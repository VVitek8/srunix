local Srunix = _G.Srunix
local VFS = Srunix.VFS
local SB = Srunix.SB
local args = Srunix.args or {}
local function spr(c, ...)
    local t={} for i=1,select("#",...) do t[i]=tostring(select(i,...)) end
    SB.addLine(table.concat(t,"\t"), c or colors.white)
end
if not args[1] or not args[2] then spr(colors.yellow, "Usage: rename <old> <new>") return end
local data = VFS.read(args[1])
if not data then spr(colors.red, "Not found: "..args[1]) return end
VFS.write(args[2], data)
VFS.delete(args[1])
spr(colors.lime, "Renamed: "..args[1].." -> "..args[2])
