local Srunix = _G.Srunix
local SB, VFS = Srunix.SB, Srunix.VFS
local args = Srunix.args or {}
if #args < 2 then SB.addLine("Usage: grep <text> <file>", colors.white) return end
local needle = args[1]:lower()
local data = VFS.read(args[2])
if not data then SB.addLine("Not found or permission denied: " .. args[2], colors.red) return end
local n, hits = 0, 0
for raw in (data .. "\n"):gmatch("([^\n]*)\n") do
    n = n + 1
    local l = raw:gsub("\r$", "")
    if l:lower():find(needle, 1, true) then
        SB.addSegments({
            {text = string.format("%4d: ", n), color = colors.yellow},
            {text = l, color = colors.white},
        })
        hits = hits + 1
    end
end
SB.addLine("Matches: " .. hits .. " / " .. n, colors.gray)
