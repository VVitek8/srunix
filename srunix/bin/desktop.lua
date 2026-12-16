-- Srunix Desktop v0.5: launcher with mouse + keyboard support.
-- Every entry runs a normal Srunix command line through Srunix.exec.
local Srunix = _G.Srunix
local SB = Srunix.SB

local apps = {
    {name = "Terminal",    key = "t", action = "quit"},
    {name = "Files",       key = "f", cmd = "tree"},
    {name = "Browser",     key = "b", ask = "URL: ",  cmd = "browser %s"},
    {name = "Weather",     key = "w", ask = "City: ", cmd = "weather %s"},
    {name = "Run command", key = "r", ask = "Command: ", cmd = "%s"},
    {name = "System info", key = "i", cmd = "about"},
    {name = "Quit",        key = "q", action = "quit"},
}

local function rowOf(i, step) return 3 + (i - 1) * step end

local function stepFor(h)
    return (h >= 2 * #apps + 4) and 2 or 1
end

local function drawDesktop()
    local w, h = term.getSize()
    local step = stepFor(h)
    term.setBackgroundColor(colors.blue)
    term.setTextColor(colors.white)
    term.clear()
    term.setCursorPos(2, 1)
    term.write("Srunix Desktop - click an item or press its letter")
    for i, app in ipairs(apps) do
        term.setCursorPos(2, rowOf(i, step))
        term.setBackgroundColor(colors.lightBlue)
        term.setTextColor(colors.white)
        term.write(" " .. app.name .. " ")
        term.setBackgroundColor(colors.blue)
        term.setTextColor(colors.yellow)
        term.write("  [" .. app.key .. "]")
    end
    term.setBackgroundColor(colors.black)
    term.setTextColor(colors.white)
end

local function waitAnyInput()
    while true do
        local ev = os.pullEvent()
        if ev == "key" or ev == "mouse_click" or ev == "monitor_touch" then return end
    end
end

-- returns "quit" if the desktop should close
local function runApp(app)
    if app.action == "quit" then return "quit" end
    local cmd = app.cmd
    if app.ask then
        SB.redraw()
        local line = Srunix.sread(app.ask, {noHistory = true, complete = false})
        if app.cmd == "%s" and (line == nil or line == "") then return end
        cmd = string.format(app.cmd, line or "")
    end
    term.setBackgroundColor(colors.black)
    term.setTextColor(colors.white)
    term.clear()
    term.setCursorPos(1, 1)
    SB.redraw()
    local r = Srunix.exec(cmd, true)
    SB.flush()
    SB.redraw()
    if r == "exit" then return "quit" end
    local w, h = term.getSize()
    term.setCursorPos(1, h)
    term.setBackgroundColor(colors.gray)
    term.setTextColor(colors.white)
    term.clearLine()
    term.write(" -- press any key or click to return to the desktop -- ")
    term.setBackgroundColor(colors.black)
    waitAnyInput()
end

drawDesktop()
while true do
    local event, p1, x, y = os.pullEvent()
    local chosen
    if event == "mouse_click" then
        local step = stepFor(select(2, term.getSize()))
        for i, app in ipairs(apps) do
            if y == rowOf(i, step) and x >= 2 and x <= 2 + #app.name + 1 then chosen = app end
        end
    elseif event == "char" then
        for _, app in ipairs(apps) do
            if app.key == tostring(p1):lower() then chosen = app end
        end
    elseif event == "term_resize" then
        drawDesktop()
    end
    if chosen then
        if runApp(chosen) == "quit" then break end
        drawDesktop()
    end
end
term.setBackgroundColor(colors.black)
term.setTextColor(colors.white)
SB.redraw()
