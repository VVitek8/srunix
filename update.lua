-- /srunix/bin/update.lua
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
    {"srunix/bin/about.lua", "/srunix/bin/about.lua"},
    {"srunix/bin/ap.lua", "/srunix/bin/ap.lua"},
    {"srunix/bin/copy.lua", "/srunix/bin/copy.lua"},
    {"srunix/bin/cube.lua", "/srunix/bin/cube.lua"},
    {"srunix/bin/df.lua", "/srunix/bin/df.lua"},
    {"srunix/bin/diag.lua", "/srunix/bin/diag.lua"},
    {"srunix/bin/find.lua", "/srunix/bin/find.lua"},
    {"srunix/bin/grep.lua", "/srunix/bin/grep.lua"},
    {"srunix/bin/log.lua", "/srunix/bin/log.lua"},
    {"srunix/bin/lua.lua", "/srunix/bin/lua.lua"},
    {"srunix/bin/morse.lua", "/srunix/bin/morse.lua"},
    {"srunix/bin/neofetch.lua", "/srunix/bin/neofetch.lua"},
    {"srunix/bin/pic.lua", "/srunix/bin/pic.lua"},
    {"srunix/bin/randomimg.lua","/srunix/bin/randomimg.lua"},
    {"srunix/bin/remove.lua", "/srunix/bin/remove.lua"},
    {"srunix/bin/rename.lua", "/srunix/bin/rename.lua"},
    {"srunix/bin/srun.lua", "/srunix/bin/srun.lua"},
    {"srunix/bin/su.lua", "/srunix/bin/su.lua"},
    {"srunix/bin/textnum.lua", "/srunix/bin/textnum.lua"},
    {"srunix/bin/tree.lua", "/srunix/bin/tree.lua"},
    {"srunix/bin/whoami.lua", "/srunix/bin/whoami.lua"},
    {"srunix/bin/x.lua", "/srunix/bin/x.lua"},
    {"srunix/bin/adduser.lua", "/srunix/bin/adduser.lua"},
    {"srunix/bin/make-root.lua","/srunix/bin/make-root.lua"},
    {"srunix/bin/monitor.lua", "/srunix/bin/monitor.lua"},
    {"srunix/bin/usermod.lua", "/srunix/bin/usermod.lua"},
    
    -- НОВЫЕ КОМАНДЫ
    {"srunix/bin/magic.lua", "/srunix/bin/magic.lua"},
    {"srunix/bin/weather.lua", "/srunix/bin/weather.lua"},
    {"srunix/bin/yt.lua", "/srunix/bin/yt.lua"},
    {"srunix/bin/fetch.lua", "/srunix/bin/fetch.lua"},
    {"srunix/bin/update.lua", "/srunix/bin/update.lua"},
    {"srunix/bin/desktop.lua", "/srunix/bin/desktop.lua"},
    {"srunix/bin/browser.lua", "/srunix/bin/browser.lua"},
    {"srunix/bin/play.lua", "/srunix/bin/play.lua"}
}

local function fetch(url)
    if not http then return nil end
    local ok, res = pcall(http.get, url)
    if not ok or not res then return nil end
    local data = res.readAll()
    res.close()
    if not data or #data == 0 then return nil end
    return data
end

local function ensureDir(p)
    if not fs.exists(p) then fs.makeDir(p) end
end

local function writeFile(p, c)
    local parent = p:match("^(.*)/[^/]+$")
    if parent and not fs.exists(parent) then fs.makeDir(parent) end
    local f = fs.open(p, "w")
    if not f then return false end
    f.write(c)
    f.close()
    return true
end

SB.addLine("Checking for updates...", colors.cyan)

local updated, failed = 0, 0

for _, pair in ipairs(FILES) do
    local remote, localPath = pair[1], pair[2]
    SB.addLine("Updating " .. remote .. "...", colors.yellow)
    
    ensureDir(localPath:match("^(.*)/[^/]+$") or "/")
    
    local data = fetch(BASE .. remote)
    if data then
        if writeFile(localPath, data) then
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
if failed == 0 then
    SB.addLine("Update complete! " .. updated .. " files updated.", colors.lime)
    SB.addLine("Reboot to apply changes.", colors.lightGray)
else
    SB.addLine("Finished with " .. failed .. " errors.", colors.red)
end