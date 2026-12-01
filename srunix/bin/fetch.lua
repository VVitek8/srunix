local Srunix = _G.Srunix
local SB = Srunix.SB
local args = Srunix.args or {}

local url = args[1]

if not url then
    SB.addLine("Usage: fetch <URL>", colors.red)
    return
end

SB.addLine("Fetching: " .. url, colors.cyan)

local response = http.get(url)
if not response then
    SB.addLine("Error: Could not connect.", colors.red)
    return
end

local content = response.readAll()
response.close()

if not content or content == "" then
    SB.addLine("Error: Empty response.", colors.red)
    return
end

SB.addLine("")
SB.addLine("--- Response ---", colors.lime)
for line in content:gmatch("(.-)\n") do
    SB.addLine(line, colors.white)
end
SB.addLine("--- End ---", colors.lime)