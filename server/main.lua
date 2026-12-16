local UI=dofile("/CrystalOS/common/ui.lua")
local Store=dofile("/CrystalOS/common/storage.lua")
local Net=dofile("/CrystalOS/common/network.lua")
local db=Store.load("/CrystalOS/server.dat",{devices={},billing={mode="time",timeRate=1,usageRate=1,planCredits=100,planPeriod="daily"}})
db.devices=db.devices or {}; db.billing=db.billing or {}
local defaults={mode="time",timeRate=1,usageRate=1,planCredits=100,planPeriod="daily"}
for k,v in pairs(defaults) do if db.billing[k]==nil then db.billing[k]=v end end
local modem=Net.open(); local online={}; local screen="home"; local selected=nil; local page=1
local function save() Store.save("/CrystalOS/server.dat",db) end
local function find(id) for _,d in ipairs(db.devices) do if d.id==id then return d end end end
local function deviceRules(d)
 d.billing=d.billing or {}
 for k,v in pairs(defaults) do if d.billing[k]==nil then d.billing[k]=v end end
 return d.billing
end
local function sendStatus(d)
 if modem then Net.send(d.id,"status",{approved=d.approved==true,credits=d.credits or 0,blocked=not d.approved or (d.credits or 0)<=0}) end
end
local function network()
 if not modem then return end
 local id,kind,data=Net.receive(0.01)
 if id and kind=="hello" then
  local d=find(id)
  if not d then
   d={id=id,name=tostring(data.name or ("Computer "..id)),approved=false,credits=0,created=os.epoch("utc"),lastSeen=os.epoch("utc")}
   db.devices[#db.devices+1]=d; deviceRules(d)
  else d.name=tostring(data.name or d.name); d.lastSeen=os.epoch("utc") end
  online[id]=os.clock(); sendStatus(d); save()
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
  if d.approved and (d.credits or 0)>0 then
   if r.mode=="time" and online[d.id] and os.clock()-online[d.id]<8 then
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
  buttons[#buttons+1]=UI.button(math.max(2,w-13),h-3,12,"SAVE","save",colors.orange)
 elseif screen=="device" then
  local d=selectedDevice()
  if not d then screen="home"; return draw() end
  local r=deviceRules(d)
  UI.label(2,4,d.name.."   ID "..d.id,colors.cyan)
  UI.label(2,5,"ACCESS: "..(d.approved and "AUTHORIZED" or "NOT AUTHORIZED"))
  UI.label(2,6,"CREDITS: "..string.format("%.2f",d.credits or 0),colors.yellow)
  UI.label(2,8,"BILLING MODE: "..string.upper(r.mode),colors.lightBlue)
  UI.label(2,9,"TIME RATE: "..r.timeRate.." credits/min")
  UI.label(2,10,"USAGE RATE: "..r.usageRate.." credits/app open")
  UI.label(2,11,"PLAN: "..r.planCredits.." credits / "..r.planPeriod)
  buttons[#buttons+1]=UI.button(2,13,18,d.approved and "REVOKE ACCESS" or "AUTHORIZE","toggle",d.approved and colors.red or colors.green)
  buttons[#buttons+1]=UI.button(22,13,18,"ADD CREDITS","add",colors.blue)
  buttons[#buttons+1]=UI.button(2,16,18,"SET BALANCE","set",colors.orange)
  buttons[#buttons+1]=UI.button(22,16,18,"BILLING SETTINGS","billing",colors.purple)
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
  UI.label(2,16,"TIME RATE: "..r.timeRate.."  |  USAGE: "..r.usageRate)
  UI.label(2,17,"PLAN: "..r.planCredits.." / "..r.planPeriod)
  buttons[#buttons+1]=UI.button(2,h-3,16,"EDIT VALUES","edit",colors.orange)
  buttons[#buttons+1]=UI.button(math.max(20,w-17),h-3,15,"BACK","back",colors.gray)
 end
 return buttons
end
while true do
 network(); billingTick()
 local buttons=draw()
 os.startTimer(0.25)
 local e,a,x,y=os.pullEvent()
 if e=="mouse_click" or e=="monitor_touch" then
  local action=UI.hit(buttons,x,y)
  if action=="prev" then page=math.max(1,page-1)
  elseif action=="next" then page=page+1
  elseif action=="save" then save()
  elseif action=="back" then screen=screen=="billing" and "device" or "home"
  elseif action=="billing" then screen="billing"
  elseif action=="toggle" then local d=selectedDevice(); if d then d.approved=not d.approved; d.denied=false; sendStatus(d); save() end
  elseif action=="add" then local d=selectedDevice(); if d then d.credits=math.max(0,(d.credits or 0)+(tonumber(UI.ask("Add credits",10)) or 0)); sendStatus(d); save() end
  elseif action=="set" then local d=selectedDevice(); if d then d.credits=math.max(0,tonumber(UI.ask("New balance",d.credits or 0)) or 0); sendStatus(d); save() end
  elseif type(action)=="number" then selected=action; screen="device"
  elseif type(action)=="string" and action:match("^allow:") then local id=tonumber(action:match(":(%d+)")); local d=find(id); if d then d.approved=true; d.denied=false; sendStatus(d); save() end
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
