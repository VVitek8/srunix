local M = {}
local function SB() return _G.Srunix.SB end

function M.readPassword(prompt)
    local sb = SB()
    local buf = ""
    sb.pendingPrompt = prompt or "Password: "
    sb.pendingPromptColor = colors.yellow
    sb.pendingInput = ""
    sb.pendingInputColor = colors.white
    sb.redraw()
    pcall(term.setCursorBlink, true)
    while true do
        local ev, p1 = os.pullEvent()
        if ev == "key" then
            if p1 == keys.enter then
                sb.pendingPrompt = ""
                sb.pendingInput = ""
                sb.pendingPromptColor = nil
                sb.pendingInputColor = nil
                sb.redraw()
                return buf
            elseif p1 == keys.backspace then
                if #buf > 0 then
                    buf = buf:sub(1, -2)
                    sb.pendingInput = string.rep("*", #buf)
                    sb.redraw()
                end
            end
        elseif ev == "char" then
            buf = buf .. p1
            sb.pendingInput = string.rep("*", #buf)
            sb.redraw()
        end
    end
end

function M.readLine(prompt)
    local sb = SB()
    local buf = ""
    sb.pendingPrompt = prompt or ""
    sb.pendingPromptColor = colors.white
    sb.pendingInput = ""
    sb.redraw()
    pcall(term.setCursorBlink, true)
    while true do
        local ev, p1 = os.pullEvent()
        if ev == "key" then
            if p1 == keys.enter then
                sb.pendingPrompt = ""
                sb.pendingInput = ""
                sb.redraw()
                return buf
            elseif p1 == keys.backspace then
                if #buf > 0 then
                    buf = buf:sub(1, -2)
                    sb.pendingInput = buf
                    sb.redraw()
                end
            end
        elseif ev == "char" then
            buf = buf .. p1
            sb.pendingInput = buf
            sb.redraw()
        end
    end
end

function M.readYesNo(prompt)
    local sb = SB()
    sb.addLine(prompt or "(Y/N)", colors.yellow)
    while true do
        local ev, p1 = os.pullEvent()
        if ev == "key" then
            if p1 == keys.y then return true end
            if p1 == keys.n or p1 == keys.escape then return false end
        elseif ev == "char" then
            local c = tostring(p1):lower()
            if c == "y" then return true end
            if c == "n" then return false end
        end
    end
end

function M.loadShadow()
    local shadow = {}
    if fs.exists("/srunix/etc/shadow") then
        local f = fs.open("/srunix/etc/shadow", "r")
        for line in f.readLine do
            local name, hash = line:match("^([^:]+):(.*)$")
            if name then shadow[name] = hash end
        end
        f.close()
    end
    return shadow
end

-- Requires current user is root. Asks for root password (or offers to set one).
function M.askRootPass()
    local Srunix = _G.Srunix
    local sb = Srunix.SB
    if Srunix.uid ~= 0 then
        sb.addLine("Permission denied (root only).", colors.red)
        return false
    end
    local shadow = M.loadShadow()
    local rootHash = shadow["root"] or ""
    local Users = Srunix.Users
    if rootHash == "" then
        sb.addLine("Root has no password set.", colors.yellow)
        if M.readYesNo("Set a root password now? (Y/N)") then
            local p1 = M.readPassword("New root password: ")
            local p2 = M.readPassword("Confirm: ")
            if p1 ~= p2 then
                sb.addLine("Passwords do not match.", colors.red)
                return false
            end
            if p1 == "" then
                sb.addLine("Password cannot be empty.", colors.red)
                return false
            end
            Users.setPassword("root", p1)
            sb.addLine("Root password set.", colors.lime)
            return true
        end
        sb.addLine("Cancelled.", colors.yellow)
        return false
    end
    local p = M.readPassword("Root password: ")
    if Users.hashPass(p) == rootHash then
        return true
    end
    sb.addLine("Wrong password.", colors.red)
    return false
end

function M.askUserPass(username)
    local Srunix = _G.Srunix
    local sb = Srunix.SB
    local Users = Srunix.Users
    local shadow = M.loadShadow()
    local hash = shadow[username] or ""
    if hash == "" then return true end
    local p = M.readPassword(username .. " password: ")
    if Users.hashPass(p) == hash then return true end
    sb.addLine("Wrong password.", colors.red)
    return false
end

return M
