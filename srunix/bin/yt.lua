-- yt <youtube-url>   (title and author via YouTube oEmbed)
local Srunix = _G.Srunix
local SB, Net = Srunix.SB, Srunix.Net
local args = Srunix.args or {}

local videoUrl = args[1]
if not videoUrl then
    SB.addLine("Usage: yt <youtube-url>", colors.red)
    return
end
if not videoUrl:match("youtube%.com") and not videoUrl:match("youtu%.be") then
    SB.addLine("Error: Not a valid YouTube URL.", colors.red)
    return
end

SB.addLine("Fetching video info...", colors.cyan)
local body, status, err = Net.get("https://www.youtube.com/oembed?format=json&url=" .. Net.urlEncode(videoUrl))
if not body then
    SB.addLine("Error: " .. tostring(err) .. (status and (" (HTTP " .. status .. ")") or ""), colors.red)
    return
end

local data = Net.json(body)
if type(data) ~= "table" or not data.title then
    SB.addLine("Could not parse video info.", colors.red)
    return
end
local function clean(s) return (tostring(s):gsub("[\128-\255]+", "?")) end
SB.addLine("")
SB.addLine("Title:  " .. clean(data.title), colors.lime)
SB.addLine("Author: " .. clean(data.author_name or "Unknown"), colors.yellow)
SB.addLine("")
