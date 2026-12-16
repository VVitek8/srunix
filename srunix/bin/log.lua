local Srunix = _G.Srunix
local SB = Srunix.SB
local args = Srunix.args or {}
local function spr(...)
    local t={} for i=1,select("#",...) do t[i]=tostring(select(i,...)) end
    SB.addLine(table.concat(t,"\t"), colors.white)
end
local function sprc(c, ...)
    local t={} for i=1,select("#",...) do t[i]=tostring(select(i,...)) end
    SB.addLine(table.concat(t,"\t"), c)
end
local LOG = "/srunix/var/log/srunix.log"
local PREV = "/srunix/var/log/prev.log"
local sub = args[1] or "tail"
if sub == "clear" then
    if Srunix.uid ~= 0 then sprc(colors.red, "Permission denied (root only).") return end
    local f = fs.open(LOG, "w") if f then f.close() end
    sprc(colors.lime, "Log cleared.")
elseif sub == "prev" then
    if not fs.exists(PREV) then sprc(colors.yellow, "No prev.") return end
    local f = fs.open(PREV, "r")
    local d = f.readAll() f.close()
    spr(d)
elseif sub == "cat" then
    if not fs.exists(LOG) then sprc(colors.yellow, "Empty.") return end
    local f = fs.open(LOG, "r")
    local d = f.readAll() f.close()
    spr(d)
elseif sub == "dir" then
    for _, n in ipairs(fs.list("/srunix/var/log") or {}) do
        sprc(colors.white, string.format("  %-20s %6d", n, fs.getSize("/srunix/var/log/"..n) or 0))
    end
else
    if not fs.exists(LOG) then sprc(colors.yellow, "Empty.") return end
    local f = fs.open(LOG, "r")
    local lines = {}
    for l in f.readLine do lines[#lines+1] = l end
    f.close()
    local start = math.max(1, #lines - 29)
    for i = start, #lines do spr(lines[i]) end
    spr("")
    spr("Total: "..#lines.." lines. 'log cat' for full.")
end
