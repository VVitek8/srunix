-- patch57.lua - higher decode resolution, saturation off
print("Srunix patch v57.0 - cleaner decode")
print("")

local function readFile(p)
    if not fs.exists(p) then return nil end
    local f=fs.open(p,"r") if not f then return nil end
    local d=f.readAll() f.close() return d
end
local function writeFile(p,c)
    local f=fs.open(p,"w") if not f then error("Cannot write "..p) end
    f.write(c) f.close()
end

local src=readFile("/srunix/bin/pic.lua")
if not src then print("[!] pic.lua not found") return end

-- 1. Turn saturation OFF by default
src = src:gsub("local SAT = 1%.3", "local SAT = 1.0", 1)
print("[OK] SAT = 1.0 (off)")

-- 2. Gray threshold a bit more generous
src = src:gsub("local GRAY_TH = 6", "local GRAY_TH = 10", 1)
print("[OK] GRAY_TH = 10")

-- 3. Increase decode resolution
src = src:gsub("local DEC_W=120", "local DEC_W=200", 1)
src = src:gsub("local DEC_H=68",  "local DEC_H=113", 1)
src = src:gsub("local DEC_W = 120", "local DEC_W = 200", 1)
src = src:gsub("local DEC_H = 68",  "local DEC_H = 113", 1)
print("[OK] decode target = 200x113")

-- 4. Remove auto-yield in rgbTo256 hot loop? No, keep it safe.

writeFile("/srunix/bin/pic.lua", src)
writeFile("/srunix/bin/randomimg.lua", src)
print("[OK] saved")

print("")
print("====================================")
print("Done! Reboot.")
print("====================================")
print("")
print("IMPORTANT: delete old .nfp and re-convert!")
print("   cd C:\\srunix\\images")
print("   rm image.nfp")
print("   pic")
print("")
print("Then pick Y to re-decode at 200x113.")
print("Saturation is off (1.0).")
print("====================================")