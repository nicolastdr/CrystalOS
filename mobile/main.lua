local UI=dofile("/CrystalOS/common/ui.lua")
pcall(function() dofile("/CrystalOS/common/audio.lua").system("boot") end)
local Store=dofile("/CrystalOS/common/storage.lua")
local Net=dofile("/CrystalOS/common/network.lua")
local Social=dofile("/CrystalOS/common/social.lua")
local Bank=dofile("/CrystalOS/common/bank.lua")
local profile=Store.load("/CrystalOS/profile.dat",{role="mobile",version="0.6.0"})
local state=Store.load("/CrystalOS/client.dat",{name=os.getComputerLabel() or ("Phone "..os.getComputerID()),serverId=nil,approved=false,credits=0,blocked=true})
local modem=Net.open()
-- Never trust authorization cached from a previous boot.
state.approved=false; state.blocked=true; state.credits=0
local lastStatus=0
local lastHello=0
local localTerm=term.current()
local INSTALLED="/CrystalOS/installed_apps"
fs.makeDir(INSTALLED)
local function save() Store.save("/CrystalOS/client.dat",state) end
local function clockText()
 local t=os.time()
 local hour=math.floor(t)%24
 local minute=math.floor((t-math.floor(t))*60)
 return string.format("%02d:%02d",hour,minute)
end
local function sendIdle(active)
 if not modem then return end
 if state.serverId then Net.send(state.serverId,"idle",{active=active}) else Net.broadcast("idle",{active=active}) end
end
local function hello()
 if modem then
  local p={name=state.name,version=profile.version,deviceType="mobile"}
  if state.serverId then Net.send(state.serverId,"hello",p) else Net.broadcast("hello",p) end
 end
end
local approved=false
local credits=0
local locked=false
local function netLoop()
 local timer=os.startTimer(0.5)
 while true do
  local e,a,b=os.pullEventRaw()
  if e=="rednet_message" then
   local id,msg=a,b
   if type(msg)=="table" and msg.channel==Net.channel then
    if msg.kind=="status" and type(msg.data)=="table" then
     if not state.serverId or state.serverId==id then
      state.serverId=id; approved=msg.data.approved==true; credits=tonumber(msg.data.credits) or 0
      state.approved=approved
      state.blocked=msg.data.blocked==true or not approved or credits<=0
      lastStatus=os.clock(); save()
     end
    elseif msg.kind=="chat_history" or msg.kind=="chat_message" or msg.kind=="chat_groups" or msg.kind=="chat_contacts" or msg.kind=="chat_error" or msg.kind=="chat_ack" or msg.kind=="social_reply" or msg.kind=="bank_reply" then
     os.queueEvent("crystal_app_message",msg.kind,msg.data or {})
    end
   end
  elseif e=="timer" and a==timer then
   modem=Net.open()
   if modem and os.clock()-lastHello>=1 then hello(); lastHello=os.clock() end
   if os.clock()-lastStatus>3 then state.blocked=true end
   if modem then sendIdle(locked) end
   timer=os.startTimer(0.5)
  elseif e=="peripheral_detach" then
   if a==modem then modem=nil; state.blocked=true; lastStatus=0 end
  elseif e=="peripheral" then modem=Net.open() end
 end
end
local function waitAppMessage(timeout)
 local timer=os.startTimer(timeout or 5)
 while true do
  local e,a,b=os.pullEventRaw()
  if e=="crystal_app_message" then return a,b end
  if e=="timer" and a==timer then return nil,nil,"timeout" end
 end
end
UI.setAccessGuard(function() return state.approved and not state.blocked and modem~=nil and lastStatus>0 and os.clock()-lastStatus<=3 end)
local function waitAction(title,subtitle,lines,buttons)
 local w,h=UI.frame(title,subtitle)
 for i,line in ipairs(lines or {}) do UI.label(2,3+i,line) end
 return UI.click(buttons)
end
local function apps()
 local names={}
 for _,id in ipairs(fs.list(INSTALLED)) do
  local base=fs.combine(INSTALLED,id)
  if fs.isDir(base) and fs.exists(base.."/app.dat") and fs.exists(base.."/main.lua") then
   local meta=Store.load(base.."/app.dat",{})
   names[#names+1]={id=id,name=meta.name or id}
  end
 end
 local w,h=UI.frame("MY APPS","PHONE")
 local buttons={}
 local y=4
 for _,app in ipairs(names) do
  UI.label(2,y,app.name,colors.white)
  buttons[#buttons+1]=UI.button(math.max(2,w-12),y,11,"OPEN","open:"..app.id,colors.blue,1)
  y=y+2
  if y>h-4 then break end
 end
 buttons[#buttons+1]=UI.button(2,h-2,12,"BANK","bank",colors.yellow,1)
 buttons[#buttons+1]=UI.button(15,h-2,12,"BACK","back",colors.gray,1)
 local action=UI.click(buttons)
 if action=="bank" then
  if state.approved and not state.blocked then Bank.run(UI,Net,state,"crystal_app_message") else waitAction("BANK LOCKED","SERVER",{"This phone needs server authorization."},{UI.button(2,h-2,12,"BACK","back",colors.gray,1)}) end
 elseif type(action)=="string" and action:match("^open:") then
  local id=action:sub(6); local base=fs.combine(INSTALLED,id)
  local f=fs.open(base.."/main.lua","r")
  if f then
   local code=f.readAll(); f.close()
   local Runtime=dofile("/CrystalOS/client/runtime.lua")
   local ok,err=Runtime.run(code,id,UI)
   if not ok then waitAction("APP ERROR","PHONE",{tostring(err)},{UI.button(2,h-2,12,"BACK","back",colors.gray,1)}) end
  end
 end
end
local function clockScreen()
 locked=true
 while locked do
  local w,h=UI.frame("CRYSTAL PHONE","LOCK SCREEN")
  UI.label(2,math.max(4,math.floor(h/3)),clockText(),colors.cyan)
  UI.label(2,math.max(6,math.floor(h/3)+2),"Day "..tostring(os.day()),colors.lightBlue)
  UI.label(2,h-4,"Touch to unlock",colors.lightGray)
  local timer=os.startTimer(1)
  while true do
   local e=os.pullEvent()
   if e=="timer" then break
   elseif e=="mouse_click" or e=="monitor_touch" then locked=false; break end
  end
 end
 if modem then sendIdle(false) end
end
local function runPhone()
 UI.animate()
 while true do
  if locked then clockScreen() end
  local w,h=UI.frame("CRYSTAL PHONE","v"..tostring(profile.version))
  UI.label(2,4,clockText(),colors.cyan)
  UI.label(2,5,"Day "..tostring(os.day()),colors.lightBlue)
  UI.label(2,7,state.name,colors.white)
  UI.label(2,8,(state.blocked and "LOCKED" or "ONLINE").."  CREDITS "..string.format("%.1f",credits),state.blocked and colors.red or colors.lime)
  local buttons={}
  buttons[#buttons+1]=UI.button(2,9,math.max(10,w-3),"MY APPS","apps",colors.blue,2)
  buttons[#buttons+1]=UI.button(2,11,math.max(10,w-3),"CHAT","chat",colors.teal,2)
  buttons[#buttons+1]=UI.button(2,13,math.max(10,w-3),"SYSTEM INFO","info",colors.purple,2)
  buttons[#buttons+1]=UI.button(2,15,math.max(10,w-3),"CRYSTAL SOCIAL","social",colors.pink,2)
  buttons[#buttons+1]=UI.button(2,h-2,math.min(12,w-3),"POWER","power",colors.red,1)
  local action=UI.click(buttons)
  if action=="reconnect" then
   state.serverId=nil; state.approved=false; state.blocked=true; approved=false; credits=0; lastStatus=0
   modem=Net.open(); lastHello=0; hello(); lastHello=os.clock(); save()
  elseif action=="power" then clockScreen()
  elseif action=="apps" or action=="chat" or action=="social" then
   if state.blocked or not state.approved or lastStatus==0 or os.clock()-lastStatus>3 then
    waitAction("ACCESS BLOCKED","SERVER",{"This phone needs server authorization."},{UI.button(2,h-2,12,"BACK","back",colors.gray,1)})
   elseif action=="apps" then apps()
   elseif action=="social" then Social.run(UI,Net,state,true)
   else
    local Messenger=dofile("/CrystalOS/client/messenger.lua")
    Messenger.run(state,waitAppMessage); save()
   end
  elseif action=="info" then
   waitAction("PHONE INFO","CRYSTAL",{"ID: "..os.getComputerID(),"Server: "..tostring(state.serverId or "SEARCHING"),"Access: "..(approved and "OK" or "DENIED"),"Credits: "..tostring(credits),"Minecraft time: "..clockText()},{UI.button(2,h-2,12,"BACK","back",colors.gray,1)})
  end
 end
end
parallel.waitForAny(runPhone,netLoop)
