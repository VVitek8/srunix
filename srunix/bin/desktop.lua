-- /srunix/bin/desktop.lua
local Srunix = _G.Srunix
local SB = Srunix.SB

local w, h = term.getSize()
local apps = {
    {name = "Terminal", cmd = "clear"},
    {name = "Browser", cmd = "browser google.com"},
    {name = "Weather", cmd = "weather"},
    {name = "Quit", cmd = "exit"}
}

local function drawDesktop()
    term.setBackgroundColor(colors.blue)
    term.clear()
    term.setCursorPos(2, 1)
    term.setTextColor(colors.white)
    term.write("Srunix Desktop (Click to run)")

    local y = 3
    for i, app in ipairs(apps) do
        term.setCursorPos(2, y)
        term.setBackgroundColor(colors.lightBlue)
        term.setTextColor(colors.white)
        term.write(" " .. app.name .. " ")
        y = y + 2
    end
end

drawDesktop()

while true do
    local event, p1, x, y = os.pullEvent()
    if event == "mouse_click" then
        local clickY = 3
        for i, app in ipairs(apps) do
            if y == clickY and x >= 2 and x <= 2 + #app.name + 1 then
                term.setBackgroundColor(colors.black)
                term.clear()
                term.setCursorPos(1, 1)
                if app.name == "Quit" then return end
                shell.run(app.cmd)
                drawDesktop()
            end
            clickY = clickY + 2
        end
    end
end