local Srunix = _G.Srunix
local SB = Srunix.SB
local args = Srunix.args or {}
local auth = dofile("/srunix/etc/auth.lua")
if not auth.askRootPass() then return end
local path = args[1] or "/scr.lua"
if not fs.exists(path) then SB.addLine("No such file: "..path, colors.red) return end
local f = fs.open(path, "r")
local code = f.readAll() f.close()
local env = setmetatable({Srunix = Srunix, SB = SB}, {__index = _G})
local chunk, err = load(code, path, "t", env)
if not chunk then SB.addLine("Error: "..tostring(err), colors.red) return end
local ok, runerr = pcall(chunk)
if not ok then SB.addLine("Runtime: "..tostring(runerr), colors.red) end
