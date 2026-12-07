#!/bin/sh
set -eu
source_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
lock_xml="$HOME/.local/share/ryoku-native/compat/wayland/hyprland-lock-notify-v1.xml"
wayland-scanner client-header "$lock_xml" "$source_dir/lock-notify-client.h"
wayland-scanner private-code "$lock_xml" "$source_dir/lock-notify-protocol.c"
wayland-scanner client-header "$source_dir/output-power.xml" "$source_dir/output-power-client.h"
wayland-scanner private-code "$source_dir/output-power.xml" "$source_dir/output-power-protocol.c"
cc -O2 -Wall -Wextra -Werror "$source_dir/activity.c" \
    "$source_dir/lock-notify-protocol.c" "$source_dir/output-power-protocol.c" \
    $(pkg-config --cflags --libs wayland-client) -o "$source_dir/rice-session-activity"
