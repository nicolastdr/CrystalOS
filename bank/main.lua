-- Crystal OS Bank Mode - Lightman's Currency account viewer
local UI=dofile("/CrystalOS/common/ui.lua")
local function call(obj,name,...)
 if type(obj)~="table" or type(obj[name])~="function" then return false,"Method unavailable: "..name end
 return pcall(obj[name],...)
end
local function findATMs()
 local out={}
 for _,side in ipairs(peripheral.getNames()) do
  local ok,t=pcall(peripheral.getType,side)
  if ok and t=="lc_atm" then out[#out+1]=side end
 end
 return out
end
local function wait(title,lines)
 local w,h=UI.frame(title,"CRYSTAL BANK")
 for i,line in ipairs(lines) do if i<h-5 then UI.label(2,3+i,tostring(line),colors.lightGray) end end
 UI.click({UI.button(2,h-2,12,"BACK","back",colors.gray,1)})
end
local function accounts(side)
 local ok,atm=pcall(peripheral.wrap,side)
 if not ok or type(atm)~="table" then return nil,"Could not connect to ATM peripheral." end
 local good,list=call(atm,"getAllBankAccounts")
 if not good or type(list)~="table" then return nil,tostring(list or "ATM did not return accounts.") end
 local out={}
 for _,account in pairs(list) do
  if type(account)=="table" then
   out[#out+1]={name=tostring(account.name or "Unnamed account"),balance=account.balance or {},key=account.key}
  end
 end
 table.sort(out,function(a,b) return a.name:lower()<b.name:lower() end)
 return out
end
local function showAccount(account)
 local balance=account.balance
 local lines={"Account: "..account.name}
 if type(balance)=="table" then
  lines[#lines+1]="Balance: "..tostring(balance.text or balance.arg or "Not formatted")
  if balance.numeric~=nil then lines[#lines+1]="Numeric value: "..tostring(balance.numeric) end
  if balance.arg then lines[#lines+1]="LC value: "..tostring(balance.arg) end
 else lines[#lines+1]="Balance: "..tostring(balance) end
 lines[#lines+1]=""
 lines[#lines+1]="Deposits and withdrawals are performed through the Lightman's Currency ATM interface."
 lines[#lines+1]="The official CC peripheral currently exposes account reading, not direct deposit/withdraw methods."
 wait("ACCOUNT DETAILS",lines)
end
local function openATM(side)
 local list,err=accounts(side)
 if not list then wait("BANK CONNECTION ERROR",{err}); return end
 if #list==0 then wait("NO ACCOUNTS",{"The ATM did not return any bank accounts."}); return end
 local page=1
 while true do
  local w,h=UI.frame("BANK ACCOUNTS",side)
  local per=math.max(1,math.min(5,math.floor((h-9)/2)))
  local pages=math.max(1,math.ceil(#list/per)); page=math.max(1,math.min(page,pages))
  UI.label(2,4,"Accounts found: "..#list,colors.cyan)
  local buttons={}
  for i=(page-1)*per+1,math.min(#list,page*per) do
   local v=list[i]; local y=6+((i-1)%per)*2
   local amount=type(v.balance)=="table" and (v.balance.text or v.balance.arg or "?") or tostring(v.balance)
   UI.label(2,y,v.name.." | "..tostring(amount),colors.white)
   buttons[#buttons+1]=UI.button(math.max(2,w-13),y,12,"DETAILS","account:"..i,colors.blue,1)
  end
  buttons[#buttons+1]=UI.button(2,h-2,9,"PREV","prev",colors.gray,1)
  buttons[#buttons+1]=UI.button(12,h-2,9,"NEXT","next",colors.gray,1)
  buttons[#buttons+1]=UI.button(math.max(2,w-12),h-2,10,"BACK","back",colors.gray,1)
  local a=UI.click(buttons)
  if a=="back" then return
  elseif a=="prev" then page=math.max(1,page-1)
  elseif a=="next" then page=math.min(pages,page+1)
  elseif type(a)=="string" and a:sub(1,8)=="account:" then
   local v=list[tonumber(a:sub(9))]
   if v then showAccount(v) end
  end
 end
end
while true do
 local atms=findATMs()
 local w,h=UI.frame("CRYSTAL BANK","LIGHTMAN'S CURRENCY")
 UI.label(2,4,"Financial data is read from the real LC bank accounts.",colors.lightGray)
 UI.label(2,6,"ATM peripherals detected: "..#atms,atms[1] and colors.lime or colors.orange)
 local buttons={}
 for i,side in ipairs(atms) do
  if i<=math.max(1,h-12) then buttons[#buttons+1]=UI.button(2,8+(i-1)*2,math.max(12,w-3),side.." - OPEN ACCOUNTS","atm:"..side,colors.blue,1) end
 end
 if #atms==0 then
  UI.label(2,8,"Connect a Lightman's Currency ATM block to this computer",colors.orange)
  UI.label(2,9,"using a wired modem to read account information.",colors.lightGray)
 end
 buttons[#buttons+1]=UI.button(2,h-2,12,"EXIT","exit",colors.red,1)
 local a=UI.click(buttons)
 if a=="exit" then break
 elseif type(a)=="string" and a:sub(1,4)=="atm:" then openATM(a:sub(5)) end
end
