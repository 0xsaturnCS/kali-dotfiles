#!/usr/bin/env bash
# Trim a Kali VM running i3: fewer background processes at login and boot,
# less disk used. Safe to run more than once.
#
#   ./optimize.sh
#
# Undo notes are printed next to each step.
set -euo pipefail

say() { printf '\n[*] %s\n' "$*"; }

# ---- login: applets i3 does not need (per user, no sudo) ---------------------
# A Hidden=true copy in ~/.config/autostart overrides the system entry.
say "Hiding unneeded autostart applets (undo: rm ~/.config/autostart/<name>.desktop)"
mkdir -p "$HOME/.config/autostart"
for name in blueman print-applet xiccd; do
    printf '[Desktop Entry]\nHidden=true\n' > "$HOME/.config/autostart/$name.desktop"
    echo "    $name"
done
pkill -f blueman-applet 2>/dev/null || true
pkill -f system-config-printer/applet.py 2>/dev/null || true
pkill -x xiccd 2>/dev/null || true

sudo -v

# ---- boot: services a VM does not need -----------------------------------------
say "Disabling boot services (undo: sudo systemctl enable <unit>)"
for unit in \
    smartmontools.service \
    NetworkManager-wait-online.service \
    cups.path \
    apt-daily.timer apt-daily-upgrade.timer; do
    if systemctl list-unit-files "$unit" --no-legend 2>/dev/null | grep -q .; then
        sudo systemctl disable --now "$unit" >/dev/null 2>&1 && echo "    $unit"
    fi
done

# Docker only starts when something uses it (bloodhound-cli, docker ps, ...).
if systemctl list-unit-files docker.service --no-legend 2>/dev/null | grep -q .; then
    say "Docker: start on demand instead of at boot (undo: sudo systemctl enable docker containerd)"
    sudo systemctl enable docker.socket >/dev/null 2>&1
    sudo systemctl disable --now docker.service containerd.service >/dev/null 2>&1 || true
    echo "    docker.socket listening, daemon stopped until first use"
fi

# ---- disk ----------------------------------------------------------------------
say "Capping the systemd journal at 100M"
sudo mkdir -p /etc/systemd/journald.conf.d
printf '[Journal]\nSystemMaxUse=100M\n' | sudo tee /etc/systemd/journald.conf.d/size.conf >/dev/null
sudo systemctl restart systemd-journald
sudo journalctl --vacuum-size=100M 2>&1 | tail -1

running="$(uname -r)"
old_kernels="$(dpkg -l 'linux-image-[0-9]*' 'linux-headers-[0-9]*' 2>/dev/null \
    | awk '/^ii/{print $2}' | grep -v -- "$running" | grep -v -- "${running%-amd64}-common" || true)"
if [ -n "$old_kernels" ]; then
    say "Removing old kernels (running $running is kept)"
    echo "$old_kernels" | sed 's/^/    /'
    # shellcheck disable=SC2086
    sudo apt-get purge -y $old_kernels >/dev/null
fi

say "Removing unused packages and the apt download cache"
sudo apt-get autoremove -y --purge >/dev/null
sudo apt-get clean

rm -rf "$HOME/.cache/pip" "$HOME"/.cache/plasma* "$HOME"/.cache/*.kcache 2>/dev/null || true

say "Done"
df -h / | awk 'NR==2{print "    disk: "$3" used, "$4" free"}'
free -h | awk 'NR==2{print "    ram:  "$3" used, "$7" available"}'
