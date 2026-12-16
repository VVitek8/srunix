local Srunix = _G.Srunix
local SB, VFS = Srunix.SB, Srunix.VFS
local args = Srunix.args or {}
local function sprc(c, ...)
    local t = {} for i = 1, select("#", ...) do t[i] = tostring(select(i, ...)) end
    SB.addLine(table.concat(t, "\t"), c)
end
if not args[1] then SB.addLine("Usage: find <text> [path]   (default: current folder)", colors.yellow) return end
local pat = args[1]:lower()
local root = VFS.realpath(args[2] or Srunix.cwd)
if not fs.exists(root) then sprc(colors.red, "Not found: " .. tostring(args[2])) return end
local found = 0
local function join(a, b) if a == "/" then return "/" .. b end return a .. "/" .. b end
local function walk(path, depth)
    if depth > 8 or not VFS.check(path, "r") then return end
    local ok, list = pcall(fs.list, path)
    if not ok or not list then return end
    for _, name in ipairs(list) do
        local full = join(path, name)
        if name:lower():find(pat, 1, true) then
            sprc(colors.lime, (fs.isDir(full) and "d " or "- ") .. full)
            found = found + 1
        end
        if fs.isDir(full) then walk(full, depth + 1) end
    end
end
walk(root, 1)
sprc(colors.gray, "Found: " .. found)
