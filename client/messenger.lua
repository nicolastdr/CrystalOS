local UI=dofile("/CrystalOS/common/ui.lua")
local Net=dofile("/CrystalOS/common/network.lua")
local function run(state,waitMessage)
 local contacts=state.contacts or {}; state.contacts=contacts
 local groups=state.chatGroups or {}; state.chatGroups=groups
 local messages=state.chatMessages or {}; state.chatMessages=messages
 local stickers=state.stickers or {}; state.stickers=stickers
 local function save() local Store=dofile("/CrystalOS/common/storage.lua"); Store.save("/CrystalOS/client.dat",state) end
 local function appendMessage(m)
  if type(m)~="table" then return end
  if m.mid then
   for _,old in ipairs(messages) do if old.mid==m.mid then return end end
  else
   for _,old in ipairs(messages) do
    if old.from==m.from and old.to==m.to and old.text==m.text and old.stamp==m.stamp then return end
   end
  end
  messages[#messages+1]=m; state.chatMessages=messages; save()
 end
 local function sync()
  if not state.serverId then return end
  Net.send(state.serverId,"chat_sync",{})
  local deadline=os.clock()+2.5
  while os.clock()<deadline do
   local k,d=waitMessage(math.max(0.2,deadline-os.clock()))
   if k=="chat_history" then
    for _,m in ipairs(d.messages or {}) do appendMessage(m) end
    groups=d.groups or groups; state.chatGroups=groups
    state.code=d.code or state.code; save()
   elseif k=="chat_message" then appendMessage(d)
   elseif k=="chat_groups" then groups=d.groups or groups; state.chatGroups=groups; save()
   elseif k=="chat_error" then UI.frame("MESSAGE ERROR",tostring(d.message or "Could not send message.")); sleep(1)
   elseif not k then break end
  end
 end
 local function stickerEditor()
  local w,h=UI.frame("STICKER CREATOR","CUSTOM")
  UI.label(2,4,"Choose a background color",colors.cyan)
  local palette={{"WHITE",colors.white},{"RED",colors.red},{"ORANGE",colors.orange},{"YELLOW",colors.yellow},{"GREEN",colors.green},{"BLUE",colors.blue},{"PURPLE",colors.purple},{"PINK",colors.pink}}
  local b={}
  for i,p in ipairs(palette) do
   local x=2+((i-1)%2)*math.max(12,math.floor((w-4)/2)); local y=6+math.floor((i-1)/2)*2
   b[#b+1]=UI.button(x,y,math.max(10,math.floor((w-5)/2)),p[1],"c:"..p[2],p[2],1)
  end
  b[#b+1]=UI.button(2,h-2,12,"BACK","back",colors.gray,1)
  local a=UI.click(b); if not a or a=="back" then return end
  local color=tonumber(a:match("c:(%d+)")); if not color then return end
  local label=UI.ask("Sticker text","HELLO"); if not label or label=="" then return end
  stickers[#stickers+1]={text=tostring(label):sub(1,18),color=color}; save()
  UI.frame("STICKER SAVED","READY"); sleep(0.7)
 end
 local function showChat(target,group)
  sync()
  while true do
   sync()
   local w,h=UI.frame(group and "GROUP CHAT" or "CHAT",target)
   local visible={}
   for _,m in ipairs(messages) do
    local match=group and m.group==target or (not group and not m.group and (m.from==target or m.to==target))
    if match then visible[#visible+1]=m end
   end
   local start=math.max(1,#visible-math.max(1,h-10)+1)
   for i=start,#visible do
    local m=visible[i]; local txt=(m.name or m.from)..": "..tostring(m.text or (m.sticker and m.sticker.text and "[STICKER] "..m.sticker.text) or "[STICKER]")
    UI.label(2,4+(i-start),txt,m.sticker and m.sticker.color or (m.from==state.code and colors.lime or colors.white))
   end
   local b={
    UI.button(2,h-3,12,"MESSAGE","send",colors.blue,1),
    UI.button(16,h-3,12,"STICKER","sticker",colors.purple,1),
    UI.button(math.max(2,w-12),h-3,10,"BACK","back",colors.gray,1)
   }
   local a=UI.click(b)
   if a=="back" then return
   elseif a=="send" then
    local txt=UI.ask("Write message",""); if txt and txt~="" then
     Net.send(state.serverId,"chat_send",{to=target,text=txt,group=group and target or nil})
     sync()
    end
   elseif a=="sticker" then
    if #stickers==0 then stickerEditor() else
     local sw,sh=UI.frame("MY STICKERS","SELECT")
     local opts={}
     for i,v in ipairs(stickers) do UI.label(2,3+i,v.text,v.color); opts[#opts+1]=UI.button(math.max(2,sw-13),3+i,11,"SEND","s:"..i,v.color,1) end
     opts[#opts+1]=UI.button(2,sh-2,12,"CREATE","create",colors.green,1)
     opts[#opts+1]=UI.button(math.max(2,sw-13),sh-2,11,"BACK","back",colors.gray,1)
     local pick=UI.click(opts)
     if pick=="create" then stickerEditor()
     elseif type(pick)=="string" and pick:match("^s:") then
      local st=stickers[tonumber(pick:sub(3))]
      if st then Net.send(state.serverId,"chat_send",{to=target,group=group and target or nil,sticker=st}); sync() end
     end
    end
   end
  end
 end
 while true do
  sync()
  local w,h=UI.frame("CRYSTAL CHAT","YOUR CODE: "..tostring(state.code or "WAITING"))
  local b={
   UI.button(2,5,math.max(12,w-3),"NEW CONTACT","contact",colors.blue,2),
   UI.button(2,8,math.max(12,w-3),"CREATE GROUP","group",colors.purple,2),
   UI.button(2,11,math.max(12,w-3),"MY STICKERS","stickers",colors.orange,2),
   UI.button(2,h-2,12,"CLOSE","close",colors.gray,1)
  }
  local y=14
  for i,c in ipairs(contacts) do
   if y<h-4 then UI.label(2,y,c.name.."  "..c.code,colors.white); b[#b+1]=UI.button(math.max(2,w-12),y,11,"OPEN","chat:"..i,colors.teal,1); y=y+2 end
  end
  for id,g in pairs(groups) do
   if y<h-4 then UI.label(2,y,"# "..g.name,colors.yellow); b[#b+1]=UI.button(math.max(2,w-12),y,11,"OPEN","groupchat:"..id,colors.purple,1); y=y+2 end
  end
  local a=UI.click(b)
  if a=="close" then save(); return
  elseif a=="contact" then
   if not state.serverId then UI.frame("SERVER OFFLINE","Connect to the server first."); sleep(1)
   else
    Net.send(state.serverId,"chat_contacts_request",{})
    local k,d=waitMessage(5)
    if k~="chat_contacts" then UI.frame("CONTACT LIST UNAVAILABLE","The server did not return its online computers."); sleep(1)
    elseif #(d.contacts or {})==0 then UI.frame("NO CONTACTS ONLINE","No other client computers are online."); sleep(1)
    else
     local list=d.contacts; local page=1
     while true do
      local cw,ch=UI.frame("ONLINE COMPUTERS","SELECT A CONTACT")
      local per=math.max(1,math.floor((ch-9)/2)); local pages=math.max(1,math.ceil(#list/per))
      page=math.max(1,math.min(page,pages))
      local buttons={}
      for i=(page-1)*per+1,math.min(#list,page*per) do
       local v=list[i]; local y=4+(i-(page-1)*per-1)*2
       UI.label(2,y,tostring(v.name),colors.white)
       UI.label(2,y+1,tostring(v.code or ""),colors.lightGray)
       buttons[#buttons+1]=UI.button(math.max(2,cw-13),y,11,"ADD","pick:"..i,colors.green,1)
      end
      UI.label(2,ch-4,"PAGE "..page.."/"..pages.."  ONLINE: "..#list,colors.gray)
      buttons[#buttons+1]=UI.button(2,ch-2,10,"PREV","prev",colors.gray,1)
      buttons[#buttons+1]=UI.button(14,ch-2,10,"NEXT","next",colors.gray,1)
      buttons[#buttons+1]=UI.button(math.max(2,cw-12),ch-2,10,"CANCEL","cancel",colors.gray,1)
      local pick=UI.click(buttons)
      if pick=="cancel" then break
      elseif pick=="prev" then page=math.max(1,page-1)
      elseif pick=="next" then page=math.min(pages,page+1)
      elseif type(pick)=="string" and pick:match("^pick:") then
       local v=list[tonumber(pick:sub(6))]
       if v then
        local exists=false
        for _,old in ipairs(contacts) do if old.code==v.code then exists=true end end
        if not exists then contacts[#contacts+1]={name=v.name,code=v.code,id=v.id}; save(); UI.frame("CONTACT ADDED",v.name.." is now in your contacts."); sleep(0.8)
        else UI.frame("ALREADY ADDED","This computer is already a contact."); sleep(0.8) end
        break
       end
      end
     end
    end
   end
  elseif a=="group" then
   local name=UI.ask("Group name","My group"); local raw=UI.ask("Member codes separated by commas","ABC-DE-123")
   local members={}; if raw then for code in raw:gmatch("[A-Z][A-Z][A-Z]%-%w%w%-%d%d%d") do members[#members+1]=code end end
   if name and #members>0 then
    Net.send(state.serverId,"chat_group_create",{name=name,members=members})
    local k,d=waitMessage(4); if k=="chat_groups" then groups=d.groups or groups; save() end
   end
  elseif a=="stickers" then stickerEditor()
  elseif type(a)=="string" and a:match("^chat:") then
   local c=contacts[tonumber(a:sub(6))]; if c then showChat(c.code,false) end
  elseif type(a)=="string" and a:match("^groupchat:") then showChat(a:sub(11),true) end
 end
end
return {run=run}
