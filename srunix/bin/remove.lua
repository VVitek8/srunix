local Srunix = _G.Srunix
local VFS = Srunix.VFS
local SB = Srunix.SB
local args = Srunix.args or {}
local function spr(c, ...)
    local t={} for i=1,select("#",...) do t[i]=tostring(select(i,...)) end
    SB.addLine(table.concat(t,"\t"), c or colors.white)
end
if not args[1] then spr(colors.yellow, "Usage: remove <file>") return end
if VFS.delete(args[1]) then spr(colors.lime, "Removed: "..args[1])
else spr(colors.red, "Not found: "..args[1]) end
