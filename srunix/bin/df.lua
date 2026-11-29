local Srunix = _G.Srunix
local SB = Srunix.SB
local function spr(...)
    local t={} for i=1,select("#",...) do t[i]=tostring(select(i,...)) end
    SB.addLine(table.concat(t,"\t"), colors.white)
end
local function sprc(c, ...)
    local t={} for i=1,select("#",...) do t[i]=tostring(select(i,...)) end
    SB.addLine(table.concat(t,"\t"), c)
end
sprc(colors.cyan, "Filesystem     Free        Used")
local free = fs.getFreeSpace("/") or 0
local used = 0
local function walk(p, d)
    if d > 6 then return end
    local ok, list = pcall(fs.list, p)
    if not ok then return end
    for _, n in ipairs(list) do
        local full = p.."/"..n
        if fs.isDir(full) then walk(full, d+1)
        else
            local ok2, s = pcall(fs.getSize, full)
            if ok2 then used = used + s end
        end
    end
end
walk("/srunix", 1)
spr(string.format("/               %-10d  %-10d", free, used))
