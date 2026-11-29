local Srunix = _G.Srunix
local SB = Srunix.SB
local args = Srunix.args or {}
local function sprc(c, ...)
    local t={} for i=1,select("#",...) do t[i]=tostring(select(i,...)) end
    SB.addLine(table.concat(t,"\t"), c)
end
local root = args[1] or Srunix.cwd or "/"
local md = tonumber(args[2]) or 5
local files, dirs, total = 0, 0, 0
local function walk(path, prefix, depth)
    if depth > md then sprc(colors.gray, prefix.."...") return end
    local ok, list = pcall(fs.list, path)
    if not ok or not list then return end
    table.sort(list)
    for i, name in ipairs(list) do
        local full = path.."/"..name
        local last = (i == #list)
        local br = last and "`-- " or "|-- "
        local cp = prefix..(last and "    " or "|   ")
        if fs.isDir(full) then
            dirs = dirs + 1
            sprc(colors.cyan, prefix..br..name.."/")
            walk(full, cp, depth+1)
        else
            files = files + 1
            local sz = fs.getSize(full) or 0
            total = total + sz
            sprc(colors.white, prefix..br..name..(sz>0 and " ("..sz.."b)" or ""))
        end
    end
end
sprc(colors.yellow, root)
walk(root, "", 1)
sprc(colors.gray, "")
sprc(colors.gray, dirs.." dirs, "..files.." files, "..total.." bytes")
