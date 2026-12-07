-- Keymap: apps, windows, workspaces, media, and the requested Mod+arrow family.
local home = os.getenv("HOME") or ""
local bin = home .. "/.local/bin/"
local lock = bin .. "rice-lock"
local qs = "qs -p " .. home .. "/.config/quickshell/rice"

local function bind(keys, description, action, options)
  local opts = options or {}
  opts.description = description
  hl.bind(keys, action, opts)
end

local function exec(keys, description, command, options)
  bind(keys, description, hl.dsp.exec_cmd(command), options)
end

-- Applications.
exec("SUPER + RETURN", "Terminal", bin .. "rice-terminal")
exec("SUPER + ALT + RETURN", "Tmux terminal", bin .. "rice-terminal tmux new-session -A -s main")
exec("SUPER + grave", "Drop-down terminal", bin .. "rice-dropdown")
exec("SUPER + comma", "System settings", qs .. " ipc call rice settings")
exec("SUPER + SHIFT + CTRL + A", "Launch OpenCode", bin .. "rice-agent launch")
exec("SUPER + CTRL + X", "Agents panel", qs .. " ipc call rice open agent")
exec("SUPER + B", "Browser", "firefox")
exec("SUPER + E", "Files", "nautilus")
exec("SUPER + SHIFT + N", "Editor", bin .. "rice-terminal -e nvim")
exec("SUPER + SPACE", "Application launcher (toggle)", bin .. "rice-launcher")
exec("SUPER + D", "Application launcher (toggle)", bin .. "rice-launcher")
exec("SUPER + SHIFT + A", "Audio mixer", "pavucontrol")
exec("SUPER + SHIFT + B", "Bluetooth menu", qs .. " ipc call rice bluetooth")

-- Window management.
bind("SUPER + mouse:272", "Drag window", hl.dsp.window.drag())
bind("SUPER + mouse:273", "Resize window", hl.dsp.window.resize())
bind("SUPER + Q", "Close window", hl.dsp.window.close())
bind("SUPER + F", "Fullscreen", hl.dsp.window.fullscreen({ mode = "fullscreen" }))
bind("SUPER + SHIFT + F", "Float window", hl.dsp.window.float({ action = "toggle" }))
bind("SUPER + P", "Pseudo tile", hl.dsp.window.pseudo())
bind("ALT + TAB", "Next window", hl.dsp.window.cycle_next())
bind("ALT + SHIFT + TAB", "Previous window", hl.dsp.window.cycle_next({ next = false }))

-- Directional focus and movement.
for _, direction in ipairs({
  { "LEFT", "left", "l" }, { "RIGHT", "right", "r" },
  { "UP", "up", "u" }, { "DOWN", "down", "d" },
}) do
  bind("SUPER + " .. direction[1], "Focus window " .. direction[2], hl.dsp.focus({ direction = direction[3] }))
  bind("SUPER + SHIFT + " .. direction[1], "Move window " .. direction[2], hl.dsp.window.move({ direction = direction[3] }))
end

-- Numbered workspaces.
for index = 1, 10 do
  local key = index % 10
  bind("SUPER + " .. key, "Workspace " .. index, hl.dsp.focus({ workspace = tostring(index) }))
  bind("SUPER + SHIFT + " .. key, "Move to workspace " .. index, hl.dsp.window.move({ workspace = tostring(index) }))
end

bind("SUPER + CTRL + LEFT", "Previous workspace", hl.dsp.focus({ workspace = "-1" }))
bind("SUPER + CTRL + RIGHT", "Next workspace (new only from occupied)", function()
  local workspace = hl.get_active_workspace()
  if not workspace or workspace.special then return end
  local current_id = tonumber(workspace.id)
  if not current_id or current_id <= 0 then return end
  local next_id = current_id + 1
  if workspace.windows > 0 or hl.get_workspace(next_id) then
    hl.dispatch(hl.dsp.focus({ workspace = tostring(next_id) }))
  end
end)

-- Window state cycle; reads live state so other fullscreen shortcuts stay in sync.
local function cycle_window_state(step)
  return function()
    local window = hl.get_active_window()
    if not window then return end
    local current = window.fullscreen >= 2 and 2 or window.fullscreen
    local next_state = (current + step) % 3
    local mode = (next_state == 1 or (next_state == 0 and current == 1)) and "maximized" or "fullscreen"
    hl.dispatch(hl.dsp.window.fullscreen({ mode = mode }))
  end
end

bind("SUPER + CTRL + UP", "Window state: normal / maximized / fullscreen", cycle_window_state(1))
bind("SUPER + CTRL + DOWN", "Window state: normal / fullscreen / maximized", cycle_window_state(-1))
bind("SUPER + CTRL + J", "Toggle tiling: side-by-side / stacked", hl.dsp.layout("togglesplit"))

-- Session tools.
exec("XF86PowerOff", "Wake / lock", bin .. "rice-wake")
exec("SUPER + L", "Lock", lock .. " lock")
exec("SUPER + V", "Clipboard history", bin .. "rice-clipboard")
exec("PRINT", "Screenshot region", bin .. "rice-screenshot region")
exec("CTRL + PRINT", "Screenshot full screen", bin .. "rice-screenshot full")
exec("SUPER + W", "Wallpaper picker", bin .. "rice-wallpaper-picker")
exec("SUPER + SHIFT + W", "Next wallpaper", bin .. "rice-wallpaper")
exec("SUPER + N", "Notification centre", "swaync-client -t")
exec("SUPER + slash", "Keyboard shortcuts", qs .. " ipc call rice shortcuts")
exec("SUPER + K", "Keyboard shortcuts", qs .. " ipc call rice shortcuts")
exec("SUPER + SHIFT + E", "Power menu", qs .. " ipc call rice power")
exec("SUPER + SHIFT + P", "Power drawer", qs .. " ipc call rice drawer power")
exec("SUPER + SHIFT + D", "Quick settings drawer", qs .. " ipc call rice drawer settings")
exec("SUPER + ALT + M", "Media drawer", qs .. " ipc call rice drawer media")
exec("SUPER + SHIFT + S", "Stage editor", qs .. " ipc call rice stage")
exec("SUPER + SHIFT + R", "Reload Hyprland", "hyprctl reload")
exec("SUPER + SHIFT + M", "Restart native bar", bin .. "rice-start --restart")

-- Media and hardware keys.
local held = { locked = true, repeating = true }
local once = { locked = true }
exec("XF86AudioRaiseVolume", "Volume up", "wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 5%+", held)
exec("XF86AudioLowerVolume", "Volume down", "wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 5%-", held)
exec("XF86AudioMute", "Mute output", "wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle", once)
exec("XF86AudioMicMute", "Mute microphone", "wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle", once)
exec("XF86MonBrightnessUp", "Brightness up", "brightnessctl set 5%+", held)
exec("XF86MonBrightnessDown", "Brightness down", "brightnessctl set 5%-", held)
exec("XF86AudioPlay", "Play / pause", "playerctl play-pause", once)
exec("XF86AudioPause", "Play / pause", "playerctl play-pause", once)
exec("XF86AudioNext", "Next track", "playerctl next", once)
exec("XF86AudioPrev", "Previous track", "playerctl previous", once)

-- BEGIN RICE DICTATION
exec("SUPER + ALT + D", "Toggle dictation", bin .. "rice-dictation toggle")
exec("SUPER + ALT + X", "Cancel dictation", bin .. "rice-dictation cancel")
-- END RICE DICTATION

-- Desktop command palette.
exec("SUPER + SHIFT + SPACE", "Desktop command palette", bin .. "rice-command-palette")
