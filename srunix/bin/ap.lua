local Srunix = _G.Srunix
local SB = Srunix.SB
local args = Srunix.args or {}
local auth = dofile("/srunix/etc/auth.lua")

if not auth.askRootPass() then return end

local path = args[1]
if not path then
    local patches = {}
    for _, f in ipairs(fs.list("/")) do
        if f:match("^patch.*%.lua$") or f == "srunix-update.lua" then
            patches[#patches+1] = f
        end
    end
    if #patches == 1 then path = "/" .. patches[1]
    elseif #patches == 0 then SB.addLine("No patch files.", colors.red) return
    else path = "/" .. patches[1] end
end
if not path:match("^/") then path = "/"..path end
if not path:match("%.lua$") then path = path..".lua" end
if not fs.exists(path) then SB.addLine("No such file: "..path, colors.red) return end

SB.addLine("Running: "..path, colors.white)
sleep(0.3)
local f = fs.open(path, "r")
local code = f.readAll() f.close()
local chunk, err = load(code, path, "t", setmetatable({
    print = function(...) local t={} for i=1,select("#",...) do t[i]=tostring(select(i,...)) end SB.addLine(table.concat(t,"\t"), colors.white) end,
}, {__index = _G}))
if not chunk then SB.addLine("Compile error: "..tostring(err), colors.red) return end
local ok, runerr = pcall(chunk)
if not ok then SB.addLine("Patch failed: "..tostring(runerr), colors.red) return end
SB.addLine("Applied. Rebooting...", colors.lime)
sleep(1)
os.reboot()
