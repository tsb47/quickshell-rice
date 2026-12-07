-- Native desktop modules; RICE_DIR also supports isolated configuration checks.
local home = os.getenv("HOME") or ""
local root = os.getenv("RICE_DIR") or (home .. "/.config/hypr/rice")
dofile(root .. "/monitors.lua")
dofile(root .. "/input.lua")
dofile(root .. "/appearance.lua")
dofile(root .. "/dropdown.lua")
dofile(root .. "/bindings.lua")
dofile(root .. "/autostart.lua")
