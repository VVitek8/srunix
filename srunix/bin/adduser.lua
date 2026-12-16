local Srunix = _G.Srunix
local SB = Srunix.SB
local Users = Srunix.Users

local function spr(...)
    local t = {}
    for i = 1, select("#", ...) do t[i] = tostring(select(i, ...)) end
    SB.addLine(table.concat(t, "\t"))
end

if Srunix.uid ~= 0 then
    SB.addLine("adduser: permission denied (root only). Try: sudo adduser", colors.red)
    return
end

local function ask(prompt, mask)
    return Srunix.sread(prompt, {mask = mask, noHistory = true, complete = false})
end

spr("=== Add user wizard ===")
spr("")

local name = ask("Username: ")
if not name or name == "" then spr("Cancelled.") return end
if not name:match("^[%w_%-]+$") then
    spr("Invalid name (use letters, digits, _ or -)")
    return
end

local _, info = Users.listUsers()
if info[name] then
    spr("User '" .. name .. "' already exists.")
    return
end

local ans = ask("Make root (uid 0)? [y/N]: "):lower()
local uid, gid
if ans == "y" or ans == "yes" then
    uid, gid = 0, 0
else
    local maxuid = 999
    for _, u in pairs(info) do
        if u.uid > maxuid then maxuid = u.uid end
    end
    uid, gid = maxuid + 1, 1000
end

local p1 = ask("Password (empty = none): ", true)
local p2 = ask("Repeat: ", true)
if p1 ~= p2 then
    spr("Passwords do not match.")
    return
end

local home = "/srunix/home/" .. name
local ok, err = Users.addUser(name, uid, gid, home)
if not ok then
    spr("Error: " .. tostring(err))
    return
end
if p1 ~= "" then Users.setPassword(name, p1) end
if not fs.exists(home) then fs.makeDir(home) end
Users.setPerms(home, name, uid == 0 and "root" or "users", tonumber("700", 8))

spr("")
spr("User created successfully!")
spr("  name:  " .. name)
spr("  uid:   " .. uid)
spr("  gid:   " .. gid)
spr("  home:  " .. home)
if uid == 0 then spr("  *** ROOT PRIVILEGES ***") end
spr("")
spr("Use 'login " .. name .. "' to switch.")
