-- install.lua - Srunix installer / repair tool
-- Usage: wget run https://raw.githubusercontent.com/VVitek8/srunix/main/install.lua
--
-- Downloads manifest.lua, then every file listed in it. Nothing is written
-- unless ALL files downloaded successfully. Files listed under `keep`
-- (users, passwords, permissions) are never overwritten if they already exist.

local BASE = "https://raw.githubusercontent.com/VVitek8/srunix/main/"

local function say(color, text)
    term.setTextColor(color)
    print(text)
    term.setTextColor(colors.white)
end

local function download(path)
    local res, err = http.get({url = BASE .. path, binary = true})
    if not res then return nil, tostring(err) end
    local data = res.readAll()
    res.close()
    return data
end

term.clear()
term.setCursorPos(1, 1)
say(colors.cyan, "=== Srunix installer ===")

if not http then
    say(colors.red, "HTTP API is disabled on this server/computer.")
    return
end

say(colors.yellow, "Downloading manifest...")
local mtext, merr = download("manifest.lua")
if not mtext then
    say(colors.red, "Cannot download manifest.lua: " .. tostring(merr))
    return
end
local mfn, perr = load(mtext, "manifest", "t", {})
local manifest = mfn and mfn()
if type(manifest) ~= "table" or type(manifest.files) ~= "table" then
    say(colors.red, "Bad manifest: " .. tostring(perr))
    return
end

local keepSet = {}
for _, p in ipairs(manifest.keep or {}) do keepSet[p] = true end

-- 1) download everything into memory first
local blobs, failed, total = {}, {}, 0
for i, rel in ipairs(manifest.files) do
    local _, y = term.getCursorPos()
    term.setCursorPos(1, y)
    term.clearLine()
    term.write(string.format("[%d/%d] %s", i, #manifest.files, rel))
    local data, err = download(rel)
    if data then
        blobs[rel] = data
        total = total + #data
    else
        failed[#failed + 1] = rel .. " (" .. tostring(err) .. ")"
    end
end
print("")

if #failed > 0 then
    say(colors.red, "Download failed for " .. #failed .. " file(s); nothing was changed:")
    for _, f in ipairs(failed) do print("  " .. f) end
    return
end

-- 2) disk space
local existing = 0
for _, rel in ipairs(manifest.files) do
    if fs.exists("/" .. rel) and not fs.isDir("/" .. rel) then existing = existing + fs.getSize("/" .. rel) end
end
if total > (fs.getFreeSpace("/") or 0) + existing then
    say(colors.red, "Not enough disk space: need " .. total .. " bytes.")
    return
end

-- 3) write
for _, d in ipairs(manifest.dirs or {}) do
    if not fs.exists("/" .. d) then fs.makeDir("/" .. d) end
end

local written, kept = 0, 0
for _, rel in ipairs(manifest.files) do
    local target = "/" .. rel
    if keepSet[rel] and fs.exists(target) then
        kept = kept + 1
    else
        if rel == "startup.lua" and fs.exists(target) then
            local old = fs.open(target, "rb")
            local cur = old and old.readAll() or ""
            if old then old.close() end
            if cur ~= blobs[rel] then
                if fs.exists("/startup.lua.bak") then fs.delete("/startup.lua.bak") end
                fs.copy(target, "/startup.lua.bak")
                say(colors.yellow, "Old startup.lua saved as /startup.lua.bak")
            end
        end
        local parent = target:match("^(.*)/[^/]+$")
        if parent and parent ~= "" and not fs.exists(parent) then fs.makeDir(parent) end
        local f = fs.open(target, "wb")
        if not f then
            say(colors.red, "Cannot write " .. target)
            return
        end
        f.write(blobs[rel])
        f.close()
        written = written + 1
    end
end

for _, rel in ipairs(manifest.remove or {}) do
    if fs.exists("/" .. rel) then fs.delete("/" .. rel) end
end

say(colors.lime, string.format("Done: %d files written, %d kept (user data). Version %s.",
    written, kept, tostring(manifest.version)))
say(colors.white, "On first boot Srunix will ask you to set a root password.")
say(colors.yellow, "Rebooting in 3 seconds...")
sleep(3)
os.reboot()
