-- fetch <url> [file]   print a page as text, or save it to a file
local Srunix = _G.Srunix
local SB, Net, VFS = Srunix.SB, Srunix.Net, Srunix.VFS
local args = Srunix.args or {}

local url = args[1]
if not url then
    SB.addLine("Usage: fetch <URL> [file]", colors.red)
    return
end
if not url:match("^https?://") then url = "http://" .. url end

SB.addLine("Fetching: " .. url, colors.cyan)
local body, status, err = Net.get(url, {binary = args[2] ~= nil})
if not body then
    SB.addLine("Error: " .. tostring(err) .. (status and (" (HTTP " .. status .. ")") or ""), colors.red)
    return
end

if args[2] then
    if VFS.write(args[2], body) then
        SB.addLine("Saved " .. #body .. " bytes to " .. args[2] .. " (HTTP " .. tostring(status) .. ")", colors.lime)
    else
        SB.addLine("Cannot write " .. args[2] .. " (permission denied?)", colors.red)
    end
    return
end

if body == "" then SB.addLine("Empty response (HTTP " .. tostring(status) .. ").", colors.yellow) return end

SB.addLine("")
SB.addLine("--- Response (HTTP " .. tostring(status) .. ") ---", colors.lime)
local shown, limit = 0, 300
for line in (body .. "\n"):gmatch("([^\n]*)\n") do
    shown = shown + 1
    if shown > limit then
        SB.addLine("... output cut after " .. limit .. " lines; use: fetch <url> <file>", colors.yellow)
        break
    end
    SB.addLine((line:gsub("\r", ""):gsub("[\128-\255]+", "?")), colors.white)
end
SB.addLine("--- End ---", colors.lime)
