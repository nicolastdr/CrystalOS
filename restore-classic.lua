-- Restore Crystal OS to standard CC:Tweaked monitor mode.
local base="https://raw.githubusercontent.com/nicolastdr/CrystalOS/main/"
local files={
 {url=base.."manifest.txt",path="/CrystalOS/manifest.txt"},
 {url=base.."screen/main.lua",path="/CrystalOS/screen/main.lua"},
 {url=base.."common/ui.lua",path="/CrystalOS/common/ui.lua"},
 {url=base.."common/graphics.lua",path="/CrystalOS/common/graphics.lua"}
}
term.setBackgroundColor(colors.black); term.setTextColor(colors.white); term.clear()
print("CRYSTAL OS - CLASSIC DISPLAY")
print("---------------------------")
for _,item in ipairs(files) do
 write("Updating "..item.path.." ... ")
 local ok,response=pcall(http.get,item.url)
 if not ok or not response then print("FAILED"); print(tostring(response or "HTTP error")); return end
 local body=response.readAll(); response.close()
 local file,err=fs.open(item.path,"w")
 if not file then print("FAILED"); print(tostring(err)); return end
 file.write(body); file.close(); print("OK")
end
fs.delete("/CrystalOS/screen/pixel.lua")
fs.delete("/CrystalOS/diagnostics")
print("")
print("Classic display restored.")
print("Restarting in 3 seconds...")
sleep(3)
os.reboot()
