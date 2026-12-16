local Srunix = _G.Srunix
local SB = Srunix.SB
local args = Srunix.args or {}
local function spr(...)
    local t={} for i=1,select("#",...) do t[i]=tostring(select(i,...)) end
    SB.addLine(table.concat(t,"\t"), colors.white)
end
local function sprc(c, ...)
    local t={} for i=1,select("#",...) do t[i]=tostring(select(i,...)) end
    SB.addLine(table.concat(t,"\t"), c)
end
local function setCB(text)
    if type(setClipboard) == "function" then return pcall(setClipboard, text) end
    return false
end
local function extractText(line)
    if type(line) == "string" then return line end
    if type(line) ~= "table" then return nil end
    if line.segments then
        local parts = {}
        for _, seg in ipairs(line.segments) do parts[#parts+1] = seg.text or "" end
        return table.concat(parts)
    end
    return line.text
end
local function isPrompt(t) return t and t:find("@srunix ", 1, true) ~= nil end
local function getLastCmdOut()
    local lines = SB.lines or {}
    local total = #lines
    local p2 = nil
    for i = total, 1, -1 do if isPrompt(extractText(lines[i])) then p2 = i break end end
    if not p2 then return "" end
    local p1 = nil
    for i = p2 - 1, 1, -1 do if isPrompt(extractText(lines[i])) then p1 = i break end end
    if not p1 then return "" end
    local out = {}
    for i = p1 + 1, p2 - 1 do
        local t = extractText(lines[i])
        if t and t ~= "" then out[#out+1] = t end
    end
    return table.concat(out, "\n")
end
local function getAll()
    local out = {}
    for _, l in ipairs(SB.lines or {}) do
        local t = extractText(l)
        if t then out[#out+1] = t end
    end
    return table.concat(out, "\n")
end
local text
if args[1] == "all" then text = getAll()
else text = getLastCmdOut() end
if not text or text == "" then sprc(colors.yellow, "Nothing to copy.") return end
if setCB(text) then
    sprc(colors.lime, "Copied "..#text.." chars.")
else
    local f = fs.open("/srunix/clipboard.txt", "w")
    if f then f.write(text) f.close()
        sprc(colors.yellow, "No native clipboard.")
        sprc(colors.lime, "Saved to /srunix/clipboard.txt") end
end
