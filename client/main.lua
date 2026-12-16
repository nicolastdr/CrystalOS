local UI=dofile("/CrystalOS/common/ui.lua")
local Store=dofile("/CrystalOS/common/storage.lua")
local Net=dofile("/CrystalOS/common/network.lua")
local profile=Store.load("/CrystalOS/profile.dat",{role="client",version="0.4.1"})
local state=Store.load("/CrystalOS/client.dat",{name=os.getComputerLabel() or ("Computer "..os.getComputerID()),serverId=nil,approved=false,credits=0,blocked=true,display="computer"})
state.display=state.display or "computer"
state.name=tostring(state.name or ("Computer "..os.getComputerID()))
state.credits=tonumber(state.credits) or 0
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
local lastStatus=0
local lastHello=0
local function applyStatus(id,data)
 if state.serverId and id~=state.serverId then return end
 state.serverId=id
 state.approved=data.approved==true
 state.credits=tonumber(data.credits) or 0
 state.blocked=data.blocked==true or not state.approved or state.credits<=0
 lastStatus=os.clock()
 save()
end
local function watchdog()
 local timer=os.startTimer(0.5)
 while true do
  local e,a,b,c=os.pullEventRaw()
  if e=="rednet_message" then
   local id,msg=a,b
   if type(msg)=="table" and msg.channel==Net.channel and msg.kind=="status" and type(msg.data)=="table" then
    applyStatus(id,msg.data)
   end
  elseif e=="timer" and a==timer then
   if os.clock()-lastHello>=1 then
    modem=Net.open()
    if modem then sendHello() end
    lastHello=os.clock()
   end
   if not modem or lastStatus==0 or os.clock()-lastStatus>3 then
    state.blocked=true
   end
   timer=os.startTimer(0.5)
  elseif e=="peripheral_detach" then
   local name=a
   if peripheral.getType(name)=="modem" or name==modem then
    modem=nil; state.blocked=true; lastStatus=0
   end
  elseif e=="peripheral" then
   modem=Net.open()
   if modem then lastHello=0 end
  end
 end
end
UI.setAccessGuard(function() return state.approved and not state.blocked and modem~=nil and lastStatus>0 and os.clock()-lastStatus<=3 end)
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
local function safeName(name)
 return type(name)=="string" and name~="" and not name:find("/",1,true) and not name:find("\\",1,true) and name~="." and name~=".." and not name:find("..",1,true)
end
local function fileManager()
 local current=USER
 local page=1
 while true do
  local w,h=UI.frame("MY FILES","PERSONAL")
  UI.label(2,4,"/ "..current:gsub(USER,"My files"),colors.cyan)
  local items=fs.list(current); table.sort(items)
  local buttons={}
  local per=math.max(1,math.min(5,math.floor((h-12)/3)))
  local pages=math.max(1,math.ceil(#items/per)); page=math.max(1,math.min(page,pages))
  local first=(page-1)*per+1
  for i=first,math.min(#items,first+per-1) do
   local name=items[i]; local path=fs.combine(current,name); local y=6+(i-first)*3
   local prefix=fs.isDir(path) and "[FOLDER] " or "[FILE] "
   UI.label(2,y,prefix..name,fs.isDir(path) and colors.yellow or colors.white)
   buttons[#buttons+1]=UI.button(math.max(2,w-29),y,9,"OPEN","open:"..name,colors.blue,2)
   buttons[#buttons+1]=UI.button(math.max(12,w-19),y,8,"RENAME","rename:"..name,colors.orange,2)
   buttons[#buttons+1]=UI.button(math.max(21,w-10),y,8,"DELETE","delete:"..name,colors.red,2)
  end
  UI.label(2,h-5,"PAGE "..page.." / "..pages.."   ITEMS "..#items,colors.lightGray)
  buttons[#buttons+1]=UI.button(2,h-3,9,"NEW FILE","newfile",colors.green,2)
  buttons[#buttons+1]=UI.button(12,h-3,11,"NEW FOLDER","newdir",colors.purple,2)
  buttons[#buttons+1]=UI.button(24,h-3,8,"PREV","prev",colors.gray,2)
  buttons[#buttons+1]=UI.button(33,h-3,8,"NEXT","next",colors.gray,2)
  buttons[#buttons+1]=UI.button(math.max(2,w-10),h-3,8,current==USER and "BACK" or "UP",current==USER and "back" or "up",colors.gray,2)
  local action=UI.click(buttons)
  if action=="back" then return
  elseif action=="up" then current=fs.getDir(current); if current~="/CrystalOS" then current=USER end; page=1
  elseif action=="prev" then page=math.max(1,page-1)
  elseif action=="next" then page=math.min(pages,page+1)
  elseif action=="newfile" or action=="newdir" then
   local name=UI.ask(action=="newfile" and "New file name" or "New folder name",action=="newfile" and "notes.txt" or "New folder")
   if safeName(name) then
    local path=fs.combine(current,name)
    if not fs.exists(path) then
     if action=="newdir" then fs.makeDir(path) else local f=fs.open(path,"w"); if f then f.close() end end
    end
   end
  elseif type(action)=="string" and action:sub(1,5)=="open:" then
   local name=action:sub(6); if safeName(name) then
    local path=fs.combine(current,name)
    if fs.isDir(path) then current=path; page=1
    elseif fs.exists(path) then
     local choice
     while true do
      local sw,sh=UI.frame("FILE ACTIONS",name)
      UI.label(2,4,"Selected file: "..name,colors.cyan)
      local opts={
       UI.button(2,7,math.min(20,sw-3),"EDIT FILE","edit",colors.blue,2),
       UI.button(2,10,math.min(20,sw-3),"VIEW FILE","view",colors.teal,2),
       UI.button(2,sh-2,math.min(14,sw-3),"BACK","back",colors.gray,2)
      }
      choice=UI.click(opts)
      if choice=="back" then break
      elseif choice=="edit" then shell.run("edit",path); break
      elseif choice=="view" then
       local f=fs.open(path,"r"); local data=f and f.readAll() or ""; if f then f.close() end
       local vw,vh=UI.frame("FILE PREVIEW",name)
       local lines={}; for line in (data.."\n"):gmatch("(.-)\n") do lines[#lines+1]=line end
       local offset=1
       while true do
        vw,vh=UI.frame("FILE PREVIEW",name)
        for n=1,math.min(vh-7,10) do UI.label(2,4+n,lines[offset+n-1] or "",colors.white) end
        local nav={UI.button(2,vh-2,10,"PREV","prev",colors.gray,2),UI.button(14,vh-2,10,"NEXT","next",colors.blue,2),UI.button(math.max(2,vw-12),vh-2,10,"BACK","back",colors.gray,2)}
        local a=UI.click(nav); if a=="back" then break elseif a=="prev" then offset=math.max(1,offset- math.max(1,vh-7)) else offset=math.min(math.max(1,#lines),offset+math.max(1,vh-7)) end
       end
      end
     end
    end
   end
  elseif type(action)=="string" and action:sub(1,7)=="rename:" then
   local old=action:sub(8); if safeName(old) then
    local name=UI.ask("Rename to",old)
    if safeName(name) and not fs.exists(fs.combine(current,name)) then fs.move(fs.combine(current,old),fs.combine(current,name)) end
   end
  elseif type(action)=="string" and action:sub(1,7)=="delete:" then
   local name=action:sub(8); if safeName(name) then
    local cw,ch=UI.frame("CONFIRM DELETE","WARNING")
    UI.label(2,5,"Delete "..name.." ?",colors.orange)
    local confirm={UI.button(2,8,14,"DELETE","yes",colors.red,2),UI.button(18,8,14,"CANCEL","no",colors.gray,2)}
    if UI.click(confirm)=="yes" then fs.delete(fs.combine(current,name)) end
   end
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
local function runDesktop()
UI.animate()
while true do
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
end
parallel.waitForAny(runDesktop,watchdog)
