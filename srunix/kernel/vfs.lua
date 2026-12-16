local VFS = {}

VFS.mounts = {
    ["C:"] = "/",
    ["SYS:"] = "/srunix",
}

function VFS.parse(vpath)
    local Srunix = _G.Srunix
    if not vpath or vpath == "" then vpath = Srunix.cwd end
    vpath = vpath:gsub("/", "\\")
    local drive
    if vpath:match("^%a:") then
        drive = vpath:sub(1, 2):upper()
        vpath = vpath:sub(3)
    else
        drive = Srunix.cwd:sub(1, 2)
        if vpath:sub(1, 1) ~= "\\" then
            local cwd_rest = Srunix.cwd:sub(3)
            if cwd_rest:sub(-1) ~= "\\" then cwd_rest = cwd_rest .. "\\" end
            vpath = cwd_rest .. vpath
        end
    end
    local parts = {}
    for part in vpath:gmatch("[^\\]+") do
        if part == ".." then
            table.remove(parts)
        elseif part ~= "." then
            table.insert(parts, part)
        end
    end
    return drive, parts
end

function VFS.realpath(vpath)
    local drive, parts = VFS.parse(vpath)
    local mount = VFS.mounts[drive] or "/"
    local real = mount
    for _, p in ipairs(parts) do
        if real:sub(-1) == "/" then
            real = real .. p
        else
            real = real .. "/" .. p
        end
    end
    return real
end

local function check(path, action)
    local Srunix = _G.Srunix
    local Users = Srunix.Users
    if not Users then return true end -- perms not loaded yet
    return Users.canAccess(Srunix.user, Srunix.uid, path, action)
end
VFS.check = check

local function parentOf(real)
    local parent = real:match("^(.*)/[^/]+$")
    if parent == "" then parent = "/" end
    return parent
end

-- newly created files belong to the user who created them
local function claim(real, isDir)
    local Srunix = _G.Srunix
    local Users = Srunix.Users
    if not Users or not Srunix.uid or Srunix.uid < 0 then return end
    Users.setPerms(real, Srunix.user, Users.groupName(Srunix.gid or 1000),
        isDir and tonumber("755", 8) or tonumber("644", 8))
end

function VFS.exists(vpath) return fs.exists(VFS.realpath(vpath)) end
function VFS.isDir(vpath) return fs.isDir(VFS.realpath(vpath)) end

function VFS.list(vpath)
    local real = VFS.realpath(vpath)
    if not fs.isDir(real) then return {} end
    if not check(real, "r") then return {} end
    return fs.list(real)
end

function VFS.read(vpath)
    local real = VFS.realpath(vpath)
    if not fs.exists(real) or fs.isDir(real) then return nil end
    if not check(real, "r") then return nil end
    local f = fs.open(real, "rb")
    if not f then return nil end
    local d = f.readAll()
    f.close()
    return d
end

function VFS.write(vpath, data)
    local real = VFS.realpath(vpath)
    local parent = parentOf(real)
    local existed = fs.exists(real)
    if existed then
        if fs.isDir(real) then return false end
        if not check(real, "w") then return false end
    else
        if parent and not fs.exists(parent) then
            if not check(parentOf(parent), "w") then return false end
            fs.makeDir(parent)
            claim(parent, true)
        end
        if parent and not check(parent, "w") then return false end
    end
    local f = fs.open(real, "wb")
    if not f then return false end
    f.write(data)
    f.close()
    if not existed then claim(real, false) end
    return true
end

function VFS.delete(vpath)
    local real = VFS.realpath(vpath)
    if not fs.exists(real) then return false end
    local parent = parentOf(real)
    if parent and not check(parent, "w") then return false end
    fs.delete(real)
    local Users = _G.Srunix.Users
    if Users then Users.deletePerms(real) end
    return true
end

function VFS.mkdir(vpath)
    local real = VFS.realpath(vpath)
    if fs.exists(real) then return true end
    local parent = parentOf(real)
    if parent and not check(parent, "w") then return false end
    fs.makeDir(real)
    claim(real, true)
    return true
end

-- If dst is an existing directory the source is placed inside it.
local function resolveDst(srcReal, dstReal)
    if fs.exists(dstReal) and fs.isDir(dstReal) then
        local name = srcReal:match("([^/]+)$")
        if dstReal:sub(-1) == "/" then return dstReal .. name end
        return dstReal .. "/" .. name
    end
    return dstReal
end

function VFS.copy(src, dst)
    local s = VFS.realpath(src)
    if not fs.exists(s) then return false, "source not found" end
    if not check(s, "r") then return false, "permission denied" end
    local d = resolveDst(s, VFS.realpath(dst))
    if d == s then return false, "source and destination are the same" end
    if fs.isDir(s) and (d .. "/"):sub(1, #s + 1) == s .. "/" then
        return false, "cannot copy a folder into itself"
    end
    if fs.exists(d) then
        if fs.isDir(d) or not check(d, "w") then return false, "permission denied" end
        fs.delete(d)
    elseif not check(parentOf(d), "w") then
        return false, "permission denied"
    end
    local ok, err = pcall(fs.copy, s, d)
    if not ok then return false, tostring(err) end
    claim(d, fs.isDir(d))
    return true
end

function VFS.move(src, dst)
    local s = VFS.realpath(src)
    if not fs.exists(s) then return false, "source not found" end
    if not check(parentOf(s), "w") then return false, "permission denied" end
    local d = resolveDst(s, VFS.realpath(dst))
    if d == s then return false, "source and destination are the same" end
    if fs.isDir(s) and (d .. "/"):sub(1, #s + 1) == s .. "/" then
        return false, "cannot move a folder into itself"
    end
    if fs.exists(d) then
        if fs.isDir(d) or not check(d, "w") then return false, "permission denied" end
        fs.delete(d)
    elseif not check(parentOf(d), "w") then
        return false, "permission denied"
    end
    local Users = _G.Srunix.Users
    local entry = Users and Users.getPerms(s)
    local ok, err = pcall(fs.move, s, d)
    if not ok then return false, tostring(err) end
    if Users then
        Users.deletePerms(s)
        if entry then Users.setPerms(d, entry.owner, entry.group, entry.mode)
        else claim(d, fs.isDir(d)) end
    end
    return true
end

return VFS
