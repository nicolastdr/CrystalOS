local UI=dofile("/CrystalOS/common/ui.lua")
pcall(function() dofile("/CrystalOS/common/audio.lua").system("boot") end)
local Store=dofile("/CrystalOS/common/storage.lua")
local Net=dofile("/CrystalOS/common/network.lua")
local profile=Store.load("/CrystalOS/profile.dat",{role="client",version="0.5.0"})
local state=Store.load("/CrystalOS/client.dat",{name=os.getComputerLabel() or ("Computer "..os.getComputerID()),serverId=nil,approved=false,credits=0,blocked=true,display="computer"})
state.display=state.display or "computer"
state.turtles=nil
state.name=tostring(state.name or ("Computer "..os.getComputerID()))
state.credits=tonumber(state.credits) or 0
local modem=Net.open()
local Runtime=dofile("/CrystalOS/client/runtime.lua")
local Market=dofile("/CrystalOS/client/market.lua")
local Bank=dofile("/CrystalOS/common/bank.lua")
local Social=dofile("/CrystalOS/common/social.lua")
local INSTALLED="/CrystalOS/installed_apps"
fs.makeDir(INSTALLED)
state.homeApps=state.homeApps or {}
local USER="/CrystalOS/arquivos do usuario"
local APPS="/CrystalOS/apps"
fs.makeDir(USER); fs.makeDir(APPS)
local localTerm=term.current()
local activeTerm=localTerm
local activeMonitor=nil
local function save() Store.save("/CrystalOS/client.dat",state) end
local function sendHello()
 if modem then
  local payload={id=os.getComputerID(),name=state.name,version=profile.version,deviceType="client"}
  if state.serverId then Net.send(state.serverId,"hello",payload) else Net.broadcast("hello",payload) end
 end
end
local lastStatus=0
local lastHello=0
local function applyStatus(id,data)
 if state.serverId and id~=state.serverId then return end
 state.serverId=id
 state.code=data.code or state.code
 state.approved=data.approved==true
 state.credits=tonumber(data.credits) or 0
 state.wallet=tonumber(data.wallet) or tonumber(state.wallet) or 0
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
   if type(msg)=="table" and msg.channel==Net.channel then
    if msg.kind=="status" and type(msg.data)=="table" then applyStatus(id,msg.data)
    elseif msg.kind=="chat_history" or msg.kind=="chat_message" or msg.kind=="chat_groups" or msg.kind=="chat_contacts" or msg.kind=="chat_error" or msg.kind=="chat_ack" or msg.kind=="store_reply" or msg.kind=="app_catalog" or msg.kind=="app_error" or msg.kind=="market_reply" or msg.kind=="social_reply" or msg.kind=="bank_reply" then os.queueEvent("crystal_app_message",msg.kind,msg.data or {}) end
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
 local rootPath=USER
 local page=1
 local copySource=nil
 local copyName=nil
 local function uniqueCopyName(folder,name)
  local suffix=" - copy"
  local candidate=name..suffix
  local n=2
  while fs.exists(fs.combine(folder,candidate)) do
   candidate=name..suffix.." "..n
   n=n+1
  end
  return candidate
 end
 local function copyInto(folder)
  if not copySource or not fs.exists(copySource) then
   copySource=nil; copyName=nil
   waitBack("COPY ERROR",{"The original item no longer exists."})
   return
  end
  if fs.isDir(copySource) and (folder==copySource or folder:sub(1,#copySource+1)==copySource.."/") then
   waitBack("INVALID DESTINATION",{"A folder cannot be copied into itself or one of its subfolders."})
   return
  end
  local target=fs.combine(folder,uniqueCopyName(folder,copyName))
  local ok,err=pcall(fs.copy,copySource,target)
  if ok then
   waitBack("DUPLICATED",{"Created: "..fs.getName(target)})
   copySource=nil; copyName=nil
  else
   waitBack("COPY ERROR",{tostring(err)})
  end
 end
 while true do
  if not fs.exists(current) or not fs.isDir(current) then current=USER; rootPath=USER; page=1 end
  local w,h=UI.frame("MY FILES",copySource and "SELECT COPY DESTINATION" or "PERSONAL")
  UI.label(2,4,"/ "..(current==USER and "My files" or current==rootPath and "Floppy disk" or current),colors.cyan)
  if copySource then
   UI.label(2,5,"COPY: "..copyName.."  - choose a folder below or this folder.",colors.orange)
  end
  local items=fs.list(current); table.sort(items)
  local buttons={}
  buttons[#buttons+1]=UI.button(math.max(2,w-12),4,10,"DISKS","disks",colors.teal,1)
  if copySource then buttons[#buttons+1]=UI.button(math.max(2,w-24),6,12,"COPY HERE","copyhere",colors.green,1) end
  local per=math.max(1,math.min(5,math.floor((h-13)/3)))
  local pages=math.max(1,math.ceil(#items/per)); page=math.max(1,math.min(page,pages))
  local first=(page-1)*per+1
  for i=first,math.min(#items,first+per-1) do
   local name=items[i]; local path=fs.combine(current,name); local y=(copySource and 8 or 7)+(i-first)*3
   local isDir=fs.isDir(path)
   local prefix=isDir and "[FOLDER] " or "[FILE] "
   UI.label(2,y,prefix..name,isDir and colors.yellow or colors.white)
   if copySource and isDir then
    buttons[#buttons+1]=UI.button(math.max(2,w-16),y,14,"COPY TO","dest:"..name,colors.green,2)
    buttons[#buttons+1]=UI.button(math.max(2,w-29),y,11,"OPEN","open:"..name,colors.blue,2)
   else
    buttons[#buttons+1]=UI.button(math.max(2,w-29),y,9,"OPEN","open:"..name,colors.blue,2)
    buttons[#buttons+1]=UI.button(math.max(12,w-19),y,8,"RENAME","rename:"..name,colors.orange,2)
    buttons[#buttons+1]=UI.button(math.max(21,w-10),y,8,"DELETE","delete:"..name,colors.red,2)
   end
  end
  UI.label(2,h-5,"PAGE "..page.." / "..pages.."   ITEMS "..#items,colors.lightGray)
  buttons[#buttons+1]=UI.button(2,h-3,9,"NEW FILE","newfile",colors.green,2)
  buttons[#buttons+1]=UI.button(12,h-3,11,"NEW FOLDER","newdir",colors.purple,2)
  buttons[#buttons+1]=UI.button(24,h-3,8,"PREV","prev",colors.gray,2)
  buttons[#buttons+1]=UI.button(33,h-3,8,"NEXT","next",colors.gray,2)
  buttons[#buttons+1]=UI.button(math.max(2,w-10),h-3,8,current==USER and "BACK" or "UP",current==USER and "back" or "up",colors.gray,2)
  local action=UI.click(buttons)
  if action=="back" then
   if copySource then copySource=nil; copyName=nil else return end
  elseif action=="up" then
   if current==rootPath then current=USER; rootPath=USER
   else
    local parent=fs.getDir(current)
    if parent=="" or parent==current then current=rootPath else current=parent end
   end
   page=1
  elseif action=="disks" then
   local choices={}
   local dw,dh=UI.frame("CONNECTED DISK DRIVES","FLOPPY STORAGE")
   UI.label(2,4,"Select a mounted disk or return to My Files.",colors.lightGray)
   local opts={UI.button(2,6,math.max(12,dw-4),"MY FILES","myfiles",colors.blue,2)}
   local y=9
   for _,side in ipairs(peripheral.getNames()) do
    if peripheral.getType(side)=="drive" then
     local ok,present=pcall(peripheral.call,side,"isDiskPresent")
     if ok and present then
      local mok,mount=pcall(peripheral.call,side,"getMountPath")
      if mok and type(mount)=="string" and fs.exists(mount) then
       opts[#opts+1]=UI.button(2,y,math.max(12,dw-4),side.." ("..mount..")","disk:"..side,colors.green,2)
       choices[side]=mount; y=y+3
      end
     end
    end
   end
   if y==9 then UI.label(2,10,"No disk found. Insert a floppy disk.",colors.orange) end
   opts[#opts+1]=UI.button(2,dh-2,12,"CANCEL","cancel",colors.gray,1)
   local pick=UI.click(opts)
   if pick=="myfiles" then current=USER; rootPath=USER; page=1
   elseif type(pick)=="string" and pick:sub(1,5)=="disk:" then
    local mount=choices[pick:sub(6)]
    if mount and fs.exists(mount) then current=mount; rootPath=mount; page=1 end
   end
  elseif action=="copyhere" and copySource then
   copyInto(current)
  elseif type(action)=="string" and action:sub(1,5)=="dest:" and copySource then
   local folder=fs.combine(current,action:sub(6))
   if fs.exists(folder) and fs.isDir(folder) then copyInto(folder) end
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
   local name=action:sub(6)
   if safeName(name) then
    local path=fs.combine(current,name)
    local isDir=fs.exists(path) and fs.isDir(path)
    while fs.exists(path) do
     local sw,sh=UI.frame("ITEM ACTIONS",name)
     UI.label(2,4,(isDir and "Folder: " or "File: ")..name,colors.cyan)
     local opts={
      UI.button(2,7,math.min(20,sw-3),isDir and "OPEN FOLDER" or "EDIT FILE",isDir and "openfolder" or "edit",colors.blue,2),
      UI.button(2,10,math.min(20,sw-3),"DUPLICATE","duplicate",colors.green,2),
      UI.button(2,13,math.min(20,sw-3),"RENAME","rename",colors.orange,2),
      UI.button(2,sh-2,math.min(14,sw-3),"BACK","back",colors.gray,2)
     }
     local choice=UI.click(opts)
     if choice=="back" then break
     elseif choice=="openfolder" and isDir then current=path; page=1; break
     elseif choice=="edit" and not isDir then shell.run("edit",path); break
     elseif choice=="duplicate" then copySource=path; copyName=name; break
     elseif choice=="rename" then
      local newName=UI.ask("Rename to",name)
      if safeName(newName) and not fs.exists(fs.combine(current,newName)) then fs.move(path,fs.combine(current,newName)) end
      break
     end
    end
   end
  elseif type(action)=="string" and action:sub(1,7)=="rename:" then
   local old=action:sub(8)
   if safeName(old) then
    local name=UI.ask("Rename to",old)
    if safeName(name) and not fs.exists(fs.combine(current,name)) then fs.move(fs.combine(current,old),fs.combine(current,name)) end
   end
  elseif type(action)=="string" and action:sub(1,7)=="delete:" then
   local name=action:sub(8)
   if safeName(name) then
    local _,ch=UI.frame("CONFIRM DELETE","WARNING")
    UI.label(2,5,"Delete "..name.." ?",colors.orange)
    local confirm={UI.button(2,8,14,"DELETE","yes",colors.red,2),UI.button(18,8,14,"CANCEL","no",colors.gray,2)}
    if UI.click(confirm)=="yes" then fs.delete(fs.combine(current,name)) end
   end
  end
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
local function requestCatalog()
 if not state.serverId or not modem then return nil,"No server connection." end
 Net.send(state.serverId,"app_list_request",{})
 local kind,data,err=waitAppMessage(5)
 if kind~="app_catalog" then return nil,err or (data and data.message) or "Server did not answer." end
 return type(data.apps)=="table" and data.apps or {}
end
local function installedList()
 local out={}
 for _,id in ipairs(fs.list(INSTALLED)) do
  local base=fs.combine(INSTALLED,id)
  if fs.isDir(base) and fs.exists(base.."/app.dat") and fs.exists(base.."/main.lua") then
   local meta=Store.load(base.."/app.dat",{})
   out[#out+1]={id=id,name=meta.name or id,description=meta.description or "",version=meta.version or "1.0"}
  end
 end
 table.sort(out,function(a,b) return a.name:lower()<b.name:lower() end)
 return out
end
local function runInstalled(id)
 local base=fs.combine(INSTALLED,id)
 local path=base.."/main.lua"
 if not fs.exists(path) then waitBack("APP ERROR",{"Application file was not found."}); return end
 local f=fs.open(path,"r")
 if not f then waitBack("APP ERROR",{"Could not read application file."}); return end
 local source=f.readAll(); f.close()
 local ok,err=Runtime.run(source,id,UI,{serverId=state.serverId,name=state.name,code=state.code})
 if not ok then waitBack("APP ERROR",{tostring(err)}) end
end
local function pinApp(id)
 local meta=Store.load(fs.combine(INSTALLED,id).."/app.dat",{})
 local homes=state.homeApps
 for _,v in ipairs(homes) do if v==id then return end end
 if #homes<3 then homes[#homes+1]=id; save(); return end
 local w,h=UI.frame("HOME SCREEN FULL","CHOOSE REPLACEMENT")
 UI.label(2,4,"Choose which shortcut to replace.",colors.orange)
 local buttons={}
 for i,v in ipairs(homes) do
  local m=Store.load(fs.combine(INSTALLED,v).."/app.dat",{})
  buttons[#buttons+1]=UI.button(2,6+(i-1)*3,math.max(12,w-3),m.name or v,"replace:"..i,colors.blue,2)
 end
 buttons[#buttons+1]=UI.button(2,h-2,12,"CANCEL","cancel",colors.gray,2)
 local a=UI.click(buttons)
 if type(a)=="string" and a:match("^replace:") then
  local index=tonumber(a:match("(%d+)")); homes[index]=id; save()
 end
end
local function appDrawer()
 while true do
  local w,h=UI.frame("APPLICATIONS","MY LIBRARY")
  local list=installedList(); local buttons={}
  UI.label(2,4,"Installed apps: "..#list,colors.cyan)
  local per=math.max(1,math.min(5,math.floor((h-9)/3)))
  for i=1,math.min(#list,per) do
   local a=list[i]; local y=6+(i-1)*3
   UI.label(2,y,a.name,colors.white)
   buttons[#buttons+1]=UI.button(math.max(2,w-25),y,10,"OPEN","open:"..a.id,colors.blue,2)
   local pinned=false; for _,v in ipairs(state.homeApps) do if v==a.id then pinned=true end end
   buttons[#buttons+1]=UI.button(math.max(13,w-14),y,12,pinned and "REMOVE" or "ADD HOME",pinned and ("unpin:"..a.id) or ("pin:"..a.id),pinned and colors.gray or colors.green,2)
  end
  buttons[#buttons+1]=UI.button(2,h-2,14,"APP STORE","store",colors.purple,2)
  buttons[#buttons+1]=UI.button(18,h-2,12,"MARKET","market",colors.green,2)
  buttons[#buttons+1]=UI.button(32,h-2,12,"SOCIAL","social",colors.pink,2)
  buttons[#buttons+1]=UI.button(2,h-4,12,"BANK","bank",colors.yellow,2)
  buttons[#buttons+1]=UI.button(math.max(45,w-12),h-2,10,"BACK","back",colors.gray,2)
  local a=UI.click(buttons)
  if a=="back" then return
  elseif a=="market" then
   if state.approved and not state.blocked then Market.run(UI,Net,state) else waitBack("MARKET LOCKED",{"Connect and authorize this computer first."}) end
  elseif a=="social" then
   if state.approved and not state.blocked then Social.run(UI,Net,state,false) else waitBack("SOCIAL LOCKED",{"Connect and authorize this computer first."}) end
  elseif a=="bank" then
   if state.approved and not state.blocked then Bank.run(UI,Net,state,"crystal_app_message") else waitBack("BANK LOCKED",{"Connect and authorize this computer first."}) end
  elseif a=="store" then
   local catalog,err=requestCatalog()
   if not catalog then waitBack("STORE UNAVAILABLE",{tostring(err)})
   else
    local page=1
    while true do
     local sw,sh=UI.frame("APP STORE","CATALOG ONLY")
     UI.label(2,4,"Install requires the app's special disk.",colors.lightGray)
     local b={}; local perPage=math.max(1,math.min(5,math.floor((sh-10)/2)))
     local pages=math.max(1,math.ceil(#catalog/perPage)); page=math.max(1,math.min(page,pages))
     for i=(page-1)*perPage+1,math.min(#catalog,page*perPage) do
      local item=catalog[i]; local y=6+((i-1)%perPage)*2
      UI.label(2,y,item.name.."  v"..tostring(item.version),colors.white)
      b[#b+1]=UI.button(math.max(2,sw-14),y,12,"DETAILS","detail:"..item.id,colors.blue,1)
     end
     UI.label(2,sh-4,"PAGE "..page.."/"..pages,colors.gray)
     b[#b+1]=UI.button(2,sh-2,10,"PREV","prev",colors.gray,1)
     b[#b+1]=UI.button(14,sh-2,10,"NEXT","next",colors.gray,1)
     b[#b+1]=UI.button(math.max(2,sw-12),sh-2,10,"BACK","back",colors.gray,1)
     local choice=UI.click(b)
     if choice=="back" then break
     elseif choice=="prev" then page=math.max(1,page-1)
     elseif choice=="next" then page=math.min(pages,page+1)
     elseif type(choice)=="string" and choice:match("^detail:") then
      local id=choice:sub(8); local selected
      for _,v in ipairs(catalog) do if v.id==id then selected=v end end
      if selected then
       local dw,dh=UI.frame(selected.name,"APP DETAILS")
       UI.label(2,4,selected.description or "No description.",colors.lightGray)
       UI.label(2,6,"Version: "..tostring(selected.version),colors.cyan)
       UI.label(2,8,"A special disk is required to install.",colors.orange)
       local diskApp=nil
       for _,side in ipairs(peripheral.getNames()) do
        if peripheral.getType(side)=="drive" and peripheral.call(side,"isDiskPresent") then
         local mount=peripheral.call(side,"getMountPath")
         if mount and fs.exists(mount.."/crystal_app.dat") then
          local fh=fs.open(mount.."/crystal_app.dat","r")
          if fh then local ok,p=pcall(textutils.unserialize,fh.readAll()); fh.close(); if ok and type(p)=="table" and p.id==id and type(p.code)=="string" then diskApp=p; break end end
         end
        end
       end
       local install=UI.button(2,dh-5,18,"INSTALL","install",diskApp and colors.green or colors.gray,2)
       local message=UI.button(22,dh-5,18,"MESSAGE","message",colors.blue,2)
       local back=UI.button(2,dh-2,12,"BACK","back",colors.gray,1)
       local act=UI.click({install,message,back})
       if act=="install" and diskApp then
        local base=fs.combine(INSTALLED,id); fs.makeDir(base)
        local fh=fs.open(base.."/main.lua","w")
        if fh then fh.write(diskApp.code); fh.close()
         Store.save(base.."/app.dat",{id=id,name=diskApp.name or selected.name,description=diskApp.description or selected.description or "",version=diskApp.version or selected.version or "1.0"})
         waitBack("APP INSTALLED",{"Installed from the special disk."})
        else waitBack("INSTALL ERROR",{"Could not write the app files."}) end
       elseif act=="message" then
        local msg=UI.ask("Message to server owner","Hello, I would like this app: "..selected.name)
        if msg and msg~="" then
         Net.send(state.serverId,"store_message",{app=selected.name,text=msg})
         waitBack("MESSAGE SENT",{"Waiting for the server owner..."})
         local k,d,why=waitAppMessage(60)
         if k=="store_reply" then waitBack("SERVER OWNER REPLIED",{tostring(d.text or "")})
         else waitBack("NO REPLY YET",{"Your message remains in the server inbox."}) end
        end
       end
      end
     end
    end
   end
  elseif type(a)=="string" and a:match("^open:") then runInstalled(a:sub(6))
  elseif type(a)=="string" and a:match("^pin:") then pinApp(a:sub(5))
  elseif type(a)=="string" and a:match("^unpin:") then local id=a:sub(7); for i=#state.homeApps,1,-1 do if state.homeApps[i]==id then table.remove(state.homeApps,i) end end; save() end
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
 term.redirect(localTerm)
 localTerm.setBackgroundColor(colors.black)
 localTerm.clear()
 os.shutdown()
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
 local drawer=UI.button(2,h-2,12,"APPS","drawer",colors.gray,1)
 buttons[#buttons+1]=drawer
 for i,id in ipairs(state.homeApps) do
  local meta=Store.load(fs.combine(INSTALLED,id).."/app.dat",{})
  buttons[#buttons+1]=UI.button(2+(i-1)*math.max(10,math.floor((w-4)/3)),13,math.max(9,math.floor((w-6)/3)),meta.name or id,"homeapp:"..id,colors.teal,2)
 end
 local action=UI.click(buttons)
 if action=="reconnect" then
  state.serverId=nil; state.approved=false; state.blocked=true; lastStatus=0
  modem=Net.open(); lastHello=0; sendHello(); save()
 elseif action=="drawer" then appDrawer()
 elseif type(action)=="string" and action:match("^homeapp:") then runInstalled(action:sub(9))
 elseif action=="files" then appOpen("files"); fileManager()
 elseif action=="info" then appOpen("info"); infoApp()
 elseif action=="settings" then settingsApp()
 elseif action=="display" then if activeMonitor then setDisplay("computer") else setDisplay("monitor") end
 elseif action=="power" then shutdown(); return end
end
end
parallel.waitForAny(runDesktop,watchdog)
