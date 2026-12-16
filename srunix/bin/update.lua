-- update: download the newest Srunix files from GitHub.
-- Users, passwords, permissions and the motd are never overwritten.
local Srunix = _G.Srunix
local SB, Net = Srunix.SB, Srunix.Net
local auth = dofile("/srunix/etc/auth.lua")

local BASE = "https://raw.githubusercontent.com/VVitek8/srunix/main/"

if not auth.askRootPass() then return end

local function say(text, color) SB.addLine(text, color or colors.white) end

local function download(path)
    local body, status, err = Net.get(BASE .. path, {binary = true, timeout = 30})
    if not body then return nil, tostring(err) .. (status and (" (HTTP " .. status .. ")") or "") end
    return body
end

say("Checking for updates...", colors.cyan)
local mtext, merr = download("manifest.lua")
if not mtext then say("Cannot download manifest: " .. tostring(merr), colors.red) return end
local mfn, perr = load(mtext, "manifest", "t", {})
local manifest = mfn and mfn()
if type(manifest) ~= "table" or type(manifest.files) ~= "table" then
    say("Bad manifest: " .. tostring(perr), colors.red)
    return
end
say("Installed: " .. tostring(Srunix.version) .. "   Available: " .. tostring(manifest.version), colors.cyan)

local keepSet = {}
for _, p in ipairs(manifest.keep or {}) do keepSet[p] = true end

local blobs, failed, total = {}, {}, 0
for i, rel in ipairs(manifest.files) do
    if not (keepSet[rel] and fs.exists("/" .. rel)) then
        say(string.format("[%d/%d] %s", i, #manifest.files, rel), colors.yellow)
        local data, err = download(rel)
        if data then blobs[rel] = data total = total + #data
        else failed[#failed + 1] = rel .. ": " .. tostring(err) end
    end
end
if #failed > 0 then
    say("Download failed; nothing was changed:", colors.red)
    for _, f in ipairs(failed) do say("  " .. f, colors.red) end
    return
end

local existing = 0
for rel in pairs(blobs) do
    if fs.exists("/" .. rel) and not fs.isDir("/" .. rel) then existing = existing + fs.getSize("/" .. rel) end
end
if total > (fs.getFreeSpace("/") or 0) + existing then
    say("Not enough disk space (need " .. total .. " bytes).", colors.red)
    return
end

for _, d in ipairs(manifest.dirs or {}) do
    if not fs.exists("/" .. d) then fs.makeDir("/" .. d) end
end
local written = 0
for rel, data in pairs(blobs) do
    local target = "/" .. rel
    local parent = target:match("^(.*)/[^/]+$")
    if parent and parent ~= "" and not fs.exists(parent) then fs.makeDir(parent) end
    local f = fs.open(target, "wb")
    if not f then say("Cannot write " .. target, colors.red) return end
    f.write(data)
    f.close()
    written = written + 1
end
for _, rel in ipairs(manifest.remove or {}) do
    if fs.exists("/" .. rel) then fs.delete("/" .. rel) end
end

srunixLog("UPDATE", "updated " .. written .. " files to " .. tostring(manifest.version))
say("Updated " .. written .. " files. Rebooting...", colors.lime)
sleep(2)
os.reboot()
