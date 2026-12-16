-- Crystal OS installer 0.9.4
local VERSION="0.9.5"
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
 local w=term.getSize()
 while true do
  term.setBackgroundColor(colors.black); term.clear()
  term.setCursorPos(2,2); term.setTextColor(colors.cyan); write("CRYSTAL OS "..VERSION)
  term.setCursorPos(2,4); term.setTextColor(colors.white); write("Choose device mode")
  local rows={}
  if w<48 then
   rows={{"CLIENT","client",6,colors.blue},{"SERVER","server",9,colors.orange},{"MOBILE","mobile",12,colors.purple}}
   for _,v in ipairs(rows) do
    term.setCursorPos(3,v[3]); term.setBackgroundColor(v[4]); write("       "..v[1].."       ")
   end
  else
   rows={{"CLIENT","client",3,7,colors.blue},{"SERVER","server",20,7,colors.orange},{"MOBILE","mobile",37,7,colors.purple}}
   for _,v in ipairs(rows) do
    term.setCursorPos(v[3],v[4]); term.setBackgroundColor(v[5]); write(" "..v[1].." ")
   end
  end
  term.setBackgroundColor(colors.black)
  local e,b,x,y=os.pullEvent()
  if e=="mouse_click" or e=="monitor_touch" then
   for _,v in ipairs(rows) do
    local bx,by,bw
    if w<48 then bx,by,bw=3,v[3],15 else bx,by,bw=v[3],v[4],#v[1]+2 end
    if y==by and x>=bx and x<bx+bw then return v[2] end
   end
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
  if p:match("^common/") or p:match("^apps/") or (role=="client" and p:match("^client/")) or (role=="server" and p:match("^server/")) or (role=="mobile" and (p:match("^mobile/") or p=="client/runtime.lua" or p=="client/messenger.lua")) or (role=="server" and p:match("^app_repository/")) then count=count+1 end
 end
 local done=0
 for _,p in ipairs(paths) do
  if p:match("^common/") or p:match("^apps/") or (role=="client" and p:match("^client/")) or (role=="server" and p:match("^server/")) or (role=="mobile" and (p:match("^mobile/") or p=="client/runtime.lua" or p=="client/messenger.lua")) or (role=="server" and p:match("^app_repository/")) then
   done=done+1
   term.setCursorPos(2,7); term.setTextColor(colors.white); term.clearLine(); write("Installing "..p.." "..done.."/"..count)
   writeFile(ROOT.."/"..p,fetch(p))
  end
 end
 -- Always replace the boot file so stale startup code cannot launch an old OS.
 local launchRole=role=="mobile" and "mobile" or role
 writeFile("/startup.lua",[[
-- Crystal OS protected boot
local originalPullEventRaw=os.pullEventRaw
local unpackValues=table.unpack or unpack
local function protectedPullEvent(filter)
 while true do
  local values={originalPullEventRaw()}
  local event=values[1]
  if event~="terminate" and (not filter or event==filter) then
   return unpackValues(values)
  end
 end
end
os.pullEventRaw=protectedPullEvent
os.pullEvent=protectedPullEvent
local launch="/CrystalOS/]]..launchRole..[[/main.lua"
while true do
 local ok,err=pcall(shell.run,launch)
 if not ok then
  term.setBackgroundColor(colors.black)
  term.setTextColor(colors.red)
  term.clear()
  term.setCursorPos(2,2)
  print("CRYSTAL OS RECOVERY")
  print("The system encountered an error:")
  print(tostring(err))
  print("Restarting the system...")
 end
 sleep(0.5)
end
]])\nshell.run("/CrystalOS/'..launchRole..'/main.lua")\n')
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
