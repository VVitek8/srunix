local Srunix = _G.Srunix
local SB = Srunix.SB
local auth = dofile("/srunix/etc/auth.lua")
if not auth.askRootPass() then return end
SB.addLine("Lua REPL. 'exit' to quit.", colors.cyan)
while true do
    local line = auth.readLine("lua> ")
    if not line or line == "exit" or line == "quit" then break end
    if line ~= "" then
        local chunk, err = load("return " .. line, "=repl", "t", _G)
        if not chunk then chunk, err = load(line, "=repl", "t", _G) end
        if not chunk then SB.addLine("Error: "..tostring(err), colors.red)
        else
            local r = table.pack(pcall(chunk))
            if not r[1] then SB.addLine("Runtime: "..tostring(r[2]), colors.red)
            elseif r.n > 1 then
                local out = {}
                for i = 2, r.n do out[#out + 1] = tostring(r[i]) end
                SB.addLine("=> " .. table.concat(out, ", "), colors.lime)
            end
        end
    end
end
