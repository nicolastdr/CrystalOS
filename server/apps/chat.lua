-- Crystal Chat app backend. Independent storage and message protocol.
local Store=dofile("/CrystalOS/common/storage.lua")
local path="/CrystalOS/chat_app.dat"
local db=Store.load(path,{users={},nextId=0})
db.users=db.users or {}; db.nextId=tonumber(db.nextId) or 0
local function copy(v)
 if type(v)~="table" then return v end
 local out={}; for k,x in pairs(v) do out[copy(k)]=copy(x) end; return out
end
local function save()
 local ok,err=pcall(Store.save,path,db)
 if not ok then return false,tostring(err) end
 return true
end
local function handle(id,kind,data,ctx)
 if not kind:match("^standalone_chat_") then return false end
 local function send(target,k,p) ctx.send(target,k,p or {}) end
 if not ctx.authorized(id) then send(id,"standalone_chat_error",{message="Access denied. Authorize this computer and add credits on the server."}); return true end
 local sender=ctx.findDevice(id); local code=sender and ctx.ensureCode(sender)
 if not code then send(id,"standalone_chat_error",{message="This computer has no chat identity yet."}); return true end
 local function user(c)
  db.users[c]=db.users[c] or {messages={}}
  db.users[c].messages=db.users[c].messages or {}
  return db.users[c]
 end
 if kind=="standalone_chat_contacts" then
  local contacts={}
  for _,d in ipairs(ctx.devices()) do
   if d.id~=id and d.approved==true and (tonumber(d.credits) or 0)>0 and d.deviceType~="server" and d.role~="server" and ctx.isOnline(d.id) then
    contacts[#contacts+1]={name=tostring(d.name or ("Computer "..d.id)),code=ctx.ensureCode(d)}
   end
  end
  table.sort(contacts,function(a,b) return a.name:lower()<b.name:lower() end)
  send(id,"standalone_chat_contacts_result",{contacts=contacts,code=code})
 elseif kind=="standalone_chat_sync" then
  send(id,"standalone_chat_history",{messages=user(code).messages,code=code})
 elseif kind=="standalone_chat_send" then
  local target=tostring(data.to or ""); local recipient=ctx.findCode(target)
  if not recipient or recipient.approved~=true or (tonumber(recipient.credits) or 0)<=0 then send(id,"standalone_chat_error",{message="Contact not found, not authorized, or out of credits."}); return true end
  if target==code then send(id,"standalone_chat_error",{message="You cannot send a message to yourself."}); return true end
  local body=tostring(data.text or ""):sub(1,300)
  if body=="" then send(id,"standalone_chat_error",{message="The message is empty."}); return true end
  db.nextId=db.nextId+1
  local message={id=tostring(db.nextId).."-"..tostring(os.epoch("utc")),from=code,fromName=tostring(sender.name or "Computer"),to=target,text=body,stamp=os.epoch("utc")}
  local a=user(code); local b=user(target)
  a.messages[#a.messages+1]=copy(message); b.messages[#b.messages+1]=copy(message)
  while #a.messages>300 do table.remove(a.messages,1) end
  while #b.messages>300 do table.remove(b.messages,1) end
  local ok,err=save()
  if not ok then
   table.remove(a.messages); table.remove(b.messages)
   send(id,"standalone_chat_error",{message="Could not save the message: "..err})
   return true
  end
  send(id,"standalone_chat_sent",{id=message.id})
  if ctx.isOnline(recipient.id) then send(recipient.id,"standalone_chat_push",message) end
 else
  send(id,"standalone_chat_error",{message="Unknown chat request: "..tostring(kind)})
 end
 return true
end
return {handle=handle}
