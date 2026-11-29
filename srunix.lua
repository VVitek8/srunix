-- srunix.lua
-- Srunix - Linux-like OS for CC:Tweaked
-- Version: 0.2.7 (textnum command)

local Srunix = {
    version = "0.2.7",
    hostname = "srunix",
    user = "root",
    cwd = "C:\\",
    env = {},
}

-- ============================================
-- VFS
-- ============================================
local VFS = {}

VFS.mounts = {
    ["C:"] = "/",
    ["SYS:"] = "/srunix",
}

function VFS.parse(vpath)
    if not vpath or vpath == "" then vpath = Srunix.cwd end
    vpath = vpath:gsub("/", "\\")
    local drive
    if vpath:match("^%a:") then
        drive = vpath:sub(1, 2)
        vpath = vpath:sub(3)
    else
        drive = Srunix.cwd:sub(1, 2)
        if vpath:sub(1, 1) ~= "\\" then
            local cwd_rest = Srunix.cwd:sub(3)
            if cwd_rest:sub(-1) ~= "\\" then cwd_rest = cwd_rest .. "\\" end
            vpath = cwd_rest .. vpath
        end
    end
    local parts = {}
    for part in vpath:gmatch("[^\\]+") do
        if part == ".." then
            table.remove(parts)
        elseif part ~= "." then
            table.insert(parts, part)
        end
    end
    return drive, parts
end

function VFS.realpath(vpath)
    local drive, parts = VFS.parse(vpath)
    local mount = VFS.mounts[drive] or "/"
    local real = mount
    for _, p in ipairs(parts) do
        if real:sub(-1) == "/" then
            real = real .. p
        else
            real = real .. "/" .. p
        end
    end
    return real
end

function VFS.exists(vpath) return fs.exists(VFS.realpath(vpath)) end
function VFS.isDir(vpath) return fs.isDir(VFS.realpath(vpath)) end

function VFS.list(vpath)
    local real = VFS.realpath(vpath)
    if not fs.isDir(real) then return {} end
    return fs.list(real)
end

function VFS.read(vpath)
    local real = VFS.realpath(vpath)
    if not fs.exists(real) or fs.isDir(real) then return nil end
    local f = fs.open(real, "r")
    if not f then return nil end
    local d = f.readAll()
    f.close()
    return d
end

function VFS.write(vpath, data)
    local real = VFS.realpath(vpath)
    local parent = real:match("^(.*)/[^/]+$")
    if parent and parent ~= "" and not fs.exists(parent) then
        fs.makeDir(parent)
    end
    local f = fs.open(real, "w")
    if not f then return false end
    f.write(data)
    f.close()
    return true
end

function VFS.delete(vpath)
    local real = VFS.realpath(vpath)
    if fs.exists(real) then fs.delete(real) return true end
    return false
end

function VFS.mkdir(vpath)
    local real = VFS.realpath(vpath)
    if not fs.exists(real) then fs.makeDir(real) end
    return true
end

-- ============================================
-- SCREEN BUFFER + SCROLL + WORD WRAP
-- ============================================
local SB = {
    lines = {},
    pendingInput = "",
    scrollOffset = 0,
}

local function textWidth()
    local w = term.getSize()
    return w - 1
end

local function viewHeight()
    local _, h = term.getSize()
    return h - 1
end

function SB.init()
    SB.lines = {}
    SB.pendingInput = ""
    SB.scrollOffset = 0
end

local function wrapLine(text, width)
    local out = {}
    if #text == 0 then
        out[1] = ""
        return out
    end
    local i = 1
    while i <= #text do
        out[#out + 1] = text:sub(i, i + width - 1)
        i = i + width
    end
    return out
end

function SB.addLine(text)
    text = tostring(text or "")
    local width = textWidth()
    local parts = wrapLine(text, width)
    for _, p in ipairs(parts) do
        table.insert(SB.lines, p)
    end
    local vh = viewHeight()
    if #SB.lines > vh then
        SB.scrollOffset = #SB.lines - vh
    end
    SB.redraw()
end

function SB.redraw()
    local w, h = term.getSize()
    local visibleRows = h - 1
    local total = #SB.lines
    local startIdx = 1
    if total > visibleRows then
        startIdx = SB.scrollOffset + 1
    end

    term.clear()

    for i = 0, visibleRows - 1 do
        local lineIdx = startIdx + i
        if lineIdx <= total then
            term.setCursorPos(1, i + 1)
            term.write(SB.lines[lineIdx])
        end
    end

    if total > visibleRows and visibleRows > 0 then
        local barX = w
        local maxOffset = total - visibleRows
        local barHeight = math.max(1, math.floor(visibleRows * visibleRows / total))
        local barPos = 1
        if maxOffset > 0 then
            barPos = math.floor((SB.scrollOffset / maxOffset) * (visibleRows - barHeight)) + 1
        end

        for i = 1, visibleRows do
            term.setCursorPos(barX, i)
            term.write(" ")
        end
        for i = 0, barHeight - 1 do
            local y = barPos + i
            if y >= 1 and y <= visibleRows then
                term.setCursorPos(barX, y)
                term.write("#")
            end
        end
    end

    term.setCursorPos(1, h)
    term.clearLine()
    term.write(SB.pendingInput)
end

function SB.handleScroll(dir)
    local visibleRows = viewHeight()
    local total = #SB.lines
    if total <= visibleRows then return end
    local maxOffset = total - visibleRows
    if dir == -1 then
        SB.scrollOffset = math.max(0, SB.scrollOffset - 1)
    else
        SB.scrollOffset = math.min(maxOffset, SB.scrollOffset + 1)
    end
    SB.redraw()
end

-- ============================================
-- PRINT REDIRECT
-- ============================================
local function spr(...)
    local n = select("#", ...)
    local parts = {}
    for i = 1, n do
        parts[i] = tostring(select(i, ...))
    end
    SB.addLine(table.concat(parts, "\t"))
end

-- ============================================
-- CUSTOM READ
-- ============================================
local function sread(prompt)
    local buf = ""
    SB.pendingInput = prompt or ""
    SB.redraw()
    term.setCursorBlink(true)

    while true do
        local event, p1 = os.pullEvent()

        if event == "key" then
            if p1 == keys.enter then
                SB.pendingInput = ""
                return buf
            elseif p1 == keys.backspace then
                if #buf > 0 then
                    buf = buf:sub(1, -2)
                    SB.pendingInput = (prompt or "") .. buf
                    term.setCursorPos(1, select(2, term.getSize()))
                    term.clearLine()
                    term.write(SB.pendingInput)
                end
            end
        elseif event == "char" then
            buf = buf .. p1
            SB.pendingInput = (prompt or "") .. buf
            term.setCursorPos(1, select(2, term.getSize()))
            term.clearLine()
            term.write(SB.pendingInput)
        elseif event == "paste" then
            buf = buf .. p1
            SB.pendingInput = (prompt or "") .. buf
            term.setCursorPos(1, select(2, term.getSize()))
            term.clearLine()
            term.write(SB.pendingInput)
        elseif event == "mouse_scroll" then
            SB.handleScroll(p1)
            term.setCursorPos(1, select(2, term.getSize()))
            term.clearLine()
            term.write(SB.pendingInput)
        end
    end
end

-- ============================================
-- UNIVERSAL NUMBER PARSER (funny)
-- ============================================
local function textToNumber(str)
    local sum = 0
    for i = 1, #str do
        local c = str:sub(i, i):upper()
        local code = c:byte()
        if code >= 65 and code <= 90 then
            sum = sum + (code - 64)
        end
    end
    return sum
end

local function argToNumber(str)
    if not str then return nil end
    local n = tonumber(str)
    if n then return n end
    local sum = textToNumber(str)
    if sum > 0 then return sum end
    return nil
end

-- ============================================
-- 3D CUBE RENDERER
-- ============================================
local function drawCube(sizeArg)
    local w, h = term.getSize()
    local centerX = math.floor(w / 2)
    local centerY = math.floor(h / 2)
    local scale = 16
    if sizeArg then
        local n = argToNumber(sizeArg)
        if n and n >= 1 and n <= 200 then
            scale = n
        else
            spr("cube: cannot use '" .. sizeArg .. "' as size, using 16")
        end
    end
    local distance = 4

    local vertices = {
        {x=-1, y=-1, z=-1},
        {x= 1, y=-1, z=-1},
        {x= 1, y= 1, z=-1},
        {x=-1, y= 1, z=-1},
        {x=-1, y=-1, z= 1},
        {x= 1, y=-1, z= 1},
        {x= 1, y= 1, z= 1},
        {x=-1, y= 1, z= 1},
    }

    local edges = {
        {1,2},{2,3},{3,4},{4,1},
        {5,6},{6,7},{7,8},{8,5},
        {1,5},{2,6},{3,7},{4,8},
    }

    local function rotate(v, ax, ay, az)
        local y1 = v.y * math.cos(ax) - v.z * math.sin(ax)
        local z1 = v.y * math.sin(ax) + v.z * math.cos(ax)
        local x2 = v.x * math.cos(ay) + z1 * math.sin(ay)
        local z2 = -v.x * math.sin(ay) + z1 * math.cos(ay)
        local x3 = x2 * math.cos(az) - y1 * math.sin(az)
        local y3 = x2 * math.sin(az) + y1 * math.cos(az)
        return {x=x3, y=y3, z=z2}
    end

    local function project(v)
        local z = v.z + distance
        if z < 0.1 then z = 0.1 end
        local px = math.floor(centerX + (v.x * scale) / z)
        local py = math.floor(centerY - (v.y * scale) / z)
        return px, py
    end

    local function drawLine(x1, y1, x2, y2)
        local dx = math.abs(x2 - x1)
        local dy = math.abs(y2 - y1)
        local sx = x1 < x2 and 1 or -1
        local sy = y1 < y2 and 1 or -1
        local err = dx - dy
        while true do
            if x1 >= 1 and x1 <= w and y1 >= 1 and y1 <= h then
                term.setCursorPos(x1, y1)
                term.write("#")
            end
            if x1 == x2 and y1 == y2 then break end
            local e2 = 2 * err
            if e2 > -dy then err = err - dy; x1 = x1 + sx end
            if e2 < dx then err = err + dx; y1 = y1 + sy end
        end
    end

    local ax, ay, az = 0, 0, 0
    local running = true

    local function animate()
        while running do
            ax = ax + 0.03
            ay = ay + 0.05
            az = az + 0.02

            term.clear()

            local proj = {}
            for i, v in ipairs(vertices) do
                local r = rotate(v, ax, ay, az)
                local px, py = project(r)
                proj[i] = {x=px, y=py}
            end

            for _, edge in ipairs(edges) do
                local p1 = proj[edge[1]]
                local p2 = proj[edge[2]]
                drawLine(p1.x, p1.y, p2.x, p2.y)
            end

            os.sleep(0.05)
        end
    end

    local function waitForKey()
        os.pullEvent("key")
        running = false
    end

    parallel.waitForAll(animate, waitForKey)

    term.clear()
    term.setCursorPos(1, 1)
    SB.redraw()
end

-- ============================================
-- SPM
-- ============================================
local SPM = {}
SPM.repo = "https://raw.githubusercontent.com/"

function SPM.fetch(url)
    if not http then
        spr("spm: HTTP is disabled in CC config")
        return nil
    end
    local ok, res = pcall(http.get, url)
    if not ok or not res then
        spr("spm: cannot fetch " .. url)
        return nil
    end
    local data = res.readAll()
    res.close()
    return data
end

function SPM.install(pkg)
    if not pkg then spr("usage: spm install <package>") return end
    spr("[spm] installing " .. pkg .. "...")
    if pkg:sub(1, 3) == "pb:" then
        local code = pkg:sub(4)
        local data = SPM.fetch("https://pastebin.com/raw/" .. code)
        if data then
            VFS.write("C:\\programs\\" .. code .. ".lua", data)
            spr("[spm] installed to C:\\programs\\" .. code .. ".lua")
        end
        return
    end
    if pkg == "basalt" or pkg == "basalt2" then
        spr("[spm] downloading Basalt2 installer...")
        local data = SPM.fetch("https://raw.githubusercontent.com/Pyroxenium/Basalt2/main/install.lua")
        if data then
            VFS.write("C:\\srunix\\basalt-install.lua", data)
            spr("[spm] saved to C:\\srunix\\basalt-install.lua")
            spr("[spm] run it with: run C:\\srunix\\basalt-install.lua")
        end
        return
    end
    spr("[spm] unknown package: " .. pkg)
end

function SPM.list()
    spr("[spm] repository: " .. SPM.repo)
    spr("[spm] available: basalt, pb:<pastebin-code>")
end

-- ============================================
-- RUN PROGRAM
-- ============================================
function Srunix.run(vpath, ...)
    local code = VFS.read(vpath)
    if not code then
        spr("srunix: file not found: " .. vpath)
        return false
    end
    local chunk, err = load(code, vpath, "t", Srunix.env)
    if not chunk then
        spr("srunix: compile error: " .. err)
        return false
    end
    parallel.waitForAny(chunk)
    return true
end

-- ============================================
-- SHELL
-- ============================================
local function split(str)
    local t = {}
    for w in str:gmatch("%S+") do table.insert(t, w) end
    return t
end

local function cmd_cd(args)
    if not args[2] then spr(Srunix.cwd) return end
    local target = args[2]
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
    local test
    if target:match("^%a:") then
        test = target
    else
        test = Srunix.cwd .. (Srunix.cwd:sub(-1) == "\\" and "" or "\\") .. target
    end
    if VFS.isDir(test) then
        Srunix.cwd = test
        if Srunix.cwd:sub(-1) ~= "\\" then
            Srunix.cwd = Srunix.cwd .. "\\"
        end
    else
        spr("The system cannot find the path specified.")
    end
end

function Srunix.shell()
    SB.init()
    SB.addLine("Srunix " .. Srunix.version)
    SB.addLine("Linux-like OS for CC:Tweaked")
    SB.addLine("Type 'help' for a list of commands.")
    SB.addLine("")

    while true do
        local line = sread(Srunix.cwd .. ">")
        SB.addLine(Srunix.cwd .. ">" .. (line or ""))

        if line and line ~= "" then
            local args = split(line)
            local cmd = args[1]:lower()

            if cmd == "dir" or cmd == "ls" then
                local items = VFS.list(args[2] or Srunix.cwd)
                table.sort(items)
                if cmd == "dir" then
                    spr(" Directory of " .. (args[2] or Srunix.cwd))
                    spr("")
                end
                for _, n in ipairs(items) do spr("   " .. n) end

            elseif cmd == "cd" or cmd == "chdir" then
                cmd_cd(args)

            elseif cmd == "type" or cmd == "cat" then
                if not args[2] then spr("specify a file")
                else
                    local data = VFS.read(args[2])
                    if data then spr(data) else spr("File not found") end
                end

            elseif cmd == "del" or cmd == "rm" then
                if not args[2] then spr("specify a file")
                elseif VFS.delete(args[2]) then spr("Deleted: " .. args[2])
                else spr("File not found") end

            elseif cmd == "copy" or cmd == "cp" then
                if not args[2] or not args[3] then spr("copy <source> <destination>")
                else
                    local data = VFS.read(args[2])
                    if data then VFS.write(args[3], data) spr("Copied")
                    else spr("Source not found") end
                end

            elseif cmd == "move" or cmd == "mv" then
                if not args[2] or not args[3] then spr("move <source> <destination>")
                else
                    local data = VFS.read(args[2])
                    if data then
                        VFS.write(args[3], data)
                        VFS.delete(args[2])
                        spr("Moved")
                    else spr("Source not found") end
                end

            elseif cmd == "md" or cmd == "mkdir" then
                if args[2] then VFS.mkdir(args[2]) spr("Folder created")
                else spr("md <name>") end

            elseif cmd == "pwd" then spr(Srunix.cwd)

            elseif cmd == "echo" then spr(table.concat(args, " ", 2))

            elseif cmd == "srun" then
                if not args[2] then
                    spr("SRUN")
                else
                    local raw = args[2]
                    local n = tonumber(raw)
                    if not n then
                        n = textToNumber(raw)
                        if n > 0 then
                            spr("srun: '" .. raw .. "' -> " .. n)
                        else
                            spr("srun: '" .. raw .. "' ne chislo i ne bukvy")
                            n = nil
                        end
                    end
                    if n then
                        if n < 1 then
                            spr("srun: number must be at least 1")
                        elseif n > 1000 then
                            spr("srun: number too large (max 1000)")
                        else
                            local parts = {}
                            for i = 1, n do parts[i] = "SRUN" end
                            spr(table.concat(parts, " "))
                        end
                    end
                end

            elseif cmd == "textnum" or cmd == "num" then
                if not args[2] then
                    spr("usage: textnum <word>")
                else
                    local word = args[2]
                    local sum = 0
                    local parts = {}
                    local ok = false
                    for i = 1, #word do
                        local c = word:sub(i, i):upper()
                        local code = c:byte()
                        if code >= 65 and code <= 90 then
                            sum = sum + (code - 64)
                            table.insert(parts, tostring(code - 64))
                            ok = true
                        end
                    end
                    if not ok then
                        spr("textnum: '" .. word .. "' has no A-Z letters")
                    else
                        spr(word:upper() .. " = " .. table.concat(parts, "+") .. " = " .. sum)
                    end
                end

            elseif cmd == "cube" then
                drawCube(args[2])

            elseif cmd == "clear" or cmd == "cls" then
                SB.lines = {}
                SB.scrollOffset = 0
                SB.redraw()

            elseif cmd == "run" then
                if args[2] then Srunix.run(args[2], table.unpack(args, 3))
                else spr("run <file>") end

            elseif cmd == "spm" then
                local sub = args[2] or ""
                if sub == "install" then SPM.install(args[3])
                elseif sub == "list" then SPM.list()
                else spr("spm install|list") end

            elseif cmd == "ver" then
                spr("Srunix " .. Srunix.version)
                spr("Host: " .. Srunix.hostname)

            elseif cmd == "whoami" then spr(Srunix.user)

            elseif cmd == "help" then
                spr("=== Srunix help ===")
                spr("dir / ls      - list files")
                spr("cd            - change directory")
                spr("type / cat    - show file")
                spr("del / rm      - delete file")
                spr("copy / cp     - copy file")
                spr("move / mv     - move file")
                spr("md / mkdir    - create folder")
                spr("run <file>    - run program")
                spr("srun [n]      - print SRUN n times")
                spr("cube [size]   - rotating 3D cube")
                spr("textnum <word>- letters to number (A=1..Z=26)")
                spr("spm install   - package manager")
                spr("clear / cls   - clear screen")
                spr("exit          - shutdown")
                spr("")
                spr("Letters can be converted to numbers")
                spr("(try: textnum SRUN)")
                spr("")
                spr("Mouse wheel   - scroll back")

            elseif cmd == "exit" or cmd == "quit" then
                spr("Shutting down Srunix...")
                return

            else
                local found = false
                for _, ext in ipairs({"", ".lua"}) do
                    if VFS.exists(args[1] .. ext) then
                        Srunix.run(args[1] .. ext, table.unpack(args, 2))
                        found = true
                        break
                    end
                end
                if not found then
                    spr("'" .. cmd .. "' is not recognized as a command.")
                end
            end
        end
    end
end

-- ============================================
-- BOOT
-- ============================================
function Srunix.boot()
    if not fs.exists("/srunix") then fs.makeDir("/srunix") end
    if not fs.exists("/programs") then fs.makeDir("/programs") end
    if not fs.exists("/srunix/users") then fs.makeDir("/srunix/users") end

    Srunix.env = {
        Srunix = Srunix,
        VFS = VFS,
        SPM = SPM,
        print = spr,
        write = write,
        sleep = sleep,
        argToNumber = argToNumber,
    }

    Srunix.shell()
end

if not _G.SRUNIX_BOOTED then
    _G.SRUNIX_BOOTED = true
    Srunix.boot()
end