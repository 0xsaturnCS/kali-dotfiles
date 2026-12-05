# kali-dotfiles

Monochrome i3 rice, tmux setup and pentest tool installs for a fresh Kali box. Light enough to stay fast in a VMware VM running without 3D acceleration (no compositor, no GPU terminal).

## Install

```sh
git clone https://github.com/0xsaturnCS/kali-dotfiles.git ~/kali-dotfiles
cd ~/kali-dotfiles
./install.sh
```

Then log out and choose **i3** at the login screen.

| Option | Effect |
| --- | --- |
| `--no-apt` | Skip package install, only place configs and fonts |
| `--link` | Symlink configs to the clone instead of copying. Edits then land in the repo, but deleting the clone breaks them |

By default configs are copied, so the clone can be deleted after install. Anything already in place is moved to `<file>.bak.<timestamp>` first.

## What's in it

| Path | Goes to | Notes |
| --- | --- | --- |
| `i3/config` | `~/.config/i3/config` | Mod is Alt, 2px mono borders, feh wallpaper, rofi on Alt+d |
| `i3/keybinds.txt` | `~/i3-keybinds.txt` | Short cheat sheet |
| `i3status/config` | `~/.config/i3status/config` | Nerd Font icons, CPU, RAM used/total, disk, VPN (tun0), IP, clock |
| `rofi/` | `~/.config/rofi/` | adi1090x type-1 style-1 launcher with a mono palette |
| `tmux/tmux.conf` | `~/.tmux.conf` | Prefix Ctrl+a, vi copy to clipboard, pane logging, tun0 IP in status |
| `wallpapers/` | `~/Pictures/wallpapers/` | Brushed metal, horizontal (default) and vertical |
| `bin/vpn-tui` | `~/.local/bin/vpn-tui` | VPN TUI, see below |
| `alacritty/alacritty.toml` | `~/.config/alacritty/alacritty.toml` | Mono palette with colored syntax, JetBrainsMono NF |
| `x11/Xresources` | `~/.Xresources` | Cursor theme and size |

Fonts (downloaded by the installer into `~/.local/share/fonts`): Inter for i3 and the bar, JetBrainsMono Nerd Font for icons and rofi.

## VM performance notes

`./optimize.sh` (sudo) trims a fresh VM: hides the Bluetooth, printer and colour applets, makes Docker start on demand, disables boot services a VM does not need (smartmontools, wait-online, cups, apt-daily), caps the journal at 100M, removes old kernels and clears the apt cache.


- No compositor (picom) and qterminal instead of a GPU terminal. Both matter when the VM renders on the CPU (llvmpipe). If you enable "Accelerate 3D graphics" in VMware, kitty/alacritty and picom become reasonable options.
- `vmware-user-suid-wrapper` is autostarted for clipboard sharing and auto resize.
- Kali starts `unclutter` system wide, which hides the pointer and often fails to bring it back inside VMware. The i3 config kills it on login.

## vpn-tui

Alt+k opens a floating, centered window (alacritty, falls back to qterminal) listing every `.ovpn`/`.conf` in `~/vpn` and one folder below it.

```
+- vpn ------------------+- status -------------------------+
| * htb/lab_saturn.ovpn  |  * connected                     |
|   htb/release.ovpn     |  config   htb/lab_saturn.ovpn    |
|   thm/saturn.ovpn      |  device   tun0                   |
|                        |  address  10.10.14.7             |
|                        |  uptime   00:12:41               |
+- log ------------------+----------------------------------+
| 14:50:03 Initialization Sequence Completed                |
+- enter connect  d disconnect  / filter  r rescan  q close-+
```

- The sudo password is asked inside the TUI, once per sudo timeout.
- openvpn runs as a daemon, so closing the window keeps the tunnel up. Alt+k again shows its state, or focuses the window if it is still open.
- Picking another config while connected switches over.
- The status pane also shows the highlighted config's remote, proto and dev.
- Log and pid live in `~/.cache/vpn-tui/`. Run `vpn-tui` in any terminal to use it inline.
- Configs that prompt for a username and password (`auth-user-pass` with no file) are not supported, because the daemon has no terminal to ask on.

## Tools

```sh
./tools/install-tools.sh                      # everything
./tools/install-tools.sh rusthound caido      # pick some
```

| Name | Source |
| --- | --- |
| `rusthound` | RustHound-CE latest GitHub release, sha256 checked, to `/usr/local/bin` |
| `bloodyad` | Kali apt |
| `bloodhound-cli` | SpecterOps latest GitHub release, md5 checked, plus docker.io and docker-compose. Run `bloodhound-cli install` after |
| `caido` | Kali apt (`caido`, `caido-cli`) |
| `extensions` | Wappalyzer and FoxyProxy via browser policy: Firefox ESR (`distribution/policies.json`, original kept as `.orig`) and Chromium if present. Installed on next browser start |

## Keys worth knowing

| i3 | |
| --- | --- |
| Alt+Enter | terminal |
| Alt+d | app launcher |
| Alt+Tab | window switcher |
| Alt+k | VPN TUI |
| Alt+r | resize mode |

| tmux (prefix Ctrl+a) | |
| --- | --- |
| `\|` / `-` | split side / below |
| `R` | recon layout (big top, two bottom) |
| `S` | sync panes |
| `L` | toggle logging pane to `~/tmux-logs` |
| `P` | save scrollback to file |
| Alt+arrows | switch pane, no prefix |
