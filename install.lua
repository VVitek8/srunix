-- install.lua - Srunix installer from GitHub
-- Usage: wget run https://raw.githubusercontent.com/VVitek8/srunix/main/install.lua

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

local DIRS = {
    "/boot", "/srunix", "/srunix/kernel", "/srunix/bin", "/srunix/etc", "/srunix/var",
    "/srunix/var/log", "/srunix/home", "/srunix/home/root", "/srunix/home/guest", "/srunix/tmp"
}

local FALLBACK = {
    ["/startup.lua"] = 'shell.run("/boot/boot")\n',
    ["/srunix/etc/passwd"] = "root:0:0:/srunix/home/root\nguest:1000:1000:/srunix/home/guest\n",
    ["/srunix/etc/shadow"] = "root:\nguest:\n",
    ["/srunix/etc/group"] = "root:0:root\nusers:1000:guest\n",
    ["/srunix/etc/perms"] = "",
    ["/srunix/etc/motd"] = "Welcome to Srunix!\n",
    ["/srunix/bin/neofetch.lua"] = 'shell.run("about")\n',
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
    if not f then return false, "Cannot open file" end
    
    -- ИСПРАВЛЕНИЕ: правильный вызов pcall для метода write
    local ok, err = pcall(function() f.write(c) end)
    
    f.close()
    return ok, err
end

term.clear()
term.setCursorPos(1, 1)
print("====================================")
print(" Srunix Installer")
print("====================================")
print("")
print("Free space: " .. fs.getFreeSpace("/") .. " bytes")
print("")

for _, d in ipairs(DIRS) do ensureDir(d) end
print("[OK] directories")

local okN, failN = 0, 0
local criticalMissing = {}
local criticalPaths = {
    ["/startup.lua"]=true, ["/boot/boot.lua"]=true,
    ["/srunix/kernel/init.lua"]=true, ["/srunix/kernel/shell.lua"]=true,
    ["/srunix/kernel/screen.lua"]=true, ["/srunix/kernel/vfs.lua"]=true,
    ["/srunix/kernel/users.lua"]=true, ["/srunix/kernel/utils.lua"]=true,
}

for _, pair in ipairs(FILES) do
    local remote, localPath = pair[1], pair[2]
    write(" " .. remote .. " ")
    local data = fetch(BASE .. remote)
    if data then
        local success, err = writeFile(localPath, data)
        if success then
            print("- " .. #data .. "b")
            okN = okN + 1
        else
            print("- FAILED: " .. tostring(err))
            failN = failN + 1
            if criticalPaths[localPath] then
                criticalMissing[#criticalMissing+1] = remote
            end
        end
    else
        if FALLBACK[localPath] then
            writeFile(localPath, FALLBACK[localPath])
            print("- fallback")
            okN = okN + 1
        else
            print("- FAILED TO DOWNLOAD")
            failN = failN + 1
            if criticalPaths[localPath] then
                criticalMissing[#criticalMissing+1] = remote
            end
        end
    end
end

print("")
print("Downloaded: " .. okN .. " / " .. #FILES .. " (" .. failN .. " failed)")

if #criticalMissing > 0 then
    print("")
    print("!!! CRITICAL FILES MISSING !!!")
    for _, n in ipairs(criticalMissing) do print(" " .. n) end
    print("Check internet connection or GitHub links.")
    print("Press any key to continue anyway, or reboot to abort.")
    os.pullEvent("key")
end

ensureDir("/srunix/var/log")
local lf = fs.open("/srunix/var/log/srunix.log", "w")
if lf then lf.writeLine("=== Srunix installed ===") lf.close() end

print("")
print("====================================")
print("Installation complete!")
print("====================================")
print("")
print("Type 'reboot' to start Srunix.")