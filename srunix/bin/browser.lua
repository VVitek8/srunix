-- browser <url>   very small text browser: strips markup, numbers links.
-- (a full interactive browser with link navigation is planned for v0.8)
local Srunix = _G.Srunix
local SB, Net = Srunix.SB, Srunix.Net
local args = Srunix.args or {}

local url = args[1]
if not url then
    SB.addLine("Usage: browser <url>", colors.red)
    return
end
if not url:match("^https?://") then url = "https://" .. url end

SB.addLine("Fetching: " .. url, colors.cyan)
local html, status, err = Net.get(url)
if not html then
    SB.addLine("Failed: " .. tostring(err) .. (status and (" (HTTP " .. status .. ")") or ""), colors.red)
    return
end

local title = html:match("<[Tt][Ii][Tt][Ll][Ee][^>]*>(.-)</[Tt][Ii][Tt][Ll][Ee]>")
local links = {}

html = html:gsub("<!%-%-.-%-%->", "")
html = html:gsub("<[Ss][Cc][Rr][Ii][Pp][Tt].-</[Ss][Cc][Rr][Ii][Pp][Tt]>", "")
html = html:gsub("<[Ss][Tt][Yy][Ll][Ee].-</[Ss][Tt][Yy][Ll][Ee]>", "")
html = html:gsub("<[Hh][Ee][Aa][Dd].-</[Hh][Ee][Aa][Dd]>", "")
html = html:gsub('<[Aa]%s[^>]-[Hh][Rr][Ee][Ff]%s*=%s*["\']([^"\']-)["\'][^>]*>(.-)</[Aa]>', function(href, text)
    if href:sub(1, 1) == "#" or href:match("^[Jj]ava[Ss]cript:") then return text end
    links[#links + 1] = href
    return text .. " [" .. #links .. "]"
end)
html = html:gsub("<[Bb][Rr]%s*/?>", "\n")
html = html:gsub("</?[Pp][^>]*>", "\n\n")
html = html:gsub("</?[Dd][Ii][Vv][^>]*>", "\n")
html = html:gsub("<[Ll][Ii][^>]*>", "\n * ")
html = html:gsub("<[Hh]%d[^>]*>", "\n\n=== ")
html = html:gsub("</[Hh]%d>", " ===\n")
html = html:gsub("<[^>]->", "")
html = html:gsub("&nbsp;", " "):gsub("&lt;", "<"):gsub("&gt;", ">"):gsub("&quot;", '"'):gsub("&#39;", "'")
html = html:gsub("&#(%d+);", function(n) n = tonumber(n) if n and n < 128 then return string.char(n) end return "?" end)
html = html:gsub("&amp;", "&")
html = html:gsub("[\194-\244][\128-\191]*", "?")
html = html:gsub("\r", ""):gsub("[ \t]+\n", "\n"):gsub("\n\n\n+", "\n\n")

SB.addLine("")
SB.addLine("--- " .. (title and title:gsub("%s+", " "):gsub("[\128-\255]+", "?") or url) .. " ---", colors.lime)
SB.addLine(html, colors.white)
if #links > 0 then
    SB.addLine("")
    SB.addLine("Links:", colors.cyan)
    for i = 1, math.min(#links, 25) do SB.addLine(" [" .. i .. "] " .. links[i], colors.lightGray) end
    if #links > 25 then SB.addLine(" ... " .. (#links - 25) .. " more", colors.gray) end
end
SB.addLine("--- End of page ---", colors.lime)
