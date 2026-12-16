-- Srunix bootloader v2.1
term.setBackgroundColor(colors.black)
term.setTextColor(colors.white)
term.clear()
term.setCursorPos(1, 1)
print("====================================")
print("  Srunix Bootloader v2.1")
print("====================================")
print("")
print("[boot] Initializing hardware...")
sleep(0.2)
print("[boot] Mounting C: at /")
print("[boot] Mounting SYS: at /srunix")
sleep(0.1)

-- startup.lua guard: runs BEFORE the kernel so it can actually help.
-- Waits 5 seconds at most, so unattended computers still boot.
do
    local expected = 'shell.run("/boot/boot")'
    local content
    if fs.exists("/startup.lua") then
        local f = fs.open("/startup.lua", "r")
        if f then content = f.readAll() f.close() end
    end
    if not content then
        local f = fs.open("/startup.lua", "w")
        if f then f.write(expected .. "\n") f.close() end
        print("[boot] startup.lua was missing - recreated.")
    elseif not content:find(expected, 1, true) then
        term.setTextColor(colors.red)
        print("")
        print("!!! startup.lua differs from the default !!!")
        print("Found: " .. content:sub(1, 60):gsub("\n", " "))
        term.setTextColor(colors.white)
        print("Press R to restore it, any other key to keep it.")
        print("(continuing in 5 seconds)")
        local timer = os.startTimer(5)
        while true do
            local ev, p1 = os.pullEventRaw()
            if ev == "timer" and p1 == timer then break end
            if ev == "key" then
                if p1 == keys.r then
                    local f = fs.open("/startup.lua", "w")
                    if f then f.write(expected .. "\n") f.close() end
                    print("startup.lua restored.")
                end
                break
            end
        end
    end
end

print("[boot] Loading kernel...")
sleep(0.2)
print("")

local ok, err = pcall(dofile, "/srunix/kernel/init.lua")

term.setBackgroundColor(colors.black)
term.setTextColor(colors.white)
pcall(term.setCursorBlink, false)

if not ok then
    term.setTextColor(colors.red)
    print("")
    print("[boot] KERNEL PANIC")
    print("[boot] " .. tostring(err))
    term.setTextColor(colors.white)
    if fs.exists("/srunix/etc/autoreboot") then
        print("[boot] autoreboot is on: restarting in 10 seconds...")
        sleep(10)
        os.reboot()
    else
        print("[boot] System halted. (create /srunix/etc/autoreboot to restart automatically)")
    end
else
    print("")
    print("[boot] Srunix stopped. Type 'reboot' to start it again.")
end
