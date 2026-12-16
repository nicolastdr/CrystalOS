local UI=dofile("/CrystalOS/common/ui.lua")
local Net=dofile("/CrystalOS/common/network.lua")
local Store=dofile("/CrystalOS/common/storage.lua")

local function run(state,waitMessage)
 local contacts=state.contacts or {}; state.contacts=contacts
 local groups=state.chatGroups or {}; state.chatGroups=groups
 local messages=state.chatMessages or {}; state.chatMessages=messages
 local stickers=state.stickers or {}; state.stickers=stickers
 local function save() Store.save("/CrystalOS/client.dat",state) end
 local function addMessage(m)
  if type(m)~="table" then return end
  local mid=tostring(m.mid or "")
  if mid~="" then
   for _,old in ipairs(messages) do if tostring(old.mid or "")==mid then return end end
  end
  messages[#messages+1]=m
  while #messages>500 do table.remove(messages,1) end
  state.chatMessages=messages; save()
 end
 local function mergeHistory(d)
  for _,m in ipairs(d.messages or {}) do addMessage(m) end
  for id,g in pairs(d.groups or {}) do groups[id]=g end
  state.chatGroups=groups
  if d.code then state.code=d.code end
  save()
 end
 local function handle(kind,d)
  if kind=="chat_message" then addMessage(d)
  elseif kind=="chat_history" then mergeHistory(d)
  elseif kind=="chat_groups" then
   for id,g in pairs(d.groups or {}) do groups[id]=g end
   state.chatGroups=groups; save()
  elseif kind=="chat_contacts" then state.chatOnlineContacts=d.contacts or {}
  elseif kind=="chat_error" then state.chatLastError=tostring(d.message or "Chat error"); save()
  end
 end
 local function waitFor(expected,timeout)
  local deadline=os.clock()+(timeout or 5)
  while os.clock()<deadline do
   local kind,d,err=waitMessage(math.max(0.2,deadline-os.clock()))
   if kind then
    handle(kind,d or {})
    if kind==expected then return d end
    if kind=="chat_error" then return nil,d.message end
   elseif err=="timeout" then break end
  end
  return nil,"Server did not answer."
 end
 local function refresh()
  if not state.serverId then return false end
  Net.send(state.serverId,"chat_sync",{})
  local d,err=waitFor("chat_history",4)
  return d~=nil,err
 end
 local function pollClick(buttons)
  local timer=os.startTimer(1)
  while true do
   local e,a,b,c=os.pullEventRaw()
   if e=="crystal_app_message" then
    handle(a,b or {})
    return "refresh"
   elseif e=="timer" and a==timer then
    return "refresh"
   elseif e=="mouse_click" or e=="monitor_touch" then
    local action=UI.hit(buttons,b,c)
    if action~=nil then return action end
   end
  end
 end
 local function onlineContacts()
  Net.send(state.serverId,"chat_contacts_request",{})
  local d,err=waitFor("chat_contacts",5)
  if not d then UI.frame("CONTACTS UNAVAILABLE",tostring(err)); sleep(1); return {} end
  return d.contacts or {}
 end
 local function addContact()
  if not state.serverId then return end
  local list=onlineContacts()
  if #list==0 then UI.frame("NO CLIENTS ONLINE","No other authorized client computers are online."); sleep(1); return end
  local page=1
  while true do
   local w,h=UI.frame("ADD CONTACT","ONLINE CLIENT COMPUTERS")
   local per=math.max(1,math.floor((h-9)/2))
   local pages=math.max(1,math.ceil(#list/per)); page=math.max(1,math.min(page,pages))
   local buttons={}
   for i=(page-1)*per+1,math.min(#list,page*per) do
    local v=list[i]; local y=4+(i-(page-1)*per)*2
    UI.label(2,y,tostring(v.name),colors.white)
    UI.label(2,y+1,tostring(v.code or ""),colors.lightGray)
    buttons[#buttons+1]=UI.button(math.max(2,w-12),y,10,"ADD","add:"..i,colors.green,1)
   end
   UI.label(2,h-4,"PAGE "..page.."/"..pages.."  ONLINE "..#list,colors.gray)
   buttons[#buttons+1]=UI.button(2,h-2,9,"PREV","prev",colors.gray,1)
   buttons[#buttons+1]=UI.button(13,h-2,9,"NEXT","next",colors.gray,1)
   buttons[#buttons+1]=UI.button(math.max(2,w-12),h-2,10,"CANCEL","cancel",colors.gray,1)
   local a=UI.click(buttons)
   if a=="cancel" then return
   elseif a=="prev" then page=math.max(1,page-1)
   elseif a=="next" then page=math.min(pages,page+1)
   elseif type(a)=="string" and a:match("^add:") then
    local v=list[tonumber(a:sub(5))]
    if v then
     local exists=false
     for _,old in ipairs(contacts) do if old.code==v.code then exists=true end end
     if not exists then contacts[#contacts+1]={name=v.name,code=v.code,id=v.id}; save() end
     UI.frame(exists and "ALREADY ADDED" or "CONTACT ADDED",v.name); sleep(0.8); return
    end
   end
  end
 end
 local function stickerEditor()
  local w,h=UI.frame("CREATE STICKER","CHOOSE A COLOR")
  local palette={{"WHITE",colors.white},{"RED",colors.red},{"ORANGE",colors.orange},{"YELLOW",colors.yellow},{"GREEN",colors.green},{"BLUE",colors.blue},{"PURPLE",colors.purple},{"PINK",colors.pink}}
  local buttons={}
  for i,p in ipairs(palette) do
   local x=2+((i-1)%2)*math.max(12,math.floor((w-4)/2))
   local y=4+math.floor((i-1)/2)*2
   buttons[#buttons+1]=UI.button(x,y,math.max(10,math.floor((w-5)/2)),p[1],"color:"..p[2],p[2],1)
  end
  buttons[#buttons+1]=UI.button(2,h-2,12,"CANCEL","cancel",colors.gray,1)
  local a=UI.click(buttons)
  if not a or a=="cancel" then return end
  local color=tonumber(a:match("color:(%d+)")); if not color then return end
  local label=UI.ask("Sticker text","HELLO")
  if not label or label=="" then return end
  stickers[#stickers+1]={text=tostring(label):sub(1,18),color=color}
  state.stickers=stickers; save()
 end
 local function sendMessage(target,isGroup,text,sticker)
  Net.send(state.serverId,"chat_send",{to=isGroup and nil or target,group=isGroup and target or nil,text=text,sticker=sticker})
  local d,err=waitFor("chat_ack",5)
  if not d then UI.frame("MESSAGE NOT SENT",tostring(err or state.chatLastError or "No confirmation from server.")); sleep(1.2); return false end
  refresh()
  return true
 end
 local function openChat(target,isGroup,title)
  refresh()
  while true do
   local w,h=UI.frame(isGroup and "GROUP CHAT" or "PRIVATE CHAT",title or target)
   local visible={}
   for _,m in ipairs(messages) do
    local match
    if isGroup then match=m.group==target
    else match=not m.group and (m.from==target or m.to==target or (m.from==state.code and m.to==target) or (m.to==state.code and m.from==target)) end
    if match then visible[#visible+1]=m end
   end
   local room=math.max(1,h-10); local first=math.max(1,#visible-room+1)
   for i=first,#visible do
    local m=visible[i]
    local own=m.from==state.code
    local body=m.sticker and ("[STICKER] "..tostring(m.sticker.text or "")) or tostring(m.text or "")
    UI.label(2,4+(i-first),tostring(own and "YOU" or (m.name or m.from))..": "..body,m.sticker and m.sticker.color or (own and colors.lime or colors.white))
   end
   local buttons={
    UI.button(2,h-3,12,"MESSAGE","send",colors.blue,1),
    UI.button(16,h-3,12,"STICKER","sticker",colors.purple,1),
    UI.button(math.max(2,w-12),h-3,10,"BACK","back",colors.gray,1)
   }
   local a=pollClick(buttons)
   if a=="back" then return
   elseif a=="send" then
    local txt=UI.ask("Message","")
    if txt and txt~="" then sendMessage(target,isGroup,txt,nil) end
   elseif a=="sticker" then
    if #stickers==0 then stickerEditor() else
     local sw,sh=UI.frame("MY STICKERS","SELECT OR CREATE")
     local opts={}
     for i,v in ipairs(stickers) do
      local y=3+i
      if y<sh-3 then UI.label(2,y,v.text,v.color); opts[#opts+1]=UI.button(math.max(2,sw-12),y,10,"SEND","st:"..i,v.color,1) end
     end
     opts[#opts+1]=UI.button(2,sh-2,12,"CREATE","create",colors.green,1)
     opts[#opts+1]=UI.button(math.max(2,sw-12),sh-2,10,"BACK","back",colors.gray,1)
     local pick=UI.click(opts)
     if pick=="create" then stickerEditor()
     elseif type(pick)=="string" and pick:match("^st:") then
      local st=stickers[tonumber(pick:sub(4))]
      if st then sendMessage(target,isGroup,nil,st) end
     end
    end
   end
  end
 end
 while true do
  refresh()
  local w,h=UI.frame("CRYSTAL CHAT","CODE "..tostring(state.code or "PENDING"))
  local buttons={
   UI.button(2,5,math.max(12,w-3),"ADD CONTACT","contact",colors.blue,2),
   UI.button(2,8,math.max(12,w-3),"CREATE GROUP","group",colors.purple,2),
   UI.button(2,11,math.max(12,w-3),"MY STICKERS","stickers",colors.orange,2),
   UI.button(2,h-2,12,"CLOSE","close",colors.gray,1)
  }
  local y=14
  for i,c in ipairs(contacts) do
   if y<h-4 then
    UI.label(2,y,tostring(c.name),colors.white)
    buttons[#buttons+1]=UI.button(math.max(2,w-12),y,10,"OPEN","contact:"..i,colors.teal,1)
    y=y+2
   end
  end
  for id,g in pairs(groups) do
   if y<h-4 then
    UI.label(2,y,"# "..tostring(g.name),colors.yellow)
    buttons[#buttons+1]=UI.button(math.max(2,w-12),y,10,"OPEN","group:"..id,colors.purple,1)
    y=y+2
   end
  end
  local a=pollClick(buttons)
  if a=="close" then save(); return
  elseif a=="contact" then addContact()
  elseif a=="group" then
   local name=UI.ask("Group name","My group")
   if name and name~="" then
    local raw=UI.ask("Member codes (comma separated)","")
    local members={}
    for code in tostring(raw or ""):gmatch("[A-Z][A-Z][A-Z]%-%w%w%-%d%d%d") do members[#members+1]=code end
    Net.send(state.serverId,"chat_group_create",{name=name,members=members})
    local d,err=waitFor("chat_groups",5)
    if not d then UI.frame("GROUP NOT CREATED",tostring(err)); sleep(1) end
   end
  elseif a=="stickers" then stickerEditor()
  elseif type(a)=="string" and a:match("^contact:") then
   local c=contacts[tonumber(a:sub(9))]
   if c then openChat(c.code,false,c.name) end
  elseif type(a)=="string" and a:match("^group:") then
   local id=a:sub(7); openChat(id,true,groups[id] and groups[id].name or id)
  end
 end
end
return {run=run}
