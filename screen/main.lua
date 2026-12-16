local UI=dofile("/CrystalOS/common/ui.lua")
local Store=dofile("/CrystalOS/common/storage.lua")
local Net=dofile("/CrystalOS/common/network.lua")
local profile=Store.load("/CrystalOS/profile.dat",{role="screen",version="0.9.9"})
local state=Store.load("/CrystalOS/client.dat",{name=os.getComputerLabel() or ("Screen "..os.getComputerID()),serverId=nil,approved=false,credits=0,blocked=true})
local localTerm=term.current()
local monitorName,monitorTerm,modem
local lastStatus,lastHello=0,0
local notifications={}
local tasks={"Desktop"}
local running=true
local function save() Store.save("/CrystalOS/client.dat",state) end
local function notify(title,message)
 notifications[#notifications+1]={title=tostring(title),message=tostring(message),time=os.clock()}
 while #notifications>30 do table.remove(notifications,1) end
end
local function findMonitor()
 for _,name in ipairs(peripheral.getNames()) do
  if peripheral.getType(name)=="monitor" then
   local ok,mon=pcall(peripheral.wrap,name)
   if ok and mon then
    pcall(mon.setTextScale,0.5)
    local w,h=mon.getSize()
    -- Four by three blocks at scale 0.5 provide approximately 28x15 characters.
    if w>=28 and h>=15 then return name,mon,w,h end
   end
  end
 end
end
local function showWaiting()
 term.redirect(localTerm)
 term.setBackgroundColor(colors.black); term.clear()
 term.setCursorPos(2,2); term.setTextColor(colors.cyan); write("CRYSTAL OS - SCREEN MODE")
 term.setCursorPos(2,5); term.setTextColor(colors.orange); write("A compatible monitor is required.")
 term.setCursorPos(2,7); term.setTextColor(colors.lightGray); write("Connect a monitor at least 4 blocks wide")
 term.setCursorPos(2,8); write("and 3 blocks tall.")
 term.setCursorPos(2,11); term.setTextColor(colors.gray); write("Waiting for monitor...")
end
local function attachMonitor()
 local name,mon,w,h=findMonitor()
 if not name then return false end
 monitorName=name; monitorTerm=mon
 term.redirect(mon)
 mon.setTextScale(0.5)
 w,h=mon.getSize()
 term.setBackgroundColor(colors.black); term.clear()
 notify("Display connected",name.." ("..w.." x "..h..")")
 return true
end
local function detachMonitor()
 term.redirect(localTerm); monitorName=nil; monitorTerm=nil
 showWaiting()
end
local function keyboard(prompt,default)
 local value=tostring(default or "")
 local shift=false
 local rows={"1234567890","qwertyuiop","asdfghjkl","zxcvbnm"}
 while true do
  if not monitorTerm then return nil end
  local w,h=UI.frame("ON-SCREEN KEYBOARD","INPUT")
  UI.label(2,4,prompt,colors.cyan)
  UI.label(2,6,value,colors.white)
  local buttons={}
  local keyRows={ "1234567890", "qwertyuiop", "asdfghjkl", "zxcvbnm" }
  local compact=h<20
  local y=compact and 7 or 8
  for _,line in ipairs(keyRows) do
   local count=#line
   local gap=w>=26 and 1 or 0
   local bw=math.max(1,math.floor((w-4-(count-1)*gap)/count))
   local total=count*bw+(count-1)*gap
   local x=math.max(2,math.floor((w-total)/2)+1)
   for i=1,count do
    local ch=line:sub(i,i)
    if shift and ch:match("%a") then ch=ch:upper() end
    buttons[#buttons+1]=UI.button(x+(i-1)*(bw+gap),y,bw,ch,"key:"..ch,colors.blue,compact and 1 or 2)
   end
   y=y+(compact and 1 or 3)
  end
  local bottomY=math.min(h-4,y+1)
  if w<24 then
   buttons[#buttons+1]=UI.button(2,bottomY,3,"SH","shift",colors.purple,2)
   buttons[#buttons+1]=UI.button(5,bottomY,5,"SPACE","space",colors.gray,2)
   buttons[#buttons+1]=UI.button(10,bottomY,5,"BK","backspace",colors.orange,2)
   buttons[#buttons+1]=UI.button(2,h-2,w-3,"ENTER","enter",colors.green,2)
  else
   buttons[#buttons+1]=UI.button(2,bottomY,math.max(6,math.floor(w*0.18)),"SHIFT","shift",colors.purple,2)
   buttons[#buttons+1]=UI.button(math.floor(w*0.22),bottomY,math.max(8,math.floor(w*0.25)),"SPACE","space",colors.gray,2)
   buttons[#buttons+1]=UI.button(math.floor(w*0.49),bottomY,math.max(7,math.floor(w*0.2)),"BACK","backspace",colors.orange,2)
   buttons[#buttons+1]=UI.button(math.max(2,w-10),h-2,9,"ENTER","enter",colors.green,2)
  end
  local action=UI.click(buttons)
  if action=="enter" then return value
  elseif action=="shift" then shift=not shift
  elseif action=="space" then value=value.." "
  elseif action=="backspace" then value=value:sub(1,-2)
  elseif type(action)=="string" and action:sub(1,4)=="key:" then value=value..action:sub(5) end
 end
end
local function sendHello()
 if not modem then return end
 local payload={name=state.name,version=profile.version,deviceType="screen"}
 if state.serverId then Net.send(state.serverId,"hello",payload) else Net.broadcast("hello",payload) end
end
local function netLoop()
 local timer=os.startTimer(0.5)
 while true do
  local e,a,b=os.pullEventRaw()
  if e=="rednet_message" then
   local id,msg=a,b
   if type(msg)=="table" and msg.channel==Net.channel and msg.kind=="status" and type(msg.data)=="table" then
    if not state.serverId or state.serverId==id then
     state.serverId=id; state.approved=msg.data.approved==true
     state.credits=tonumber(msg.data.credits) or 0
     state.blocked=msg.data.blocked==true or not state.approved or state.credits<=0
     lastStatus=os.clock(); save()
     notify("Server status",state.blocked and "Access is blocked." or "Access authorized.")
    end
   end
  elseif e=="timer" and a==timer then
   if not modem then modem=Net.open() end
   if modem and os.clock()-lastHello>=1 then sendHello(); lastHello=os.clock() end
   if os.clock()-lastStatus>3 then state.blocked=true end
   timer=os.startTimer(0.5)
  elseif e=="peripheral_detach" then
   if a==monitorName then detachMonitor() end
   if a==modem then modem=nil end
  elseif e=="peripheral" then
   modem=Net.open()
   if not monitorTerm then attachMonitor() end
  end
 end
end
local function accessOK()
 return state.approved and not state.blocked and modem~=nil and lastStatus>0 and os.clock()-lastStatus<=3
end
UI.setAccessGuard(accessOK)
local function back(title,lines)
 local w,h=UI.frame(title,"SCREEN MODE")
 for i,v in ipairs(lines) do UI.label(2,4+i,v) end
 UI.click({UI.button(2,h-2,14,"BACK","back",colors.gray,2)})
end
local function fileBrowser()
 local path="/CrystalOS/arquivos do usuario"
 while true do
  local w,h=UI.frame("FILE MANAGER",path)
  local entries=fs.list(path); table.sort(entries)
  local buttons={}
  local y=4
  for i,name in ipairs(entries) do
   if y>h-5 then break end
   local full=fs.combine(path,name)
   UI.label(2,y,(fs.isDir(full) and "[DIR] " or "[FILE] ")..name)
   buttons[#buttons+1]=UI.button(math.max(2,w-12),y,11,fs.isDir(full) and "OPEN" or "INFO","item:"..name,colors.blue,1)
   y=y+2
  end
  buttons[#buttons+1]=UI.button(2,h-2,12,"UP","up",colors.gray,2)
  buttons[#buttons+1]=UI.button(math.max(15,w-14),h-2,13,"NEW FOLDER","newfolder",colors.teal,2)
  local a=UI.click(buttons)
  if a=="up" then return
  elseif a=="newfolder" then
   local name=keyboard("New folder name","New folder")
   if name and name~="" then fs.makeDir(fs.combine(path,name)) end
  elseif type(a)=="string" and a:sub(1,5)=="item:" then
   local name=a:sub(6); local full=fs.combine(path,name)
   if fs.isDir(full) then path=full
   else back("FILE INFO",{name,"Size: "..fs.getSize(full).." bytes"}) end
  end
 end
end
local function notificationsApp()
 local w,h=UI.frame("NOTIFICATIONS","SYSTEM")
 local y=4
 for i=#notifications,1,-1 do
  local n=notifications[i]
  if y>h-4 then break end
  UI.label(2,y,n.title,colors.cyan); UI.label(2,y+1,n.message,colors.lightGray); y=y+3
 end
 UI.click({UI.button(2,h-2,14,"CLEAR","clear",colors.orange,2),UI.button(math.max(18,w-14),h-2,12,"BACK","back",colors.gray,2)})
 notifications={}
end
local function taskManager()
 back("TASK MANAGER",{"Crystal OS Desktop - running","Network monitor - running","Display: "..tostring(monitorName),"Mode: SCREEN"})
end
local function settings()
 while true do
  local w,h=UI.frame("SETTINGS","SCREEN MODE")
  UI.label(2,4,"Computer: "..state.name)
  UI.label(2,5,"Monitor: "..tostring(monitorName))
  UI.label(2,6,"Resolution: "..w.." x "..h)
  local a=UI.click({
   UI.button(2,9,math.min(24,w-3),"CHANGE NAME","name",colors.blue,2),
   UI.button(2,12,math.min(24,w-3),"RECONNECT SERVER","reconnect",colors.teal,2),
   UI.button(2,h-2,12,"BACK","back",colors.gray,2)
  })
  if a=="back" then return
  elseif a=="name" then
   local name=keyboard("Computer name",state.name)
   if name and name~="" then state.name=name; save(); sendHello() end
  elseif a=="reconnect" then state.serverId=nil; state.approved=false; state.blocked=true; lastStatus=0; modem=Net.open(); sendHello() end
 end
end
local function desktop()
 while true do
  if not monitorTerm then
   if not attachMonitor() then showWaiting(); os.pullEvent("peripheral"); attachMonitor() end
  end
  local w,h=UI.frame("CRYSTAL OS","SCREEN MODE  "..tostring(profile.version))
  UI.label(2,4,state.name,colors.cyan)
  UI.label(2,5,(accessOK() and "ONLINE" or "LOCKED").." | CREDITS "..string.format("%.1f",state.credits),accessOK() and colors.lime or colors.red)
  UI.label(2,7,"Display: "..w.." x "..h.." | "..tostring(monitorName),colors.lightGray)
  if not accessOK() then UI.label(2,9,"Waiting for server authorization or credits.",colors.orange) end
  local cols=w>=60 and 4 or (w>=36 and 3 or 2)
  local bw=math.max(5,math.floor((w-4-(cols-1))/cols))
  local items={{"FILE","files",colors.blue},{"TASK","tasks",colors.teal},{"ALRT","notices",colors.purple},{"SET","settings",colors.orange},{"NET","network",colors.cyan}}
  local buttons={}
  for i,item in ipairs(items) do
   local col=(i-1)%cols; local row=math.floor((i-1)/cols)
   buttons[#buttons+1]=UI.button(2+col*(bw+1),11+row*3,bw,item[1],item[2],item[3],2)
  end
  buttons[#buttons+1]=UI.button(math.max(2,w-12),h-2,10,"POWER","power",colors.red,2)
  local a=UI.click(buttons)
  if a=="display_event" then
   if not monitorName or not peripheral.isPresent(monitorName) then detachMonitor() end
   if not monitorTerm then attachMonitor() else attachMonitor() end
  elseif a=="reconnect" then state.serverId=nil; state.approved=false; state.blocked=true; lastStatus=0; modem=Net.open(); sendHello(); lastHello=os.clock(); save()
  elseif a=="files" and accessOK() then fileBrowser()
  elseif a=="tasks" then taskManager()
  elseif a=="notices" then notificationsApp()
  elseif a=="settings" then settings()
  elseif a=="network" then back("NETWORK",{"Modem: "..tostring(modem),"Server ID: "..tostring(state.serverId),"Last status: "..tostring(lastStatus),"Authorized: "..tostring(state.approved)})
  elseif a=="power" then term.redirect(localTerm); os.shutdown() end
 end
end
showWaiting()
parallel.waitForAny(desktop,netLoop)
