-- Crystal OS installer and updater 0.9.34
local VERSION="0.9.34"
local BASE="https://raw.githubusercontent.com/nicolastdr/CrystalOS/main/"
local ROOT="/CrystalOS"
local args={...}
local updateOnly=args[1]=="--update"
local forceUpdate=args[2]=="--force"

local function fetch(path)
 local h,err=http.get(BASE..path.."?"..VERSION,nil,true)
 if not h then error("Download failed: "..path.." ("..tostring(err)..")") end
 local data=h.readAll(); h.close()
 return data
end

local function writeFile(path,data)
 local dir=fs.getDir(path)
 if dir~="" then fs.makeDir(dir) end
 local h=assert(fs.open(path,"w"),"Cannot write "..path)
 h.write(data); h.close()
end

local function readProfile()
 if not fs.exists(ROOT.."/profile.dat") then return nil end
 local h=fs.open(ROOT.."/profile.dat","r")
 if not h then return nil end
 local raw=h.readAll(); h.close()
 local ok,p=pcall(textutils.unserialize,raw)
 if ok and type(p)=="table" then return p end
 return nil
end

local function choose()
 local w=term.getSize()
 local modes={{"CLIENT","client",colors.blue},{"SERVER","server",colors.orange},{"BANK","bank",colors.green},{"MOBILE","mobile",colors.purple},{"SCREEN MODE","screen",colors.cyan}}
 while true do
  term.setBackgroundColor(colors.black); term.clear()
  term.setCursorPos(2,2); term.setTextColor(colors.cyan); write("CRYSTAL OS "..VERSION)
  term.setCursorPos(2,4); term.setTextColor(colors.white); write("Choose device mode")
  local hit={}
  if w<56 then
   for i,v in ipairs(modes) do
    local x,y,bw=3,6+(i-1)*3,math.max(10,w-5)
    term.setCursorPos(x,y); term.setBackgroundColor(v[3]); write(string.rep(" ",bw))
    term.setCursorPos(x+1,y); term.setTextColor(colors.white); write(v[1])
    hit[#hit+1]={role=v[2],x=x,y=y,w=bw}
   end
  else
   local bw=math.floor((w-14)/5)
   for i,v in ipairs(modes) do
    local x,y=2+(i-1)*(bw+2),8
    term.setCursorPos(x,y); term.setBackgroundColor(v[3]); write(string.rep(" ",bw))
    term.setCursorPos(x+1,y); term.setTextColor(colors.white); write(v[1])
    hit[#hit+1]={role=v[2],x=x,y=y,w=bw}
   end
  end
  term.setBackgroundColor(colors.black)
  local e,b,x,y=os.pullEvent()
  if e=="mouse_click" or e=="monitor_touch" then
   for _,v in ipairs(hit) do
    if y==v.y and x>=v.x and x<v.x+v.w then return v.role end
   end
  end
 end
end

local profile=readProfile()
local role
local validProfile=profile and (profile.role=="client" or profile.role=="server" or profile.role=="mobile" or profile.role=="screen" or profile.role=="bank")

-- A clean computer has no profile yet: --update must become first-time setup.
if updateOnly and not validProfile then
 updateOnly=false
end

if updateOnly then
 role=profile.role
 if tostring(profile.version or "")==VERSION and not forceUpdate then
  print("Crystal OS is already up to date.")
  return
 end
else
 role=choose()
end

if not http then
 if not updateOnly then printError("Enable HTTP in CC:Tweaked settings.") end
 return
end

local ok,err=pcall(function()
 term.setBackgroundColor(colors.black); term.clear()
 term.setCursorPos(2,2); term.setTextColor(colors.cyan)
 write(updateOnly and "UPDATING CRYSTAL OS" or "CHECKING EXISTING INSTALLATION")

 local oldVersion=profile and tostring(profile.version or "unknown") or "none"
 if updateOnly and oldVersion==VERSION and not forceUpdate then return end
 term.setCursorPos(2,4); term.setTextColor(colors.white)
 write("Previous version: "..oldVersion)

 writeFile(ROOT.."/install_backup_info.txt","Previous version: "..oldVersion.."\nUpgrade: "..VERSION.."\n")
 local manifest=fetch("manifest.txt")
 local paths={}
 local first=true
 for line in manifest:gmatch("[^\r\n]+") do
  if first then first=false else paths[#paths+1]=line end
 end

 local function include(path)
  return path:match("^common/") or path:match("^apps/")
   or (role=="client" and path:match("^client/"))
   or (role=="server" and path:match("^server/"))\n   or (role=="bank" and path:match("^bank/"))
   or (role=="mobile" and (path:match("^mobile/") or path=="client/runtime.lua" or path=="client/messenger.lua"))
   or (role=="screen" and (path:match("^screen/") or path=="client/runtime.lua"))
   or (role=="server" and path:match("^app_repository/"))
 end

 local count=0
 local downloads={}
 for _,p in ipairs(paths) do
  if include(p) then
   count=count+1
   term.setCursorPos(2,7); term.setTextColor(colors.white); term.clearLine()
   write("Downloading "..p.." "..count)
   downloads[p]=fetch(p)
  end
 end

 -- Preserve personal files and device/server settings.
 local managed={ROOT.."/common",ROOT.."/client",ROOT.."/server",ROOT.."/mobile",ROOT.."/screen",ROOT.."/bank",ROOT.."/apps",ROOT.."/system",ROOT.."/desktop",ROOT.."/old"}
 for _,p in ipairs(managed) do if fs.exists(p) then fs.delete(p) end end
 fs.makeDir(ROOT); fs.makeDir(ROOT.."/common"); fs.makeDir(ROOT.."/client"); fs.makeDir(ROOT.."/server"); fs.makeDir(ROOT.."/screen"); fs.makeDir(ROOT.."/bank")
 fs.makeDir(ROOT.."/apps"); fs.makeDir(ROOT.."/arquivos do usuario")

 local done=0
 for _,p in ipairs(paths) do
  if downloads[p] then
   done=done+1
   term.setCursorPos(2,7); term.setTextColor(colors.white); term.clearLine()
   write("Installing "..p.." "..done.."/"..count)
   writeFile(ROOT.."/"..p,downloads[p])
  end
 end

 local launchRole=role=="mobile" and "mobile" or role
 local startup=[[
-- Crystal OS protected boot with automatic updater
local ROOT="/CrystalOS"
local UPDATE_URL="https://raw.githubusercontent.com/nicolastdr/CrystalOS/main/installer.lua"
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

-- Try to download and run the updater. If internet is unavailable,
-- continue with the installed version without blocking startup.
if http then
 local ok,response=pcall(http.get,UPDATE_URL.."?"..tostring(os.epoch("utc")),nil,true)
 if ok and response then
  local source=response.readAll()
  response.close()
  local chunk,loadError=load(source,"@CrystalOS updater","t",_ENV)
  if chunk then pcall(chunk,"--update","--force") end
 end
end

local launch="]]..ROOT..[[/]]..launchRole..[[/main.lua"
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
]]
 writeFile("/startup.lua",startup)
 writeFile(ROOT.."/profile.dat",textutils.serialize({role=role,version=VERSION}))
 for _,p in ipairs({"/crystal_installer.lua","/crystal_updater.lua","/CrystalOS_Instalador.zip"}) do
  if fs.exists(p) then fs.delete(p) end
 end
end)

term.setBackgroundColor(colors.black); term.clear(); term.setCursorPos(2,3)
if ok then
 term.setTextColor(colors.lime)
 print(updateOnly and ("CRYSTAL OS UPDATED TO "..VERSION) or ("CRYSTAL OS "..VERSION.." INSTALLED"))
 print("Role: "..string.upper(role))
 print("Personal files and saved data were kept.")
 if not updateOnly then print("Restart the computer to start.") end
else
 term.setTextColor(colors.red); print("INSTALL/UPDATE FAILED")
 print(tostring(err))
 print("Existing user data was not intentionally removed.")
 return false
end
