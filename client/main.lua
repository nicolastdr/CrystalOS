local UI=dofile("/CrystalOS/common/ui.lua")
local Store=dofile("/CrystalOS/common/storage.lua")
local Net=dofile("/CrystalOS/common/network.lua")
local profile=Store.load("/CrystalOS/profile.dat",{role="client",version="0.3.0"})
local state=Store.load("/CrystalOS/client.dat",{name=os.getComputerLabel() or ("Computer "..os.getComputerID()),serverId=nil,approved=false,credits=0,blocked=true,display="computer"})
local modem=Net.open()
local USER="/CrystalOS/arquivos do usuario"
local APPS="/CrystalOS/apps"
fs.makeDir(USER); fs.makeDir(APPS)
local localTerm=term.current()
local activeTerm=localTerm
local activeMonitor=nil
local function save() Store.save("/CrystalOS/client.dat",state) end
local function sendHello()
 if modem then
  local payload={id=os.getComputerID(),name=state.name,version=profile.version}
  if state.serverId then Net.send(state.serverId,"hello",payload) else Net.broadcast("hello",payload) end
 end
end
local function refresh()
 if not modem then return end
 sendHello()
 local id,kind,data=Net.receive(1)
 if kind=="status" and (not state.serverId or id==state.serverId) then
  state.serverId=id; state.approved=data.approved==true; state.credits=tonumber(data.credits) or 0
  state.blocked=data.blocked==true or not state.approved or state.credits<=0; save()
 end
end
local function setDisplay(mode)
 if mode=="computer" then
  term.redirect(localTerm); activeTerm=localTerm; activeMonitor=nil; state.display="computer"; save(); return true
 end
 local names=peripheral.getNames()
 local found={}
 for _,name in ipairs(names) do if peripheral.getType(name)=="monitor" then found[#found+1]=name end end
 if #found==0 then return false end
 local buttons={}; local w,h=UI.frame("CHOOSE DISPLAY","MONITORS")
 UI.label(2,4,"Select the external monitor:")
 for i,name in ipairs(found) do buttons[#buttons+1]=UI.button(2,5+(i-1)*3,math.max(8,w-3),name,"monitor:"..name,colors.blue,2) end
 buttons[#buttons+1]=UI.button(2,h-2,math.min(16,w-3),"CANCEL","cancel",colors.gray,2)
 local action=UI.click(buttons)
 if action=="cancel" then return false end
 local name=action:sub(9)
 local ok,mon=pcall(peripheral.wrap,name)
 if not ok or not mon then return false end
 pcall(function() mon.setTextScale(0.5) end)
 term.redirect(mon); activeTerm=term.current(); activeMonitor=name; state.display="monitor:"..name; save()
 return true
end
local function waitBack(title,lines)
 local w,h=UI.frame(title,"INFO")
 for i,s in ipairs(lines) do UI.label(2,4+i,s) end
 local b=UI.button(2,h-2,math.min(16,w-2),"BACK","back",colors.gray,2)
 UI.click({b})
end
local function fileManager()
 local current=USER
 while true do
  local w,h=UI.frame("USER FILES","PERSONAL")
  UI.label(2,4,"Private area: "..current:gsub(USER,"/My files"),colors.cyan)
  local items=fs.list(current); local buttons={}
  local cols=w>=46 and 2 or 1
  local bw=math.max(8,math.floor((w-4-(cols-1)*2)/cols))
  local capacity=math.max(1,math.floor((h-11)/3)*cols)
  for i=1,math.min(#items,capacity) do
   local col=(i-1)%cols; local row=math.floor((i-1)/cols)
   local name=items[i]; local label=(fs.isDir(fs.combine(current,name)) and "[DIR] " or "")..name
   buttons[#buttons+1]=UI.button(2+col*(bw+2),6+row*3,bw,label,"open:"..name,colors.blue,2)
  end
  buttons[#buttons+1]=UI.button(2,h-4,math.min(13,w-2),"NEW FILE","newfile",colors.green,2)
  buttons[#buttons+1]=UI.button(16,h-4,math.min(13,w-16),"NEW FOLDER","newdir",colors.purple,2)
  if current~=USER then buttons[#buttons+1]=UI.button(2,h-2,12,"UP","up",colors.gray,2) else buttons[#buttons+1]=UI.button(2,h-2,12,"BACK","back",colors.gray,2) end
  local action=UI.click(buttons)
  if action=="back" then return
  elseif action=="up" then current=fs.getDir(current)
  elseif action=="newfile" then
   local name=UI.ask("File name","notes.txt")
   if name and name~="" and not name:find("%.%.") and not name:find("/") then
    local path=fs.combine(current,name); if not fs.exists(path) then local f=fs.open(path,"w"); f.write(""); f.close() end
   end
  elseif action=="newdir" then
   local name=UI.ask("Folder name","New folder")
   if name and name~="" and not name:find("%.%.") and not name:find("/") then fs.makeDir(fs.combine(current,name)) end
  elseif type(action)=="string" and action:sub(1,5)=="open:" then
   local name=action:sub(6); local path=fs.combine(current,name)
   if fs.isDir(path) then current=path else shell.run("edit",path) end
  end
 end
end
local function settingsApp()
 while true do
  local w,h=UI.frame("SETTINGS","SYSTEM")
  UI.label(2,4,"Computer name: "..state.name)
  UI.label(2,5,"Current display: "..state.display)
  local buttons={
   UI.button(2,7,math.min(22,w-3),"CHANGE NAME","name",colors.blue,2),
   UI.button(2,10,math.min(22,w-3),"COMPUTER SCREEN","computer",colors.purple,2),
   UI.button(2,13,math.min(22,w-3),"EXTERNAL MONITOR","monitor",colors.teal,2),
   UI.button(2,h-2,math.min(14,w-3),"BACK","back",colors.gray,2)
  }
  local a=UI.click(buttons)
  if a=="back" then return
  elseif a=="name" then state.name=tostring(UI.ask("New computer name",state.name)); save(); sendHello()
  elseif a=="computer" then setDisplay("computer")
  elseif a=="monitor" then setDisplay("monitor") end
 end
end
local function infoApp()
 waitBack("SYSTEM INFO",{"Computer ID: "..os.getComputerID(),"Name: "..state.name,"Access: "..(state.approved and "APPROVED" or "PENDING"),"Credits: "..string.format("%.2f",state.credits),"Server ID: "..tostring(state.serverId or "NOT LINKED"),"Display: "..state.display,"Crystal OS "..tostring(profile.version)})
end
local function appOpen(app)
 if state.serverId then Net.send(state.serverId,"usage",{app=app}) end
end
local function shutdown()
 term.redirect(localTerm); localTerm.setBackgroundColor(colors.black); localTerm.clear(); return true
end
UI.animate()
while true do
 refresh()
 local w,h=UI.frame("DESKTOP","v"..tostring(profile.version))
 UI.label(2,4,state.name,colors.cyan)
 UI.label(2,5,(modem and "ONLINE" or "OFFLINE").."  |  CREDITS "..string.format("%.1f",state.credits),colors.lightBlue)
 if not state.approved then UI.label(2,7,"Waiting for server authorization",colors.orange)
 elseif state.blocked then UI.label(2,7,"Access paused - no credits",colors.red) end
 local buttons={}
 local power=UI.button(math.max(1,w-9),1,9,"POWER","power",colors.red,1)
 buttons[#buttons+1]=power
 local display=UI.button(math.max(1,w-13),3,13,activeMonitor and "LOCAL" or "SCREEN","display",colors.gray,1)
 buttons[#buttons+1]=display
 local apps={{"FILES","files",colors.blue},{"SETTINGS","settings",colors.purple},{"SYSTEM INFO","info",colors.teal}}
 local cols=w>=42 and 3 or 2
 local bw=math.max(8,math.floor((w-4-(cols-1)*2)/cols))
 for i,a in ipairs(apps) do
  if state.approved and not state.blocked then
   local col=(i-1)%cols; local row=math.floor((i-1)/cols)
   buttons[#buttons+1]=UI.button(2+col*(bw+2),9+row*3,bw,a[1],a[2],a[3],2)
  end
 end
 local action=UI.click(buttons)
 if action=="files" then appOpen("files"); fileManager()
 elseif action=="info" then appOpen("info"); infoApp()
 elseif action=="settings" then settingsApp()
 elseif action=="display" then if activeMonitor then setDisplay("computer") else setDisplay("monitor") end
 elseif action=="power" then shutdown(); return end
end
