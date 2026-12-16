local Srunix = _G.Srunix
local SB, VFS = Srunix.SB, Srunix.VFS
local args = Srunix.args or {}
local function sprc(c, ...)
    local t = {} for i = 1, select("#", ...) do t[i] = tostring(select(i, ...)) end
    SB.addLine(table.concat(t, "\t"), c)
end

local vroot = args[1] or Srunix.cwd
local root = VFS.realpath(vroot)
local md = tonumber(args[2]) or 5
local files, dirs, total = 0, 0, 0

if not fs.exists(root) then sprc(colors.red, "Not found: " .. vroot) return end
if not VFS.check(root, "r") then sprc(colors.red, "Permission denied: " .. vroot) return end

local function join(a, b) if a == "/" then return "/" .. b end return a .. "/" .. b end

local function walk(path, prefix, depth)
    if depth > md then sprc(colors.gray, prefix .. "...") return end
    local ok, list = pcall(fs.list, path)
    if not ok or not list then return end
    table.sort(list)
    for i, name in ipairs(list) do
        local full = join(path, name)
        local last = (i == #list)
        local br = last and "`-- " or "|-- "
        local cp = prefix .. (last and "    " or "|   ")
        if fs.isDir(full) then
            dirs = dirs + 1
            if VFS.check(full, "r") then
                sprc(colors.cyan, prefix .. br .. name .. "/")
                walk(full, cp, depth + 1)
            else
                sprc(colors.gray, prefix .. br .. name .. "/ (no access)")
            end
        else
            files = files + 1
            local sz = fs.getSize(full) or 0
            total = total + sz
            sprc(colors.white, prefix .. br .. name .. (sz > 0 and (" (" .. sz .. "b)") or ""))
        end
    end
end

sprc(colors.yellow, root)
walk(root, "", 1)
sprc(colors.gray, dirs .. " dirs, " .. files .. " files, " .. total .. " bytes")
