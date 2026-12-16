local UI=dofile("/CrystalOS/common/ui.lua")
local Store=dofile("/CrystalOS/common/storage.lua")
local Net=dofile("/CrystalOS/common/network.lua")
local profile=Store.load("/CrystalOS/profile.dat",{role="client",version="0.2.2"})
local state=Store.load("/CrystalOS/client.dat",{name=os.getComputerLabel() or ("Computer "..os.getComputerID()),serverId=nil,approved=false,credits=0,blocked=true})
local modem=Net.open()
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
 local id,kind,data=Net.receive(2)
 if kind=="status" and (not state.serverId or id==state.serverId) then
  state.serverId=id; state.approved=data.approved==true; state.credits=tonumber(data.credits) or 0
  state.blocked=data.blocked==true or not state.approved or state.credits<=0; save()
 end
end
local function waitBack(title,lines)
 local w,h=UI.frame(title,"INFO")
 for i,s in ipairs(lines) do UI.label(2,4+i,s) end
 local b=UI.button(2,h-3,math.min(18,w-2),"BACK","back",colors.gray)
 UI.click({b})
end
local function filesApp()
 while true do
  local w,h=UI.frame("FILE MANAGER","APPS")
  local items=fs.list("/")
  local buttons={}
  local cols=w>=45 and 2 or 1
  local per=math.max(1,math.floor((h-7)/3))*cols
  local shown=math.min(#items,per)
  for i=1,shown do
   local col=(i-1)%cols; local row=math.floor((i-1)/cols)
   local bw=math.floor((w-6-(cols-1)*2)/cols)
   local x=2+col*(bw+2); local y=4+row*3
   buttons[#buttons+1]=UI.button(x,y,bw,items[i],items[i],colors.blue)
  end
  buttons[#buttons+1]=UI.button(2,h-3,math.min(16,w-2),"BACK","back",colors.gray)
  local a=UI.click(buttons)
  if a=="back" then return end
  if a and fs.exists("/"..a) then
   if fs.isDir("/"..a) then
    local names=fs.list("/"..a); local lines={}
    for i=1,math.min(#names,h-7) do lines[#lines+1]=names[i] end
    waitBack(a,lines)
   else shell.run("edit","/"..a) end
  end
 end
end
local function infoApp()
 waitBack("SYSTEM INFO",{"Computer ID: "..os.getComputerID(),"Name: "..state.name,"Access: "..(state.approved and "APPROVED" or "PENDING"),"Credits: "..string.format("%.2f",state.credits),"Server ID: "..tostring(state.serverId or "NOT LINKED"),"Crystal OS "..tostring(profile.version)})
end
local function settingsApp()
 local w,h=UI.frame("SETTINGS","CLIENT")
 UI.label(2,4,"Computer name: "..state.name)
 UI.label(2,6,"Change the visible computer name.")
 local b={
  UI.button(2,8,math.min(24,w-3),"CHANGE NAME","name",colors.blue),
  UI.button(2,h-3,math.min(16,w-3),"BACK","back",colors.gray)
 }
 local a=UI.click(b)
 if a=="name" then state.name=tostring(UI.ask("New computer name",state.name)); save(); sendHello() end
end
local function shutdownButton(w)
 return UI.button(math.max(1,w-11),1,10,"POWER","power",colors.red)
end
while true do
 refresh()
 local w,h=UI.frame("MY COMPUTER","v"..tostring(profile.version))
 UI.label(2,4,state.name,colors.cyan)
 UI.label(2,5,"Network: "..(modem and "CONNECTED" or "NO MODEM"),colors.lightBlue)
 UI.label(2,6,"Credits: "..string.format("%.2f",state.credits),colors.yellow)
 if not state.approved then UI.label(2,8,"Waiting for server approval",colors.orange)
 elseif state.blocked then UI.label(2,8,"Access paused - no credits",colors.red)
 else UI.label(2,8,"SYSTEM READY",colors.lime) end
 local buttons={}
 local cols=w>=44 and 3 or 2
 local bw=math.max(10,math.floor((w-4-(cols-1)*2)/cols))
 local apps={{"FILES","files",colors.blue},{"INFO","info",colors.purple},{"SETTINGS","settings",colors.orange}}
 if state.approved and not state.blocked then
  for i,a in ipairs(apps) do
   local col=(i-1)%cols; local row=math.floor((i-1)/cols)
   buttons[#buttons+1]=UI.button(2+col*(bw+2),10+row*4,bw,a[1],a[2],a[3])
  end
 end
 buttons[#buttons+1]=shutdownButton(w)
 local action=UI.click(buttons)
 if action=="files" then if state.serverId then Net.send(state.serverId,"usage",{app="files"}) end; filesApp()
 elseif action=="info" then if state.serverId then Net.send(state.serverId,"usage",{app="info"}) end; infoApp()
 elseif action=="settings" then settingsApp()
 elseif action=="power" then term.setBackgroundColor(colors.black); term.clear(); return end
end
