#!/usr/bin/env bash
# Quick Kali rice: i3, i3status, rofi, tmux, wallpaper, fonts.
# Pentest tools live in tools/install-tools.sh.
#
#   ./install.sh            packages + fonts + copy configs into place
#   ./install.sh --no-apt   skip apt (configs and fonts only)
#   ./install.sh --link     symlink configs to this clone instead of copying
#                           (edits land in the repo, but keep the clone around)
#
# Existing files are moved to <name>.bak.<timestamp> before anything is replaced.
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STAMP="$(date +%Y%m%d-%H%M%S)"
DO_APT=1
MODE=copy

for arg in "$@"; do
    case "$arg" in
        --no-apt) DO_APT=0 ;;
        --link)   MODE=link ;;
        --copy)   MODE=copy ;;
        -h|--help) sed -n '2,9p' "$0"; exit 0 ;;
        *) echo "Unknown option: $arg"; exit 1 ;;
    esac
done

say() { printf '\n[*] %s\n' "$*"; }

PACKAGES=(
    i3-wm i3status rofi feh dex        # window manager, bar, launcher, wallpaper, autostart
    tmux xclip alacritty                # multiplexer, clipboard, terminal for the vpn-tui window
    x11-xserver-utils                   # xrdb, xsetroot
    network-manager-gnome               # nm-applet
    pulseaudio-utils                    # pactl for the volume keys
    openvpn python3                     # vpn-tui
    curl unzip fontconfig
)

# ---- packages ---------------------------------------------------------------
if [ "$DO_APT" -eq 1 ]; then
    say "Installing packages (sudo)"
    sudo apt-get update
    sudo apt-get install -y "${PACKAGES[@]}"
fi

# ---- fonts ------------------------------------------------------------------
FONT_DIR="$HOME/.local/share/fonts"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

if [ ! -f "$FONT_DIR/Inter/Inter-Medium.ttf" ]; then
    say "Fetching Inter (rsms/inter latest release)"
    url="$(curl -fsSL https://api.github.com/repos/rsms/inter/releases/latest \
        | grep -o '"browser_download_url": *"[^"]*\.zip"' | head -1 | cut -d'"' -f4)"
    curl -fsSL "$url" -o "$TMP/inter.zip"
    unzip -q "$TMP/inter.zip" -d "$TMP/inter"
    mkdir -p "$FONT_DIR/Inter"
    for w in Regular Medium SemiBold Bold Italic; do
        find "$TMP/inter" -name "Inter-$w.ttf" -exec cp {} "$FONT_DIR/Inter/" \; -quit
    done
else
    say "Inter already installed, skipping"
fi

if [ ! -f "$FONT_DIR/JetBrainsMonoNF/JetBrainsMonoNerdFont-Regular.ttf" ]; then
    say "Fetching JetBrainsMono Nerd Font"
    curl -fsSL https://github.com/ryanoasis/nerd-fonts/releases/latest/download/JetBrainsMono.zip \
        -o "$TMP/jbm.zip"
    mkdir -p "$FONT_DIR/JetBrainsMonoNF"
    # Regular + Mono variants only; Propo is not used and doubles the size.
    unzip -q -o "$TMP/jbm.zip" 'JetBrainsMonoNerdFont-*.ttf' 'JetBrainsMonoNerdFontMono-*.ttf' \
        -d "$FONT_DIR/JetBrainsMonoNF"
else
    say "JetBrainsMono Nerd Font already installed, skipping"
fi
fc-cache -f >/dev/null

# ---- configs ----------------------------------------------------------------
place() {   # place <repo-relative source> <absolute destination>
    local src="$REPO/$1" dst="$2"
    mkdir -p "$(dirname "$dst")"
    if [ -L "$dst" ] && [ "$(readlink -f "$dst")" = "$src" ]; then
        return   # already linked to this repo
    fi
    if [ -e "$dst" ] || [ -L "$dst" ]; then
        mv "$dst" "$dst.bak.$STAMP"
        echo "    backup: $dst.bak.$STAMP"
    fi
    if [ "$MODE" = link ]; then ln -s "$src" "$dst"; else cp -r "$src" "$dst"; fi
    [ "$MODE" = copy ] && [ -f "$src" ] && [ -x "$src" ] && chmod +x "$dst"
    echo "    $MODE: $dst"
}

say "Placing configs ($MODE)"
place i3/config                        "$HOME/.config/i3/config"
place i3/keybinds.txt                  "$HOME/i3-keybinds.txt"
place i3status/config                  "$HOME/.config/i3status/config"
place tmux/tmux.conf                   "$HOME/.tmux.conf"
place rofi/config.rasi                 "$HOME/.config/rofi/config.rasi"
place rofi/colors/mono.rasi            "$HOME/.config/rofi/colors/mono.rasi"
place rofi/launchers                   "$HOME/.config/rofi/launchers"
place x11/Xresources                   "$HOME/.Xresources"
place alacritty/alacritty.toml         "$HOME/.config/alacritty/alacritty.toml"
place wallpapers/metal-h.png           "$HOME/Pictures/wallpapers/metal-h.png"
place wallpapers/metal-v.png           "$HOME/Pictures/wallpapers/metal-v.png"
place bin/vpn-tui                      "$HOME/.local/bin/vpn-tui"

mkdir -p "$HOME/tmux-logs" "$HOME/vpn"   # tmux prefix+L logging, vpn-tui configs

# ---- apply live if we are inside an X/i3 session -----------------------------
if [ -n "${DISPLAY:-}" ]; then
    xrdb -merge "$HOME/.Xresources" 2>/dev/null || true
    command -v i3-msg >/dev/null && i3-msg -q reload 2>/dev/null || true
fi
if [ -n "${TMUX:-}" ]; then tmux source-file "$HOME/.tmux.conf"; fi

say "Done."
cat <<'EOF'
    - Log out and pick "i3" at the login screen if you are not in i3 yet.
    - Keybinds: ~/i3-keybinds.txt   (Mod = Alt)
    - tmux prefix is Ctrl+a. Logs go to ~/tmux-logs.
    - Drop .ovpn files in ~/vpn, then Alt+k for the VPN TUI.
EOF
