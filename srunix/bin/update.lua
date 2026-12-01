local Srunix = _G.Srunix
local SB = Srunix.SB

local BASE = "https://raw.githubusercontent.com/VVitek8/srunix/main/"
local FILES = {
    {"startup.lua", "/startup.lua"},
    {"boot/boot.lua", "/boot/boot.lua"},
    {"srunix/kernel/init.lua", "/srunix/kernel/init.lua"},
    {"srunix/kernel/vfs.lua", "/srunix/kernel/vfs.lua"},
    {"srunix/kernel/screen.lua","/srunix/kernel/screen.lua"},
    {"srunix/kernel/shell.lua", "/srunix/kernel/shell.lua"},
    {"srunix/kernel/users.lua", "/srunix/kernel/users.lua"},
    {"srunix/kernel/utils.lua", "/srunix/kernel/utils.lua"},
    {"srunix/etc/auth.lua", "/srunix/etc/auth.lua"},
    {"srunix/etc/passwd", "/srunix/etc/passwd"},
    {"srunix/etc/shadow", "/srunix/etc/shadow"},
    {"srunix/etc/group", "/srunix/etc/group"},
    {"srunix/etc/perms", "/srunix/etc/perms"},
    {"srunix/etc/motd", "/srunix/etc/motd"},
    {"srunix/bin/magic.lua", "/srunix/bin/magic.lua"},
    {"srunix/bin/weather.lua", "/srunix/bin/weather.lua"},
    {"srunix/bin/yt.lua", "/srunix/bin/yt.lua"},
    {"srunix/bin/fetch.lua", "/srunix/bin/fetch.lua"},
    {"srunix/bin/update.lua", "/srunix/bin/update.lua"},
    {"srunix/bin/desktop.lua", "/srunix/bin/desktop.lua"},
    {"srunix/bin/browser.lua", "/srunix/bin/browser.lua"},
    {"srunix/bin/play.lua", "/srunix/bin/play.lua"}
    -- Добавь сюда остальные твои старые файлы (about.lua, cube.lua и т.д.)
}

local function fetch(url)
    if not http then return nil end
    local ok, res = pcall(http.get, url)
    if not ok or not res then return nil end
    local data = res.readAll()
    res.close()
    return data
end

SB.addLine("Checking for updates...", colors.cyan)
local updated, failed = 0, 0

for _, pair in ipairs(FILES) do
    local remote, localPath = pair[1], pair[2]
    SB.addLine("Updating " .. remote .. "...", colors.yellow)
    
    local data = fetch(BASE .. remote)
    if data then
        local parent = localPath:match("^(.*)/[^/]+$")
        if parent and not fs.exists(parent) then fs.makeDir(parent) end
        local f = fs.open(localPath, "w")
        if f then
            f.write(data)
            f.close()
            updated = updated + 1
        else
            SB.addLine("  Write error!", colors.red)
            failed = failed + 1
        end
    else
        SB.addLine("  Download failed!", colors.red)
        failed = failed + 1
    end
end

SB.addLine("")
SB.addLine("Update complete! " .. updated .. " updated, " .. failed .. " failed.", colors.lime)