local UI=dofile("/CrystalOS/common/ui.lua")
pcall(function() dofile("/CrystalOS/common/audio.lua").system("boot") end)
local Store=dofile("/CrystalOS/common/storage.lua")
local BankService=dofile("/CrystalOS/server/apps/bank.lua")
local Net=dofile("/CrystalOS/common/network.lua")
local db=Store.load("/CrystalOS/server.dat",{devices={},billing={mode="time",timeRate=1,usageRate=1,planCredits=100,planPeriod="daily"}})
db.devices=db.devices or {}; db.billing=db.billing or {}
BankService.ensure(db)
local defaults={mode="time",timeRate=1,usageRate=1,planCredits=100,planPeriod="daily"}
for k,v in pairs(defaults) do if db.billing[k]==nil then db.billing[k]=v end end
local modem=Net.open(); local online={}; local idle={}; local screen="home"; local selected=nil; local selectedAccount=nil; local page=1
local APPROOT="/CrystalOS/app_repository"
local transfers={}
local save,find
db.ownerMessages=db.ownerMessages or {}
db.groups=db.groups or {}
db.codes=db.codes or {}; db.nextMessageId=tonumber(db.nextMessageId) or 0
db.economy=type(db.economy)=="table" and db.economy or {listings={},transactions={},vault=0,nextListing=0}
db.economy.listings=db.economy.listings or {}; db.economy.transactions=db.economy.transactions or {}; db.economy.vault=tonumber(db.economy.vault) or 0; db.economy.nextListing=tonumber(db.economy.nextListing) or 0
for _,device in ipairs(db.devices) do device.wallet=tonumber(device.wallet) or 0 end

-- ComputerCraft's serializer cannot safely serialize shared table references.
-- Copy persisted chat messages so each device owns an independent message tree.
local function copyTable(value)
 if type(value)~="table" then return value end
 local out={}
 for k,v in pairs(value) do out[copyTable(k)]=copyTable(v) end
 return out
end
for _,device in ipairs(db.devices) do
 if type(device.messages)=="table" then
  for i,message in ipairs(device.messages) do device.messages[i]=copyTable(message) end
 end
end
fs.makeDir(APPROOT)
local function safeId(s) return type(s)=="string" and s:match("^[a-z0-9%-]+$") and #s<=24 end
local function readApp(id)
 if not safeId(id) then return nil end
 local base=fs.combine(APPROOT,id)
 if not fs.exists(base.."/app.dat") or not fs.exists(base.."/main.lua") then return nil end
 local meta=Store.load(base.."/app.dat",nil)
 if type(meta)~="table" then return nil end
 local h=fs.open(base.."/main.lua","r"); if not h then return nil end
 local code=h.readAll(); h.close()
 return {id=id,name=meta.name or id,description=meta.description or "",version=meta.version or "1.0",code=code}
end
local function listApps()
 local out={}
 for _,id in ipairs(fs.list(APPROOT)) do local a=readApp(id); if a then a.code=nil; out[#out+1]=a end end
 table.sort(out,function(a,b) return a.name:lower()<b.name:lower() end)
 return out
end
local function createApp()
 local name=UI.ask("Application name","My App")
 if not name or name=="" then return end
 local id=name:lower():gsub("[^a-z0-9]+","-"):gsub("^-",""):gsub("-$","")
 if not safeId(id) then UI.frame("INVALID APP NAME","ERROR"); sleep(1); return end
 local base=fs.combine(APPROOT,id)
 if fs.exists(base) then UI.frame("APP ALREADY EXISTS","ERROR"); sleep(1); return end
 fs.makeDir(base)
 Store.save(base.."/app.dat",{id=id,name=name,description="Crystal OS application",version="1.0"})
 local template=[[
-- Crystal OS App API v1
-- Use the crystal.ui functions to create screens and buttons.
return function(crystal)
 while true do
  local w,h=crystal.ui.frame("MY APP","APP")
  crystal.ui.label(2,4,"Hello from your app!",crystal.colors.cyan)
  local b=crystal.ui.button(2,h-2,14,"CLOSE","close",crystal.colors.gray,2)
  if crystal.ui.click({b})=="close" then return end
 end
end
]]
 local h=fs.open(base.."/main.lua","w"); h.write(template); h.close()
 shell.run("edit",base.."/main.lua")
 UI.frame("APP CREATED","SUCCESS")
 UI.label(2,5,"Saved in the server app library.",colors.lime)
 sleep(1.2)
end
local function sendNextAppLine(id)
 local t=transfers[id]
 if not t then return end
 if t.index>#t.lines then
  Net.send(id,"app_transfer_end",{id=t.id,total=#t.lines})
  transfers[id]=nil
 else
  Net.send(id,"app_transfer_line",{id=t.id,index=t.index,line=t.lines[t.index]})
 end
end
local function serveApps(id,kind,data)
 if kind=="app_list_request" then
  Net.send(id,"app_catalog",{apps=listApps()})
 elseif kind=="app_install_request" then
  local app=readApp(tostring(data.id or ""))
  if not app then Net.send(id,"app_error",{message="Application not found."}); return end
  if #app.code>48000 then Net.send(id,"app_error",{message="App source exceeds 48 KB."}); return end
  local lines={}
  for line in (app.code.."\\n"):gmatch("(.-)\\n") do lines[#lines+1]=line end
  transfers[id]={id=app.id,name=app.name,description=app.description,version=app.version,lines=lines,index=1}
  Net.send(id,"app_transfer_start",{id=app.id,name=app.name,description=app.description,version=app.version,total=#lines})
 elseif kind=="app_chunk_ack" then
  local t=transfers[id]
  if t and data.id==t.id and tonumber(data.index)==t.index then
   t.index=t.index+1; sendNextAppLine(id)
  end
 end
end

save=function() Store.save("/CrystalOS/server.dat",db) end
find=function(id) for _,d in ipairs(db.devices) do if d.id==id then return d end end end
local function deviceRules(d)
 d.billing=d.billing or {}
 for k,v in pairs(defaults) do if d.billing[k]==nil then d.billing[k]=v end end
 return d.billing
end
local function makeCode()
 local alphabet="ABCDEFGHIJKLMNOPQRSTUVWXYZ"
 local function letters(n) local out="" for i=1,n do local k=math.random(1,#alphabet); out=out..alphabet:sub(k,k) end return out end
 return letters(3).."-"..letters(2).."-"..string.format("%03d",math.random(0,999))
end
local function ensureCode(d)
 if d.code and db.codes[d.code]==d.id then return d.code end
 for _=1,5000 do local c=makeCode(); if not db.codes[c] then d.code=c; db.codes[c]=d.id; return c end end
 return nil
end
local function sendStatus(d)
 if modem then Net.send(d.id,"status",{approved=d.approved==true,credits=d.credits or 0,wallet=BankService.balance(db,d),blocked=not d.approved or (d.credits or 0)<=0,code=ensureCode(d)}) end
end
local function findCode(code)
 local id=db.codes[tostring(code or "")]; return id and find(id) or nil
end
local function relayChat(sender,data)
 local from=find(sender); if not from then return end
 local fromCode=ensureCode(from); if not fromCode then return end
 local packet={from=fromCode,name=from.name,text=tostring(data.text or ""):sub(1,300),to=data.to,sticker=data.sticker,group=data.group,stamp=os.epoch("utc")}
 if packet.text=="" and type(packet.sticker)~="table" then return end
 db.nextMessageId=db.nextMessageId+1
 packet.mid=tostring(db.nextMessageId).."-"..tostring(os.epoch("utc")).."-"..tostring(sender)
 local recipients={}
 local function addRecipient(d)
  if not d then return end
  for _,v in ipairs(recipients) do if v.id==d.id then return end end
  recipients[#recipients+1]=d
 end
 if packet.group then
  local g=db.groups[packet.group]
  if not g then return false,"Group does not exist." end
  local isMember=false
  for _,code in ipairs(g.members or {}) do if code==fromCode then isMember=true end; addRecipient(findCode(code)) end
  if not isMember then return false,"You are not a member of this group." end
 else
  local target=findCode(data.to)
  if not target then return false,"Contact not found on this server." end
  addRecipient(target); addRecipient(from)
 end
 for _,d in ipairs(recipients) do
  d.messages=d.messages or {}
  -- Never store the same table object in two devices' histories.
  d.messages[#d.messages+1]=copyTable(packet)
  while #d.messages>500 do table.remove(d.messages,1) end
 end
 save()
 for _,d in ipairs(recipients) do
  if online[d.id] and os.clock()-online[d.id]<5 then Net.send(d.id,"chat_message",packet) end
 end
 return true,packet.mid
end
local function economyLog(kind,from,to,amount,note)
 db.economy.transactions[#db.economy.transactions+1]={kind=kind,from=from,to=to,amount=amount,note=tostring(note or ""):sub(1,80),stamp=os.epoch("utc")}
 while #db.economy.transactions>300 do table.remove(db.economy.transactions,1) end
end
local function marketReply(id,ok,message,extra)
 local payload={ok=ok==true,message=tostring(message or "")}
 if type(extra)=="table" then for k,v in pairs(extra) do payload[k]=v end end
 Net.send(id,"market_reply",payload)
end
local function marketListings()
 local out={}
 for _,v in ipairs(db.economy.listings) do if v.active~=false and (tonumber(v.stock) or 0)>0 then
  out[#out+1]={id=v.id,title=v.title,description=v.description,price=v.price,stock=v.stock,seller=v.sellerName,sellerId=v.seller}
 end end
 table.sort(out,function(a,b) return a.id>b.id end)
 return out
end
local function marketRequest(id,kind,data)
 local buyer=find(id)
 if not buyer or not buyer.approved or (tonumber(buyer.credits) or 0)<=0 then marketReply(id,false,"Computer is not authorized."); return end
 buyer.wallet=BankService.balance(db,buyer)
 if kind=="market_sync" then
  marketReply(id,true,"Market updated.",{wallet=buyer.wallet,listings=marketListings(),name=buyer.name})
 elseif kind=="market_create" then
  local title=tostring(data.title or ""):gsub("[%c]"," "):sub(1,32)
  local desc=tostring(data.description or ""):gsub("[%c]"," "):sub(1,90)
  local price=tonumber(data.price); local stock=math.floor(tonumber(data.stock) or 0)
  if title=="" or not price or price<=0 or price>100000000 or stock<1 or stock>999 then marketReply(id,false,"Enter a title, price above zero and stock from 1 to 999."); return end
  db.economy.nextListing=db.economy.nextListing+1
  db.economy.listings[#db.economy.listings+1]={id=db.economy.nextListing,seller=id,sellerName=buyer.name,title=title,description=desc,price=price,stock=stock,active=true,stamp=os.epoch("utc")}
  save(); marketReply(id,true,"Your listing is now published.",{wallet=buyer.wallet,listings=marketListings()})
 elseif kind=="market_remove" then
  local target=tonumber(data.id); local found
  for _,v in ipairs(db.economy.listings) do if v.id==target and v.seller==id then found=v end end
  if not found then marketReply(id,false,"Your listing was not found."); return end
  found.active=false; save(); marketReply(id,true,"Listing removed.",{wallet=buyer.wallet,listings=marketListings()})
 elseif kind=="market_buy" then
  local target=tonumber(data.id); local listing
  for _,v in ipairs(db.economy.listings) do if v.id==target and v.active~=false then listing=v end end
  if not listing or (tonumber(listing.stock) or 0)<1 then marketReply(id,false,"This product is no longer available."); return end
  if listing.seller==id then marketReply(id,false,"You cannot buy your own product."); return end
  local seller=find(listing.seller); local price=tonumber(listing.price) or 0
  if not seller then marketReply(id,false,"Seller account no longer exists."); return end
  if buyer.wallet<price then marketReply(id,false,"Insufficient balance. Your wallet has "..buyer.wallet.."."); return end
  buyer.wallet=buyer.wallet-price; BankService.setBalance(db,buyer,buyer.wallet); BankService.setBalance(db,seller,BankService.balance(db,seller)+price); seller.wallet=BankService.balance(db,seller)
  listing.stock=listing.stock-1; if listing.stock<=0 then listing.active=false end
  economyLog("purchase",buyer.name,seller.name,price,"Product: "..listing.title)
  save(); sendStatus(buyer); sendStatus(seller)
  marketReply(id,true,"Purchase paid. Contact the seller in game to receive the item.",{wallet=buyer.wallet,listings=marketListings()})
 end
end
local function network(id,kind,data)
 if not modem or not id or type(kind)~="string" then return end
 data=type(data)=="table" and data or {}
 if kind:match("^standalone_chat_") then
  local ChatService=dofile("/CrystalOS/server/apps/chat.lua")
  local function authorized(deviceId)
   local device=find(deviceId)
   return device~=nil and device.approved==true and (tonumber(device.credits) or 0)>0
  end
  local function isOnline(deviceId) return online[deviceId]~=nil and os.clock()-online[deviceId]<5 end
  local context={
   send=function(target,replyKind,payload) Net.send(target,replyKind,payload) end,
   authorized=authorized,
   findDevice=find,
   ensureCode=ensureCode,
   findCode=findCode,
   devices=function() return db.devices end,
   isOnline=isOnline
  }
  ChatService.handle(id,kind,data,context)
  return
 end
 if kind:match("^bank_") then BankService.handle(db,id,kind,data,{findDevice=find,send=function(target,k,p) Net.send(target,k,p) end,save=save}); return end
 if kind:match("^market_") then marketRequest(id,kind,data); return end
 if kind:match("^social_") then
  local Social=dofile("/CrystalOS/server/apps/social.lua")
  Social.handle(id,kind,data,{db=db,findDevice=find,authorized=function(deviceId) local d=find(deviceId); return d and d.approved==true and (tonumber(d.credits) or 0)>0 end,send=function(target,k,p) Net.send(target,k,p) end,save=save})
  return
 end
 if kind=="hello" then
  local d=find(id)
  if not d then
   d={id=id,name=tostring(data.name or ("Computer "..id)),deviceType=tostring(data.deviceType or "client"),approved=false,credits=tonumber(db.billing.planCredits) or 100,created=os.epoch("utc"),lastSeen=os.epoch("utc")}
   db.devices[#db.devices+1]=d; deviceRules(d)
  else d.name=tostring(data.name or d.name); d.deviceType=tostring(data.deviceType or d.deviceType or "client"); d.lastSeen=os.epoch("utc") end
  online[id]=os.clock(); sendStatus(d); save()
 elseif id and kind=="idle" then
  local d=find(id)
  if d and d.approved and (d.credits or 0)>0 then idle[id]=data.active==true; sendStatus(d) end
 elseif id and (kind=="app_list_request" or kind=="app_install_request" or kind=="app_chunk_ack") then
  local d=find(id)
  if d and d.approved and (d.credits or 0)>0 then serveApps(id,kind,data)
  else Net.send(id,"app_error",{message="Access denied or no credits. Ask the server administrator to authorize this device and add credits."}) end
 elseif id and kind=="store_message" then
  local d=find(id)
  if d then db.ownerMessages[#db.ownerMessages+1]={from=d.name,code=ensureCode(d),app=tostring(data.app or ""),text=tostring(data.text or ""):sub(1,300),stamp=os.epoch("utc")}; save() end
 elseif id and (kind=="chat_contacts_request" or kind=="chat_sync" or kind=="chat_send" or kind=="chat_group_create") then
  local d=find(id)
  if not d or not d.approved or (tonumber(d.credits) or 0)<=0 then
   Net.send(id,"chat_error",{message="This computer is not authorized by the server or has no credits."})
  elseif kind=="chat_contacts_request" then
   local contacts={}
   for _,v in ipairs(db.devices) do
    if v.id~=id and v.deviceType~="server" and v.role~="server" and online[v.id] and os.clock()-online[v.id]<5 then
     contacts[#contacts+1]={id=v.id,name=v.name or ("Computer "..v.id),code=ensureCode(v)}
    end
   end
   table.sort(contacts,function(x,y) return tostring(x.name):lower()<tostring(y.name):lower() end)
   save(); Net.send(id,"chat_contacts",{contacts=contacts})
  elseif kind=="chat_sync" then
   d.messages=d.messages or {}
   local ownGroups={}
   for gid,g in pairs(db.groups) do
    for _,code in ipairs(g.members or {}) do
     if code==ensureCode(d) then ownGroups[gid]=g; break end
    end
   end
   save(); Net.send(id,"chat_history",{messages=d.messages,groups=ownGroups,code=ensureCode(d)})
  elseif kind=="chat_send" then
   local ok,why=relayChat(id,data)
   if ok then Net.send(id,"chat_ack",{mid=why}) else Net.send(id,"chat_error",{message=why or "Message could not be saved."}) end
  elseif kind=="chat_group_create" then
   local name=tostring(data.name or "Group"):sub(1,24); local members={ensureCode(d)}
   for _,code in ipairs(data.members or {}) do
    if findCode(code) then
     local exists=false; for _,v in ipairs(members) do if v==code then exists=true end end
     if not exists then members[#members+1]=code end
    end
   end
   local gid="g"..tostring(os.epoch("utc"))..tostring(math.random(100,999))
   db.groups[gid]={id=gid,name=name,members=members,owner=d.code}
   save()
   for _,code in ipairs(members) do
    local member=findCode(code)
    if member then
     member.groups=member.groups or {}; member.groups[gid]=true
     if online[member.id] then Net.send(member.id,"chat_groups",{groups={[gid]=db.groups[gid]}}) end
    end
   end
   Net.send(id,"chat_groups",{groups={[gid]=db.groups[gid]}})
  end
 elseif id and kind=="usage" then
  local d=find(id)
  if d and d.approved then
   local r=deviceRules(d); local rate=tonumber(r.usageRate) or 0
   if r.mode=="usage" then d.credits=math.max(0,(d.credits or 0)-rate); sendStatus(d); save() end
  end
 end
end
local function billingTick()
 local now=os.epoch("utc")
 for _,d in ipairs(db.devices) do
  local r=deviceRules(d)
  if d.approved then
   if r.mode=="time" and not idle[d.id] and (d.credits or 0)>0 and online[d.id] and os.clock()-online[d.id]<8 then
    local last=d.lastCharge or now; local elapsed=math.max(0,math.min(2,(now-last)/1000))
    d.credits=math.max(0,d.credits-(tonumber(r.timeRate) or 0)*elapsed/60); d.lastCharge=now; sendStatus(d)
   elseif r.mode=="plan" then
    local days=r.planPeriod=="weekly" and 7 or (r.planPeriod=="monthly" and 30 or 1)
    if not d.nextPlanAt then d.nextPlanAt=now+days*86400000 end
    if now>=d.nextPlanAt then d.credits=tonumber(r.planCredits) or 0; d.nextPlanAt=now+days*86400000; sendStatus(d) end
   end
  end
 end
 save()
end
local function selectedDevice()
 for _,d in ipairs(db.devices) do if d.id==selected then return d end end
end
local function draw()
 local w,h=UI.frame("SERVER CONTROL","CRYSTAL")
 local buttons={}
 if screen=="home" then
  local approved,pending=0,0
  for _,d in ipairs(db.devices) do if d.approved then approved=approved+1 else pending=pending+1 end end
  UI.label(2,4,"DEVICES: "..#db.devices.."   APPROVED: "..approved.."   WAITING: "..pending,colors.cyan)
  UI.label(2,5,"Select a computer to manage its access and billing.",colors.lightGray)
  local per=math.max(1,math.floor((h-10)/4)); local start=(page-1)*per+1
  for i=start,math.min(#db.devices,start+per-1) do
   local d=db.devices[i]; local y=7+(i-start)*4
   local onlineNow=online[d.id] and os.clock()-online[d.id]<8
   UI.label(2,y,d.name.."  #"..d.id.."  "..(onlineNow and "ONLINE" or "OFFLINE"),onlineNow and colors.lime or colors.gray)
   UI.label(2,y+1,"ACCESS: "..(d.approved and "ALLOWED" or (d.denied and "DENIED" or "WAITING")).."   CREDITS: "..string.format("%.1f",d.credits or 0))
   buttons[#buttons+1]=UI.button(math.max(2,w-17),y,15,"MANAGE",d.id,colors.blue)
   if not d.approved then buttons[#buttons+1]=UI.button(math.max(2,w-17),y+1,15,"AUTHORIZE","allow:"..d.id,colors.green) end
  end
  buttons[#buttons+1]=UI.button(2,h-3,12,"PREVIOUS","prev",colors.gray)
  buttons[#buttons+1]=UI.button(16,h-3,12,"NEXT","next",colors.gray)
  buttons[#buttons+1]=UI.button(math.max(2,w-13),h-3,12,"APP STORE","apps",colors.purple)
  buttons[#buttons+1]=UI.button(30,h-3,12,"MESSAGES","messages",colors.teal)
  buttons[#buttons+1]=UI.button(44,h-3,12,"ECONOMY","economy",colors.green)
 elseif screen=="economy" then
  UI.label(2,4,"BANK ACCOUNTS / SERVER TREASURY",colors.cyan)
  UI.label(2,5,"VAULT: $"..string.format("%.2f",db.economy.vault).." | CDI: "..string.format("%.2f",db.bank.cdiRate).."%",colors.yellow)
  local rows={}
  for _,a in ipairs(BankService.accounts(db,os.epoch("utc"))) do rows[#rows+1]={kind="account",id=a.id,name=a.name,balance=a.balance,devices=a.devices} end
  for _,d in ipairs(db.devices) do
   if not BankService.accountFor(db,d) and (tonumber(d.wallet) or 0)>0 then
    rows[#rows+1]={kind="legacy",id=d.id,name=d.name,balance=tonumber(d.wallet) or 0}
   end
  end
  table.sort(rows,function(a,b) return tostring(a.name):lower()<tostring(b.name):lower() end)
  local per=math.max(1,math.min(5,math.floor((h-10)/2))); local start=(page-1)*per+1
  for i=start,math.min(#rows,start+per-1) do local row=rows[i]; local y=7+(i-start)*2
   local label=(row.kind=="account" and "ACCOUNT "..row.id or "LEGACY #"..row.id)
   UI.label(2,y,row.name.."  "..label.."  $"..string.format("%.2f",tonumber(row.balance) or 0),colors.white)
   buttons[#buttons+1]=UI.button(math.max(2,w-14),y,12,"MANAGE",row.kind=="account" and ("bankacc:"..row.id) or ("wallet:"..row.id),colors.blue,1)
  end
  buttons[#buttons+1]=UI.button(2,h-3,10,"PREV","prev",colors.gray,1)
  buttons[#buttons+1]=UI.button(14,h-3,10,"NEXT","next",colors.gray,1)
  buttons[#buttons+1]=UI.button(26,h-3,10,"CDI RATE","cdi",colors.yellow,1)
  buttons[#buttons+1]=UI.button(math.max(39,w-12),h-3,10,"BACK","back",colors.gray,1)
 elseif screen=="bankaccount" then
  local a=db.bank.accounts[tostring(selectedAccount or "")]
  if not a then screen="economy"; return draw() end
  UI.label(2,4,a.name.."  /  ACCOUNT "..a.id,colors.cyan)
  UI.label(2,6,"AVAILABLE: $"..string.format("%.2f",tonumber(a.balance) or 0),colors.yellow)
  UI.label(2,8,"LINKED COMPUTERS:",colors.lightBlue)
  local y=9
  for id,name in pairs(a.devices or {}) do
   if y<h-7 then UI.label(3,y,tostring(name).."  #"..tostring(id),colors.lightGray); y=y+1 end
  end
  if y<h-7 then UI.label(2,y,"SAVINGS GOALS: "..tostring(#(a.savings or {})),colors.lightGray); y=y+1 end
  for _,saving in ipairs(a.savings or {}) do
   if y<h-7 then UI.label(3,y,tostring(saving.name).."  $"..string.format("%.2f",tonumber(saving.balance) or 0),colors.lightGray); y=y+1 end
  end
  buttons[#buttons+1]=UI.button(2,h-5,16,"DEPOSIT CASH","bankcashin",colors.green,1)
  buttons[#buttons+1]=UI.button(19,h-5,16,"GRANT MONEY","bankgrant",colors.blue,1)
  buttons[#buttons+1]=UI.button(2,h-3,16,"WITHDRAW","bankcashout",colors.red,1)
  buttons[#buttons+1]=UI.button(19,h-3,16,"SET BALANCE","bankwalletset",colors.orange,1)
  buttons[#buttons+1]=UI.button(math.max(39,w-12),h-3,10,"BACK","back",colors.gray,1)
 elseif screen=="walletplayer" then
  local d=selectedDevice()
  if not d then screen="economy"; return draw() end
  UI.label(2,4,d.name.."  /  ID "..d.id,colors.cyan)
  UI.label(2,6,"WALLET: $"..string.format("%.2f",tonumber(d.wallet) or 0),colors.yellow)
  UI.label(2,8,"Cash deposits must be physically secured in the vault first.",colors.lightGray)
  buttons[#buttons+1]=UI.button(2,10,20,"DEPOSIT CASH","cashin",colors.green,2)
  buttons[#buttons+1]=UI.button(24,10,20,"GRANT MONEY","grant",colors.blue,2)
  buttons[#buttons+1]=UI.button(2,13,20,"CASH WITHDRAW","cashout",colors.red,2)
  buttons[#buttons+1]=UI.button(24,13,20,"SET BALANCE","walletset",colors.orange,2)
  buttons[#buttons+1]=UI.button(2,h-3,14,"BACK","back",colors.gray,2)
 elseif screen=="messages" then
  UI.label(2,4,"CLIENT REQUESTS",colors.cyan)
  local msgs=db.ownerMessages or {}
  for i=math.max(1,#msgs-4),#msgs do local m=msgs[i]; local y=5+(i-math.max(1,#msgs-4))*3; UI.label(2,y,tostring(m.from).." ["..tostring(m.code).."]",colors.yellow); UI.label(2,y+1,tostring(m.app)..": "..tostring(m.text),colors.white); buttons[#buttons+1]=UI.button(math.max(2,w-12),y,11,"REPLY","reply:"..i,colors.blue,1) end
  buttons[#buttons+1]=UI.button(2,h-3,14,"CLEAR","clearmessages",colors.red)
  buttons[#buttons+1]=UI.button(math.max(2,w-13),h-3,12,"BACK","back",colors.gray)
 elseif screen=="apps" then
  UI.label(2,4,"SERVER APPLICATION LIBRARY",colors.cyan)
  UI.label(2,5,"Create Lua apps for authorized client computers.",colors.lightGray)
  local list=listApps()
  for i=1,math.min(#list,math.max(1,h-12)) do
   local a=list[i]; local y=7+(i-1)*2
   UI.label(2,y,a.name.."  v"..a.version,colors.white)
   buttons[#buttons+1]=UI.button(math.max(2,w-13),y,11,"EDIT","editapp:"..a.id,colors.blue,1)
  end
  buttons[#buttons+1]=UI.button(2,h-3,15,"CREATE APP","createapp",colors.green,2)
  buttons[#buttons+1]=UI.button(19,h-3,13,"BACK","back",colors.gray,2)
 elseif screen=="device" then
  local d=selectedDevice()
  if not d then screen="home"; return draw() end
  local r=deviceRules(d)
  UI.label(2,4,d.name.."   ID "..d.id,colors.cyan)
  UI.label(2,7,"CODE: "..tostring(ensureCode(d) or "ERROR"),colors.lightBlue)
  UI.label(2,5,"ACCESS: "..(d.approved and "AUTHORIZED" or "NOT AUTHORIZED"))
  UI.label(2,6,"CREDITS: "..string.format("%.2f",d.credits or 0),colors.yellow)
  UI.label(2,8,"BILLING: "..string.upper(r.mode),colors.lightBlue)
  buttons[#buttons+1]=UI.button(2,10,18,d.approved and "REVOKE ACCESS" or "AUTHORIZE","toggle",d.approved and colors.red or colors.green)
  buttons[#buttons+1]=UI.button(22,10,18,"ADD CREDITS","add",colors.blue)
  buttons[#buttons+1]=UI.button(2,13,18,"SET BALANCE","set",colors.orange)
  buttons[#buttons+1]=UI.button(22,13,18,"BILLING SETTINGS","billing",colors.purple)
  buttons[#buttons+1]=UI.button(2,h-3,14,"BACK","back",colors.gray)
 elseif screen=="billing" then
  local d=selectedDevice()
  if not d then screen="home"; return draw() end
  local r=deviceRules(d)
  UI.label(2,4,"CUSTOM BILLING FOR "..d.name,colors.cyan)
  UI.label(2,6,"Choose one mode for this computer:")
  buttons[#buttons+1]=UI.button(2,8,math.min(15,w-3),"TIME","mode:time",r.mode=="time" and colors.green or colors.blue)
  buttons[#buttons+1]=UI.button(19,8,math.min(17,w-20),"USAGE","mode:usage",r.mode=="usage" and colors.green or colors.purple)
  buttons[#buttons+1]=UI.button(2,12,math.min(15,w-3),"PLAN","mode:plan",r.mode=="plan" and colors.green or colors.orange)
  UI.label(2,14,"TIME RATE: "..r.timeRate.."  |  USAGE: "..r.usageRate)
  UI.label(2,15,"PLAN: "..r.planCredits.." / "..r.planPeriod)
  buttons[#buttons+1]=UI.button(2,h-3,16,"EDIT VALUES","edit",colors.orange)
  buttons[#buttons+1]=UI.button(math.max(20,w-17),h-3,15,"BACK","back",colors.gray)
 end
 return buttons
end
while true do
 billingTick()
 local buttons=draw()
 local e,a,b,c,d=os.pullEvent()
 if e=="rednet_message" then
  local sender,msg=a,b
  if type(msg)=="table" and msg.channel==Net.channel then
   network(sender,msg.kind,msg.data)
  end
 elseif e=="peripheral" or e=="peripheral_detach" then
  -- Reopen Rednet when a modem is connected or replaced after server startup.
  modem=Net.open()
 elseif e=="mouse_click" or e=="monitor_touch" then
  local action=UI.hit(buttons,b,c)
  if action=="prev" then page=math.max(1,page-1)
  elseif action=="next" then page=page+1
  elseif action=="save" then save()
  elseif action=="back" then screen=(screen=="billing" and "device") or ((screen=="walletplayer" or screen=="bankaccount") and "economy") or "home"
  elseif action=="billing" then screen="billing"
  elseif action=="apps" then screen="apps"
  elseif action=="messages" then screen="messages"
  elseif action=="economy" then screen="economy"; page=1
  elseif action=="cdi" then BankService.accounts(db,os.epoch("utc")); db.bank.cdiRate=math.max(0,math.min(100,tonumber(UI.ask("Annual CDI rate (%)",db.bank.cdiRate)) or db.bank.cdiRate)); save()
  elseif type(action)=="string" and action:match("^bankacc:") then selectedAccount=action:sub(9); screen="bankaccount"
  elseif type(action)=="string" and action:match("^wallet:") then selected=tonumber(action:sub(8)); screen="walletplayer"
  elseif action=="clearmessages" then db.ownerMessages={}; save()
  elseif type(action)=="string" and action:match("^reply:") then
   local i=tonumber(action:sub(7)); local m=db.ownerMessages[i]
   if m then
    local target=findCode(m.code); local reply=UI.ask("Reply to "..m.from,"")
    if target and reply and reply~="" then Net.send(target.id,"store_reply",{text=reply,app=m.app}); m.replied=true; save() end
   end
  elseif action=="createapp" then createApp()
  elseif type(action)=="string" and action:match("^editapp:") then local id=action:sub(9); if safeId(id) then
    local aw,ah=UI.frame("APP ACTIONS",id)
    local ex=UI.button(2,6,20,"EDIT SOURCE","edit",colors.blue,2)
    local diskButton=UI.button(2,9,20,"CREATE APP DISK","disk",colors.green,2)
    local back=UI.button(2,ah-2,14,"BACK","back",colors.gray,2)
    local act=UI.click({ex,diskButton,back})
    if act=="edit" then shell.run("edit",fs.combine(APPROOT,id).."/main.lua")
    elseif act=="disk" then
     local app=readApp(id); local drive
     for _,side in ipairs(peripheral.getNames()) do if peripheral.getType(side)=="drive" and peripheral.call(side,"isDiskPresent") then drive=side; break end end
     if app and drive then
      local root=peripheral.call(drive,"getMountPath")
      if root then
       local f=fs.open(root.."/crystal_app.dat","w")
       if f then f.write(textutils.serialize({id=app.id,name=app.name,description=app.description,version=app.version,code=app.code})); f.close(); UI.frame("APP DISK CREATED","REMOVE THE DISK") else UI.frame("DISK ERROR","CANNOT WRITE") end
      end
     else UI.frame("INSERT A DISK","NO DISK DRIVE FOUND") end
     sleep(1)
    end
   end
  elseif action=="bankcashin" or action=="bankgrant" or action=="bankcashout" or action=="bankwalletset" then
   local a=db.bank.accounts[tostring(selectedAccount or "")]
   if a then
    local amount=tonumber(UI.ask("Amount",10))
    if amount and amount>0 and amount<=100000000 then
     if action=="bankcashin" then
      amount=math.max(0,math.min(amount,100000000-db.economy.vault))
      if amount>0 then db.economy.vault=db.economy.vault+amount; a.balance=(tonumber(a.balance) or 0)+amount
       economyLog("cash deposit",a.name,"VAULT",amount,"Physical cash received and secured") end
     elseif action=="bankgrant" then a.balance=(tonumber(a.balance) or 0)+amount; economyLog("grant","SERVER",a.name,amount,"Administrator grant")
     elseif action=="bankcashout" then amount=math.min(amount,tonumber(a.balance) or 0,db.economy.vault); a.balance=(tonumber(a.balance) or 0)-amount; db.economy.vault=db.economy.vault-amount; economyLog("cash withdrawal",a.name,"VAULT",amount,"Physical cash paid out")
     else a.balance=amount; economyLog("balance set","SERVER",a.name,amount,"Administrator set balance") end
     for id in pairs(a.devices or {}) do local d=find(tonumber(id)); if d then sendStatus(d) end end
     save()
    end
   end
  elseif action=="cashin" or action=="grant" or action=="cashout" or action=="walletset" then
   local d=selectedDevice()
   if d then
    local amount=tonumber(UI.ask("Amount",10))
    if amount and amount>0 and amount<=100000000 then
     d.wallet=tonumber(d.wallet) or 0
     if action=="cashin" then
      if amount>100000000-db.economy.vault then amount=100000000-db.economy.vault end
      db.economy.vault=db.economy.vault+amount; d.wallet=d.wallet+amount
      economyLog("cash deposit",d.name,"VAULT",amount,"Physical cash received and secured")
     elseif action=="grant" then d.wallet=d.wallet+amount; economyLog("grant","SERVER",d.name,amount,"Administrator grant")
     elseif action=="cashout" then amount=math.min(amount,d.wallet,db.economy.vault); d.wallet=d.wallet-amount; db.economy.vault=db.economy.vault-amount; economyLog("cash withdrawal",d.name,"VAULT",amount,"Physical cash paid out")
     else d.wallet=amount; economyLog("balance set","SERVER",d.name,amount,"Administrator set balance") end
     sendStatus(d); save()
    end
   end
  elseif action=="toggle" then local d=selectedDevice(); if d then d.approved=not d.approved; d.denied=false; if d.approved and (tonumber(d.credits) or 0)<=0 then d.credits=tonumber(db.billing.planCredits) or 100 end; sendStatus(d); save() end
  elseif action=="add" then local d=selectedDevice(); if d then d.credits=math.max(0,(d.credits or 0)+(tonumber(UI.ask("Add credits",10)) or 0)); sendStatus(d); save() end
  elseif action=="set" then local d=selectedDevice(); if d then d.credits=math.max(0,tonumber(UI.ask("New balance",d.credits or 0)) or 0); sendStatus(d); save() end
  elseif type(action)=="number" then selected=action; screen="device"
  elseif type(action)=="string" and action:match("^allow:") then local id=tonumber(action:match(":(%d+)")); local d=find(id); if d then d.approved=true; d.denied=false; if (tonumber(d.credits) or 0)<=0 then d.credits=tonumber(db.billing.planCredits) or 100 end; sendStatus(d); save() end
  elseif type(action)=="string" and action:match("^mode:") then local d=selectedDevice(); if d then deviceRules(d).mode=action:sub(6); save() end
  elseif action=="edit" then
   local d=selectedDevice()
   if d then
    local r=deviceRules(d)
    r.timeRate=math.max(0,tonumber(UI.ask("Credits per minute",r.timeRate)) or r.timeRate)
    r.usageRate=math.max(0,tonumber(UI.ask("Credits per app open",r.usageRate)) or r.usageRate)
    r.planCredits=math.max(0,tonumber(UI.ask("Plan credits",r.planCredits)) or r.planCredits)
    local period=UI.ask("Plan period daily/weekly/monthly",r.planPeriod)
    if period=="daily" or period=="weekly" or period=="monthly" then r.planPeriod=period end
    d.nextPlanAt=os.epoch("utc")+(r.planPeriod=="weekly" and 7 or (r.planPeriod=="monthly" and 30 or 1))*86400000
    save()
   end
  end
 end
end
