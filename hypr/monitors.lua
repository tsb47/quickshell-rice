-- Primary laptop panel; anything hotplugged comes up cleanly to the right.
hl.monitor({
  output = "eDP-1",
  mode = "1920x1080@120.02",
  position = "0x0",
  scale = 1.2,
  cm = "srgb",
  bitdepth = 8,
})

hl.monitor({
  output = "",
  mode = "preferred",
  position = "auto",
  scale = 1,
})

hl.env("GDK_SCALE", "1")
hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")

-- Rice display overrides (saved only after Keep in Display settings).
local display_override = (os.getenv("HOME") or "") .. "/.config/hypr/rice/display-overrides.lua"
local display_file = io.open(display_override, "r")
if display_file then display_file:close(); dofile(display_override) end
