-- US keyboard, comfortable repeat, and a natural-feeling touchpad.
hl.config({
  input = {
    kb_layout = "us",
    repeat_rate = 40,
    repeat_delay = 250,
    sensitivity = 0.2,
    follow_mouse = 1,
    touchpad = {
      natural_scroll = true,
      tap_to_click = true,
      disable_while_typing = true,
      scroll_factor = 0.8,
      clickfinger_behavior = true,
    },
  },
})
