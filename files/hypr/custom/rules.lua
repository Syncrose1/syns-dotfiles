-- Syn's dotfiles: window rules, loaded after ii's hyprland/rules.lua.

-- Monitor Settings (nwg-displays) as a floating settings window
hl.window_rule({ match = { class = "^(nwg-displays)$" }, float = true, center = true, size = { "monitor_w*0.6", "monitor_h*0.7" } })

-- Blur behind translucent windows (kitty etc.). ii turns blur off for every window (hyprland/rules.lua);
-- these load later, so they win. Cost is GPU time while windows redraw, next to no VRAM.
hl.window_rule({ match = { class = ".*" }, no_blur = false })
-- ...but keep ii's exception: XWayland context menus look wrong blurred
hl.window_rule({ match = { class = "^()$", title = "^()$" }, no_blur = true })
