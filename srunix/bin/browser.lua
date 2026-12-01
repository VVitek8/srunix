-- /srunix/bin/browser.lua
local Srunix = _G.Srunix
local SB = Srunix.SB
local args = Srunix.args or {}

local url = args[1]
if not url then
    SB.addLine("Usage: browser <url>", colors.red)
    return
end

SB.addLine("Fetching: " .. url, colors.cyan)
local response = http.get(url)
if not response then
    SB.addLine("Failed to connect.", colors.red)
    return
end

local html = response.readAll()
response.close()

-- Очистка HTML
html = html:gsub("<script.->.-</script>", "")
html = html:gsub("<style.->.-</style>", "")
html = html:gsub("<br%s*/?>", "\n")
html = html:gsub("<p>", "\n\n")
html = html:gsub("<h%d>", "\n\n=== ")
html = html:gsub("</h%d>", " ===\n")
html = html:gsub("<[^>]->", "")
html = html:gsub("&nbsp;", " ")
html = html:gsub("&amp;", "&")
html = html:gsub("&lt;", "<")
html = html:gsub("&gt;", ">")

SB.addLine("")
SB.addLine("--- Page Content ---", colors.lime)
SB.addLine("")

for line in html:gmatch("([^\n]*)\n?") do
    SB.addLine(line, colors.white)
end
SB.addLine("")
SB.addLine("--- End of Page ---", colors.lime)