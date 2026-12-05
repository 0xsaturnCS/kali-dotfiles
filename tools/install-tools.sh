#!/usr/bin/env bash
# Pentest tool installs for a fresh Kali box.
#
#   ./install-tools.sh                 everything
#   ./install-tools.sh rusthound caido one or more of:
#       rusthound  bloodyad  bloodhound-cli  caido  extensions
#
# Kali packages come from apt. Tools Kali does not package are pulled as
# prebuilt GitHub release binaries into /usr/local/bin (no compiling).
set -euo pipefail

BIN_DIR="${BIN_DIR:-/usr/local/bin}"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

say() { printf '\n[*] %s\n' "$*"; }

# Print the download URL of the latest release asset whose name matches $2.
gh_asset() {
    curl -fsSL "https://api.github.com/repos/$1/releases/latest" \
        | grep -o '"browser_download_url": *"[^"]*"' | cut -d'"' -f4 \
        | grep -E "$2" | head -1
}

# Extract a tarball and install the executable named $2 found inside it.
install_from_tar() {
    local tarball="$1" name="$2" dir="$TMP/x-$name" found
    mkdir -p "$dir"
    tar -xzf "$tarball" -C "$dir"
    found="$(find "$dir" -type f -name "$name" | head -1)"
    [ -n "$found" ] || { echo "    $name not found in archive"; return 1; }
    sudo install -m 755 "$found" "$BIN_DIR/$name"
    echo "    installed $BIN_DIR/$name"
}

apt_install() {
    sudo apt-get install -y "$@"
}

# ---- tools ------------------------------------------------------------------
t_rusthound() {
    say "RustHound-CE (g0h4n/RustHound-CE latest release)"
    local url
    url="$(gh_asset g0h4n/RustHound-CE 'Linux-gnu-x86_64\.tar\.gz$')"
    curl -fsSL "$url" -o "$TMP/rh.tar.gz"
    curl -fsSL "$url.sha256" -o "$TMP/rh.sha256"
    # .sha256 holds the hash (and maybe a filename); compare the hash only.
    if [ "$(awk '{print $1}' "$TMP/rh.sha256")" != "$(sha256sum "$TMP/rh.tar.gz" | awk '{print $1}')" ]; then
        echo "    checksum mismatch, not installing"; return 1
    fi
    install_from_tar "$TMP/rh.tar.gz" rusthound-ce
}

t_bloodyad() {
    say "bloodyAD (apt)"
    apt_install bloodyad
}

t_bloodhound_cli() {
    say "bloodhound-cli (SpecterOps/bloodhound-cli latest release)"
    # BloodHound CE runs in Docker; bloodhound-cli drives docker compose.
    apt_install docker.io docker-compose
    local url
    url="$(gh_asset SpecterOps/bloodhound-cli 'linux-amd64\.tar\.gz$')"
    curl -fsSL "$url" -o "$TMP/bh.tar.gz"
    curl -fsSL "$url.md5" -o "$TMP/bh.md5"
    if [ "$(awk '{print $1}' "$TMP/bh.md5")" != "$(md5sum "$TMP/bh.tar.gz" | awk '{print $1}')" ]; then
        echo "    checksum mismatch, not installing"; return 1
    fi
    install_from_tar "$TMP/bh.tar.gz" bloodhound-cli
    if ! id -nG "$USER" | grep -qw docker; then
        sudo usermod -aG docker "$USER"
        echo "    added $USER to the docker group (log out and back in)"
    fi
    echo "    first run: bloodhound-cli install"
}

t_caido() {
    say "Caido desktop + CLI (apt)"
    apt_install caido caido-cli
}

# Firefox ESR: an enterprise policy installs the extensions from
# addons.mozilla.org on next launch. Users can disable them but not remove them.
# Chromium: same idea through the managed policy directory.
t_extensions() {
    say "Browser extensions: Wappalyzer + FoxyProxy"
    local ff_policy=/usr/lib/firefox-esr/distribution/policies.json
    if [ -f "$ff_policy" ]; then
        sudo cp -n "$ff_policy" "$ff_policy.orig"
        sudo python3 - "$ff_policy" <<'PY'
import json, sys
path = sys.argv[1]
with open(path) as f:
    data = json.load(f)
ext = data.setdefault("policies", {}).setdefault("ExtensionSettings", {})
amo = "https://addons.mozilla.org/firefox/downloads/latest/{}/latest.xpi"
for ext_id, slug in {
    "wappalyzer@crunchlabz.com": "wappalyzer",
    "foxyproxy@eric.h.jung": "foxyproxy-standard",
}.items():
    ext[ext_id] = {"installation_mode": "normal_installed", "install_url": amo.format(slug)}
with open(path, "w") as f:
    json.dump(data, f, indent=2)
PY
        echo "    firefox-esr: policy written to $ff_policy (restart Firefox)"
        echo "    note: a firefox-esr package upgrade can reset this file; rerun this step"
    else
        echo "    firefox-esr not found, skipping"
    fi

    if command -v chromium >/dev/null; then
        sudo mkdir -p /etc/chromium/policies/managed
        sudo tee /etc/chromium/policies/managed/extensions.json >/dev/null <<'JSON'
{
  "ExtensionInstallForcelist": [
    "gppongmhjkpfnbhagpmjfkannfbllamg;https://clients2.google.com/service/update2/crx",
    "gcknhkkoolaabfmlnjonogaaifnjlfnp;https://clients2.google.com/service/update2/crx"
  ]
}
JSON
        echo "    chromium: policy written to /etc/chromium/policies/managed/extensions.json"
    fi
}

# ---- dispatch ---------------------------------------------------------------
ALL=(rusthound bloodyad bloodhound-cli caido extensions)
[ $# -eq 0 ] && set -- "${ALL[@]}"

sudo -v
sudo apt-get update -qq
for t in "$@"; do
    case "$t" in
        rusthound)      t_rusthound ;;
        bloodyad)       t_bloodyad ;;
        bloodhound-cli) t_bloodhound_cli ;;
        caido)          t_caido ;;
        extensions)     t_extensions ;;
        -h|--help)      sed -n '2,9p' "$0"; exit 0 ;;
        *) echo "Unknown tool: $t (choose from: ${ALL[*]})"; exit 1 ;;
    esac
done
say "Done."
