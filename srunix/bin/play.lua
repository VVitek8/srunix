-- /srunix/bin/play.lua
local Srunix = _G.Srunix
local SB = Srunix.SB
local args = Srunix.args or {}

local url = args[1]
if not url then
    SB.addLine("Usage: play <url_to_dfpwm>", colors.red)
    return
end

SB.addLine("Downloading audio...", colors.cyan)
local response = http.get(url)
if not response then
    SB.addLine("Download failed.", colors.red)
    return
end
local fileData = response.readAll()
response.close()

if not fs.exists("/srunix/tmp") then fs.makeDir("/srunix/tmp") end
local tempFile = "/srunix/tmp/music.dfpwm"
local f = fs.open(tempFile, "wb")
f.write(fileData)
f.close()

SB.addLine("Playing audio...", colors.lime)

-- В CraftOS-PC для звука нужен динамик
local hasSpeaker = peripheral.isPresent("left") or peripheral.isPresent("right")
if hasSpeaker then
    shell.run("speaker play " .. tempFile)
else
    SB.addLine("Speaker not found. Attach one first:", colors.yellow)
    SB.addLine("Type in base shell: attach left speaker", colors.yellow)
end