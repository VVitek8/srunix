local Srunix = _G.Srunix
local SB = Srunix.SB
local function sprc(c, s) SB.addLine(s, c) end
local free = fs.getFreeSpace("/") or 0
local used = 0
local function walk(p, d)
    if d > 8 then return end
    local ok, list = pcall(fs.list, p)
    if not ok then return end
    for _, n in ipairs(list) do
        local full = (p == "/" and "" or p) .. "/" .. n
        if fs.isDir(full) then walk(full, d + 1)
        else
            local ok2, s = pcall(fs.getSize, full)
            if ok2 then used = used + s end
        end
    end
end
walk("/srunix", 1)
sprc(colors.cyan, "Where        Bytes")
sprc(colors.white, string.format("free on /   %d", free))
sprc(colors.white, string.format("/srunix     %d", used))
