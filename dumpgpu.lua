-- testgpu3.lua
print("=== makeTerm error ===")
local m = peripheral.find("monitor")
if m then
    local ok, err = pcall(directgpu.makeTerm, m)
    print("makeTerm(monitor): "..tostring(ok).." / "..tostring(err))
end

print("")
print("=== trying wrap ===")
if m then
    local ok2, r2 = pcall(directgpu.wrap, m)
    print("wrap(monitor): "..tostring(ok2).." / "..tostring(r2))
end

print("")
print("=== try find directgpu peripheral ===")
local dg = peripheral.find("directgpu")
print("find('directgpu'): "..tostring(dg))

print("")
print("=== all peripherals ===")
for _, n in ipairs(peripheral.getNames()) do
    print("  "..n.." ("..peripheral.getType(n)..")")
end

print("")
print("=== check mod files ===")
if fs.exists("/rom/programs") then
    for _, f in ipairs(fs.list("/rom/programs")) do
        if f:lower():find("gpu") or f:lower():find("dgpu") or f:lower():find("direct") then
            print("  /rom/programs/"..f)
        end
    end
end
if fs.exists("/rom/apis") then
    for _, f in ipairs(fs.list("/rom/apis")) do
        if f:lower():find("gpu") or f:lower():find("direct") then
            print("  /rom/apis/"..f)
        end
    end
end