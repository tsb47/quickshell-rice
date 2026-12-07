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

usage() {
    cat <<EOF
Usage: ./install.sh [options]

  --check-only    check dependencies and exit without changing files
  --yes           do not prompt before installing packages
  --no-deps       skip package installation
  --no-services   do not enable/start user services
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
    python3 python3-pil python3-numpy python3-gi libnotify-bin
    swaync cliphist wl-clipboard brightnessctl fd-find curl qalc zenity
    grim slurp kitty fuzzel playerctl pipewire wireplumber
    network-manager bluez bluez-utils upower libpam0g libpam-systemd
    gsettings-desktop-schemas gir1.2-gtk-3.0
)
ARCH_PACKAGES=(
    quickshell hyprland hypridle hyprlock pipewire wireplumber
    networkmanager bluez bluez-utils upower swaync cliphist wl-clipboard
    brightnessctl fd curl qalc zenity grim slurp kitty fuzzel playerctl
    python-pillow python-numpy python-gobject libnotify pam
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
        brightnessctl curl matugen fc-list setpriv gsettings busctl systemctl notify-send qalc)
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
        .config/quickshell .config/hypr/rice .config/hypr/hyprland.lua
        .config/rice .config/kitty .config/foot .config/ghostty
        .config/alacritty .config/wezterm .config/swaync .config/btop
        .config/fuzzel .local/share/rice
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

install_files() {
    say "Installing shell"
    mkdir -p "$HOME_DIR/.config/quickshell/rice"
    if command -v rsync >/dev/null 2>&1; then
        rsync -a --no-owner --no-group \
            --exclude='.git' --exclude='.backups' --exclude='*.bak*' \
            --exclude='helpers' --exclude='hypr' --exclude='units' \
            --exclude='tests/.work' "$REPO/" "$HOME_DIR/.config/quickshell/rice/"
    else
        copy_tree "$REPO" "$HOME_DIR/.config/quickshell/rice"
        rm -rf "$HOME_DIR/.config/quickshell/rice/helpers" \
            "$HOME_DIR/.config/quickshell/rice/hypr" \
            "$HOME_DIR/.config/quickshell/rice/units"
    fi

    say "Installing helpers and palette command"
    mkdir -p "$HOME_DIR/.local/bin" "$HOME_DIR/.local/share/rice"
    install -m 755 "$REPO"/helpers/bin/* "$HOME_DIR/.local/bin/"
    cp -a "$REPO"/helpers/lib/. "$HOME_DIR/.local/share/rice/"
    # The repository carries the author's home path in a few fallbacks; rewrite
    # those in the installed copies only.
    while IFS= read -r file; do
        sed -i "s#/home/tom#$HOME_DIR#g" "$file"
    done < <(grep -Il '/home/tom' "$HOME_DIR"/.local/bin/rice-* "$HOME_DIR"/.local/share/rice/*.py "$HOME_DIR"/.local/share/rice/system-sleep/* 2>/dev/null || true)
    find "$HOME_DIR/.local/share/rice" -type f -name '*.py' -exec chmod 644 {} +
    find "$HOME_DIR/.local/share/rice" -type f -perm /111 -exec chmod 755 {} + 2>/dev/null || true

    say "Installing Hyprland rice configuration"
    mkdir -p "$HOME_DIR/.config/hypr/rice"
    for file in "$REPO"/hypr/*.lua; do
        [ "$(basename "$file")" = hyprland.lua ] && continue
        install -m 644 "$file" "$HOME_DIR/.config/hypr/rice/"
    done
    if [ ! -e "$HOME_DIR/.config/hypr/hyprland.lua" ]; then
        install -m 644 "$REPO/hypr/hyprland.lua" "$HOME_DIR/.config/hypr/hyprland.lua"
    elif ! grep -q 'hypr/rice' "$HOME_DIR/.config/hypr/hyprland.lua"; then
        warn "Existing ~/.config/hypr/hyprland.lua does not load ~/.config/hypr/rice/*.lua."
        warn "Add: dofile((os.getenv('HOME') or '') .. '/.config/hypr/rice/monitors.lua') and the other rice files."
    fi

    say "Installing user units"
    mkdir -p "$HOME_DIR/.config/systemd/user"
    for unit in "$REPO"/units/*.service "$REPO"/units/*.timer; do
        [ -e "$unit" ] || continue
        destination="$HOME_DIR/.config/systemd/user/$(basename "$unit")"
        sed "s#/home/tom#$HOME_DIR#g" "$unit" > "$destination"
        chmod 644 "$destination"
    done
    systemctl --user daemon-reload 2>/dev/null || true

    if [ ! -s "$HOME_DIR/.config/rice/look.json" ]; then
        mkdir -p "$HOME_DIR/.config/rice"
        /usr/bin/python3 "$HOME_DIR/.local/bin/rice-stage" get > "$HOME_DIR/.config/rice/look.json"
        say "Created initial look.json"
    fi
    if [ ! -e "$HOME_DIR/.config/rice/logrotate.conf" ]; then
        install -m 644 "$REPO/config/logrotate.conf" "$HOME_DIR/.config/rice/logrotate.conf"
    fi
}

enable_services() {
    [ "$NO_SERVICES" -eq 1 ] && return
    say "Enabling user services"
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
        rice-lid.service rice-logrotate.timer rice-agent-usage.timer
    )
    for unit in "${units[@]}"; do
        if [ -e "$HOME_DIR/.config/systemd/user/$unit" ]; then
            systemctl --user enable --now "$unit" >/dev/null 2>&1 || warn "Could not start $unit"
        fi
    done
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
