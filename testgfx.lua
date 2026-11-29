local function size(path, depth)
    depth = depth or 0
    local total = 0
    local ok, list = pcall(fs.list, path)
    if not ok then return 0 end
    for _, n in ipairs(list) do
        local full = path.."/"..n
        if fs.isDir(full) then
            total = total + size(full, depth+1)
        else
            local s = fs.getSize(full) or 0
            total = total + s
            if depth < 3 then
                print(string.format("  %-50s %8d", full, s))
            end
        end
    end
    if depth == 0 then
        print("TOTAL: "..total.." bytes ("..math.floor(total/1024).." KB)")
        print("FREE: "..fs.getFreeSpace("/").." bytes")
    end
    return total
end
size("/")