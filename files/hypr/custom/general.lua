-- Syn's dotfiles: general settings, loaded after all of ii's defaults.
-- Managed by the installer (re-run it to update); put your own changes in custom/extra/*.lua.
-- Keyboard layout, scrolling and focus live in end4-pC's own settings (Settings > Hyprland), because
-- end4-pC writes them to hyprland/shellOverrides/main.lua, which Hyprland loads after this file.

-- Normal pointer acceleration
hl.config({ input = { accel_profile = "adaptive" } })

-- This machine's monitors and env: custom/hosts/<hostname>.lua (syns-host-init writes it)
local function read_hostname()
    local f = io.open("/etc/hostname", "r")
    local name = f and f:read("*l") or ""
    if f then f:close() end
    return name
end
local host_file = HOME .. "/.config/hypr/custom/hosts/" .. read_hostname() .. ".lua"
if is_file_exists(host_file) then
    local host = dofile(host_file)
    if host.vars then host.vars() end
    if host.setup then host.setup() end
else
    -- New machine: create the host file from the connected monitors at login (start only, not on reload)
    hl.on("hyprland.start", function () hl.exec_cmd("sleep 2; ~/.local/bin/syns-host-init") end)
end

-- Your own additions: every custom/extra/*.lua, in name order. The installer never touches this folder.
local extra = io.popen('ls -1 "' .. HOME .. '/.config/hypr/custom/extra/"*.lua 2>/dev/null')
if extra then
    for path in extra:lines() do dofile(path) end
    extra:close()
end
