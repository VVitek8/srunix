-- cc.lua - run standard CC:Tweaked programs from Srunix
-- Usage: cc <program> [args]
local Srunix = _G.Srunix
local SB = Srunix.SB
local args = Srunix.args or {}

local function spr(...)
    local t = {}
    for i = 1, select("#", ...) do t[i] = tostring(select(i, ...)) end
    SB.addLine(table.concat(t, "\t"), colors.white)
end
local function sprc(c, ...)
    local t = {}
    for i = 1, select("#", ...) do t[i] = tostring(select(i, ...)) end
    SB.addLine(table.concat(t, "\t"), c)
end

if not args[1] then
    sprc(colors.cyan, "cc - run standard CC:Tweaked program")
    spr("Usage: cc <program> [args]")
    spr("")
    spr("Examples:")
    spr("  cc edit            - file editor")
    spr("  cc paint           - pixel editor")
    spr("  cc lua             - Lua REPL")
    spr("  cc clear           - clear screen")
    spr("  cc help            - CraftOS help")
    return
end

local auth = dofile("/srunix/etc/auth.lua")
if not auth.askRootPass() then return end

local prog = args[1]
local progArgs = {}
for i = 2, #args do progArgs[#progArgs + 1] = args[i] end

-- === shell stub fallback ===
local function makeShellStub()
    local stub = {
        path = ".:/rom/programs:/rom/programs/fun",
        aliases = {},
    }
    stub.dir = function() return "/" end
    stub.setDir = function(d) end
    stub.resolve = function(p, t)
        if p:sub(1,1) == "/" then return p end
        return "/" .. p
    end
    stub.resolveProgram = function(name)
        if fs.exists(name) then return name end
        if fs.exists(name .. ".lua") then return name .. ".lua" end
        for dir in stub.path:gmatch("[^:]+") do
            local full = dir .. "/" .. name
            if fs.exists(full) then return full end
            if fs.exists(full .. ".lua") then return full .. ".lua" end
        end
        return nil
    end
    stub.run = function(p, ...)
        local path = stub.resolveProgram(p)
        if not path then
            print("No such program: " .. p)
            return false
        end
        local f = fs.open(path, "r")
        if not f then return false end
        local code = f.readAll()
        f.close()
        local eargs = {...}
        eargs[0] = path
        local env = setmetatable({
            shell = stub,
            multishell = _G.multishell,
            arg = eargs,
            _G = _G,
        }, {__index = _G})
        local fn = load(code, path, "t", env)
        if not fn then return false end
        return pcall(fn, table.unpack(eargs))
    end
    stub.openTab = stub.run
    stub.switchTab = function() end
    stub.getRunningProgram = function() return "" end
    stub.setAlias = function(n, v) stub.aliases[n] = v end
    stub.clearAlias = function(n) stub.aliases[n] = nil end
    stub.complete = function() return {} end
    stub.completeProgram = function() return {} end
    stub.setCompletionFunction = function() end
    stub.getCompletionFunction = function() return nil end
    return stub
end

-- Find shell
local nativeShell = _G.shell
if not nativeShell then
    nativeShell = makeShellStub()
end

-- Find program path
local function findPath(p)
    if fs.exists(p) then return p end
    if fs.exists(p .. ".lua") then return p .. ".lua" end
    local tries = {
        "/rom/programs/" .. p,
        "/rom/programs/" .. p .. ".lua",
        "/rom/programs/fun/" .. p,
        "/rom/programs/fun/" .. p .. ".lua",
        "/rom/programs/fun/" .. p .. ".lua",
        "/srunix/bin/" .. p,
        "/srunix/bin/" .. p .. ".lua",
    }
    for _, t in ipairs(tries) do
        if fs.exists(t) then return t end
    end
    return nil
end

local path = findPath(prog)
if not path then
    sprc(colors.red, "Program not found: " .. prog)
    spr("")
    spr("Try 'cc help' or check /rom/programs/")
    return
end

-- Save Srunix screen
local savedLines = SB.lines
local savedScroll = SB.scrollOffset

-- Switch to native text mode
pcall(term.setGraphicsMode, 0)
term.setBackgroundColor(colors.black)
term.setTextColor(colors.white)
term.clear()
term.setCursorPos(1, 1)

-- Build env
local env = setmetatable({
    shell = nativeShell,
    multishell = _G.multishell,
    _G = _G,
    arg = progArgs,
}, {__index = _G})
env.arg[0] = path

-- Run the program
local ok, err = pcall(function()
    local f = fs.open(path, "r")
    local code = f.readAll()
    f.close()
    local chunk, lerr = load(code, path, "t", env)
    if not chunk then error("Compile: " .. tostring(lerr), 0) end
    parallel.waitForAny(chunk)
end)

if not ok then
    term.setBackgroundColor(colors.black)
    term.setTextColor(colors.red)
    term.setCursorPos(1, 1)
    print("Error: " .. tostring(err))
    print("")
    print("Press any key to return...")
    os.pullEvent("key")
else
    term.setBackgroundColor(colors.black)
    term.setTextColor(colors.gray)
    term.setCursorPos(1, select(2, term.getSize()))
    term.clearLine()
    term.write(" [program exited - press any key] ")
    os.pullEvent("key")
end

-- Restore Srunix screen
SB.lines = savedLines or {}
SB.scrollOffset = savedScroll or 0
SB.redraw()
