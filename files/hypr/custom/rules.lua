-- Syn's dotfiles: window rules, loaded after ii's hyprland/rules.lua.

-- Monitor Settings (nwg-displays) as a floating settings window
hl.window_rule({ match = { class = "^(nwg-displays)$" }, float = true, center = true, size = { "monitor_w*0.6", "monitor_h*0.7" } })
