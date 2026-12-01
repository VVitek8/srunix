local Srunix = _G.Srunix
local SB = Srunix.SB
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

local apiUrl = "https://www.youtube.com/oembed?url=" .. videoUrl .. "&format=json"
SB.addLine("Fetching video info...", colors.cyan)

local response = http.get(apiUrl)
if not response then
    SB.addLine("Error: Could not connect to YouTube.", colors.red)
    return
end

local jsonText = response.readAll()
response.close()

if not jsonText or jsonText == "" then
    SB.addLine("Error: Empty response.", colors.red)
    return
end

local function extract(key)
    return jsonText:match('"' .. key .. '":"(.-)"')
end

local title = extract("title")
local author = extract("author_name")

if title then
    SB.addLine("")
    SB.addLine("Title: " .. title, colors.lime)
    SB.addLine("Author: " .. (author or "Unknown"), colors.yellow)
    SB.addLine("")
else
    SB.addLine("Could not parse video info.", colors.red)
end