-- Crystal OS installer 0.6.0
local VERSION="0.6.0"
local BASE="https://raw.githubusercontent.com/nicolastdr/CrystalOS/main/"
local ROOT="/CrystalOS"
local function fetch(path)
 local h,err=http.get(BASE..path.."?"..VERSION,nil,true)
 if not h then error("Download failed: "..path.." ("..tostring(err)..")") end
 local data=h.readAll(); h.close(); return data
end
local function writeFile(path,data)
 local dir=fs.getDir(path); if dir~="" then fs.makeDir(dir) end
 local h=assert(fs.open(path,"w"),"Cannot write "..path)
 h.write(data); h.close()
end
local function choose()
 while true do
  term.setBackgroundColor(colors.black); term.clear()
  term.setCursorPos(2,2); term.setTextColor(colors.cyan); write("CRYSTAL OS "..VERSION)
  term.setCursorPos(2,4); term.setTextColor(colors.white); write("Choose computer role")
  term.setCursorPos(3,7); term.setBackgroundColor(colors.blue); write(" CLIENT ")
  term.setCursorPos(20,7); term.setBackgroundColor(colors.orange); write(" SERVER ")
  term.setCursorPos(37,7); term.setBackgroundColor(colors.purple); write(" MOBILE ")
  term.setBackgroundColor(colors.black)
  local e,b,x,y=os.pullEvent()
  if (e=="mouse_click" or e=="monitor_touch") and y==7 then
   if x>=3 and x<12 then return "client" end
   if x>=20 and x<29 then return "server" end
   if x>=37 and x<46 then return "mobile" end
  end
 end
end
if not http then printError("Enable HTTP in CC:Tweaked settings."); return end
local role=choose()
local ok,err=pcall(function()
 term.setBackgroundColor(colors.black); term.clear()
 term.setCursorPos(2,2); term.setTextColor(colors.cyan); write("CHECKING EXISTING INSTALLATION")
 local oldVersion="none"
 if fs.exists(ROOT.."/profile.dat") then
  local h=fs.open(ROOT.."/profile.dat","r")
  if h then local ok2,p=pcall(textutils.unserialize,h.readAll()); h.close(); if ok2 and type(p)=="table" then oldVersion=tostring(p.version or "unknown") end end
 end
 term.setCursorPos(2,4); term.setTextColor(colors.white); write("Found version: "..oldVersion)
 writeFile(ROOT.."/install_backup_info.txt","Previous version: "..oldVersion.."\nUpgrade: "..VERSION.."\n")
 -- Rebuild all managed code directories from scratch.
 -- Keep client.dat, server.dat and the user's personal files directory.
 local managed={ROOT.."/common",ROOT.."/client",ROOT.."/server",ROOT.."/mobile",ROOT.."/apps",ROOT.."/system",ROOT.."/desktop",ROOT.."/old"}
 for _,p in ipairs(managed) do if fs.exists(p) then fs.delete(p) end end
 fs.makeDir(ROOT); fs.makeDir(ROOT.."/common"); fs.makeDir(ROOT.."/client"); fs.makeDir(ROOT.."/server")
 fs.makeDir(ROOT.."/apps"); fs.makeDir(ROOT.."/arquivos do usuario")
 local manifest=fetch("manifest.txt")
 local paths={}; local first=true
 for line in manifest:gmatch("[^\r\n]+") do if first then first=false else paths[#paths+1]=line end end
 local count=0
 for _,p in ipairs(paths) do
  if p:match("^common/") or p:match("^apps/") or (role=="client" and p:match("^client/")) or (role=="server" and p:match("^server/")) or (role=="mobile" and p:match("^mobile/")) then count=count+1 end
 end
 local done=0
 for _,p in ipairs(paths) do
  if p:match("^common/") or p:match("^apps/") or (role=="client" and p:match("^client/")) or (role=="server" and p:match("^server/")) or (role=="mobile" and p:match("^mobile/")) then
   done=done+1
   term.setCursorPos(2,7); term.setTextColor(colors.white); term.clearLine(); write("Installing "..p.." "..done.."/"..count)
   writeFile(ROOT.."/"..p,fetch(p))
  end
 end
 -- Always replace the boot file so stale startup code cannot launch an old OS.
 local launchRole=role=="mobile" and "mobile" or role
 writeFile("/startup.lua",'-- Crystal OS managed startup\nshell.run("/CrystalOS/'..launchRole..'/main.lua")\n')
 writeFile(ROOT.."/profile.dat",textutils.serialize({role=role,version=VERSION}))
 -- Remove known old root-level Crystal OS launchers; do not touch user files.
 for _,p in ipairs({"/crystal_installer.lua","/crystal_updater.lua","/CrystalOS_Instalador.zip"}) do
  if fs.exists(p) then fs.delete(p) end
 end
end)
term.setBackgroundColor(colors.black); term.clear(); term.setCursorPos(2,3)
if ok then
 term.setTextColor(colors.lime); print("CRYSTAL OS "..VERSION.." INSTALLED")
 print("Role: "..string.upper(role))
 print("Personal files and saved data were kept.")
 print("Restart the computer to start.")
else
 term.setTextColor(colors.red); print("INSTALL FAILED")
 print(tostring(err))
 print("Existing user data was not intentionally removed.")
end
