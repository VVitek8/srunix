local Srunix = _G.Srunix
local SB = Srunix.SB
local auth = dofile("/srunix/etc/auth.lua")
if not auth.askRootPass() then return end
SB.addLine("Lua REPL. 'exit' to quit.", colors.cyan)
while true do
    local line = auth.readLine("lua> ")
    if not line or line == "exit" or line == "quit" then break end
    if line ~= "" then
        local chunk, err = load(line, "=repl", "t", _G)
        if not chunk then SB.addLine("Error: "..tostring(err), colors.red)
        else
            local ok, res = pcall(chunk)
            if not ok then SB.addLine("Runtime: "..tostring(res), colors.red)
            elseif res ~= nil then SB.addLine("=> "..tostring(res), colors.lime) end
        end
    end
end
