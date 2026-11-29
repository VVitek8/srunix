local Srunix = _G.Srunix
local SB = Srunix.SB
local function spr(...)
    local t={} for i=1,select("#",...) do t[i]=tostring(select(i,...)) end
    SB.addLine(table.concat(t,"\t"), colors.white)
end
local function sprc(c, ...)
    local t={} for i=1,select("#",...) do t[i]=tostring(select(i,...)) end
    SB.addLine(table.concat(t,"\t"), c)
end
spr("Collecting...")
local out = {}
local function line(s) out[#out+1] = s end
line("Srunix "..(Srunix.version or "?"))
line("User: "..(Srunix.user or "?").." uid="..(Srunix.uid or "?"))
line("")
line("Peripherals:")
for _, n in ipairs(peripheral.getNames()) do
    line("  "..n.." = "..tostring(peripheral.getType(n)))
end
line("")
line("Commands:")
for _, cmd in ipairs({"morse","about","neofetch","tree","find","grep","df","diag","log","rename","remove","copy","ap","x","lua","su","login"}) do
    line(string.format("  %-12s %s", cmd, fs.exists("/srunix/bin/"..cmd..".lua") and "OK" or "MISSING"))
end
line("")
line("Globals: setClipboard="..type(_G.setClipboard).." directgpu="..type(_G.directgpu))
local f = fs.open("/srunix/diag.txt", "w")
for _, l in ipairs(out) do f.writeLine(l) end
f.close()
sprc(colors.lime, "Saved to /srunix/diag.txt")
