#!/usr/bin/env bash
# Install the rice Quickshell desktop on Ubuntu/Debian or Arch.
set -euo pipefail

REPO=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
HOME_DIR=${HOME:?HOME is not set}
STAMP=$(date +%Y%m%d-%H%M%S)
BACKUP="$HOME_DIR/.local/state/desktop-backups/rice-install-$STAMP"
CHECK_ONLY=0
ASSUME_YES=0
NO_SERVICES=0
NO_DEPS=0
NO_START=0

usage() {
    cat <<EOF
Usage: ./install.sh [options]

  --check-only    check dependencies and exit without changing files
  --yes           do not prompt before installing packages
  --no-deps       skip package installation
  --no-services   do not enable/start user services
  --no-start      do not reload Hyprland or start the shell after install
  -h, --help      show this help

The installer backs up existing rice, Hyprland, terminal, notification and
systemd configuration under:
  $HOME_DIR/.local/state/desktop-backups/rice-install-<timestamp>/
EOF
}

say() { printf '\033[1;34m::\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m warning:\033[0m %s\n' "$*" >&2; }
die() { printf '\033[1;31m error:\033[0m %s\n' "$*" >&2; exit 1; }

for arg in "$@"; do
    case "$arg" in
        --check-only) CHECK_ONLY=1 ;;
        --yes|-y) ASSUME_YES=1 ;;
        --no-deps) NO_DEPS=1 ;;
        --no-services) NO_SERVICES=1 ;;
        --no-start) NO_START=1 ;;
        -h|--help) usage; exit 0 ;;
        *) die "Unknown option: $arg" ;;
    esac
done

[ "$(id -u)" -eq 0 ] && die "Run this as your desktop user, not root."

run_root() {
    if [ "$(id -u)" -eq 0 ]; then "$@"; else sudo "$@"; fi
}

distro_id() {
    [ -r /etc/os-release ] || return 1
    # shellcheck disable=SC1091
    . /etc/os-release
    printf '%s %s' "${ID:-}" "${ID_LIKE:-}"
}

DISTRO=$(distro_id || true)
case "$DISTRO" in
    *arch*) FAMILY=arch ;;
    *ubuntu*|*debian*) FAMILY=debian ;;
    *) die "Unsupported distribution ($DISTRO). This installer supports Ubuntu/Debian and Arch." ;;
esac

UBUNTU_PACKAGES=(
    python3 python3-pil python3-numpy python3-gi libnotify-bin cava
    swaync cliphist wl-clipboard brightnessctl fd-find curl qalc zenity
    grim slurp kitty fuzzel playerctl pipewire wireplumber pipewire-pulse pipewire-alsa
    network-manager bluez bluez-utils upower libpam0g libpam-systemd
    gsettings-desktop-schemas gir1.2-gtk-3.0 xdg-desktop-portal-gtk
    blueman pavucontrol network-manager-gnome pulseaudio-utils xdg-utils btop gnome-calendar
    fonts-noto-core fonts-jetbrains-mono vim qt6ct qt5ct qt-style-kvantum
)
ARCH_PACKAGES=(
    quickshell hyprland hypridle hyprlock hyprsunset pipewire wireplumber pipewire-pulse pipewire-alsa
    networkmanager bluez bluez-utils upower swaync cliphist wl-clipboard
    brightnessctl fd curl qalc zenity grim slurp kitty fuzzel playerctl
    python-pillow python-numpy python-gobject libnotify pam cava
    blueman pavucontrol network-manager-applet libpulse xdg-utils btop gnome-calendar
    xdg-desktop-portal-hyprland noto-fonts ttf-jetbrains-mono-nerd
    vim qt6ct qt5ct kvantum
)
AUR_PACKAGES=(awww matugen)

install_deps() {
    say "Checking package manager dependencies"
    if [ "$FAMILY" = debian ]; then
        run_root apt-get update
        local available=() missing=()
        for package in "${UBUNTU_PACKAGES[@]}"; do
            if apt-cache show "$package" >/dev/null 2>&1; then available+=("$package"); else missing+=("$package"); fi
        done
        if [ "${#available[@]}" -gt 0 ]; then
            run_root env DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends "${available[@]}"
        fi
        for package in "${missing[@]}"; do
            warn "Ubuntu package not available in the configured repositories: $package"
        done
        warn "Quickshell, awww and matugen are not installed by apt on Ubuntu; see README if they are missing below."
    else
        local available=() missing=() aur=("${AUR_PACKAGES[@]}")
        for package in "${ARCH_PACKAGES[@]}"; do
            if pacman -Si "$package" >/dev/null 2>&1; then available+=("$package"); else missing+=("$package"); fi
        done
        if [ "${#available[@]}" -gt 0 ]; then
            run_root pacman -S --needed --noconfirm "${available[@]}"
        fi
        for package in "${missing[@]}"; do
            warn "Arch package not available in the official repositories: $package"
            aur+=("$package")
        done
        if command -v yay >/dev/null 2>&1; then
            yay -S --needed --noconfirm "${aur[@]}" || warn "AUR install failed for: ${aur[*]}"
        elif command -v paru >/dev/null 2>&1; then
            paru -S --needed --noconfirm "${aur[@]}" || warn "AUR install failed for: ${aur[*]}"
        else
            warn "Install the AUR packages manually: ${aur[*]}"
        fi
    fi
    if ! command -v matugen >/dev/null 2>&1; then
        say "Downloading matugen"
        matugen_url=$(curl -fsSL --max-time 20 https://api.github.com/repos/InioX/matugen/releases/latest |
            python3 -c 'import json,sys; print(next((a["browser_download_url"] for a in json.load(sys.stdin).get("assets",[]) if "x86_64" in a["name"] and a["name"].endswith(".tar.gz")), ""))' 2>/dev/null || true)
        if [ -n "$matugen_url" ]; then
            mkdir -p "$HOME_DIR/.local/bin"
            temporary=$(mktemp -d)
            if curl -fsSL --max-time 60 "$matugen_url" | tar -xz -C "$temporary"; then
                find "$temporary" -type f -name matugen -exec install -m 755 {} "$HOME_DIR/.local/bin/matugen" \;
            fi
            rm -rf "$temporary"
        else
            warn "Could not find a matugen release download; install matugen manually."
        fi
    fi
    if ! python3 -c 'import PIL, numpy' >/dev/null 2>&1; then
        say "Installing Python image/numpy helpers with pip"
        python3 -m pip install --user --break-system-packages pillow numpy >/dev/null 2>&1 || \
            warn "Install python3-pil and python3-numpy (or pip install pillow numpy)."
    fi
}

check_deps() {
    local critical=(qs hyprctl python3)
    local wanted=(pactl nmcli bluetoothctl upower awww swaync-client cliphist wl-copy
        brightnessctl curl matugen fc-list setpriv gsettings busctl systemctl notify-send qalc cava
        xdg-open blueman-manager pavucontrol nm-connection-editor btop paplay gnome-calendar
        vim kvantummanager wpctl hyprlock hypridle hyprsunset firefox nautilus)
    local missing=()
    for command in "${critical[@]}"; do
        command -v "$command" >/dev/null 2>&1 || missing+=("$command")
    done
    for command in "${wanted[@]}"; do
        command -v "$command" >/dev/null 2>&1 || warn "Optional command not found: $command"
    done
    if ! command -v fd >/dev/null 2>&1; then
        if command -v fdfind >/dev/null 2>&1; then
            mkdir -p "$HOME_DIR/.local/bin"
            ln -sf "$(command -v fdfind)" "$HOME_DIR/.local/bin/fd"
            say "Linked fd to fdfind"
        else
            warn "fd/fdfind not found; launcher file search will be unavailable."
        fi
    fi
    if command -v fc-list >/dev/null 2>&1 && ! fc-list 2>/dev/null | grep -i 'JetBrainsMono Nerd' >/dev/null; then
        warn "JetBrainsMono Nerd Font not found; icon glyphs may fall back to another font."
    fi
    if [ "${#missing[@]}" -gt 0 ]; then
        printf 'Missing required commands: %s\n' "${missing[*]}" >&2
        return 1
    fi
    return 0
}

backup() {
    say "Backing up existing configuration to $BACKUP"
    mkdir -p "$BACKUP/files"
    local paths=(
        .config/quickshell .config/hypr .config/rice
        .config/kitty .config/foot .config/ghostty .config/alacritty
        .config/wezterm .config/swaync .config/btop .config/fuzzel
        .config/nvim/plugin/rice.vim .config/nvim/colors
        .vim/plugin/rice.vim .vim/colors .local/share/rice
    )
    ( cd "$HOME_DIR" && for path in "${paths[@]}"; do
        if [ -e "$path" ] || [ -L "$path" ]; then
            cp -a --parents "$path" "$BACKUP/files/"
        fi
    done ) || die "Could not back up the existing configuration."
    ( cd "$HOME_DIR" && find .local/bin -maxdepth 1 -type f -name 'rice-*' -print0 |
        xargs -0 -r cp -a --parents -t "$BACKUP/files" ) || true
    ( cd "$HOME_DIR" && find .config/systemd/user -maxdepth 1 \( -name 'rice-*.service' -o -name 'rice-*.timer' \) -print0 |
        xargs -0 -r cp -a --parents -t "$BACKUP/files" ) || true
    ( cd "$BACKUP" && find files -type f > manifest.txt )
    tar -czf "$BACKUP/files.tar.gz" -C "$BACKUP" files
    say "Backup: $BACKUP"
}

copy_tree() {
    local source=$1 target=$2
    mkdir -p "$target"
    if command -v rsync >/dev/null 2>&1; then
        rsync -a --no-owner --no-group "$source/" "$target/"
    else
        cp -a "$source/." "$target/"
    fi
}

install_default_wallpaper() {
    local target="$HOME_DIR/.local/share/rice/wallpapers/rice-default.png"
    [ -f "$target" ] && return 0
    mkdir -p "$(dirname "$target")"
    /usr/bin/python3 - "$target" <<'PY' || return 1
import sys

from PIL import Image

path = sys.argv[1]
try:
    import numpy as np
except Exception:
    Image.new("RGB", (1920, 1080), (15, 20, 23)).save(path)
    raise SystemExit(0)

width, height = 1920, 1080
y, x = np.mgrid[0:height, 0:width]
top = np.array([0x0F, 0x14, 0x17], dtype=float)
bottom = np.array([0x1A, 0x1B, 0x26], dtype=float)
base = top[None, None, :] + (bottom - top)[None, None, :] * (y[..., None] / (height - 1))
cx, cy = 0.72, 0.38
distance = np.sqrt(((x / width) - cx) ** 2 + ((y / height) - cy) ** 2)
glow = np.clip(1 - distance / 0.62, 0, 1) ** 2.1
accent = (np.array([0x8F, 0xCE, 0xF3], dtype=float) * 0.55
          + np.array([0xCA, 0xC1, 0xEA], dtype=float) * 0.45)
base = base * (1 - 0.52 * glow[..., None]) + accent[None, None, :] * (0.52 * glow[..., None])
vignette = np.clip(1 - 0.45 * np.sqrt(((x / width - 0.5) * 1.35) ** 2
                                      + ((y / height - 0.5) * 0.95) ** 2), 0, 1)
base *= vignette[..., None]
Image.fromarray(np.clip(base, 0, 255).astype("uint8")).save(path, optimize=True)
PY
}

install_files() {
    say "Installing shell"
    local shell_target="$HOME_DIR/.config/quickshell/rice"
    local shell_copy=1
    if [ -d "$shell_target" ]; then
        if [ "$REPO" -ef "$shell_target" ]; then
            say "Repository is already the active shell; keeping its files in place"
            shell_copy=0
        elif [[ "$REPO" == "$shell_target/"* ]]; then
            warn "Repository lives inside the shell target; not deleting the target."
            shell_copy=0
        fi
    fi
    if [ "$shell_copy" -eq 1 ]; then
        # Replace stale/renamed QML from an earlier rice rather than layering it.
        rm -rf "$shell_target"
        mkdir -p "$shell_target"
        if command -v rsync >/dev/null 2>&1; then
            rsync -a --no-owner --no-group \
                --exclude='.git' --exclude='.backups' --exclude='*.bak*' \
                --exclude='__pycache__' --exclude='*.pyc' \
                --exclude='helpers' --exclude='hypr' --exclude='units' \
                --exclude='assets' --exclude='tests/.work' "$REPO/" "$shell_target/"
        else
            copy_tree "$REPO" "$shell_target"
            rm -rf "$shell_target/helpers" "$shell_target/hypr" "$shell_target/units" "$shell_target/assets"
            find "$shell_target" -name __pycache__ -type d -prune -exec rm -rf {} + 2>/dev/null || true
        fi
    fi

    say "Installing helpers and palette command"
    mkdir -p "$HOME_DIR/.local/bin" "$HOME_DIR/.local/share/rice"
    for file in "$REPO"/helpers/bin/*; do
        [ -f "$file" ] || continue
        install -m 755 "$file" "$HOME_DIR/.local/bin/"
    done
    cp -a "$REPO"/helpers/lib/. "$HOME_DIR/.local/share/rice/"
    find "$HOME_DIR/.local/share/rice" "$HOME_DIR/.local/bin" -maxdepth 2 \
        -name __pycache__ -type d -prune -exec rm -rf {} + 2>/dev/null || true
    # The repository carries the author's home path in a few fallbacks; rewrite
    # those in the installed copies only.
    while IFS= read -r file; do
        sed -i "s#/home/tom#$HOME_DIR#g" "$file"
    done < <(grep -Il '/home/tom' "$HOME_DIR"/.local/bin/rice-* "$HOME_DIR"/.local/share/rice/*.py "$HOME_DIR"/.local/share/rice/system-sleep/* 2>/dev/null || true)
    find "$HOME_DIR/.local/share/rice" -type f -name '*.py' -exec chmod 644 {} +
    find "$HOME_DIR/.local/share/rice" -type f -perm /111 -exec chmod 755 {} + 2>/dev/null || true

    say "Installing Vim theme loader"
    mkdir -p "$HOME_DIR/.vim/plugin" "$HOME_DIR/.vim/colors"
    install -m 644 "$REPO/config/vim/rice.vim" "$HOME_DIR/.vim/plugin/rice.vim"
    if [ -d "$HOME_DIR/.config/nvim" ]; then
        mkdir -p "$HOME_DIR/.config/nvim/plugin" "$HOME_DIR/.config/nvim/colors"
        install -m 644 "$REPO/config/vim/rice.vim" "$HOME_DIR/.config/nvim/plugin/rice.vim"
    fi

    say "Installing Hyprland rice configuration"
    rm -rf "$HOME_DIR/.config/hypr/rice"
    mkdir -p "$HOME_DIR/.config/hypr/rice"
    for file in "$REPO"/hypr/*.lua; do
        [ "$(basename "$file")" = hyprland.lua ] && continue
        install -m 644 "$file" "$HOME_DIR/.config/hypr/rice/"
    done
    if [ -e "$HOME_DIR/.config/hypr/hyprland.conf" ]; then
        mv -f "$HOME_DIR/.config/hypr/hyprland.conf" "$HOME_DIR/.config/hypr/hyprland.conf.rice-backup"
        warn "Moved the existing hyprland.conf aside; the rice uses hyprland.lua."
    fi
    install -m 644 "$REPO/hypr/hyprland.lua" "$HOME_DIR/.config/hypr/hyprland.lua"

    say "Installing user units"
    mkdir -p "$HOME_DIR/.config/systemd/user"
    for unit in "$REPO"/units/*.service "$REPO"/units/*.timer; do
        [ -e "$unit" ] || continue
        destination="$HOME_DIR/.config/systemd/user/$(basename "$unit")"
        sed "s#/home/tom#$HOME_DIR#g" "$unit" > "$destination"
        chmod 644 "$destination"
    done
    systemctl --user daemon-reload 2>/dev/null || true

    say "Installing wallpaper library"
    if [ -d "$REPO/assets/wallpapers" ]; then
        mkdir -p "$HOME_DIR/Pictures/wallpapers"
        if command -v rsync >/dev/null 2>&1; then
            rsync -a --ignore-existing --exclude='README.md' \
                "$REPO/assets/wallpapers/" "$HOME_DIR/Pictures/wallpapers/"
        else
            cp -an "$REPO/assets/wallpapers/." "$HOME_DIR/Pictures/wallpapers/"
        fi
    fi

    local look="$HOME_DIR/.config/rice/look.json"
    if [ ! -s "$look" ]; then
        mkdir -p "$HOME_DIR/.config/rice"
        /usr/bin/python3 "$HOME_DIR/.local/bin/rice-stage" get > "$look"
        say "Created initial look.json"
    fi
    if install_default_wallpaper; then
        say "Prepared the default wallpaper fallback"
    else
        warn "Could not create a default wallpaper; choose one in the wallpaper picker."
    fi
    local wallpaper
    wallpaper=$(/usr/bin/python3 - "$look" <<'PY'
import json
import sys
try:
    print(json.load(open(sys.argv[1])).get("wallpaper", ""))
except (OSError, ValueError):
    print("")
PY
)
    if [ -z "$wallpaper" ] || [ ! -f "$wallpaper" ]; then
        wallpaper="$HOME_DIR/Pictures/wallpapers/Favourite Wallpapers/138032536_p0.jpg"
        [ -f "$wallpaper" ] || wallpaper="$HOME_DIR/.local/share/rice/wallpapers/rice-default.png"
        if [ -f "$wallpaper" ]; then
            # Record the default without trying to display it: a TTY install
            # has no compositor yet, and rice-stage would roll the setting back.
            /usr/bin/python3 - "$look" "$wallpaper" <<'PY'
import json
import os
import sys
from pathlib import Path

path = Path(sys.argv[1])
try:
    data = json.loads(path.read_text())
except (OSError, ValueError):
    data = {}
data["wallpaper"] = sys.argv[2]
temporary = path.with_name(path.name + ".rice-tmp")
temporary.write_text(json.dumps(data, indent=2) + "\n")
os.replace(temporary, path)
PY
            say "Set the default wallpaper; choose your own in the wallpaper picker."
        fi
    fi
    # Seed the generated Hyprland and idle files even when a profile already exists.
    /usr/bin/python3 "$HOME_DIR/.local/bin/rice-stage" apply '{}' >/dev/null 2>&1 || warn "Could not generate the initial Hyprland settings."
    if [ -n "$wallpaper" ] && [ -f "$wallpaper" ]; then
        "$HOME_DIR/.local/bin/rice-theme" apply --install --wallpaper "$wallpaper" >/dev/null 2>&1 || warn "Theme generation will finish when the shell starts."
    fi
    if [ ! -e "$HOME_DIR/.config/rice/logrotate.conf" ]; then
        sed "s#/home/tom#${HOME_DIR}#g" "$REPO/config/logrotate.conf" > "$HOME_DIR/.config/rice/logrotate.conf"
        chmod 644 "$HOME_DIR/.config/rice/logrotate.conf"
    fi
}

replace_conflicts() {
    say "Replacing conflicting panels, notification daemons and theme watchers"
    local units=(
        waybar.service polybar.service swaync.service hyprsunset.service
        hyprpaper.service swww.service swaybg.service dunst.service mako.service
        wallust.service wallust-theme.service ryoku-cliphist-watch.service
    )
    for unit in "${units[@]}"; do
        systemctl --user disable --now "$unit" >/dev/null 2>&1 || true
        systemctl --user mask "$unit" >/dev/null 2>&1 || true
    done
    # Kill copies that were started outside systemd; the rice starts its own.
    for proc in waybar polybar hyprpaper swww-daemon swaybg dunst mako wallust; do
        pkill -x "$proc" >/dev/null 2>&1 || true
    done
    systemctl --user daemon-reload 2>/dev/null || true
    # Keep notifications working after stopping a previous daemon.
    if command -v swaync >/dev/null 2>&1 && ! pgrep -x swaync >/dev/null 2>&1; then
        mkdir -p "$HOME_DIR/.local/state/rice"
        setsid swaync >> "$HOME_DIR/.local/state/rice/swaync.log" 2>&1 &
    fi
}

enable_services() {
    [ "$NO_SERVICES" -eq 1 ] && return
    say "Enabling user services"
    replace_conflicts
    # Earlier releases installed one unit per watcher. Stop and remove those so
    # the old processes cannot compete with rice-watch for the same locks.
    for legacy in rice-theme-watch rice-power-policy rice-audio-route \
                  rice-display-autoload rice-agent-crash-notify; do
        if [ -e "$HOME_DIR/.config/systemd/user/$legacy.service" ]; then
            systemctl --user disable --now "$legacy.service" >/dev/null 2>&1 || true
            rm -f "$HOME_DIR/.config/systemd/user/$legacy.service"
        fi
    done
    systemctl --user daemon-reload 2>/dev/null || true
    local units=(
        rice-watch.service rice-nightlight.service rice-battery-effects.service
        rice-lid.service rice-cliphist.service rice-browser-standby.service
        rice-agent-core-limit.service hypridle.service
        rice-logrotate.timer rice-agent-usage.timer
    )
    for unit in "${units[@]}"; do
        if [ -e "$HOME_DIR/.config/systemd/user/$unit" ] || systemctl --user cat "$unit" >/dev/null 2>&1; then
            systemctl --user enable --now "$unit" >/dev/null 2>&1 || warn "Could not start $unit"
        fi
    done
}

start_rice() {
    [ "$NO_SERVICES" -eq 1 ] && return 1
    [ "$NO_START" -eq 1 ] && return 1
    if [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] && command -v hyprctl >/dev/null 2>&1; then
        say "Reloading Hyprland and starting the rice"
        hyprctl reload >/dev/null 2>&1 || warn "Could not reload Hyprland; run: hyprctl reload"
        "$HOME_DIR/.local/bin/rice-start" --restart >/dev/null 2>&1 || warn "Could not start the shell; run: rice-start --restart"
        return 0
    fi
    return 1
}

say "Rice installer for $FAMILY"
if [ "$CHECK_ONLY" -eq 1 ]; then
    check_deps || exit 1
    say "Dependency check passed (optional tools may still be missing)"
    exit 0
fi

if [ "$NO_DEPS" -eq 0 ]; then
    if [ "$ASSUME_YES" -eq 0 ]; then
        say "Packages will be installed with the system package manager."
        read -r -p "Continue with dependency installation? [Y/n] " answer
        case "$answer" in [nN]*) NO_DEPS=1 ;; esac
    fi
    [ "$NO_DEPS" -eq 0 ] && install_deps
fi

check_deps || die "Install the required commands above, then rerun ./install.sh --check-only."
backup
install_files
enable_services
started=0
if start_rice; then started=1; fi

if [ "$started" -eq 1 ]; then
    cat <<EOF

Rice installed and the running session was switched over.

The previous panels, notification daemons and theme watchers were stopped and
masked so only the rice versions start.

If you use a different terminal profile, include the generated files:
  kitty:     include ~/.config/rice/theme/kitty.conf
  ghostty:   config-file = ~/.config/rice/theme/ghostty.conf
  foot:      include=~/.config/rice/theme/foot.ini
  alacritty: import ["~/.config/rice/theme/alacritty.toml"]

Terminal palettes:
  rice-terminal-palette list
  rice-terminal-palette choose
  rice-terminal-palette auto

Backup: $BACKUP
EOF
else
    cat <<EOF

Rice installed.

Next:
  1. Re-read Hyprland and start the shell:
       hyprctl reload
       ~/.local/bin/rice-start --restart
  2. If you use a different terminal profile, include the generated files:
       kitty:     include ~/.config/rice/theme/kitty.conf
       ghostty:   config-file = ~/.config/rice/theme/ghostty.conf
       foot:      include=~/.config/rice/theme/foot.ini
       alacritty: import ["~/.config/rice/theme/alacritty.toml"]
  3. Terminal palettes:
       rice-terminal-palette list
       rice-terminal-palette choose
       rice-terminal-palette auto
     Auto mode follows the wallpaper's complementary palette on every change.

Backup: $BACKUP
EOF
fi
