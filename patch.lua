-- install_magic.lua
print("Downloading magic.lua from GitHub...")

-- Ссылка на RAW-версию твоего файла magic.lua
-- ВАЖНО: Замени 'main' на твою ветку, если это не main (например, 'master')
local url = "https://raw.githubusercontent.com/VVitek8/srunix/main/magic.lua"

-- Куда сохраяем (в папку с командами Srunix)
local targetDir = "/srunix/bin"
local targetFile = targetDir .. "/magic.lua"

-- Проверяем, существует ли папка, если нет - создаем
if not fs.exists(targetDir) then
    fs.makeDir(targetDir)
end

-- Скачиваем файл
local response = http.get(url)

if not response then
    print("Error: Could not download file. Check URL or server HTTP settings.")
    return
end

local content = response.readAll()
response.close()

-- Записываем файл на диск
local file = fs.open(targetFile, "w")
if file then
    file.write(content)
    file.close()
    print("Success! magic.lua installed to " .. targetFile)
    print("Type 'magic 10 5' to test it.")
else
    print("Error: Could not write file to disk.")
end