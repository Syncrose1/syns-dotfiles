hl.bind("CTRL+SUPER+ALT+Slash", hl.dsp.exec_cmd("xdg-open ~/.config/hypr/custom/keybinds.lua"), {description = "Edit user keybinds"} )

-- Syn's dotfiles: keybinds, loaded after ii's hyprland/keybinds.lua.

-- end4-pC's Settings panel (an overlay: the same bind or Esc closes it)
hl.bind("SUPER + Escape", hl.dsp.global("quickshell:settingsToggle"), { description = "Toggle settings" })
