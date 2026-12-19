-- Syn's dotfiles: variable overrides, loaded right after ii's hyprland/variables.lua.
-- Managed by the installer (re-run it to update); put your own changes in custom/extra/*.lua.

-- The shell: pctrade's end4-pC (a fork of ii) instead of ii itself
hl.env("qsConfig", "end4-pC")

-- Browser: Zen when it's installed, otherwise ii's own list
if is_file_exists("/opt/zen-browser-bin/zen") then
    browser = "/opt/zen-browser-bin/zen"
    hl.env("BROWSER", browser)
end
