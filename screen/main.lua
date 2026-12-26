local UI=dofile("/CrystalOS/common/ui.lua")
local Graphics=dofile("/CrystalOS/common/graphics.lua")
local Store=dofile("/CrystalOS/common/storage.lua")
local Net=dofile("/CrystalOS/common/network.lua")
local Market=dofile("/CrystalOS/screen/market.lua")
local Bank=dofile("/CrystalOS/common/bank.lua")
local Social=dofile("/CrystalOS/common/social.lua")
local profile=Store.load("/CrystalOS/profile.dat",{role="screen",version="0.9.16"})
local visual=Store.load("/CrystalOS/visual.dat",{enabled=true,animation="intense",theme="hybrid",density="comfortable",windowMode="hybrid"})
UI.setVisualConfig(visual)
visual.chartMode=visual.chartMode or "disk"
local function saveVisual() Store.save("/CrystalOS/visual.dat",visual); UI.setVisualConfig(visual) end
local state=Store.load("/CrystalOS/client.dat",{name=os.getComputerLabel() or ("Screen "..os.getComputerID()),serverId=nil,approved=false,credits=0,blocked=true})
local localTerm=term.current()
local monitorName,monitorTerm,modem
local lastStatus,lastHello=0,0
local notifications={}
local INSTALLED="/CrystalOS/installed_apps"
local USER="/CrystalOS/arquivos do usuario"
fs.makeDir(INSTALLED); fs.makeDir(USER)
local function save() Store.save("/CrystalOS/client.dat",state) end
local function notify(title,message)
 notifications[#notifications+1]={title=tostring(title),message=tostring(message),time=os.clock()}
 while #notifications>40 do table.remove(notifications,1) end
end
local function findMonitor()
 for _,name in ipairs(peripheral.getNames()) do
  if peripheral.getType(name)=="monitor" then
   local ok,mon=pcall(peripheral.wrap,name)
   if ok and mon then
    pcall(mon.setTextScale,0.5)
    local w,h=mon.getSize()
    if w>=28 and h>=15 then return name,mon,w,h end
   end
  end
 end
end
local function showWaiting()
 term.redirect(localTerm); term.setBackgroundColor(colors.black); term.clear()
 term.setCursorPos(2,2); term.setTextColor(colors.cyan); write("CRYSTAL OS - SCREEN MODE")
 term.setCursorPos(2,5); term.setTextColor(colors.orange); write("A compatible monitor is required.")
 term.setCursorPos(2,7); term.setTextColor(colors.lightGray); write("Connect a monitor at least 4 blocks wide")
 term.setCursorPos(2,8); write("and 3 blocks tall.")
 term.setCursorPos(2,11); term.setTextColor(colors.gray); write("Waiting for monitor...")
end
local function attachMonitor()
 local name,mon,w,h=findMonitor()
 if not name then return false end
 monitorName=name; monitorTerm=mon; term.redirect(mon); mon.setTextScale(0.5)
 term.setBackgroundColor(colors.black); term.clear()
 notify("Display connected",name.." ("..w.." x "..h..")")
 return true
end
local function detachMonitor()
 term.redirect(localTerm); monitorName=nil; monitorTerm=nil; showWaiting()
end
local function keyboard(prompt,default)
 local value=tostring(default or ""); local shift=false
 while true do
  if not monitorTerm then return nil end
  local w,h=UI.frame("ON-SCREEN KEYBOARD","INPUT")
  UI.label(2,4,prompt,colors.cyan); UI.label(2,6,value,colors.white)
  local buttons={}; local rows={"1234567890","qwertyuiop","asdfghjkl","zxcvbnm"}
  -- Keyboard keys stay one character cell tall so rows never overlap on large displays.
  local keyTop=8
  local keyBottom=math.min(h-5,keyTop+#rows-1)
  if keyBottom-keyTop+1<#rows then keyTop=math.max(7,h-9); keyBottom=keyTop+#rows-1 end
  for row,line in ipairs(rows) do
   local count=#line; local gap=w>=32 and 1 or 0
   local bw=math.max(1,math.floor((w-4-(count-1)*gap)/count))
   local total=count*bw+(count-1)*gap
   local x=math.max(2,math.floor((w-total)/2)+1)
   for i=1,count do
    local ch=line:sub(i,i); if shift and ch:match("%a") then ch=ch:upper() end
    buttons[#buttons+1]=UI.button(x+(i-1)*(bw+gap),keyTop+row-1,bw,ch,"key:"..ch,colors.blue,1)
   end
  end
  local by=math.min(h-3,keyBottom+2)
  local shiftW=math.max(5,math.floor(w*.18))
  local spaceW=math.max(6,math.floor(w*.22))
  local deleteW=math.max(6,math.floor(w*.20))
  buttons[#buttons+1]=UI.button(2,by,shiftW,"SHIFT","shift",colors.purple,1)
  buttons[#buttons+1]=UI.button(math.max(2,math.floor((w-spaceW)/2)),by,spaceW,"SPACE","space",colors.gray,1)
  buttons[#buttons+1]=UI.button(math.max(2,w-deleteW-1),by,deleteW,"DELETE","backspace",colors.orange,1)
  buttons[#buttons+1]=UI.button(math.max(2,w-10),h-1,9,"ENTER","enter",colors.green,1)
  local a=UI.click(buttons)
  if a=="back" then return nil
  elseif a=="enter" then return value
  elseif a=="shift" then shift=not shift
  elseif a=="space" then value=value.." "
  elseif a=="backspace" then value=value:sub(1,-2)
  elseif type(a)=="string" and a:sub(1,4)=="key:" then value=value..a:sub(5) end
 end
end
local function sendHello()
 if modem then
  local payload={name=state.name,version=profile.version,deviceType="screen"}
  if state.serverId then Net.send(state.serverId,"hello",payload) else Net.broadcast("hello",payload) end
 end
end
local function netLoop()
 local timer=os.startTimer(0.5)
 while true do
  local e,a,b=os.pullEventRaw()
  if e=="rednet_message" then
   local id,msg=a,b
   if type(msg)=="table" and msg.channel==Net.channel then
    if msg.kind=="status" and type(msg.data)=="table" and (not state.serverId or state.serverId==id) then
     state.serverId=id; state.approved=msg.data.approved==true
     state.credits=tonumber(msg.data.credits) or 0
     state.wallet=tonumber(msg.data.wallet) or tonumber(state.wallet) or 0
     state.blocked=msg.data.blocked==true or not state.approved or state.credits<=0
     lastStatus=os.clock(); save()
     notify("Server status",state.blocked and "Access is blocked." or "Access authorized.")
    elseif msg.kind=="app_catalog" or msg.kind=="app_error" or msg.kind=="store_reply" or msg.kind=="market_reply" or msg.kind=="social_reply" or msg.kind=="bank_reply" then
     os.queueEvent("screen_net_message",msg.kind,msg.data or {})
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
local function message(title,lines)
 local w,h=UI.frame(title,"CRYSTAL OS")
 local y=4
 for _,line in ipairs(lines or {}) do if y<h-3 then UI.label(2,y,line,colors.lightGray); y=y+1 end end
 UI.click({UI.button(2,h-2,math.min(16,w-2),"BACK","back",colors.gray,1)})
end
local function waitNetwork(timeout)
 local timer=os.startTimer(timeout or 5)
 while true do
  local e,a,b=os.pullEventRaw()
  if e=="screen_net_message" then return a,b end
  if e=="timer" and a==timer then return nil,nil,"timeout" end
 end
end
local function safeName(name)
 return type(name)=="string" and name~="" and name~="." and name~=".." and not name:find("/",1,true) and not name:find("\\",1,true)
end
local function fileInfo(path)
 local w,h=UI.frame("FILE INFORMATION","DETAILS")
 local name=fs.getName(path)
 UI.label(2,4,"Name: "..name,colors.cyan)
 UI.label(2,5,"Type: "..(fs.isDir(path) and "Folder" or "File"))
 UI.label(2,6,"Size: "..fs.getSize(path).." bytes")
 UI.label(2,7,"Path: "..path,colors.lightGray)
 UI.click({UI.button(2,h-2,14,"BACK","back",colors.gray,1)})
end
local function fileBrowser()
 local path=USER; local page=1; local selected=nil; local clipboard=nil
 while true do
  if not fs.exists(path) then path=USER end
  local w,h=UI.frame("FILE MANAGER",path)
  local entries=fs.list(path); table.sort(entries,function(a,b) return a:lower()<b:lower() end)
  local per=math.max(1,math.min(5,math.floor((h-11)/2)))
  local pages=math.max(1,math.ceil(#entries/per)); page=math.max(1,math.min(page,pages))
  local buttons={}
  UI.label(2,4,"ITEMS "..#entries.." | PAGE "..page.."/"..pages,colors.cyan)
  for i=(page-1)*per+1,math.min(#entries,page*per) do
   local name=entries[i]; local full=fs.combine(path,name); local y=6+((i-1)%per)*2
   UI.label(2,y,(fs.isDir(full) and "[DIR] " or "[FILE] ")..name,selected==name and colors.yellow or colors.white)
   buttons[#buttons+1]=UI.button(math.max(2,w-13),y,12,fs.isDir(full) and "OPEN" or "SELECT","item:"..name,colors.blue,1)
  end
  local by=h-4
  buttons[#buttons+1]=UI.button(2,by,7,"UP","up",colors.gray,1)
  buttons[#buttons+1]=UI.button(10,by,8,"HOME","home",colors.gray,1)
  buttons[#buttons+1]=UI.button(19,by,math.max(8,math.min(13,w-20)),"NEW DIR","mkdir",colors.teal,1)
  buttons[#buttons+1]=UI.button(2,h-2,12,"ACTIONS","actions",colors.purple,1)
  buttons[#buttons+1]=UI.button(15,h-2,6,"PREV","prev",colors.gray,1)
  buttons[#buttons+1]=UI.button(22,h-2,6,"NEXT","next",colors.gray,1)
  local a=UI.click(buttons)
  if a=="up" then
   if path~=USER then path=fs.getDir(path); if path=="" then path=USER end; page=1 end
  elseif a=="back" then return
  elseif a=="home" then path=USER; page=1; selected=nil
  elseif a=="prev" then page=math.max(1,page-1)
  elseif a=="next" then page=math.min(pages,page+1)
  elseif a=="actions" then
   local actionPage=1
   while true do
    local aw,ah=UI.frame("FILE ACTIONS","MANAGE SELECTED ITEM")
    local actions={{"OPEN","open",colors.blue},{"NEW FILE","newfile",colors.green},{"RENAME","rename",colors.orange},{"DELETE","delete",colors.red},{"COPY","copy",colors.purple},{"PASTE","paste",clipboard and colors.green or colors.gray},{"INFO","info",colors.cyan}}
    local per=math.max(2,math.min(4,math.floor((ah-6)/2)*2))
    local total=math.max(1,math.ceil(#actions/per)); actionPage=math.max(1,math.min(actionPage,total))
    local bs={}
    for i=(actionPage-1)*per+1,math.min(#actions,actionPage*per) do
     local item=actions[i]; local n=i-(actionPage-1)*per-1; local col=n%2; local row=math.floor(n/2)
     local bw=math.max(8,math.floor((aw-5)/2))
     bs[#bs+1]=UI.button(2+col*(bw+1),5+row*2,bw,item[1],item[2],item[3],1)
    end
    bs[#bs+1]=UI.button(2,ah-2,8,"BACK","back",colors.gray,1)
    bs[#bs+1]=UI.button(math.max(11,aw-18),ah-2,8,"PREV","prev",colors.gray,1)
    bs[#bs+1]=UI.button(math.max(20,aw-9),ah-2,8,"NEXT","next",colors.gray,1)
    local act=UI.click(bs)
    if act=="back" then break
    elseif act=="prev" then actionPage=math.max(1,actionPage-1)
    elseif act=="next" then actionPage=math.min(total,actionPage+1)
    elseif act=="open" then
     if selected and fs.exists(fs.combine(path,selected)) then
      local target=fs.combine(path,selected)
      if fs.isDir(target) then path=target; page=1; selected=nil; break else fileInfo(target) end
     else message("SELECT AN ITEM",{"Choose an item first."}) end
    elseif act=="newfile" then
     local n=keyboard("File name","New file.txt")
     if safeName(n) then local target=fs.combine(path,n); if not fs.exists(target) then local f=fs.open(target,"w"); if f then f.close() end; selected=n else message("ALREADY EXISTS",{"An item with that name already exists."}) end end
    elseif act=="rename" then
     if selected and fs.exists(fs.combine(path,selected)) then local n=keyboard("New name",selected); if safeName(n) and not fs.exists(fs.combine(path,n)) then fs.move(fs.combine(path,selected),fs.combine(path,n)); selected=n end
     else message("SELECT AN ITEM",{"Choose an item first."}) end
    elseif act=="delete" then
     if selected and fs.exists(fs.combine(path,selected)) then
      local _,hh=UI.frame("DELETE ITEM","CONFIRM"); UI.label(2,5,"Delete "..selected.."?",colors.red)
      local c=UI.click({UI.button(2,hh-3,12,"DELETE","yes",colors.red,1),UI.button(16,hh-3,12,"CANCEL","no",colors.gray,1)})
      if c=="yes" then fs.delete(fs.combine(path,selected)); selected=nil; page=1 end
     else message("SELECT AN ITEM",{"Choose an item first."}) end
    elseif act=="copy" then
     if selected and fs.exists(fs.combine(path,selected)) then clipboard=fs.combine(path,selected); notify("File manager","Copied "..selected) else message("SELECT AN ITEM",{"Choose an item first."}) end
    elseif act=="paste" then
     if clipboard and fs.exists(clipboard) then
      local name=fs.getName(clipboard); local target=fs.combine(path,name); local suffix=1
      while fs.exists(target) do target=fs.combine(path,name.." - copy "..suffix); suffix=suffix+1 end
      local ok,err=pcall(fs.copy,clipboard,target)
      if ok then selected=fs.getName(target); notify("File manager","Item pasted.") else message("COPY ERROR",{tostring(err)}) end
     end
    elseif act=="info" then
     if selected and fs.exists(fs.combine(path,selected)) then fileInfo(fs.combine(path,selected)) else message("SELECT AN ITEM",{"Choose an item first."}) end
    end
   end
  elseif a=="mkdir" then
   local n=keyboard("Folder name","New folder")
   if safeName(n) then local target=fs.combine(path,n); if not fs.exists(target) then fs.makeDir(target) else message("ALREADY EXISTS",{"An item with that name already exists."}) end end
  elseif a=="newfile" then
   local n=keyboard("File name","New file.txt")
   if safeName(n) then local target=fs.combine(path,n); if not fs.exists(target) then local f=fs.open(target,"w"); if f then f.write(""); f.close() end; selected=n else message("ALREADY EXISTS",{"An item with that name already exists."}) end end
  elseif a=="rename" then
   if selected and fs.exists(fs.combine(path,selected)) then
    local n=keyboard("New name",selected)
    if safeName(n) and not fs.exists(fs.combine(path,n)) then fs.move(fs.combine(path,selected),fs.combine(path,n)); selected=n end
   else message("SELECT AN ITEM",{"Choose an item first using SELECT or OPEN."}) end
  elseif a=="delete" then
   if selected and fs.exists(fs.combine(path,selected)) then
    local confirm=UI.frame("DELETE ITEM","CONFIRM")
    UI.label(2,5,"Delete "..selected.."?",colors.red)
    local c=UI.click({UI.button(2,h-3,12,"DELETE","yes",colors.red,1),UI.button(16,h-3,12,"CANCEL","no",colors.gray,1)})
    if c=="yes" then fs.delete(fs.combine(path,selected)); selected=nil; page=1 end
   else message("SELECT AN ITEM",{"Choose an item first."}) end
  elseif a=="copy" then
   if selected and fs.exists(fs.combine(path,selected)) then clipboard=fs.combine(path,selected); notify("File manager","Copied "..selected) else message("SELECT AN ITEM",{"Choose an item first."}) end
  elseif a=="paste" then
   if clipboard and fs.exists(clipboard) then
    local name=fs.getName(clipboard); local target=fs.combine(path,name); local suffix=1
    while fs.exists(target) do target=fs.combine(path,name.." - copy "..suffix); suffix=suffix+1 end
    local ok,err=pcall(fs.copy,clipboard,target)
    if ok then selected=fs.getName(target); notify("File manager","Item pasted.") else message("COPY ERROR",{tostring(err)}) end
   end
  elseif type(a)=="string" and a:sub(1,5)=="item:" then
   selected=a:sub(6)
  end
 end
end
local function notesApp()
 local dbPath=fs.combine(USER,"notes.dat")
 local legacyPath=fs.combine(USER,"notes.txt")
 local db=Store.load(dbPath,{version=1,notes={},nextId=1,legacyImported=false})
 if type(db.notes)~="table" then db.notes={} end
 db.nextId=tonumber(db.nextId) or 1
 local function persist() Store.save(dbPath,db) end
 local function readLegacy()
  if db.legacyImported then return end
  db.legacyImported=true
  if fs.exists(legacyPath) then
   local f=fs.open(legacyPath,"r")
   local raw=f and f.readAll() or ""
   if f then f.close() end
   raw=raw:gsub("^CRYSTAL OS NOTES\n?","")
   if raw:gsub("%s","")~="" then
    db.notes[#db.notes+1]={id=db.nextId,title="Notas antigas",kind="text",body=raw,tags={},links={}}
    db.nextId=db.nextId+1
   end
  end
  persist()
 end
 readLegacy()
 local function findNote(id)
  for i,n in ipairs(db.notes) do if n.id==id then return n,i end end
 end
 local function editText(initial)
  local value=tostring(initial or "")
  while true do
   local w,h=UI.frame("TEXT NOTE","ENTER = NEW LINE | SAVE = FINISH")
   UI.label(2,4,"Write your note below. Use ENTER for a new line.",colors.cyan)
   local lines={}
   for line in (value.."\n"):gmatch("(.-)\n") do lines[#lines+1]=line end
   local visible=math.max(2,h-17)
   local first=math.max(1,#lines-visible+1)
   for i=first,#lines do
    local y=6+i-first
    UI.label(2,y,lines[i]=="" and " " or lines[i],colors.white)
   end
   local keys={"1234567890","qwertyuiop","asdfghjkl","zxcvbnm"}
   local buttons={}
   local top=math.max(7,h-11)
   for row,line in ipairs(keys) do
    local gap=1; local bw=math.max(1,math.floor((w-4-(#line-1)*gap)/#line))
    local total=#line*bw+(#line-1)*gap
    local x=math.max(2,math.floor((w-total)/2)+1)
    for i=1,#line do
     local ch=line:sub(i,i)
     buttons[#buttons+1]=UI.button(x+(i-1)*(bw+gap),top+row-1,bw,ch,"char:"..ch,colors.blue,1)
    end
   end
   local by=math.min(h-5,top+4)
   buttons[#buttons+1]=UI.button(2,by,8,"SPACE","space",colors.gray,1)
   buttons[#buttons+1]=UI.button(11,by,10,"BACKSPACE","delete",colors.orange,1)
   buttons[#buttons+1]=UI.button(22,by,8,"ENTER","newline",colors.teal,1)
   buttons[#buttons+1]=UI.button(2,h-2,12,"CANCEL","cancel",colors.gray,1)
   buttons[#buttons+1]=UI.button(math.max(16,w-13),h-2,12,"SAVE","save",colors.green,1)
   local a=UI.click(buttons)
   if a=="cancel" then return nil
   elseif a=="save" then return value
   elseif a=="space" then value=value.." "
   elseif a=="newline" then value=value.."\n"
   elseif a=="delete" then value=value:sub(1,-2)
   elseif type(a)=="string" and a:sub(1,5)=="char:" then value=value..a:sub(6) end
  end
 end
 local function drawMap(note)
  note.tags=note.tags or {}; note.links=note.links or {}
  local nextTagId=1
  for _,tag in ipairs(note.tags) do nextTagId=math.max(nextTagId,(tonumber(tag.id) or 0)+1) end
  local connect=false; local moving=nil; local selected=nil; local messageText="Tap a tag to select it."
  while true do
   local w,h=UI.frame(note.title,"MIND MAP")
   -- Draw simple orthogonal connections first, then draw the tag blocks over them.
   for _,link in ipairs(note.links) do
    local from,to
    for _,tag in ipairs(note.tags) do
     if tag.id==link.from then from=tag elseif tag.id==link.to then to=tag end
    end
    if from and to then
     local x1=from.x+math.floor(from.w/2); local y1=from.y
     local x2=to.x+math.floor(to.w/2); local y2=to.y
     local mid=math.floor((x1+x2)/2)
     if y1==y2 then
      for x=math.min(x1,x2),math.max(x1,x2) do term.setCursorPos(x,y1); term.setTextColor(colors.lightGray); write("-") end
     else
      for x=math.min(x1,mid),math.max(x1,mid) do term.setCursorPos(x,y1); term.setTextColor(colors.lightGray); write("-") end
      for y=math.min(y1,y2),math.max(y1,y2) do term.setCursorPos(mid,y); term.setTextColor(colors.lightGray); write("|") end
      for x=math.min(mid,x2),math.max(mid,x2) do term.setCursorPos(x,y2); term.setTextColor(colors.lightGray); write("-") end
     end
    end
   end
   local buttons={}
   for _,tag in ipairs(note.tags) do
    local color=tag.color or colors.lightBlue
    local label=tag.name or "Tag"
    buttons[#buttons+1]=UI.button(tag.x,tag.y,tag.w or 14,label,"tag:"..tag.id,selected==tag.id and colors.yellow or color,2)
    if tag.subtitle and tag.subtitle~="" then UI.label(tag.x,tag.y+2,tag.subtitle,colors.lightGray) end
   end
   UI.label(2,4,messageText,colors.cyan)
   if connect then UI.label(2,5,"CONNECT: select two tags",colors.yellow)
   elseif moving then UI.label(2,5,"MOVE: tap a destination on the canvas",colors.orange) end
   local by=h-4
   local bw=math.max(7,math.floor((w-6)/3))
   buttons[#buttons+1]=UI.button(2,by,bw,"ADD TAG","add",colors.green,1)
   buttons[#buttons+1]=UI.button(3+bw,by,bw,connect and "CANCEL" or "CONNECT","connect",connect and colors.orange or colors.teal,1)
   buttons[#buttons+1]=UI.button(4+2*bw,by,bw,"MOVE","move",colors.purple,1)
   buttons[#buttons+1]=UI.button(2,h-2,10,"DELETE","delete",colors.red,1)
   buttons[#buttons+1]=UI.button(math.max(13,w-11),h-2,10,"DONE","done",colors.gray,1)
   local e,a,b,c=os.pullEvent()
   if e=="monitor_touch" or e=="mouse_click" then
    local x,y=b,c
    local action=UI.hit(buttons,x,y)
    if action=="done" then return
    elseif action=="add" then
     local name=keyboard("Tag name","New tag")
     if name and name~="" then
      local subtitle=keyboard("Subtitle (optional)","")
      local palette={colors.pink,colors.lightBlue,colors.lightPurple,colors.lightGray,colors.lime,colors.yellow,colors.orange,colors.cyan,colors.magenta}
      local color=palette[math.random(1,#palette)]
      local tagW=math.max(10,math.min(16,#name+4))
      local nx=math.max(2,math.floor((w-tagW)/2))
      local ny=math.max(7,math.min(h-9,7+(#note.tags%math.max(1,math.floor((h-17)/3)))*3))
      note.tags[#note.tags+1]={id=nextTagId,name=name,subtitle=subtitle or "",x=nx,y=ny,w=tagW,color=color}; nextTagId=nextTagId+1
      persist(); messageText="Tag added."
     end
    elseif action=="connect" then connect=not connect; moving=nil; selected=nil; note.pendingLink=nil; messageText=connect and "Select the first tag, then the second." or "Connection mode cancelled."
    elseif action=="move" then
     if selected then moving=selected; connect=false; messageText="Tap the new position for the selected tag."
     else messageText="Select a tag first, then press MOVE." end
    elseif action=="delete" then
     if selected then
      for i,t in ipairs(note.tags) do if t.id==selected then table.remove(note.tags,i); break end end
      for i=#note.links,1,-1 do if note.links[i].from==selected or note.links[i].to==selected then table.remove(note.links,i) end end
      selected=nil; moving=nil; persist(); messageText="Tag deleted."
     else messageText="Select a tag first." end
    elseif type(action)=="string" and action:sub(1,4)=="tag:" then
     local id=tonumber(action:sub(5)); selected=id
     if moving then
      for _,tag in ipairs(note.tags) do if tag.id==moving then
       tag.x=math.max(2,math.min(w-(tag.w or 14),x-math.floor((tag.w or 14)/2)))
       tag.y=math.max(7,math.min(h-8,y))
       break
      end end
      moving=nil; persist(); messageText="Tag moved."
     elseif connect then
      if not note.pendingLink then note.pendingLink=id; messageText="First tag selected. Now select another."
      elseif note.pendingLink~=id then
       local duplicate=false
       for _,link in ipairs(note.links) do if (link.from==note.pendingLink and link.to==id) or (link.from==id and link.to==note.pendingLink) then duplicate=true end end
       if not duplicate then note.links[#note.links+1]={from=note.pendingLink,to=id}; persist() end
       note.pendingLink=nil; connect=false; messageText=duplicate and "Those tags are already connected." or "Tags connected."
      end
     else messageText="Selected: "..tostring((findNote(id) and "tag" or "tag"))..". Press MOVE or DELETE." end
    elseif moving and x>=2 and x<=w-2 and y>=6 and y<=h-5 then
     for _,tag in ipairs(note.tags) do if tag.id==moving then
      tag.x=math.max(2,math.min(w-(tag.w or 14),x-math.floor((tag.w or 14)/2)))
      tag.y=math.max(7,math.min(h-8,y))
      break
     end end
     moving=nil; persist(); messageText="Tag moved."
    end
   end
  end
 end
 local page=1
 while true do
  local w,h=UI.frame("NOTES","PERSONAL")
  local buttons={}
  UI.label(2,4,"Your notes are saved as separate cards.",colors.cyan)
  local per=math.max(1,math.min(6,math.floor((h-12)/2)))
  local pages=math.max(1,math.ceil(#db.notes/per)); page=math.max(1,math.min(page,pages))
  for i=(page-1)*per+1,math.min(#db.notes,page*per) do
   local note=db.notes[i]; local y=6+((i-1)%per)*2
   local kind=note.kind=="map" and "MIND MAP" or "TEXT"
   buttons[#buttons+1]=UI.button(2,y,math.max(12,w-18),note.title.."  ["..kind.."]","open:"..note.id,colors.blue,1)
  end
  UI.label(2,h-4,"PAGE "..page.."/"..pages.." | NOTES "..#db.notes,colors.lightGray)
  buttons[#buttons+1]=UI.button(math.max(2,w-12),4,10,"+ NEW","+new",colors.green,1)
  buttons[#buttons+1]=UI.button(2,h-2,8,"BACK","back",colors.gray,1)
  buttons[#buttons+1]=UI.button(math.max(11,w-18),h-2,7,"PREV","prev",colors.gray,1)
  buttons[#buttons+1]=UI.button(math.max(19,w-9),h-2,7,"NEXT","next",colors.gray,1)
  local a=UI.click(buttons)
  if a=="prev" then page=math.max(1,page-1)
  elseif a=="next" then page=math.min(pages,page+1)
  if a=="back" then return
  elseif a=="+new" then
   local title=keyboard("Note title","New note")
   if title and title~="" then
    local kind=UI.click({UI.button(2,7,math.max(12,w-4),"TEXT NOTE","text",colors.blue,2),UI.button(2,11,math.max(12,w-4),"MIND MAP","map",colors.purple,2),UI.button(2,h-2,10,"CANCEL","cancel",colors.gray,1)})
    if kind=="text" or kind=="map" then
     local note={id=db.nextId,title=title,kind=kind,body="",tags={},links={}}
     db.nextId=db.nextId+1; db.notes[#db.notes+1]=note; persist()
     if kind=="text" then local body=editText(""); if body~=nil then note.body=body; persist() else table.remove(db.notes,#db.notes); persist() end
     else drawMap(note) end
    end
   end
  elseif type(a)=="string" and a:sub(1,5)=="open:" then
   local id=tonumber(a:sub(6)); local note,index=findNote(id)
   if note then
    if note.kind=="map" then drawMap(note)
    else
     local body=editText(note.body)
     if body~=nil then note.body=body; persist() end
    end
   end
  end
 end
end
local function calculator()
 local current=""; local result="Use buttons to calculate."
 while true do
  local w,h=UI.frame("CALCULATOR","TOOLS")
  UI.label(2,4,"Expression: "..current,colors.cyan)
  UI.label(2,6,"Result: "..tostring(result),colors.lime)
  local keys={"7","8","9","/","4","5","6","*","1","2","3","-","0",".","=","+"}
  local buttons={}
  local bw=math.max(4,math.floor((w-6)/4))
  for i,k in ipairs(keys) do
   local col=(i-1)%4; local row=math.floor((i-1)/4)
   buttons[#buttons+1]=UI.button(2+col*(bw+1),8+row*2,bw,k,"key:"..k,k=="=" and colors.green or colors.blue,1)
  end
  buttons[#buttons+1]=UI.button(2,h-2,10,"CLEAR","clear",colors.red,1)
  buttons[#buttons+1]=UI.button(math.max(2,w-12),h-2,10,"BACK","back",colors.gray,1)
  local a=UI.click(buttons)
  if a=="back" then return elseif a=="clear" then current=""; result="Cleared."
  elseif type(a)=="string" and a:sub(1,4)=="key:" then
   local k=a:sub(5)
   if k=="=" then
    local x,op,y=current:match("^%s*(-?[%d%.]+)%s*([%+%-%*/])%s*(-?[%d%.]+)%s*$")
    x=tonumber(x); y=tonumber(y)
    if x and y then
     if op=="+" then result=x+y elseif op=="-" then result=x-y elseif op=="*" then result=x*y elseif y~=0 then result=x/y else result="Division by zero" end
    else result="Use: number operator number" end
   else current=current..k end
  end
 end
end
local function clockApp()
 while true do
  local w,h=UI.frame("CLOCK","SYSTEM")
  local t=os.time(); local hour=math.floor(t)%24; local minute=math.floor((t-math.floor(t))*60)
  UI.label(2,5,string.format("%02d:%02d",hour,minute),colors.cyan)
  UI.label(2,7,"Minecraft time: "..tostring(os.time("ingame")),colors.lightGray)
  UI.label(2,9,"Computer ID: "..os.getComputerID(),colors.gray)
  local a=UI.click({UI.button(2,h-2,12,"BACK","back",colors.gray,1)})
  if a=="back" then return end
 end
end
local function systemInfo()
 local w,h=UI.frame("SYSTEM INFORMATION","ABOUT")
 local lines={"Device: "..state.name,"Computer ID: "..os.getComputerID(),"Mode: SCREEN","Crystal OS: "..tostring(profile.version),"Monitor: "..tostring(monitorName),"Resolution: "..w.." x "..h,"Modem: "..tostring(modem),"Server ID: "..tostring(state.serverId),"Authorized: "..tostring(state.approved),"Credits: "..tostring(state.credits),"Free space: "..tostring(fs.getFreeSpace("/"))}
 for i,line in ipairs(lines) do if i<h-5 then UI.label(2,3+i,line) end end
 UI.click({UI.button(2,h-2,12,"BACK","back",colors.gray,1)})
end
local function networkApp()
 local w,h=UI.frame("NETWORK CENTER","CONNECTION")
 UI.label(2,4,"Modem: "..tostring(modem),colors.cyan)
 UI.label(2,5,"Server ID: "..tostring(state.serverId))
 UI.label(2,6,"Last status: "..tostring(lastStatus))
 UI.label(2,7,"Connection: "..(accessOK() and "ONLINE" or "OFFLINE"),accessOK() and colors.lime or colors.red)
 UI.label(2,8,"Authorized: "..tostring(state.approved))
 local a=UI.click({UI.button(2,10,20,"RECONNECT SERVER","reconnect",colors.teal,1),UI.button(2,h-2,12,"BACK","back",colors.gray,1)})
 if a=="reconnect" then state.serverId=nil; state.approved=false; state.blocked=true; lastStatus=0; modem=Net.open(); sendHello(); lastHello=os.clock(); save()
 elseif a=="back" then return end
end
local function settings()
 while true do
  local w,h=UI.frame("SETTINGS","SCREEN MODE")
  UI.label(2,4,"DEVICE",colors.cyan)
  UI.label(2,5,"Computer: "..state.name)
  UI.label(2,6,"Monitor: "..tostring(monitorName))
  UI.label(2,7,"Resolution: "..w.." x "..h)
  UI.label(2,8,"Access: "..(accessOK() and "AUTHORIZED" or "LOCKED"))
  UI.label(2,10,"VISUAL EXPERIENCE",colors.cyan)
  UI.label(2,11,"Advanced visuals are exclusive to Screen Mode.",colors.lightGray)
  UI.label(2,12,"Animations: "..tostring(visual.animation):upper(),colors.white)
  UI.label(2,13,"Theme: "..tostring(visual.theme):upper(),colors.white)
  UI.label(2,14,"Density: "..tostring(visual.density):upper(),colors.white)
  UI.label(2,15,"Windows: "..tostring(visual.windowMode):upper(),colors.white)
  local buttons={
   UI.button(2,math.max(17,h-7),math.min(19,w-3),"ANIMATION","animation",colors.purple,1),
   UI.button(22,math.max(17,h-7),math.min(16,w-23),"THEME","theme",colors.teal,1),
   UI.button(2,math.max(19,h-5),math.min(19,w-3),"DENSITY","density",colors.blue,1),
   UI.button(22,math.max(19,h-5),math.min(16,w-23),"WINDOW MODE","windows",colors.orange,1),
   UI.button(2,h-2,math.min(18,w-3),"CHANGE NAME","name",colors.blue,1),
   UI.button(math.max(21,w-22),h-2,math.min(20,w-23),"RECONNECT","reconnect",colors.teal,1)
  }
  local a=UI.click(buttons)
  if a=="back" then return
  elseif a=="animation" then
   local v={off="subtle",subtle="normal",normal="intense",intense="off"}; visual.animation=v[visual.animation] or "intense"; visual.enabled=visual.animation~="off"; saveVisual()
  elseif a=="theme" then
   local v={hybrid="industrial",industrial="violet",violet="emerald",emerald="hybrid"}; visual.theme=v[visual.theme] or "hybrid"; saveVisual()
  elseif a=="density" then
   local v={comfortable="compact",compact="spacious",spacious="comfortable"}; visual.density=v[visual.density] or "comfortable"; saveVisual()
  elseif a=="windows" then
   local v={hybrid="fullscreen",fullscreen="windowed",windowed="hybrid"}; visual.windowMode=v[visual.windowMode] or "hybrid"; saveVisual()
  elseif a=="name" then local name=keyboard("Computer name",state.name); if name and name~="" then state.name=name; save(); sendHello() end
  elseif a=="reconnect" then state.serverId=nil; state.approved=false; state.blocked=true; lastStatus=0; modem=Net.open(); sendHello() end
 end
end
local function notificationsApp()
 while true do
  local w,h=UI.frame("NOTIFICATIONS","SYSTEM")
  local per=math.max(1,math.floor((h-7)/2)); local page=1
  local pages=math.max(1,math.ceil(#notifications/per))
  UI.label(2,4,"Recent system messages: "..#notifications,colors.cyan)
  for i=math.max(1,#notifications-per+1),#notifications do
   local n=notifications[i]; local y=5+(i-math.max(1,#notifications-per+1))*2
   if y<h-3 then UI.label(2,y,n.title,colors.yellow); UI.label(2,y+1,n.message,colors.lightGray) end
  end
  local a=UI.click({UI.button(2,h-2,12,"CLEAR","clear",colors.orange,1),UI.button(math.max(2,w-12),h-2,10,"BACK","back",colors.gray,1)})
  if a=="back" then return elseif a=="clear" then notifications={} end
 end
end
local function appStore()
 if not accessOK() then message("APP STORE LOCKED",{"Connect and authorize this screen on the server first."}); return end
 if not state.serverId then message("STORE OFFLINE",{"No server is selected."}); return end
 Net.send(state.serverId,"app_list_request",{})
 local kind,data,err=waitNetwork(6)
 if kind~="app_catalog" then message("STORE UNAVAILABLE",{tostring((data and data.message) or err or "The server did not answer.")}); return end
 local catalog=type(data.apps)=="table" and data.apps or {}
 local page=1
 while true do
  local w,h=UI.frame("APP STORE","SERVER CATALOG")
  local per=math.max(1,math.min(5,math.floor((h-9)/2)))
  local pages=math.max(1,math.ceil(#catalog/per)); page=math.max(1,math.min(page,pages))
  UI.label(2,4,"Available applications: "..#catalog,colors.cyan)
  local buttons={}
  if #catalog==0 then UI.label(2,7,"The server has no published applications.",colors.orange) end
  for i=(page-1)*per+1,math.min(#catalog,page*per) do
   local item=catalog[i]; local y=6+((i-1)%per)*2
   UI.label(2,y,item.name.." v"..tostring(item.version),colors.white)
   buttons[#buttons+1]=UI.button(math.max(2,w-13),y,12,"DETAILS","detail:"..item.id,colors.blue,1)
  end
  UI.label(2,h-4,"PAGE "..page.."/"..pages,colors.gray)
  buttons[#buttons+1]=UI.button(2,h-2,8,"PREV","prev",colors.gray,1)
  buttons[#buttons+1]=UI.button(11,h-2,8,"NEXT","next",colors.gray,1)
  buttons[#buttons+1]=UI.button(math.max(2,w-12),h-2,10,"BACK","back",colors.gray,1)
  local a=UI.click(buttons)
  if a=="back" then return elseif a=="prev" then page=math.max(1,page-1) elseif a=="next" then page=math.min(pages,page+1)
  elseif type(a)=="string" and a:sub(1,7)=="detail:" then
   local item; for _,v in ipairs(catalog) do if v.id==a:sub(8) then item=v end end
   if item then
    local dw,dh=UI.frame(item.name,"APP DETAILS")
    UI.label(2,4,item.description or "No description.",colors.lightGray)
    UI.label(2,6,"Version: "..tostring(item.version),colors.cyan)
    local diskApp
    for _,side in ipairs(peripheral.getNames()) do
     if peripheral.getType(side)=="drive" then
      local ok,present=pcall(peripheral.call,side,"isDiskPresent")
      if ok and present then
       local mount=peripheral.call(side,"getMountPath")
       if mount and fs.exists(mount.."/crystal_app.dat") then
        local f=fs.open(mount.."/crystal_app.dat","r")
        if f then local good,obj=pcall(textutils.unserialize,f.readAll()); f.close(); if good and type(obj)=="table" and obj.id==item.id and type(obj.code)=="string" then diskApp=obj end end
       end
      end
     end
    end
    UI.label(2,8,diskApp and "Compatible app disk detected." or "Install requires its special app disk.",diskApp and colors.lime or colors.orange)
    local act=UI.click({UI.button(2,dh-5,16,"INSTALL","install",diskApp and colors.green or colors.gray,1),UI.button(math.max(20,dw-18),dh-5,16,"CONTACT OWNER","message",colors.teal,1),UI.button(2,dh-2,12,"BACK","back",colors.gray,1)})
    if act=="install" and diskApp then
     local base=fs.combine(INSTALLED,item.id); fs.makeDir(base)
     local f=fs.open(base.."/main.lua","w")
     if f then f.write(diskApp.code); f.close(); Store.save(base.."/app.dat",{id=item.id,name=diskApp.name or item.name,description=diskApp.description or item.description or "",version=diskApp.version or item.version or "1.0"}); notify("App Store",item.name.." installed."); message("APP INSTALLED",{item.name.." is ready in My Apps."})
     else message("INSTALL ERROR",{"Could not save the application."}) end
    elseif act=="message" then
     local msg=keyboard("Request app: "..item.name,"Please make this app available.")
     if msg and msg~="" then Net.send(state.serverId,"store_message",{app=item.name,text=msg}); message("REQUEST SENT",{"Your request was sent to the server owner."}) end
    end
   end
  end
 end
end
local function taskManager()
 local w,h=UI.frame("TASK MANAGER","SYSTEM")
 local lines={"Crystal OS desktop: running","Network service: running","Display service: running","File Manager: available","App Store: available"}
 for i,line in ipairs(lines) do if i<h-5 then UI.label(2,4+i,line) end end
 UI.click({UI.button(2,h-2,12,"BACK","back",colors.gray,1)})
end
local function installedApps()
 local out={}
 for _,id in ipairs(fs.list(INSTALLED)) do
  local base=fs.combine(INSTALLED,id)
  if fs.isDir(base) and fs.exists(base.."/app.dat") and fs.exists(base.."/main.lua") then
   local meta=Store.load(base.."/app.dat",{})
   out[#out+1]={id=id,name=meta.name or id}
  end
 end
 table.sort(out,function(a,b) return a.name:lower()<b.name:lower() end)
 return out
end
local function runInstalled(id)
 local runtimePath="/CrystalOS/client/runtime.lua"
 if not fs.exists(runtimePath) then message("APP RUNTIME MISSING",{"Update Crystal OS to install the app runtime."}); return end
 local Runtime=dofile(runtimePath)
 local base=fs.combine(INSTALLED,id); local f=fs.open(base.."/main.lua","r")
 if not f then message("APP ERROR",{"Application source not found."}); return end
 local source=f.readAll(); f.close()
 local ok,err=Runtime.run(source,id,UI,{serverId=state.serverId,name=state.name})
 if not ok then message("APP ERROR",{tostring(err)}) end
end
local function workspace()
 local apps={{"FILES","files",colors.blue},{"CALCULATOR","calc",colors.teal},{"NOTES","notes",colors.green},{"CLOCK","clock",colors.purple},{"SYSTEM INFO","info",colors.cyan},{"NETWORK","network",colors.orange},{"NOTIFICATIONS","alerts",colors.yellow},{"TASK MANAGER","tasks",colors.gray},{"SETTINGS","settings",colors.blue},{"APP STORE","store",colors.purple},{"MARKET","market",colors.green},{"SOCIAL","social",colors.pink},{"BANK","bank",colors.yellow},{"MY APPS","myapps",colors.green}}
 local page=1
 while true do
  local w,h=UI.frame("CRYSTAL WORKSPACE","ALL TOOLS")
  local tier=(w>=120 and h>=32) and 4 or ((w>=100 and h>=28) and 3 or ((w>=80 and h>=24) and 2 or 1))
  UI.setDisplayProfile(tier)
  local cols=tier>=4 and 5 or (tier>=3 and 4 or (tier>=2 and 3 or 2)); local rows=math.max(1,math.floor((h-8)/(tier>=2 and 4 or 3)))
  local per=cols*rows; local pages=math.max(1,math.ceil(#apps/per)); page=math.max(1,math.min(page,pages))
  UI.label(2,4,"One place for your system tools and applications.",colors.lightGray)
  local buttons={}
  for i=(page-1)*per+1,math.min(#apps,page*per) do
   local item=apps[i]; local n=i-(page-1)*per-1; local col=n%cols; local row=math.floor(n/cols)
   local bw=math.max(7,math.floor((w-4-(cols-1)*2)/cols))
   buttons[#buttons+1]=UI.button(2+col*(bw+2),6+row*(tier>=2 and 4 or 3),bw,item[1],item[2],item[3],2)
  end
  UI.label(2,h-4,"PAGE "..page.."/"..pages,colors.gray)
  buttons[#buttons+1]=UI.button(2,h-2,10,"PREVIOUS","prev",colors.gray,1)
  buttons[#buttons+1]=UI.button(13,h-2,10,"NEXT","next",colors.gray,1)
  buttons[#buttons+1]=UI.button(math.max(2,w-12),h-2,10,"DESKTOP","back",colors.gray,1)
  local a=UI.click(buttons)
  if a=="back" then return elseif a=="prev" then page=math.max(1,page-1) elseif a=="next" then page=math.min(pages,page+1)
  elseif a=="files" then fileBrowser()
  elseif a=="calc" then calculator()
  elseif a=="notes" then notesApp()
  elseif a=="clock" then clockApp()
  elseif a=="info" then systemInfo()
  elseif a=="network" then networkApp()
  elseif a=="alerts" then notificationsApp()
  elseif a=="tasks" then taskManager()
  elseif a=="settings" then settings()
  elseif a=="store" then appStore()
  elseif a=="market" and accessOK() then Market.run(UI,Net,state,keyboard)
  elseif a=="social" and accessOK() then Social.run(UI,Net,state,false,"screen_net_message")
   elseif a=="bank" and accessOK() then Bank.run(UI,Net,state,"screen_net_message",keyboard)
  elseif a=="myapps" then
   local list=installedApps(); local ap=1
   while true do
    local mw,mh=UI.frame("MY APPLICATIONS","INSTALLED")
    local per=math.max(1,math.min(5,math.floor((mh-8)/2)))
    local total=math.max(1,math.ceil(#list/per)); ap=math.max(1,math.min(ap,total))
    local mb={}; UI.label(2,4,"Installed apps: "..#list,colors.cyan)
    if #list==0 then UI.label(2,7,"No extra apps installed yet.",colors.orange) end
    for i=(ap-1)*per+1,math.min(#list,ap*per) do
     local item=list[i]; local y=6+((i-1)%per)*2
     UI.label(2,y,item.name)
     mb[#mb+1]=UI.button(math.max(2,mw-12),y,10,"OPEN","run:"..item.id,colors.blue,1)
    end
    mb[#mb+1]=UI.button(2,mh-2,8,"PREV","prev",colors.gray,1)
    mb[#mb+1]=UI.button(11,mh-2,8,"NEXT","next",colors.gray,1)
    mb[#mb+1]=UI.button(math.max(2,mw-12),mh-2,10,"BACK","back",colors.gray,1)
    local choice=UI.click(mb)
    if choice=="back" then break elseif choice=="prev" then ap=math.max(1,ap-1) elseif choice=="next" then ap=math.min(total,ap+1)
    elseif type(choice)=="string" and choice:sub(1,4)=="run:" then runInstalled(choice:sub(5)) end
   end
  end
 end
end
local function desktop()
 while true do
  if not monitorTerm then if not attachMonitor() then showWaiting(); os.pullEvent("peripheral"); attachMonitor() end end
  local function drawDesktop()
   local w,h=UI.frame("CRYSTAL OS","SCREEN MODE "..tostring(profile.version))
   local tier=(w>=120 and h>=32) and 4 or ((w>=100 and h>=28) and 3 or ((w>=80 and h>=24) and 2 or 1))
   UI.setDisplayProfile(tier)
   local large=tier>=2
   UI.label(2,4,state.name,colors.cyan)
   UI.label(2,5,(accessOK() and "ONLINE" or "LOCKED").." | CREDITS "..string.format("%.1f",state.credits),accessOK() and colors.lime or colors.red)
   UI.label(2,7,"Display: "..w.." x "..h.." | "..tostring(monitorName),colors.lightGray)
   if not accessOK() then UI.label(2,9,"Waiting for server authorization or credits.",colors.orange) end
   local buttons={}
   if large then
    local buttonW=15+(tier-2)*2
    buttons={
     UI.button(2,11,buttonW,"WORKSPACE","workspace",colors.blue,2),
     UI.button(buttonW+4,11,buttonW-1,"APP STORE","store",colors.purple,2),
     UI.button(2,16,buttonW,"NETWORK","network",colors.teal,2),
     UI.button(buttonW+4,16,buttonW-1,"POWER OFF","power",colors.red,2)
    }
    local px=buttonW*2+8; local pw=w-px-1
    Graphics.panel(px,4,pw,h-4,colors.gray,colors.lightBlue)
    Graphics.text(px+2,5,"SYSTEM OVERVIEW",colors.cyan,colors.gray,pw-4)
    Graphics.hline(px+2,6,pw-4,colors.blue)
    Graphics.text(px+2,8,"CONNECTION",colors.lightGray,colors.gray,12)
    Graphics.text(px+16,8,accessOK() and "ONLINE" or "LOCKED",accessOK() and colors.lime or colors.red,colors.gray,pw-18)
    Graphics.text(px+2,10,"SERVER ID",colors.lightGray,colors.gray,12)
    Graphics.text(px+16,10,tostring(state.serverId or "NOT CONNECTED"),colors.white,colors.gray,pw-18)
    Graphics.text(px+2,12,"CREDITS",colors.lightGray,colors.gray,12)
    Graphics.text(px+16,12,string.format("%.1f",state.credits),colors.yellow,colors.gray,pw-18)
    Graphics.hline(px+2,14,pw-4,colors.blue)
    Graphics.text(px+2,15,"DISPLAY ANALYTICS",colors.cyan,colors.gray,pw-4)
    local modeButtons={
     UI.button(px+pw-23,15,10,"DISK","chart_disk",visual.chartMode=="disk" and colors.green or colors.blue,2),
     UI.button(px+pw-11,15,10,"GRAPH","chart_graph",visual.chartMode=="graph" and colors.green or colors.blue,2)
    }
    for _,v in ipairs(modeButtons) do buttons[#buttons+1]=v end
    local capacity=math.min(100,math.floor((w*h)/(120*32)*100))
    if visual.chartMode=="graph" then
     local gh=math.max(4,math.min(7,h-20))
     Graphics.lineChart(px+2,19,pw-4,gh,os.clock()*1.6)
     Graphics.text(px+2,19+gh,"LIVE VISUAL PULSE",colors.lightGray,colors.gray,pw-4)
     Graphics.text(px+2,20+gh,"DISPLAY CAPACITY INDEX: "..capacity.."%",colors.lime,colors.gray,pw-4)
    else
     local radius=math.max(2,math.min(5,math.floor((h-22)/2),math.floor((pw-19)/4)))
     local cy=math.min(h-1-radius,25+radius)
     Graphics.pieChart(px+8,cy,radius,capacity,os.clock()*0.22)
     Graphics.text(px+17,cy-2,"DISPLAY CAPACITY",colors.cyan,colors.gray,pw-19)
     Graphics.text(px+17,cy,""..capacity.."%",colors.lime,colors.gray,pw-19)
     Graphics.text(px+17,cy+2,"RESOLUTION TIER "..tier.."/4",colors.lightGray,colors.gray,pw-19)
    end
    if tier>=4 and h>=36 then
     Graphics.text(px+2,h-2,"UPTIME "..string.format("%.0f",os.clock()).."s",colors.lightGray,colors.gray,pw-4)
    end
   else
    buttons={
     UI.button(2,11,math.min(20,w-3),"OPEN WORKSPACE","workspace",colors.blue,2),
     UI.button(math.max(2,w-20),11,18,"APP STORE","store",colors.purple,2),
     UI.button(2,14,math.min(20,w-3),"NETWORK","network",colors.teal,2),
     UI.button(math.max(2,w-20),14,18,"POWER OFF","power",colors.red,2)
    }
   end
   return buttons
  end
  local buttons=drawDesktop()
  local function redraw()
   local fresh=drawDesktop()
   for i=#buttons,1,-1 do buttons[i]=nil end
   for _,button in ipairs(fresh) do buttons[#buttons+1]=button end
  end
  local a=UI.click(buttons,visual.enabled and visual.animation~="off" and redraw or nil)
  if a=="display_event" then if not monitorName or not peripheral.isPresent(monitorName) then detachMonitor() end; if monitorTerm then attachMonitor() end
  elseif a=="reconnect" then state.serverId=nil; state.approved=false; state.blocked=true; lastStatus=0; modem=Net.open(); sendHello(); lastHello=os.clock(); save()
  elseif a=="chart_disk" then visual.chartMode="disk"; saveVisual(); redraw()
  elseif a=="chart_graph" then visual.chartMode="graph"; saveVisual(); redraw()
  elseif a=="workspace" and accessOK() then workspace()
  elseif a=="store" and accessOK() then appStore()
  elseif a=="network" then networkApp()
  elseif a=="power" then term.redirect(localTerm); os.shutdown() end
 end
end

showWaiting()
parallel.waitForAny(desktop,netLoop)
