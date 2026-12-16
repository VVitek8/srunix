-- weather [city]   (data from wttr.in)
local Srunix = _G.Srunix
local SB, Net = Srunix.SB, Srunix.Net
local args = Srunix.args or {}

local city = (#args > 0) and table.concat(args, " ") or "London"
SB.addLine("Fetching weather for " .. city .. "...", colors.cyan)

local body, status, err = Net.get("https://wttr.in/" .. Net.urlEncode(city) .. "?format=3")
if not body then
    SB.addLine("Error: " .. tostring(err), colors.red)
    return
end
if status and status >= 400 or body == "" then
    SB.addLine("Weather service answered with status " .. tostring(status), colors.red)
    return
end
SB.addLine("")
SB.addLine((body:gsub("[\128-\255]+", "?")), colors.cyan)
SB.addLine("")
