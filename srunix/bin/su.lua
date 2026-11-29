local Srunix = _G.Srunix
local SB = Srunix.SB
local args = Srunix.args or {}
local auth = dofile("/srunix/etc/auth.lua")
local Users = Srunix.Users
local user = args[1] or "root"
local _, info = Users.listUsers()
if not info[user] then SB.addLine("No such user: "..user, colors.red) return end
if not auth.askUserPass(user) then return end
Users.setCurrent(user)
SB.addLine("Switched to "..user.." (uid="..Srunix.uid..")", colors.lime)
Srunix.loadHistory()
