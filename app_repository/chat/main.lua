-- Crystal Chat 1.0.0 - independent application
return function(crystal)
 local ui=crystal.ui; local colors=crystal.colors; local net=crystal.net
 local code=crystal.device.code or "PENDING"; local contacts={}; local messages={}; local lastError=nil
 local function request(kind,data,expected)
  local result,err=net.request(kind,data,expected,6)
  if not result then lastError=tostring(err or "Unknown network error"); return nil end
  lastError=nil; return result
 end
 local function sync()
  local r=request("standalone_chat_sync",{},"standalone_chat_history")
  if r then messages=r.messages or {}; code=r.code or code end
 end
 local function loadContacts()
  local r=request("standalone_chat_contacts",{},"standalone_chat_contacts_result")
  if r then contacts=r.contacts or {}; code=r.code or code end
 end
 local function showError()
  local message=tostring(lastError or "Unknown error")
  local w,h=ui.frame("CHAT ERROR","MESSAGE NOT SENT")
  local width=math.max(12,w-4); local lines={}
  for word in message:gmatch("%S+") do
   local n=#lines
   if n==0 or #lines[n]+#word+1>width then lines[#lines+1]=word
   else lines[n]=lines[n].." "..word end
  end
  local page=1; local per=math.max(1,h-8)
  while true do
   w,h=ui.frame("CHAT ERROR","MESSAGE NOT SENT")
   local pages=math.max(1,math.ceil(#lines/per)); page=math.min(page,pages)
   for i=(page-1)*per+1,math.min(#lines,page*per) do ui.label(2,4+i-(page-1)*per,lines[i],colors.red) end
   local buttons={}
   buttons[#buttons+1]=ui.button(2,h-2,10,"PREV","prev",colors.gray,1)
   buttons[#buttons+1]=ui.button(14,h-2,10,"NEXT","next",colors.blue,1)
   buttons[#buttons+1]=ui.button(math.max(2,w-12),h-2,10,"CLOSE","close",colors.gray,1)
   local a=ui.click(buttons)
   if a=="close" then return elseif a=="prev" then page=math.max(1,page-1) elseif a=="next" then page=math.min(pages,page+1) end
  end
 end
 local function conversation(target,name)
  while true do
   sync()
   local w,h=ui.frame("PRIVATE CHAT",name or target); local shown={}
   for _,m in ipairs(messages) do
    if (m.from==code and m.to==target) or (m.from==target and m.to==code) then shown[#shown+1]=m end
   end
   local room=math.max(1,h-10); local first=math.max(1,#shown-room+1)
   for i=first,#shown do
    local m=shown[i]; local own=m.from==code
    ui.label(2,4+i-first,(own and "YOU" or (m.fromName or target))..": "..tostring(m.text),own and colors.lime or colors.white)
   end
   local a=ui.click({
    ui.button(2,h-3,14,"SEND MESSAGE","send",colors.blue,2),
    ui.button(18,h-3,12,"REFRESH","refresh",colors.teal,2),
    ui.button(math.max(2,w-12),h-3,10,"BACK","back",colors.gray,2)
   })
   if a=="back" then return
   elseif a=="send" then
    local text=ui.ask("Write a message","")
    if text and text~="" then
     local sent=request("standalone_chat_send",{to=target,text=text},"standalone_chat_sent")
     if not sent then showError() else sync() end
    end
   end
  end
 end
 while true do
  loadContacts(); sync()
  local w,h=ui.frame("CRYSTAL CHAT","INDEPENDENT APP 1.0")
  ui.label(2,4,"YOUR CODE: "..tostring(code),colors.cyan)
  ui.label(2,5,"Separate app storage and messaging service.",colors.lightGray)
  local buttons={}; local y=7
  for _,c in ipairs(contacts) do
   if y<h-5 then
    ui.label(2,y,tostring(c.name).." ["..tostring(c.code).."]",colors.white)
    buttons[#buttons+1]=ui.button(math.max(2,w-12),y,10,"OPEN","open:"..c.code,colors.blue,1)
    y=y+2
   end
  end
  buttons[#buttons+1]=ui.button(2,h-3,16,"NEW CHAT","new",colors.green,2)
  buttons[#buttons+1]=ui.button(20,h-3,14,"REFRESH","refresh",colors.teal,2)
  buttons[#buttons+1]=ui.button(math.max(2,w-12),h-3,10,"EXIT","exit",colors.gray,2)
  local a=ui.click(buttons)
  if a=="exit" then return
  elseif a=="refresh" then loadContacts(); sync()
  elseif a=="new" then
   local target=ui.ask("Contact code (ABC-DE-123)","")
   if target and target~="" then
    target=target:upper(); local found=nil
    for _,c in ipairs(contacts) do if c.code==target then found=c end end
    if not found then
     local r=request("standalone_chat_contacts",{},"standalone_chat_contacts_result")
     if r then for _,c in ipairs(r.contacts or {}) do if c.code==target then found=c end end end
    end
    if found then conversation(found.code,found.name) else lastError="Contact is offline or the code is invalid."; showError() end
   end
  elseif type(a)=="string" and a:match("^open:") then
   local target=a:sub(6); local name=target
   for _,c in ipairs(contacts) do if c.code==target then name=c.name end end
   conversation(target,name)
  end
 end
end
