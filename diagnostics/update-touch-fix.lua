-- Crystal OS touch-fix updater
local base = "https://raw.githubusercontent.com/nicolastdr/CrystalOS/main/"
local files = {
  {url=base.."common/ui.lua", path="/CrystalOS/common/ui.lua"},
  {url=base.."screen/main.lua", path="/CrystalOS/screen/main.lua"},
}
term.setBackgroundColor(colors.black)
term.setTextColor(colors.white)
term.clear()
print("CRYSTAL OS - TOUCH FIX")
print("----------------------")
for _, item in ipairs(files) do
  write("Updating "..item.path.." ... ")
  local ok, response = pcall(http.get, item.url)
  if not ok or not response then
    print("FAILED")
    print(tostring(response or "HTTP request failed"))
    print("No files after this point were changed.")
    return
  end
  local body = response.readAll()
  response.close()
  local f, err = fs.open(item.path, "w")
  if not f then
    print("FAILED")
    print(tostring(err))
    return
  end
  f.write(body)
  f.close()
  print("OK")
end
print("")
print("Update installed.")
print("The computer will reboot in 3 seconds.")
sleep(3)
os.reboot()
