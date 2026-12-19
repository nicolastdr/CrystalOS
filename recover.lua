-- Crystal OS recovery: restore the previous stable CC:Tweaked interface and automatic boot.
term.setBackgroundColor(colors.black)
term.setTextColor(colors.white)
term.clear()
print("CRYSTAL OS - RESTORING")
print("Recovering the previous stable version...")
if not http then
 print("HTTP is disabled. Enable HTTP in CC:Tweaked settings and run this file again.")
 return
end
local url="https://raw.githubusercontent.com/nicolastdr/CrystalOS/main/installer.lua"
local ok,response=pcall(http.get,url,nil,true)
if not ok or not response then
 print("Could not download the recovery update.")
 print(tostring(response or "HTTP request failed"))
 return
end
local source=response.readAll()
response.close()
local chunk,err=load(source,"@Crystal OS recovery updater","t",_ENV)
if not chunk then printError(err); return end
local ran,runErr=pcall(chunk,"--update")
if not ran then printError(runErr); return end
print("")
print("Recovery finished. The computer will restart into Crystal OS.")
