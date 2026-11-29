-- patch.lua - full shell.lua rewrite (clean)
print("Srunix patch - shell.lua full rewrite")
print("")

local function readFile(p)
    if not fs.exists(p) then return nil end
    local f=fs.open(p,"r") if not f then return nil end
    local d=f.readAll() f.close() return d
end
local function writeFile(p,c)
    local parent = p:match("^(.*)/[^/]+$")
    if parent and not fs.exists(parent) then fs.makeDir(parent) end
    local f=fs.open(p,"w") if not f then error("cannot write "..p) end
    f.write(c) f.close()
end

-- Backup current
local old = readFile("/srunix/kernel/shell.lua")
if old then
    writeFile("/srunix/kernel/shell.lua.backup", old)
    print("[OK] backup: shell.lua.backup ("..#old.." bytes)")
end

-- ============================================================
-- Fresh shell.lua
-- ============================================================
local shell = [==[
local Srunix = _G.Srunix
local VFS = Srunix.VFS
local SB = Srunix.SB
local Utils = Srunix.Utils
local Users = Srunix.Users

-- ============================================================
-- LOGGER + ROTATION
-- ============================================================
local function srunixLog(category, message)
    local ok, f = pcall(fs.open, "/srunix/var/log/srunix.log", "a")
    if not ok or not f then return end
    local t = (os.time and os.time()) or 0
    local d = (os.day and os.day()) or 0
    local u = (Srunix and Srunix.user) or "?"
    pcall(function()
        f.writeLine(string.format("[d%d t%d] [%s] [%s] %s", d, t, u, category, message or ""))
    end)
    f.close()
end
_G.srunixLog = srunixLog

do
    local logDir = "/srunix/var/log"
    if not fs.exists(logDir) then pcall(fs.makeDir, logDir) end
    local cur = logDir .. "/srunix.log"
    if fs.exists(cur) then
        local sz = fs.getSize(cur) or 0
        if sz > 0 then
            local prev = logDir .. "/prev.log"
            if fs.exists(prev) then pcall(fs.delete, prev) end
            pcall(fs.move, cur, prev)
        end
    end
    local lf = fs.open(cur, "w")
    if lf then lf.writeLine("=== Srunix shell started ===") lf.close() end
end

-- ============================================================
-- BLACKLIST
-- ============================================================
local function parseBlacklist(content)
    local list = {}
    local seen = {}
    for block in content:gmatch("blacklist%s*%((.-)%)") do
        for item in block:gmatch("([^,\n]+)") do
            local s = item:gsub("^%s+", ""):gsub("%s+$", ""):lower()
            if s ~= "" and not seen[s] then
                seen[s] = true
                list[#list + 1] = s
            end
        end
    end
    return list
end

local BLACKLIST = {}
do
    if fs.exists("/srunix/etc/blacklist") then
        local f = fs.open("/srunix/etc/blacklist", "r")
        if f then
            local content = f.readAll()
            f.close()
            BLACKLIST = parseBlacklist(content or "")
        end
    end
end
_G.SrunixBlacklist = BLACKLIST

local function isBlacklisted(line, cmd)
    if #BLACKLIST == 0 then return false end
    local normalized = (line or ""):lower():gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
    for _, b in ipairs(BLACKLIST) do
        if normalized == b then return true end
    end
    if cmd then
        for _, b in ipairs(BLACKLIST) do
            if cmd == b then return true end
        end
    end
    return false
end

-- ============================================================
-- PRINT FAMILY
-- ============================================================
local function cat(...)
    local n = select("#", ...)
    local t = {}
    for i = 1, n do t[i] = tostring(select(i, ...)) end
    return table.concat(t, "\t")
end

local function col(x)
    if Srunix and Srunix.colorOverride then return Srunix.colorOverride end
    return x
end

local function spr(...)     SB.addLine(cat(...), col(colors.white)) end
local function sprOk(...)   SB.addLine(cat(...), col(colors.lime)) end
local function sprErr(...)  local m = cat(...) SB.addLine(m, col(colors.red)) srunixLog("ERR", m) end
local function sprWarn(...) SB.addLine(cat(...), col(colors.yellow)) end
local function sprInfo(...) SB.addLine(cat(...), col(colors.cyan)) end
local function sprHead(...) SB.addLine(cat(...), col(colors.cyan)) end
local function sprc(c, ...) SB.addLine(cat(...), col(c)) end

Srunix.print = spr
Srunix.env.print = spr
Srunix.env.sprc = sprc

local function sprCmd(cmd, argstr, desc)
    argstr = argstr or ""
    desc = desc or ""
    local segs = {
        {text = "  ", color = col(colors.white)},
        {text = cmd, color = col(colors.purple)},
    }
    if argstr ~= "" then
        table.insert(segs, {text = " " .. argstr, color = col(colors.lime)})
    end
    local len = 2 + #cmd
    if argstr ~= "" then len = len + 1 + #argstr end
    if desc ~= "" then
        local pad = 32 - len
        if pad < 2 then pad = 2 end
        table.insert(segs, {text = string.rep(" ", pad) .. "- " .. desc, color = col(colors.white)})
    end
    SB.addSegments(segs)
end

local function sprUsage(usage)
    local cmd, rest = usage:match("^(%S+)%s*(.*)$")
    if not cmd then spr(usage) return end
    local segs = {{text = cmd, color = col(colors.purple)}}
    if rest and rest ~= "" then
        table.insert(segs, {text = " " .. rest, color = col(colors.lime)})
    end
    SB.addSegments(segs)
end

-- ============================================================
-- HISTORY
-- ============================================================
local HIST_LIMIT = 200

local function historyPath()
    if not Srunix.home then return nil end
    return Srunix.home .. "/.srunix_history"
end

local function loadHistory()
    Srunix.history = {}
    local p = historyPath()
    if not p or not fs.exists(p) then return end
    local f = fs.open(p, "r")
    if not f then return end
    local data = f.readAll()
    f.close()
    for line in (data .. "\n"):gmatch("([^\n]*)\n") do
        if line ~= "" then table.insert(Srunix.history, line) end
    end
end

local function saveHistory()
    local p = historyPath()
    if not p then return end
    if Srunix.home and not fs.exists(Srunix.home) then
        pcall(fs.makeDir, Srunix.home)
    end
    local f = fs.open(p, "w")
    if not f then return end
    local start = math.max(1, #Srunix.history - HIST_LIMIT + 1)
    local out = {}
    for i = start, #Srunix.history do
        table.insert(out, Srunix.history[i])
    end
    f.write(table.concat(out, "\n"))
    f.close()
end

local function pushHistory(cmd)
    if not cmd or cmd == "" then return end
    if #Srunix.history > 0 and Srunix.history[#Srunix.history] == cmd then return end
    table.insert(Srunix.history, cmd)
    if #Srunix.history > HIST_LIMIT then
        table.remove(Srunix.history, 1)
    end
    saveHistory()
end

loadHistory()
Srunix.loadHistory = loadHistory

-- ============================================================
-- INPUT
-- ============================================================
local function split(str)
    local t = {}
    for w in str:gmatch("%S+") do table.insert(t, w) end
    return t
end

local function promptColor()
    if Srunix.uid == -1 then return colors.orange end
    if Srunix.uid == 0 then return colors.lightBlue end
    return colors.lime
end

local function drawPromptLine()
    local h = select(2, term.getSize())
    term.setBackgroundColor(colors.black)
    term.setCursorPos(1, h)
    term.clearLine()
    term.setTextColor(SB.colorOverride or SB.pendingPromptColor or colors.white)
    term.write(SB.pendingPrompt)
    term.setTextColor(SB.colorOverride or SB.pendingInputColor or colors.white)
    term.write(SB.pendingInput)
end

local KEY_LETTERS = {
    [keys.a]="a",[keys.b]="b",[keys.c]="c",[keys.d]="d",[keys.e]="e",
    [keys.f]="f",[keys.g]="g",[keys.h]="h",[keys.i]="i",[keys.j]="j",
    [keys.k]="k",[keys.l]="l",[keys.m]="m",[keys.n]="n",[keys.o]="o",
    [keys.p]="p",[keys.q]="q",[keys.r]="r",[keys.s]="s",[keys.t]="t",
    [keys.u]="u",[keys.v]="v",[keys.w]="w",[keys.x]="x",[keys.y]="y",
    [keys.z]="z",
}
local KEY_DIGITS = {
    [keys.zero]="0",[keys.one]="1",[keys.two]="2",[keys.three]="3",
    [keys.four]="4",[keys.five]="5",[keys.six]="6",[keys.seven]="7",
    [keys.eight]="8",[keys.nine]="9",
}
local KEY_SYMBOLS = {
    [keys.space]=" ",
    [keys.minus]="-",[keys.equals]="=",
    [keys.leftBracket]="[",[keys.rightBracket]="]",
    [keys.backslash]="\\",[keys.semicolon]=";",
    [keys.apostrophe]="'",[keys.comma]=",",
    [keys.period]=".",[keys.slash]="/",[keys.grave]="`",
}
local KEY_SYMBOLS_SHIFT = {
    [keys.zero]=")",[keys.one]="!",[keys.two]="@",[keys.three]="#",
    [keys.four]="$",[keys.five]="%",[keys.six]="^",[keys.seven]="&",
    [keys.eight]="*",[keys.nine]="(",
    [keys.minus]="_",[keys.equals]="+",
    [keys.leftBracket]="{",[keys.rightBracket]="}",
    [keys.backslash]="|",[keys.semicolon]=":",
    [keys.apostrophe]="\"",[keys.comma]="<",
    [keys.period]=">",[keys.slash]="?",[keys.grave]="~",
    [keys.space]=" ",
}

local function keyToChar(code, shift)
    local l = KEY_LETTERS[code]
    if l then if shift then return l:upper() end return l end
    if shift then
        local s = KEY_SYMBOLS_SHIFT[code] if s then return s end
        local d = KEY_DIGITS[code] if d then return d end
    else
        local d = KEY_DIGITS[code] if d then return d end
        local s = KEY_SYMBOLS[code] if s then return s end
    end
    return nil
end

local function sread(prompt)
    local buf = ""
    SB.pendingPrompt = prompt or ""
    SB.pendingPromptColor = promptColor()
    SB.pendingInputColor = colors.white
    SB.pendingInput = ""
    SB.redraw()
    pcall(term.setCursorBlink, true)

    local histIdx = #Srunix.history + 1
    local savedBuf = ""
    local shiftDown = false

    while true do
        local event, p1 = os.pullEvent()
        if event == "key" then
            if p1 == keys.leftShift or p1 == keys.rightShift then
                shiftDown = true
            elseif p1 == keys.enter or p1 == keys.numPadEnter then
                SB.pendingPrompt = ""
                SB.pendingInput = ""
                SB.pendingPromptColor = nil
                SB.pendingInputColor = nil
                return buf
            elseif p1 == keys.backspace then
                if #buf > 0 then
                    buf = buf:sub(1, -2)
                    SB.pendingInput = buf
                    drawPromptLine()
                end
            elseif p1 == keys.up then
                if #Srunix.history > 0 then
                    if histIdx == #Srunix.history + 1 then
                        savedBuf = buf
                        histIdx = #Srunix.history
                        buf = Srunix.history[histIdx] or ""
                    elseif histIdx > 1 then
                        histIdx = histIdx - 1
                        buf = Srunix.history[histIdx] or ""
                    end
                    SB.pendingInput = buf
                    drawPromptLine()
                end
            elseif p1 == keys.down then
                if histIdx < #Srunix.history then
                    histIdx = histIdx + 1
                    buf = Srunix.history[histIdx] or ""
                elseif histIdx == #Srunix.history then
                    histIdx = histIdx + 1
                    buf = savedBuf
                end
                SB.pendingInput = buf
                drawPromptLine()
            else
                local ch = keyToChar(p1, shiftDown)
                if ch then
                    buf = buf .. ch
                    SB.pendingInput = buf
                    drawPromptLine()
                    histIdx = #Srunix.history + 1
                end
            end
        elseif event == "key_up" then
            if p1 == keys.leftShift or p1 == keys.rightShift then
                shiftDown = false
            end
        elseif event == "paste" then
            buf = buf .. p1
            SB.pendingInput = buf
            drawPromptLine()
            histIdx = #Srunix.history + 1
        elseif event == "mouse_scroll" then
            SB.handleScroll(p1)
            drawPromptLine()
        end
    end
end

Srunix.env.sread = sread

-- ============================================================
-- EXTERNAL COMMANDS
-- ============================================================
local function tryExternal(cmd, args)
    local file = "/srunix/bin/" .. cmd .. ".lua"
    if fs.exists(file) then
        if not Users.canAccess(Srunix.user, Srunix.uid, file, "x") then
            sprErr("Permission denied: " .. cmd)
            return true
        end
        local f = fs.open(file, "r")
        local code = f.readAll()
        f.close()
        local chunk, err = load(code, file, "t")
        if chunk then
            Srunix.args = args or {}
            local ok, runerr = pcall(function()
                parallel.waitForAny(chunk)
            end)
            if not ok then sprErr(tostring(runerr)) end
            return true
        else
            sprErr("compile: " .. tostring(err))
            return true
        end
    end
    return false
end

-- ============================================================
-- HELPERS
-- ============================================================
local function cmd_cd(args)
    if not args[2] then spr(Srunix.cwd) return end
    local target = args[2]
    if target == "/" or target == "\\" or target == "C:" or target == "C:\\" then
        Srunix.cwd = "C:\\"
        return
    end
    if target == ".." then
        local drive, parts = VFS.parse(Srunix.cwd)
        table.remove(parts)
        local newcwd = drive .. "\\"
        if #parts > 0 then
            newcwd = drive .. "\\" .. table.concat(parts, "\\") .. "\\"
        end
        Srunix.cwd = newcwd
        return
    end
    if target:match("^[\\/]") then
        local drive = Srunix.cwd:sub(1,2)
        target = drive .. target
    end
    local test
    if target:match("^%a:") then test = target
    else test = Srunix.cwd .. (Srunix.cwd:sub(-1) == "\\" and "" or "\\") .. target end
    if VFS.isDir(test) then
        Srunix.cwd = test
        if Srunix.cwd:sub(-1) ~= "\\" then Srunix.cwd = Srunix.cwd .. "\\" end
    else sprErr("The system cannot find the path specified.") end
end

local function formatMode(mode)
    local function bits(n)
        local r = (n >= 4) and "r" or "-"
        local w = (n == 2 or n == 3 or n == 6 or n == 7) and "w" or "-"
        local x = (n % 2 == 1) and "x" or "-"
        return r .. w .. x
    end
    local o = math.floor(mode / 64) % 8
    local g = math.floor(mode / 8) % 8
    local t = mode % 8
    return bits(o) .. bits(g) .. bits(t)
end

-- ============================================================
-- MAIN LOOP
-- ============================================================
SB.init()
sprHead("Srunix " .. (Srunix.version or "?"))
if Srunix.uid == -1 then
    sprWarn("Not logged in. Type 'help' for available commands.")
else
    spr("Booted as: " .. Srunix.user .. " (uid=" .. Srunix.uid .. ")")
    spr("Type 'help' for a list of commands.")
end
spr("")

local __allowed_when_logged_out = {
    login = true,
    help = true,
    exit = true,
    quit = true,
    clear = true,
    cls = true,
}

while true do
    local promptUser = (Srunix.uid == -1) and "login" or Srunix.user
    local line = sread(promptUser .. "@srunix " .. Srunix.cwd .. ">")
    SB.addLine(promptUser .. "@srunix " .. Srunix.cwd .. ">" .. (line or ""), col(promptColor()))

    if line and line ~= "" then
        srunixLog("CMD", line)
        pushHistory(line)
        local args = split(line)
        local cmd = args[1]:lower()

        -- BLACKLIST
        if isBlacklisted(line, cmd) then
            srunixLog("BLOCK", "blacklisted: " .. line)
            sprErr(">>> Command is BLACKLISTED. Rebooting... <<<")
            sprErr(">>> " .. line)
            sleep(3)
            os.reboot()
            return
        end

        -- LOGIN GATE
        local blocked = false
        if Srunix.uid == -1 and not __allowed_when_logged_out[cmd] then
            sprErr("Not logged in. Use 'login <user>' first.")
            blocked = true
        end

        if not blocked then

        if cmd == "dir" or cmd == "ls" then
            local showAll, longFmt = false, false
            local targetPath = Srunix.cwd
            for i = 2, #args do
                local a = args[i]:lower()
                if a == "-a" or a == "/a" then showAll = true
                elseif a == "-l" or a == "/l" then longFmt = true
                elseif a == "-la" or a == "-al" or a == "/la" or a == "/al" then
                    showAll = true longFmt = true
                else targetPath = args[i] end
            end
            local items = VFS.list(targetPath)
            table.sort(items)
            if longFmt then
                for _, name in ipairs(items) do
                    if showAll or name:sub(1,1) ~= "." then
                        local full = targetPath
                        if full:sub(-1) ~= "\\" then full = full .. "\\" end
                        full = full .. name
                        local real = VFS.realpath(full)
                        local p = Users.getPerms(real)
                        local owner, group, mode
                        if p then owner, group, mode = p.owner, p.group, p.mode
                        else owner, group = "root", "root"
                            mode = fs.isDir(real) and tonumber("755", 8) or tonumber("644", 8)
                        end
                        local isdir = fs.isDir(real)
                        sprc(isdir and colors.cyan or colors.white,
                            string.format("%s%s %-8s %-8s %s%s",
                            isdir and "d" or "-", formatMode(mode),
                            owner, group, name, isdir and "/" or ""))
                    end
                end
            else
                for _, n in ipairs(items) do
                    if showAll or n:sub(1,1) ~= "." then
                        local full = targetPath
                        if full:sub(-1) ~= "\\" then full = full .. "\\" end
                        full = full .. n
                        if VFS.isDir(full) then sprc(colors.cyan, "   " .. n)
                        else spr("   " .. n) end
                    end
                end
            end

        elseif cmd == "cd" or cmd == "chdir" then cmd_cd(args)

        elseif cmd == "type" or cmd == "cat" then
            if not args[2] then sprWarn("specify a file")
            else
                local data = VFS.read(args[2])
                if data then spr(data) else sprErr("File not found or permission denied") end
            end

        elseif cmd == "del" or cmd == "rm" then
            if not args[2] then sprWarn("specify a file")
            elseif VFS.delete(args[2]) then sprOk("Deleted: " .. args[2])
            else sprErr("File not found or permission denied") end

        elseif cmd == "copy" or cmd == "cp" then
            if not args[2] or not args[3] then sprWarn("copy <source> <destination>")
            else
                local data = VFS.read(args[2])
                if data then
                    if VFS.write(args[3], data) then sprOk("Copied")
                    else sprErr("Permission denied") end
                else sprErr("Source not found or permission denied") end
            end

        elseif cmd == "move" or cmd == "mv" then
            if not args[2] or not args[3] then sprWarn("move <source> <destination>")
            else
                local data = VFS.read(args[2])
                if data then
                    if VFS.write(args[3], data) and VFS.delete(args[2]) then sprOk("Moved")
                    else sprErr("Permission denied") end
                else sprErr("Source not found or permission denied") end
            end

        elseif cmd == "md" or cmd == "mkdir" then
            if args[2] then
                if VFS.mkdir(args[2]) then sprOk("Folder created")
                else sprErr("Permission denied") end
            else sprWarn("md <name>") end

        elseif cmd == "pwd" then spr(Srunix.cwd)
        elseif cmd == "echo" then spr(table.concat(args, " ", 2))

        elseif cmd == "colorall" or cmd == "color" then
            local c = args[2] and args[2]:lower()
            if not c or c == "reset" or c == "off" or c == "default" then
                SB.colorOverride = nil
                sprOk("Color override cleared.")
            elseif Utils.colorNames[c] then
                SB.colorOverride = Utils.colorNames[c]
                SB.addLine("All output now " .. c .. ".", SB.colorOverride)
                SB.addLine("Type 'colorall reset' to restore.", SB.colorOverride)
            else sprErr("Unknown color: " .. tostring(c)) end

        elseif cmd == "clear" or cmd == "cls" then
            SB.lines = {}
            SB.scrollOffset = 0
            SB.redraw()

        elseif cmd == "colors" then
            sprHead("=== Srunix color palette ===")
            for _, name in ipairs(Utils.colorOrder) do
                local val = Utils.colorNames[name]
                local mark = (val ~= colors.black) and "*" or " "
                sprc(val, string.format(" %s %-12s = %5d", mark, name, val))
            end

        elseif cmd == "loglevel" then
            local lvl = args[2]
            if not lvl then spr("Current log level: " .. (Utils.logLevelNames[Utils.currentLogLevel] or "?"))
            else
                lvl = lvl:upper()
                if Utils.logLevels[lvl] then
                    Utils.currentLogLevel = Utils.logLevels[lvl]
                    sprOk("Log level set to " .. lvl)
                else sprErr("Invalid level.") end
            end

        elseif cmd == "history" then
            if args[2] == "-c" then
                Srunix.history = {}
                saveHistory()
                sprOk("History cleared.")
            else
                for i, h in ipairs(Srunix.history) do
                    sprc(colors.gray, string.format("%4d  ", i))
                    spr(h)
                end
            end

        elseif cmd == "run" then
            if args[2] then
                if not tryExternal(args[2], {table.unpack(args, 3)}) then
                    sprErr("run: '" .. args[2] .. "' not found")
                end
            else sprWarn("run <file>") end

        elseif cmd == "login" then
            local name = args[2]
            if not name then name = sread("login: ") end
            if not name or name == "" then name = "root" end
            local users = Users.loadUsers()
            local u = users[name]
            if not u then sprErr("No such user: " .. name)
            else
                local shadow = Users.loadShadow()
                local stored = shadow[name]
                local pass = ""
                if stored ~= nil and stored ~= "" then
                    pass = sread("Password: ")
                end
                local ok = false
                if stored == nil or stored == "" then ok = true
                elseif Users.hashPass(pass) == stored then ok = true end
                if ok then
                    Srunix.user = u.name
                    Srunix.uid = u.uid
                    Srunix.gid = u.gid
                    Srunix.home = u.home
                    local cwd = "C:\\" .. u.home:sub(2):gsub("/", "\\")
                    if cwd:sub(-1) ~= "\\" then cwd = cwd .. "\\" end
                    Srunix.cwd = cwd
                    sprOk("Logged in as " .. u.name .. " (uid=" .. u.uid .. ")")
                    loadHistory()
                else sprErr("Login incorrect") end
            end

        elseif cmd == "logout" then
            Srunix.user = "login"
            Srunix.uid = -1
            Srunix.gid = -1
            Srunix.home = "/srunix/home"
            Srunix.cwd = "C:\\"
            sprOk("Logged out.")
            loadHistory()

        elseif cmd == "sudo" then
            if Srunix.uid == -1 then sprErr("Login first.")
            else
                local target = args[2]
                if not target then sprWarn("Usage: sudo <command> [args]")
                else
                    local auth = dofile("/srunix/etc/auth.lua")
                    if auth.askRootPass() then
                        local old = {user = Srunix.user, uid = Srunix.uid,
                                     gid = Srunix.gid, home = Srunix.home, cwd = Srunix.cwd}
                        Srunix.user = "root" Srunix.uid = 0 Srunix.gid = 0
                        Srunix.home = "/srunix/home/root"
                        Srunix.cwd = "C:\\srunix\\home\\root\\"
                        local ran = tryExternal(target:lower(), {table.unpack(args, 3)})
                        if not ran then sprErr("sudo: no such command: " .. target) end
                        Srunix.user = old.user Srunix.uid = old.uid
                        Srunix.gid = old.gid Srunix.home = old.home
                        Srunix.cwd = old.cwd
                    end
                end
            end

        elseif cmd == "whoami" then
            if Srunix.uid == -1 then sprWarn("Not logged in.")
            else spr(Srunix.user) end

        elseif cmd == "id" then
            spr("uid=" .. Srunix.uid .. "(" .. Srunix.user .. ") gid=" .. Srunix.gid)

        elseif cmd == "users" then
            local names, info = Users.listUsers()
            for _, n in ipairs(names) do
                local line2 = string.format("%-12s uid=%-5d gid=%-5d home=%s",
                    n, info[n].uid, info[n].gid, info[n].home)
                if info[n].uid == 0 then sprc(colors.cyan, line2)
                else spr(line2) end
            end

        elseif cmd == "useradd" then
            if Srunix.uid ~= 0 then sprErr("Permission denied")
            elseif not args[2] then sprWarn("usage: useradd <name>")
            else
                local name = args[2]
                local _, info = Users.listUsers()
                local maxuid = 999
                for _, u in pairs(info) do if u.uid > maxuid then maxuid = u.uid end end
                local uid = maxuid + 1
                local home = "/srunix/home/" .. name
                local ok, err = Users.addUser(name, uid, 1000, home)
                if ok then
                    fs.makeDir(home)
                    sprOk("User " .. name .. " created (uid=" .. uid .. ")")
                else sprErr("useradd: " .. tostring(err)) end
            end

        elseif cmd == "userdel" then
            if Srunix.uid ~= 0 then sprErr("Permission denied")
            elseif not args[2] then sprWarn("usage: userdel <name>")
            else
                local ok, err = Users.deleteUser(args[2])
                if ok then sprOk("User " .. args[2] .. " deleted")
                else sprErr("userdel: " .. tostring(err)) end
            end

        elseif cmd == "passwd" then
            local target = args[2] or Srunix.user
            if target ~= Srunix.user and Srunix.uid ~= 0 then
                sprErr("Permission denied: only root can change others' passwords")
            else
                local p1 = sread("New password: ")
                local p2 = sread("Repeat: ")
                if p1 ~= p2 then sprErr("Passwords do not match")
                else
                    Users.setPassword(target, p1)
                    sprOk("Password changed for " .. target)
                end
            end

        elseif cmd == "chmod" then
            if not args[2] or not args[3] then sprWarn("usage: chmod <mode> <file>")
            else
                local real = VFS.realpath(args[3])
                if not fs.exists(real) then sprErr("chmod: no such file: " .. args[3])
                else
                    local p = Users.getPerms(real)
                    local owner = p and p.owner or Srunix.user
                    local group = p and p.group or "users"
                    if Srunix.uid ~= 0 and Srunix.user ~= owner then
                        sprErr("chmod: permission denied")
                    else
                        local mode = tonumber(args[2], 8)
                        if not mode then sprErr("chmod: invalid mode")
                        else
                            Users.setPerms(real, owner, group, mode)
                            sprOk("Mode changed: " .. args[3] .. " -> " .. args[2])
                        end
                    end
                end
            end

        elseif cmd == "chown" then
            if not args[2] or not args[3] then sprWarn("usage: chown <user>[:group] <file>")
            elseif Srunix.uid ~= 0 then sprErr("chown: permission denied (root only)")
            else
                local real = VFS.realpath(args[3])
                if not fs.exists(real) then sprErr("chown: no such file: " .. args[3])
                else
                    local newowner, newgroup = args[2]:match("^([^:]+):?(.*)$")
                    if newgroup == "" then newgroup = nil end
                    local p = Users.getPerms(real)
                    local owner = newowner or (p and p.owner) or "root"
                    local group = newgroup or (p and p.group) or "root"
                    local mode = (p and p.mode) or tonumber("644", 8)
                    Users.setPerms(real, owner, group, mode)
                    sprOk("Owner changed: " .. args[3] .. " -> " .. owner .. ":" .. group)
                end
            end

        elseif cmd == "log" then
            local logDir = "/srunix/var/log"
            local sub = args[2] or "tail"
            if sub == "clear" then
                local f = fs.open(logDir .. "/srunix.log", "w") if f then f.close() end
                sprOk("Log cleared.")
            elseif sub == "prev" then
                local pp = logDir .. "/prev.log"
                if not fs.exists(pp) then sprWarn("No prev log.")
                else
                    local f = fs.open(pp, "r")
                    local data = f.readAll() f.close()
                    spr(data)
                end
            elseif sub == "cat" then
                local f = fs.open(logDir .. "/srunix.log", "r")
                if not f then sprWarn("No log.") return end
                local data = f.readAll() f.close()
                spr(data)
            elseif sub == "dir" or sub == "ls" then
                if fs.exists(logDir) then
                    for _, name in ipairs(fs.list(logDir)) do
                        local sz = fs.getSize(logDir .. "/" .. name) or 0
                        spr(string.format("  %-20s %6d bytes", name, sz))
                    end
                end
            else
                local f = fs.open(logDir .. "/srunix.log", "r")
                if not f then sprWarn("No log.") return end
                local lines = {}
                for line in f.readLine do lines[#lines+1] = line end
                f.close()
                local start = math.max(1, #lines - 19)
                for i = start, #lines do spr(lines[i]) end
                spr("")
                spr("Total: "..#lines.." lines.")
            end

        elseif cmd == "blacklist" or cmd == "bl" then
            if #BLACKLIST == 0 then spr("Blacklist is empty.")
            else
                sprHead("=== Blacklist (" .. #BLACKLIST .. ") ===")
                for i, b in ipairs(BLACKLIST) do
                    sprc(colors.red, string.format("  %2d. %s", i, b))
                end
            end
            spr("")
            spr("Edit: /srunix/etc/blacklist")

        elseif cmd == "ver" then
            sprHead("Srunix " .. (Srunix.version or "?"))
            spr("Host: " .. (Srunix.hostname or "?"))
            spr("User: " .. Srunix.user)

        elseif cmd == "help" then
            sprHead("=== Srunix help ===")
            sprHead("File ops:")
            sprCmd("dir / ls", "[-a] [-l] [path]", "list files")
            sprCmd("cd", "[path]", "change dir")
            sprCmd("cat", "<file>", "show file")
            sprCmd("del", "<file>", "delete file")
            sprCmd("copy", "<src> <dst>", "copy")
            sprCmd("move", "<src> <dst>", "move / rename")
            sprCmd("mkdir", "<name>", "create folder")
            sprCmd("tree", "[path]", "interactive file browser")
            sprCmd("find", "<pattern>", "find files")
            sprCmd("grep", "<text> <file>", "search in file")
            sprCmd("df", "", "disk free")
            sprCmd("rename", "<old> <new>", "rename file")
            sprCmd("remove", "<file>", "remove file")
            sprHead("Programs:")
            sprCmd("srun", "[n]", "print SRUN")
            sprCmd("cube", "[size] [color] [mode]", "3D cube")
            sprCmd("textnum", "<word>", "letters to number")
            sprCmd("print", "<msg> [color] [size]", "colored message")
            sprCmd("morse", "<text>", "Morse encode/decode")
            sprCmd("about", "", "system info")
            sprCmd("neofetch", "", "alias for about")
            sprCmd("cc", "<program>", "run standard CC program")
            sprHead("Users:")
            sprCmd("login", "[user]", "log in")
            sprCmd("logout", "", "back to login")
            sprCmd("whoami", "", "current user")
            sprCmd("id", "", "show uid/gid")
            sprCmd("users", "", "list users")
            sprCmd("useradd", "<name>", "create user (root)")
            sprCmd("passwd", "[user]", "change password")
            sprCmd("su", "[user]", "switch user")
            sprCmd("sudo", "<cmd>", "run as root (asks password)")
            sprHead("Permissions:")
            sprCmd("chmod", "<mode> <file>", "change mode")
            sprCmd("chown", "<user> <file>", "change owner (root)")
            sprHead("System:")
            sprCmd("colorall", "<color>", "override colors")
            sprCmd("blacklist", "", "show blacklisted commands")
            sprCmd("history", "[-c]", "command history")
            sprCmd("colors", "", "color palette")
            sprCmd("log", "[tail|cat|prev]", "view log")
            sprCmd("diag", "", "diagnostics")
            sprCmd("copy", "[all|N]", "copy last output")
            sprCmd("clear", "", "clear screen")
            sprCmd("exit", "", "shutdown")
            spr("")
            sprWarn("Dangerous commands (need root password):")
            sprCmd("ap", "[file]", "apply patch")
            sprCmd("x", "[file]", "run file")
            sprCmd("lua", "", "Lua REPL")
            spr("")
            spr("Up/Down - history")

        elseif cmd == "exit" or cmd == "quit" then
            sprWarn("Shutting down Srunix...")
            return

        else
            if not tryExternal(cmd, {table.unpack(args, 2)}) then
                sprErr("'" .. cmd .. "' is not a command. Try 'help'.")
            end
        end

        end -- if not blocked
    end
end
]==]

-- Verify syntax
local fn, err = load(shell, "shell", "t")
if not fn then
    print("[!!] new shell.lua INVALID: "..tostring(err))
    print("     NOT writing. Backup kept.")
    return
end
print("[OK] new shell.lua is valid")

writeFile("/srunix/kernel/shell.lua", shell)
print("[OK] shell.lua rewritten ("..#shell.." bytes)")

print("")
print("====================================")
print("Done! Reboot.")
print("====================================")
print("")
print("If it works, everything is fine.")
print("If something breaks, restore backup:")
print("  cp /srunix/kernel/shell.lua.backup /srunix/kernel/shell.lua")
print("")
print("cc is now external (/srunix/bin/cc.lua)")