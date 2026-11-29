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
if #args < 2 then spr("Usage: grep <text> <file>") return end
local needle = args[1]:lower()
local path = args[2]
if not fs.exists(path) then spr("Not found: "..path) return end
local f = fs.open(path, "r")
if not f then spr("Cannot open") return end
local line, hits = 1, 0
while true do
    local l = f.readLine()
    if not l then break end
    if l:lower():find(needle, 1, true) then
        sprc(colors.yellow, string.format("%4d:", line))
        spr(l)
        hits = hits + 1
    end
    line = line + 1
end
f.close()
sprc(colors.gray, "Matches: "..hits.." / "..(line-1))
