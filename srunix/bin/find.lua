local Srunix = _G.Srunix
local SB = Srunix.SB
local args = Srunix.args or {}
local function sprc(c, ...)
    local t={} for i=1,select("#",...) do t[i]=tostring(select(i,...)) end
    SB.addLine(table.concat(t,"\t"), c)
end
if not args[1] then SB.addLine("Usage: find <pattern> [path]", colors.yellow) return end
local pat = args[1]:lower()
local root = args[2] or "/"
local found = 0
local function walk(path, depth)
    if depth > 6 then return end
    local ok, list = pcall(fs.list, path)
    if not ok or not list then return end
    for _, name in ipairs(list) do
        local full = path.."/"..name
        if name:lower():find(pat, 1, true) then
            sprc(colors.lime, (fs.isDir(full) and "d " or "- ")..full)
            found = found + 1
        end
        if fs.isDir(full) then walk(full, depth+1) end
    end
end
walk(root, 1)
sprc(colors.gray, "Found: "..found)
