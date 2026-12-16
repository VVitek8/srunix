-- play <url>   download a DFPWM file and play it on an attached speaker
local Srunix = _G.Srunix
local SB, Net = Srunix.SB, Srunix.Net
local args = Srunix.args or {}

local url = args[1]
if not url then
    SB.addLine("Usage: play <url_to_dfpwm>", colors.red)
    return
end

local speaker = peripheral.find("speaker")
if not speaker then
    SB.addLine("No speaker found. Place a speaker next to the computer.", colors.yellow)
    return
end

SB.addLine("Downloading audio...", colors.cyan)
local data, status, err = Net.get(url, {binary = true, timeout = 60})
if not data then
    SB.addLine("Download failed: " .. tostring(err) .. (status and (" (HTTP " .. status .. ")") or ""), colors.red)
    return
end

if not fs.exists("/srunix/tmp") then fs.makeDir("/srunix/tmp") end
local tempFile = "/srunix/tmp/music.dfpwm"
local f = fs.open(tempFile, "wb")
f.write(data)
f.close()

SB.addLine("Playing audio... (hold Ctrl+T to stop)", colors.lime)
shell.run("speaker play " .. tempFile)
