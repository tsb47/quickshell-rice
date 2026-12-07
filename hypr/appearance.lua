-- Tokyo-night palette, crisp edges, no blur. Everything is kept cheap.
hl.config({
  general = {
    gaps_in = 6,
    gaps_out = 12,
    border_size = 2,
    layout = "dwindle",
    resize_on_border = true,
    allow_tearing = false,
    col = {
      active_border = "rgba(7aa2f7ee)",
      inactive_border = "rgba(414868aa)",
    },
  },
  decoration = {
    rounding = 10,
    rounding_power = 2,
    active_opacity = 1.0,
    inactive_opacity = 0.96,
    shadow = {
      enabled = true,
      range = 22,
      render_power = 3,
      color = "rgba(00000055)",
    },
    blur = { enabled = false },
  },
  animations = { enabled = true },
  dwindle = {
    preserve_split = true,
    smart_split = false,
    force_split = 0,
  },
  misc = {
    disable_hyprland_logo = true,
    disable_splash_rendering = true,
    focus_on_activate = true,
    allow_session_lock_restore = true,
    mouse_move_enables_dpms = true,
    key_press_enables_dpms = true,
  },
  xwayland = { enabled = true },
})

-- Fast, calm motion: quick settle rather than long springs.
hl.curve("riceSettle", { type = "bezier", points = { { 0.16, 1 }, { 0.3, 1 } } })
hl.animation({ leaf = "global", enabled = true, speed = 1.6, bezier = "riceSettle" })
hl.animation({ leaf = "windows", enabled = true, speed = 1.6, bezier = "riceSettle" })
hl.animation({ leaf = "windowsMove", enabled = true, speed = 1.6, bezier = "riceSettle" })
hl.animation({ leaf = "windowsIn", enabled = true, speed = 1.6, bezier = "riceSettle", style = "popin 97%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 1.2, bezier = "riceSettle", style = "popin 97%" })
hl.animation({ leaf = "fade", enabled = true, speed = 1.2, bezier = "riceSettle" })
hl.animation({ leaf = "border", enabled = true, speed = 1.6, bezier = "riceSettle" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 1.6, bezier = "riceSettle" })
hl.animation({ leaf = "layers", enabled = true, speed = 1.2, bezier = "riceSettle" })

-- Stage editor overrides, generated from ~/.config/rice/look.json.
local generated = (os.getenv("HOME") or "") .. "/.config/hypr/rice/generated.lua"
local file = io.open(generated, "r")
if file then
  file:close()
  dofile(generated)
end

-- BEGIN RICE WALLPAPER COLOURS
local rice_theme = (os.getenv("HOME") or "") .. "/.config/rice/theme/hyprland.lua"
local theme_file = io.open(rice_theme, "r")
if theme_file then theme_file:close(); dofile(rice_theme) end
-- END RICE WALLPAPER COLOURS
