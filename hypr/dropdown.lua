-- Start hidden so opening the drop-down never rearranges tiled windows.
hl.window_rule({
  name = "rice-dropdown",
  match = { class = "^rice-dropdown$" },
  float = true,
  workspace = "special:dropdown silent",
  size = { "monitor_w * 0.85", "monitor_h * 0.5" },
  center = true,
  suppress_event = "maximize",
})
