-- Crystal Bank shared interface
local M={}
local function ask(UI,keyboard,prompt,default)
 if keyboard then return keyboard(prompt,default) end
 return UI.ask(prompt,default)
end
local function waitReply(Net,state,eventName,kind,data)
 if not state.serverId then return nil,"No server connection." end
 Net.send(state.serverId,kind,data or {})
 local timer=os.startTimer(7)
 while true do
  local e,a,b=os.pullEventRaw()
  if e==eventName and a=="bank_reply" then return b or {} end
  if e=="timer" and a==timer then return nil,"Server did not answer in time." end
 end
end
local function show(UI,title,lines)
 local w,h=UI.frame(title,"CRYSTAL BANK")
 for i,v in ipairs(lines or {}) do if i<h-4 then UI.label(2,3+i,tostring(v),colors.lightGray) end end
 UI.click({UI.button(2,h-2,12,"BACK","back",colors.gray,1)})
end
local function request(UI,Net,state,eventName,kind,data)
 local r,err=waitReply(Net,state,eventName,kind,data)
 if not r then show(UI,"BANK OFFLINE",{tostring(err)}); return nil end
 if not r.ok then show(UI,"BANK MESSAGE",{r.message or "Operation failed."}); return nil end
 return r
end
local function createOrLink(UI,Net,state,eventName,keyboard)
 while true do
  local w,h=UI.frame("WELCOME TO CRYSTAL BANK","ACCOUNT SETUP")
  UI.label(2,4,"This computer is not linked to a bank account.",colors.lightGray)
  UI.label(2,5,"Create a new account or link one you already use.",colors.lightGray)
  local a=UI.click({UI.button(2,8,math.min(22,w-3),"CREATE ACCOUNT","create",colors.green,2),UI.button(2,11,math.min(22,w-3),"LINK ACCOUNT","link",colors.blue,2),UI.button(math.max(2,w-13),h-2,11,"BACK","back",colors.gray,1)})
  if a=="back" then return nil end
  if a=="create" then
   local name=ask(UI,keyboard,"Account name","My Account")
   if not name or name=="" then
   else
    local password=ask(UI,keyboard,"Create password","")
    local r=request(UI,Net,state,eventName,"bank_create",{name=name,password=password or ""})
    if r and r.account then
     show(UI,"ACCOUNT CREATED",{"Account number: "..r.account.id,"Account name: "..r.account.name,"Available balance: $"..string.format("%.2f",r.account.balance),"Keep your account number and password safe."})
     return r.account
    end
   end
  elseif a=="link" then
   local id=ask(UI,keyboard,"Account number","")
   local password=ask(UI,keyboard,"Account password","")
   local r=request(UI,Net,state,eventName,"bank_link",{accountId=id or "",password=password or ""})
   if r and r.account then show(UI,"ACCOUNT LINKED",{"Account: "..r.account.id,"Name: "..r.account.name,"Available balance: $"..string.format("%.2f",r.account.balance)}); return r.account end
  end
 end
end
local function savingDate(ms)
 local ok,t=pcall(os.date,"!*t",ms/1000)
 if not ok or not t then return "unknown date" end
 return string.format("%02d/%02d/%04d",t.day,t.month,t.year)
end
local function savings(UI,Net,state,eventName,account,keyboard)
 local page=1
 while true do
  local w,h=UI.frame("MY SAVINGS","LOCKED GOALS")
  local list=account.savings or {}
  local active={}
  for _,s in ipairs(list) do if not s.redeemed then active[#active+1]=s end end
  local per=math.max(1,math.min(4,math.floor((h-10)/3)))
  local pages=math.max(1,math.ceil(#active/per)); page=math.max(1,math.min(page,pages))
  UI.label(2,4,"Active goals: "..#active,colors.cyan)
  local buttons={}
  if #active==0 then UI.label(2,7,"No savings goals yet.",colors.orange) end
  for i=(page-1)*per+1,math.min(#active,page*per) do
   local s=active[i]; local y=6+((i-1)%per)*3
   local total=tonumber(s.balance) or 0
   local principal=tonumber(s.principal) or 0
   UI.label(2,y,tostring(s.name).."  TOTAL $"..string.format("%.2f",total),colors.white)
   UI.label(2,y+1,"Invested $"..string.format("%.2f",principal).." | Earned $"..string.format("%.2f",math.max(0,total-principal)),colors.lightGray)
   UI.label(2,y+2,"Matures: "..savingDate(s.maturityAt).." | 100% CDI ("..string.format("%.2f",tonumber(s.annualRate) or 0).."% a.a.)",colors.lightGray)
   local matured=os.epoch("utc")>=tonumber(s.maturityAt or 0)
   buttons[#buttons+1]=UI.button(math.max(2,w-14),y,12,matured and "REDEEM" or "LOCKED",matured and ("redeem:"..s.id) or "locked",matured and colors.green or colors.gray,1)
  end
  buttons[#buttons+1]=UI.button(2,h-2,9,"PREV","prev",colors.gray,1)
  buttons[#buttons+1]=UI.button(12,h-2,9,"NEXT","next",colors.gray,1)
  buttons[#buttons+1]=UI.button(math.max(2,w-12),h-2,10,"BACK","back",colors.gray,1)
  local a=UI.click(buttons)
  if a=="back" then return account
  elseif a=="prev" then page=math.max(1,page-1)
  elseif a=="next" then page=math.min(pages,page+1)
  elseif type(a)=="string" and a:match("^redeem:") then
   local id=tonumber(a:sub(8))
   local r=request(UI,Net,state,eventName,"bank_saving_redeem",{id=id})
   if r and r.account then account=r.account end
  end
 end
end
function M.run(UI,Net,state,eventName,keyboard)
 eventName=eventName or "crystal_app_message"
 local status=request(UI,Net,state,eventName,"bank_status",{})
 if not status then return end
 local account=status.account
 if not account then
  account=createOrLink(UI,Net,state,eventName,keyboard)
  if not account then return end
 end
 while account do
  local w,h=UI.frame("CRYSTAL BANK",tostring(account.name).." | "..tostring(account.id))
  UI.label(2,4,"AVAILABLE BALANCE",colors.cyan)
  UI.label(2,6,"$ "..string.format("%.2f",tonumber(account.balance) or 0),colors.lime)
  UI.label(2,8,"RETURN: 100% CDI | RATE "..string.format("%.2f",tonumber(status.cdiRate) or 10.65).."% a.a.",colors.lightGray)
  local active=0
  for _,s in ipairs(account.savings or {}) do if not s.redeemed then active=active+1 end end
  UI.label(2,10,"Locked savings goals: "..active,colors.white)
  local compact=h<24
  local y1=compact and 11 or 12
  local y2=compact and 13 or 15
  local y3=compact and 15 or 18
  local a=UI.click({
   UI.button(2,y1,math.min(22,w-3),"CREATE SAVINGS","create",colors.green,1),
   UI.button(2,y2,math.min(22,w-3),"MY SAVINGS","savings",colors.blue,1),
   UI.button(2,y3,math.min(22,w-3),"REFRESH","refresh",colors.teal,1),
   UI.button(math.max(2,w-13),h-2,11,"EXIT","exit",colors.gray,1)
  })
  if a=="exit" then return
  elseif a=="refresh" then
   local r=request(UI,Net,state,eventName,"bank_status",{})
   if r then status=r; account=r.account or account end
  elseif a=="savings" then account=savings(UI,Net,state,eventName,account,keyboard)
  elseif a=="create" then
   local name=ask(UI,keyboard,"Savings goal name","My Savings")
   local amount=tonumber(ask(UI,keyboard,"Amount to save","10"))
   local term=ask(UI,keyboard,"Term in days (30/90/180/365)","30")
   local days=tonumber(term)
   local r=request(UI,Net,state,eventName,"bank_saving_create",{name=name or "My Savings",amount=amount,days=days})
   if r and r.account then account=r.account; status=r end
  end
 end
end
return M
