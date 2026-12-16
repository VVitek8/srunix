-- Authentication helpers. All input goes through the kernel line editor
-- (Srunix.sread) so passwords are masked and keyboards behave the same everywhere.
local M = {}

local function S() return _G.Srunix end

function M.readPassword(prompt)
    return S().sread(prompt or "Password: ", {mask = true, promptColor = colors.yellow})
end

function M.readLine(prompt)
    return S().sread(prompt or "", {noHistory = true, complete = false, promptColor = colors.white})
end

function M.readYesNo(prompt)
    local sb = S().SB
    sb.addLine(prompt or "(Y/N)", colors.yellow)
    while true do
        local ev, p1 = os.pullEventRaw()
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
    return S().Users.loadShadow()
end

-- Asks for the root password. Works for any logged-in user who knows it
-- (this is what `sudo`, `ap`, `x`, `lua` and `cc` use).
function M.askRootPass()
    local Srunix = S()
    local sb = Srunix.SB
    local Users = Srunix.Users
    if Srunix.uid == nil or Srunix.uid < 0 then
        sb.addLine("Login first.", colors.red)
        return false
    end
    local rootHash = M.loadShadow()["root"] or ""
    if rootHash == "" then
        if Srunix.uid ~= 0 then
            sb.addLine("Root has no password: log in as root and run 'passwd'.", colors.red)
            return false
        end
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
    if Users.hashPass(p) == rootHash then return true end
    sb.addLine("Wrong password.", colors.red)
    sleep(1)
    return false
end

function M.askUserPass(username)
    local Srunix = S()
    local sb = Srunix.SB
    local Users = Srunix.Users
    local hash = M.loadShadow()[username] or ""
    if hash == "" then return true end
    local p = M.readPassword(username .. " password: ")
    if Users.hashPass(p) == hash then return true end
    sb.addLine("Wrong password.", colors.red)
    sleep(1)
    return false
end

return M
