-- /srunix/bin/weather.lua
local Srunix = _G.Srunix
local SB = Srunix.SB
local args = Srunix.args or {}

local city = args[1] or "London"
local url = "http://wttr.in/" .. city .. "?format=3"

SB.addLine("Fetching weather for " .. city .. "...", colors.cyan)

local response = http.get(url)
if not response then
    SB.addLine("Error: Could not connect to weather service.", colors.red)
    return
end

local weatherText = response.readAll()
response.close()

if weatherText and weatherText ~= "" then
    SB.addLine("")
    SB.addLine(weatherText, colors.cyan)
    SB.addLine("")
else
    SB.addLine("Error: Empty response.", colors.red)
end