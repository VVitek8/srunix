local Srunix = _G.Srunix
local VFS = Srunix.VFS
local SB = Srunix.SB
local Utils = Srunix.Utils
local Users = Srunix.Users

-- ============================================================
-- LOGGER + ROTATION
-- ============================================================
local LOG_FILE = "/srunix/var/log/srunix.log"
local LOG_MAX = 65536 -- rotate to prev.log when the log gets bigger than this

local function srunixLog(category, message)
    if fs.exists(LOG_FILE) and (fs.getSize(LOG_FILE) or 0) > LOG_MAX then
        pcall(function()
            local prev = "/srunix/var/log/prev.log"
            if fs.exists(prev) then fs.delete(prev) end
            fs.move(LOG_FILE, prev)
        end)
    end
    local ok, f = pcall(fs.open, LOG_FILE, "a")
    if not ok or not f then return end
    local t = (os.time and os.time()) or 0
    local d = (os.day and os.day()) or 0
    local u = (Srunix and Srunix.user) or "?"
    pcall(function()
        f.writeLine(string.format("[d%d t%.2f] [%s] [%s] %s", d, t, u, category, message or ""))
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
        local pad = 24 - len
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
    if not Srunix.home or Srunix.uid == nil or Srunix.uid < 0 then return nil end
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
    if not Users.getPerms(p) and Srunix.user then
        Users.setPerms(p, Srunix.user, Users.groupName(Srunix.gid or 1000), tonumber("600", 8))
    end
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
-- splits a command line into arguments; "double" or 'single' quotes keep spaces
local function split(str)
    local t, i, n = {}, 1, #str
    while i <= n do
        local c = str:sub(i, i)
        if c:match("%s") then
            i = i + 1
        elseif c == '"' or c == "'" then
            local j = str:find(c, i + 1, true) or (n + 1)
            t[#t + 1] = str:sub(i + 1, j - 1)
            i = j + 1
        else
            local j = str:find("%s", i) or (n + 1)
            t[#t + 1] = str:sub(i, j - 1)
            i = j
        end
    end
    return t
end

local BUILTINS = {
    "dir","ls","cd","chdir","type","cat","del","rm","copy","cp","move","mv","md","mkdir",
    "pwd","echo","colorall","color","clear","cls","colors","loglevel","history","run",
    "login","logout","sudo","whoami","id","users","useradd","userdel","passwd","chmod",
    "chown","blacklist","bl","ver","help","exit","quit","reboot","shutdown",
}
local ALIASES = { neofetch = "about", randomimg = "pic", poweroff = "shutdown", ["?"] = "help" }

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
    [keys.space or -1]=" ",
    [keys.minus or -1]="-",[keys.equals or -1]="=",
    [keys.leftBracket or -1]="[",[keys.rightBracket or -1]="]",
    [keys.backslash or -1]="\\",[keys.semicolon or -1]=";",
    [keys.apostrophe or -1]="'",[keys.comma or -1]=",",
    [keys.period or -1]=".",[keys.slash or -1]="/",[keys.grave or -1]="`",
}
local KEY_SYMBOLS_SHIFT = {
    [keys.zero or -1]=")",[keys.one or -1]="!",[keys.two or -1]="@",[keys.three or -1]="#",
    [keys.four or -1]="$",[keys.five or -1]="%",[keys.six or -1]="^",[keys.seven or -1]="&",
    [keys.eight or -1]="*",[keys.nine or -1]="(",
    [keys.minus or -1]="_",[keys.equals or -1]="+",
    [keys.leftBracket or -1]="{",[keys.rightBracket or -1]="}",
    [keys.backslash or -1]="|",[keys.semicolon or -1]=":",
    [keys.apostrophe or -1]="\"",[keys.comma or -1]="<",
    [keys.period or -1]=">",[keys.slash or -1]="?",[keys.grave or -1]="~",
    [keys.space or -1]=" ",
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

-- Tab completion: returns the start index of the token being completed and
-- the list of candidate replacements for it.
local function completeToken(head)
    local tokStart = head:find("[^%s]*$")
    local token = head:sub(tokStart)
    local before = head:sub(1, tokStart - 1)
    local isFirst = not before:find("%S")
    local cands = {}
    if isFirst and not token:find("[\\/:]") then
        local lower, seen = token:lower(), {}
        local function add(n)
            if not seen[n] and n:sub(1, #lower) == lower then
                seen[n] = true
                cands[#cands + 1] = n
            end
        end
        for _, n in ipairs(BUILTINS) do add(n) end
        for n in pairs(ALIASES) do add(n) end
        if fs.isDir("/srunix/bin") then
            for _, f in ipairs(fs.list("/srunix/bin")) do
                local n = f:match("^(.+)%.lua$")
                if n then add(n) end
            end
        end
    else
        local dirPart, namePart = token:match("^(.*[\\/])([^\\/]*)$")
        if not dirPart then dirPart, namePart = "", token end
        local base = (dirPart ~= "") and dirPart or Srunix.cwd
        local lp = namePart:lower()
        for _, n in ipairs(VFS.list(base)) do
            if n:sub(1, #lp):lower() == lp then
                local isDir = VFS.isDir(base .. "\\" .. n)
                cands[#cands + 1] = dirPart .. n .. (isDir and "\\" or "")
            end
        end
    end
    table.sort(cands)
    return tokStart, cands
end

local function commonPrefix(list)
    local p = list[1]
    for i = 2, #list do
        while list[i]:sub(1, #p) ~= p do p = p:sub(1, -2) end
    end
    return p
end

-- Line editor. opts: mask = true (password), noHistory = true, complete = false
local function sread(prompt, opts)
    opts = opts or {}
    local mask = opts.mask
    local useHist = (not mask) and (not opts.noHistory)
    local canComplete = useHist and opts.complete ~= false
    local buf, pos = "", 0

    SB.pendingPrompt = prompt or ""
    SB.pendingPromptColor = opts.promptColor or promptColor()
    SB.pendingInputColor = colors.white
    SB.pendingInput = ""
    SB.redraw()

    local function show()
        local w, h = term.getSize()
        local P = #SB.pendingPrompt
        local avail = w - P - 1
        if avail < 1 then avail = 1 end
        local shown = mask and string.rep("*", #buf) or buf
        local startIdx = math.max(1, pos - avail + 1)
        SB.pendingInput = shown:sub(startIdx, startIdx + avail - 1)
        drawPromptLine()
        term.setCursorPos(P + (pos - startIdx + 1) + 1, h)
        pcall(term.setCursorBlink, true)
    end
    show()

    local histIdx = #Srunix.history + 1
    local savedBuf = ""
    local shiftDown = false
    local charSeen = false      -- true once the keyboard has produced a "char" event
    local lastKeyCh, lastKeyAt = nil, 0

    local function insert(str)
        str = str:gsub("%c", "")
        if str == "" then return end
        buf = buf:sub(1, pos) .. str .. buf:sub(pos + 1)
        pos = pos + #str
        histIdx = #Srunix.history + 1
        show()
    end

    local function finish()
        if opts.echo ~= false then
            SB.addLine((prompt or "") .. (mask and "" or buf), colors.white)
        end
        SB.pendingPrompt = ""
        SB.pendingInput = ""
        SB.pendingPromptColor = nil
        SB.pendingInputColor = nil
        pcall(term.setCursorBlink, false)
        return buf
    end

    local function setBuf(text)
        buf = text
        pos = #buf
        show()
    end

    while true do
        -- Raw events: Ctrl+T must not kill the system while someone is typing.
        local event, p1 = os.pullEventRaw()
        if event == "char" then
            if not charSeen and lastKeyCh and os.clock() - lastKeyAt < 0.3 then
                -- the key-fallback already inserted this character
                if lastKeyCh ~= p1 then
                    buf = buf:sub(1, pos - #lastKeyCh) .. buf:sub(pos + 1)
                    pos = pos - #lastKeyCh
                    insert(p1)
                end
            else
                insert(p1)
            end
            charSeen = true
            lastKeyCh = nil
        elseif event == "key" then
            if p1 == keys.leftShift or p1 == keys.rightShift then
                shiftDown = true
            elseif p1 == keys.enter or p1 == keys.numPadEnter then
                return finish()
            elseif p1 == keys.backspace then
                if pos > 0 then
                    buf = buf:sub(1, pos - 1) .. buf:sub(pos + 1)
                    pos = pos - 1
                    show()
                end
            elseif p1 == keys.delete then
                if pos < #buf then
                    buf = buf:sub(1, pos) .. buf:sub(pos + 2)
                    show()
                end
            elseif p1 == keys.left then
                if pos > 0 then pos = pos - 1 show() end
            elseif p1 == keys.right then
                if pos < #buf then pos = pos + 1 show() end
            elseif p1 == keys.home then
                pos = 0 show()
            elseif p1 == keys["end"] then
                pos = #buf show()
            elseif p1 == keys.pageUp or p1 == keys.pageDown then
                for _ = 1, 5 do SB.handleScroll(p1 == keys.pageUp and -1 or 1) end
                show()
            elseif p1 == keys.up and useHist then
                if #Srunix.history > 0 then
                    if histIdx == #Srunix.history + 1 then
                        savedBuf = buf
                        histIdx = #Srunix.history
                    elseif histIdx > 1 then
                        histIdx = histIdx - 1
                    end
                    setBuf(Srunix.history[histIdx] or "")
                end
            elseif p1 == keys.down and useHist then
                if histIdx < #Srunix.history then
                    histIdx = histIdx + 1
                    setBuf(Srunix.history[histIdx] or "")
                elseif histIdx == #Srunix.history then
                    histIdx = histIdx + 1
                    setBuf(savedBuf)
                end
            elseif p1 == keys.tab and canComplete then
                local head, tail = buf:sub(1, pos), buf:sub(pos + 1)
                local ts, cands = completeToken(head)
                if #cands >= 1 then
                    local token = head:sub(ts)
                    local rep = (#cands == 1) and cands[1] or commonPrefix(cands)
                    if #cands == 1 and rep:sub(-1) ~= "\\" and not token:find("[\\/]") and ts == 1 then
                        rep = rep .. " "
                    end
                    if #cands > 1 and #rep <= #token then
                        SB.addLine(table.concat(cands, "  "), colors.lightGray)
                    end
                    head = head:sub(1, ts - 1) .. rep
                    buf = head .. tail
                    pos = #head
                    show()
                end
            elseif not charSeen then
                -- fallback for keyboards that only send key events
                local ch = keyToChar(p1, shiftDown)
                if ch then
                    insert(ch)
                    lastKeyCh, lastKeyAt = ch, os.clock()
                end
            end
        elseif event == "key_up" then
            if p1 == keys.leftShift or p1 == keys.rightShift then shiftDown = false end
        elseif event == "paste" then
            insert(p1)
        elseif event == "mouse_scroll" then
            SB.handleScroll(p1)
            show()
        elseif event == "term_resize" or event == "monitor_resize" then
            SB.redraw()
            show()
        end
    end
end

Srunix.sread = sread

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
            local prevArgs = Srunix.args
            Srunix.args = args or {}
            local ok, runerr = pcall(function()
                parallel.waitForAny(function() chunk(table.unpack(Srunix.args)) end)
            end)
            Srunix.args = prevArgs
            pcall(term.setCursorBlink, false)
            SB.flush()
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
    local drive, parts = VFS.parse(test)
    local canon = drive .. "\\" .. (#parts > 0 and (table.concat(parts, "\\") .. "\\") or "")
    if VFS.isDir(canon) then
        if not VFS.check(VFS.realpath(canon), "x") then
            sprErr("Permission denied.")
            return
        end
        Srunix.cwd = canon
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

-- The root account must not stay open: ask for a password on first boot.
local function firstBoot()
    local shadow = Users.loadShadow()
    if shadow.root ~= nil and shadow.root ~= "" then return end
    if fs.exists("/srunix/etc/rootpass.skip") then return end
    SB.addLine("=== First boot: set a root password ===", col(colors.yellow))
    spr("The root account has no password yet.")
    while true do
        local p1 = sread("New root password: ", {mask = true, promptColor = colors.yellow})
        if p1 == "" then
            sprWarn("Empty password: anyone with access to this computer becomes admin.")
            local ans = sread("Type 'yes' to confirm: ", {noHistory = true, complete = false, promptColor = colors.red})
            if ans:lower() == "yes" then
                local f = fs.open("/srunix/etc/rootpass.skip", "w")
                if f then f.write("root password intentionally left empty\n") f.close() end
                sprWarn("Root left without a password.")
                return
            end
        elseif #p1 < 4 then
            sprErr("Password must be at least 4 characters")
        else
            local p2 = sread("Repeat: ", {mask = true, promptColor = colors.yellow})
            if p1 == p2 then
                Users.bootstrap = true
                Users.setPassword("root", p1)
                Users.bootstrap = false
                srunixLog("SYS", "root password set (first boot)")
                sprOk("Root password set.")
                return
            end
            sprErr("Passwords do not match")
        end
    end
end
firstBoot()

local __allowed_when_logged_out = {
    login = true,
    help = true,
    exit = true,
    quit = true,
    clear = true,
    cls = true,
}

local execute
execute = function(line, nohist)
    if line and line ~= "" then
        srunixLog("CMD", line)
        if not nohist then pushHistory(line) end
        local args = split(line)
        if #args == 0 then return end
        local cmd = args[1]:lower()
        cmd = ALIASES[cmd] or cmd

        -- BLACKLIST
        if isBlacklisted(line, cmd) then
            srunixLog("BLOCK", "blacklisted: " .. line)
            sprErr(">>> Command is BLACKLISTED. Rebooting... <<<")
            sprErr(">>> " .. line)
            sleep(3)
            os.reboot()
            return "exit"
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
            if not args[2] or not args[3] then sprWarn("copy <source> <destination>  (files and folders)")
            else
                local ok, err = VFS.copy(args[2], args[3])
                if ok then sprOk("Copied") else sprErr("Copy failed: " .. tostring(err)) end
            end

        elseif cmd == "move" or cmd == "mv" then
            if not args[2] or not args[3] then sprWarn("move <source> <destination>")
            else
                local ok, err = VFS.move(args[2], args[3])
                if ok then sprOk("Moved") else sprErr("Move failed: " .. tostring(err)) end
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
            if not name then name = sread("login: ", {noHistory = true, complete = false}) end
            if not name or name == "" then name = "root" end
            local users = Users.loadUsers()
            local u = users[name]
            if not u then sprErr("No such user: " .. name)
            else
                local shadow = Users.loadShadow()
                local stored = shadow[name]
                local pass = ""
                if stored ~= nil and stored ~= "" then
                    pass = sread("Password: ", {mask = true})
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
                else sprErr("Login incorrect") sleep(1) end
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
            elseif not args[2] then sprWarn("Usage: sudo <command> [args]")
            else
                local auth = dofile("/srunix/etc/auth.lua")
                if Srunix.uid == 0 or auth.askRootPass() then
                    local old = {user = Srunix.user, uid = Srunix.uid,
                                 gid = Srunix.gid, home = Srunix.home}
                    srunixLog("SUDO", line)
                    Srunix.user = "root" Srunix.uid = 0 Srunix.gid = 0
                    Srunix.home = "/srunix/home/root"
                    local rest = line:match("^%s*%S+%s+(.*)$")
                    local okRun, res = pcall(execute, rest, true)
                    Srunix.user = old.user Srunix.uid = old.uid
                    Srunix.gid = old.gid Srunix.home = old.home
                    if not okRun then sprErr(tostring(res))
                    elseif res == "exit" then return "exit" end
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
            if Srunix.uid == -1 then sprErr("Login first.")
            elseif target ~= Srunix.user and Srunix.uid ~= 0 then
                sprErr("Permission denied: only root can change others' passwords")
            elseif not Users.loadUsers()[target] then
                sprErr("No such user: " .. target)
            else
                local proceed = true
                if Srunix.uid ~= 0 then
                    local stored = Users.loadShadow()[target]
                    if stored and stored ~= "" then
                        local cur = sread("Current password: ", {mask = true})
                        proceed = (Users.hashPass(cur) == stored)
                        if not proceed then sprErr("Wrong password") sleep(1) end
                    end
                end
                if proceed then
                    local p1 = sread("New password: ", {mask = true})
                    local p2 = sread("Repeat: ", {mask = true})
                    if p1 ~= p2 then sprErr("Passwords do not match")
                    else
                        local ok, err = Users.setPassword(target, p1)
                        if ok then sprOk("Password changed for " .. target)
                        else sprErr("Failed: " .. tostring(err)) end
                    end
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

        elseif cmd == "reboot" or cmd == "shutdown" then
            if Srunix.uid ~= 0 then
                sprErr("Permission denied (root only). Try: sudo " .. cmd)
            else
                sprWarn(cmd == "reboot" and "Rebooting..." or "Shutting down...")
                srunixLog("SYS", cmd)
                sleep(0.5)
                if cmd == "reboot" then os.reboot() else os.shutdown() end
            end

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
            sprCmd("tree", "[path]", "folder tree")
            sprCmd("find", "<pattern>", "find files")
            sprCmd("grep", "<text> <file>", "search in file")
            sprCmd("df", "", "disk free")
            sprCmd("rename", "<old> <new>", "rename file")
            sprCmd("remove", "<file>", "remove file")
            sprHead("Programs:")
            sprCmd("srun", "[n]", "print SRUN")
            sprCmd("cube", "[size] [color] [mode]", "3D cube")
            sprCmd("textnum", "<word>", "letters to number")
            sprCmd("morse", "<text>", "Morse encode/decode")
            sprCmd("about", "", "system info")
            sprCmd("neofetch", "", "alias for about")
            sprCmd("clip", "[all|N]", "copy last output to clipboard")
            sprCmd("cc", "<program>", "run standard CC program (root password)")
            
            -- НОВЫЕ ПРОГРАММЫ
            sprCmd("desktop", "", "Start GUI with mouse support")
            sprCmd("browser", "<url>", "Text-based web browser")
            sprCmd("weather", "[city]", "Get weather forecast")
            sprCmd("yt", "<url>", "Get YouTube video info")
            sprCmd("fetch", "<url>", "Download web page text")
            sprCmd("play", "<url>", "Play DFPWM audio (CraftOS-PC)")
            sprCmd("magic", "<start> <target>", "Find math path between numbers")
            sprCmd("monitor", "[on|off|scale]", "use an attached monitor")

            sprHead("Users:")
            sprCmd("login", "[user]", "log in")
            sprCmd("logout", "", "back to login")
            sprCmd("whoami", "", "current user")
            sprCmd("id", "", "show uid/gid")
            sprCmd("users", "", "list users")
            sprCmd("useradd", "<name>", "create user (root)")
            sprCmd("passwd", "[user]", "change password")
            sprCmd("su", "[user]", "switch user")
            sprCmd("sudo", "<cmd>", "run as root (asks root password)")
            sprCmd("adduser", "", "user creation wizard (root)")
            sprCmd("usermod", "...", "modify a user (root)")
            sprCmd("make-root", "<user>", "give a user uid 0 (root)")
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
            sprCmd("update", "", "update system files (keeps users and settings)")
            sprCmd("clear", "", "clear screen")
            sprCmd("reboot", "", "restart the computer (root)")
            sprCmd("shutdown", "", "turn the computer off (root)")
            sprCmd("exit", "", "leave Srunix (back to CraftOS)")
            spr("")
            sprWarn("Dangerous commands (need root password):")
            sprCmd("ap", "[file]", "apply patch")
            sprCmd("x", "[file]", "run file")
            sprCmd("lua", "", "Lua REPL")
            spr("")
            spr("Up/Down - history")

        elseif cmd == "exit" or cmd == "quit" then
            sprWarn("Leaving Srunix (back to CraftOS). Type 'reboot' to start again.")
            return "exit"

        else
            if not tryExternal(cmd, {table.unpack(args, 2)}) then
                sprErr("'" .. cmd .. "' is not a command. Try 'help'.")
            end
        end

        end -- if not blocked
    end
end

-- other programs (desktop, scripts) can run any command line through this
Srunix.exec = execute

while true do
    local promptUser = (Srunix.uid == -1) and "login" or Srunix.user
    local prompt = promptUser .. "@srunix " .. Srunix.cwd .. ">"
    local line = sread(prompt, {echo = false})
    SB.addLine(prompt .. (line or ""), col(promptColor()))
    local r = execute(line)
    SB.flush()
    if r == "exit" then return end
end