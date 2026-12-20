hl.bind("CTRL+SUPER+ALT+Slash", hl.dsp.exec_cmd("xdg-open ~/.config/hypr/custom/keybinds.lua"), {description = "Shell: Edit user keybinds"} )

-- Syn's dotfiles: keybinds, loaded after ii's hyprland/keybinds.lua.
-- Descriptions start with "Category:" so they appear under that heading in the cheatsheet (Super+/).

-- end4-pC's Settings panel (an overlay: the same bind or Esc closes it)
hl.bind("SUPER + Escape", hl.dsp.global("quickshell:settingsToggle"), { description = "Shell: Toggle settings" })

-- ii's light/dark shortcut calls a shell action end4-pC doesn't have: do what end4-pC's Dark Mode toggle does
hl.unbind("CTRL + SUPER + SHIFT + D")
hl.bind("CTRL + SUPER + SHIFT + D", hl.dsp.exec_cmd([[sh -c 's=$HOME/.config/quickshell/$qsConfig/scripts/colors/switchwall.sh; case "$(gsettings get org.gnome.desktop.interface color-scheme)" in *dark*) "$s" --mode light --noswitch;; *) "$s" --mode dark --noswitch;; esac']]),
    { description = "Shell: Toggle light/dark mode" })

-- ii's "Cycle panel family": end4-pC has a single panel family, so the bind does nothing
hl.unbind("CTRL + SUPER + P")
