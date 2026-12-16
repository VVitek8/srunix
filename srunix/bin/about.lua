local Srunix = _G.Srunix
local SB = Srunix.SB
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

-- Uniform 5-wide letters: S R U N I X
local art = {
    " ####  ####  #  # #  #  ###  #  #",
    " #     #  # #  # ## #   #   #  #",
    " ###   ###  #  # # ##   #    ## ",
    "    #  #  # #  # #  #   #   #  #",
    " ####  #  #  ##   #  #  ###  #  #",
}
for _, line in ipairs(art) do sprc(colors.red, line) end
spr("")

local host = os.getComputerLabel() or ("computer #" .. os.getComputerID())
local free = fs.getFreeSpace("/") or 0
local used = 0
local function walk(p, d)
    if d > 5 then return end
    local ok, list = pcall(fs.list, p)
    if not ok then return end
    for _, n in ipairs(list) do
        local full = p .. "/" .. n
        if fs.isDir(full) then walk(full, d + 1)
        else
            local ok2, s = pcall(fs.getSize, full)
            if ok2 then used = used + s end
        end
    end
end
walk("/srunix", 1)

local gpuName = "no"
for _, n in ipairs(peripheral.getNames()) do
    local t = peripheral.getType(n)
    if type(t) == "string" and t:lower():find("gpu") then
        gpuName = "GPU at " .. n
    end
end

sprc(colors.cyan, "  OS:       Srunix " .. (Srunix.version or "?"))
sprc(colors.cyan, "  Kernel:   monolithic (Lua)")
sprc(colors.cyan, "  Host:     " .. host)
sprc(colors.cyan, "  User:     " .. (Srunix.user or "?"))
sprc(colors.cyan, "  Disk:     " .. math.floor(used / 1024) .. " KB used / " ..
                  math.floor(free / 1024) .. " KB free")
local sw, sh = term.getSize()
sprc(colors.cyan, "  Screen:   " .. sw .. "x" .. sh .. " (text)")
sprc(colors.cyan, "  Graphics: " .. (term.setGraphicsMode and "CC:Graphics (256 colors)" or "no"))
sprc(colors.cyan, "  GPU:      " .. gpuName)
sprc(colors.cyan, "  Rednet:   " .. (rednet.isOpen() and "open" or "closed"))
