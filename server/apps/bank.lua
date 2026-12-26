-- Crystal Bank server service
local B={}
local DAY=86400000
local function ensure(db)
 db.bank=type(db.bank)=="table" and db.bank or {}
 db.bank.accounts=type(db.bank.accounts)=="table" and db.bank.accounts or {}
 db.bank.nextAccount=tonumber(db.bank.nextAccount) or 10000000
 db.bank.cdiRate=tonumber(db.bank.cdiRate) or 10.65
end
local function findAccount(db,id)
 return db.bank.accounts[tostring(id or "")]
end
local function cleanAccount(a)
 local devices={}
 for id,name in pairs(a.devices or {}) do devices[#devices+1]={id=tostring(id),name=tostring(name)} end
 table.sort(devices,function(x,y) return x.name:lower()<y.name:lower() end)
 local savings={}
 for _,s in ipairs(a.savings or {}) do
  savings[#savings+1]={id=s.id,name=s.name,principal=s.principal,balance=s.balance,createdAt=s.createdAt,maturityAt=s.maturityAt,redeemed=s.redeemed==true,annualRate=s.annualRate}
 end
 return {id=a.id,name=a.name,balance=tonumber(a.balance) or 0,createdAt=a.createdAt,devices=devices,savings=savings}
end
local function addLegacyWallet(d,a)
 local old=tonumber(d.wallet) or 0
 if old>0 then a.balance=(tonumber(a.balance) or 0)+old end
 d.wallet=0
 d.legacyWalletMigrated=true
end
local function attach(d,a)
 d.bankAccount=a.id
 a.devices=a.devices or {}
 a.devices[tostring(d.id)]=tostring(d.name or ("Computer "..d.id))
 addLegacyWallet(d,a)
end
local function accrue(account,now,cdiRate)
 for _,s in ipairs(account.savings or {}) do
  if not s.redeemed then
   local rate=math.max(0,tonumber(cdiRate) or tonumber(s.annualRate) or 10.65)
   local daily=(1+rate/100)^(1/252)-1
   s.annualRate=rate
   local endAt=math.min(now,tonumber(s.maturityAt) or now)
   local cursor=math.floor((tonumber(s.lastAccruedAt) or s.createdAt or now)/DAY)*DAY+DAY
   while cursor<=endAt do
    local ok,date=pcall(os.date,"!*t",cursor/1000)
    if ok and date and date.wday~=1 and date.wday~=7 then
     s.balance=(tonumber(s.balance) or 0)*(1+daily)
    end
    cursor=cursor+DAY
   end
   s.lastAccruedAt=math.max(tonumber(s.lastAccruedAt) or 0,endAt)
  end
 end
end
local function makeId(db)
 for _=1,10000 do
  db.bank.nextAccount=db.bank.nextAccount+1
  local id=string.format("%08d",db.bank.nextAccount)
  if not db.bank.accounts[id] then return id end
 end
 return nil
end
function B.ensure(db) ensure(db) end
function B.accountFor(db,d)
 if not d or not d.bankAccount then return nil end
 local a=findAccount(db,d.bankAccount)
 if a then
  a.id=tostring(a.id or d.bankAccount)
  a.name=tostring(a.name or d.name or ("Account "..a.id))
  a.balance=tonumber(a.balance) or 0
  a.devices=type(a.devices)=="table" and a.devices or {}
  a.savings=type(a.savings)=="table" and a.savings or {}
  a.nextSaving=tonumber(a.nextSaving) or 0
  a.devices[tostring(d.id)]=tostring(d.name or ("Computer "..d.id))
  -- If an older build linked this device but left its wallet behind, migrate it once.
  if (tonumber(d.wallet) or 0)>0 then addLegacyWallet(d,a) end
 end
 return a
end
function B.balance(db,d)
 local a=B.accountFor(db,d)
 if a then return tonumber(a.balance) or 0 end
 return tonumber(d and d.wallet) or 0
end
function B.setBalance(db,d,value)
 local a=B.accountFor(db,d)
 if a then a.balance=math.max(0,tonumber(value) or 0)
 elseif d then d.wallet=math.max(0,tonumber(value) or 0) end
end
function B.accounts(db,now)
 ensure(db)
 local out={}
 for _,a in pairs(db.bank.accounts) do
  accrue(a,now or os.epoch("utc"),db.bank.cdiRate)
  out[#out+1]=cleanAccount(a)
 end
 table.sort(out,function(x,y) return tostring(x.id)<tostring(y.id) end)
 return out
end
function B.handle(db,deviceId,kind,data,ctx)
 ensure(db)
 local d=ctx.findDevice(deviceId)
 local function reply(ok,message,extra)
  local p={ok=ok==true,message=tostring(message or "")}
  if extra then for k,v in pairs(extra) do p[k]=v end end
  ctx.send(deviceId,"bank_reply",p)
 end
 if not d or not d.approved or (tonumber(d.credits) or 0)<=0 then reply(false,"Computer is not authorized by the server."); return end
 local now=os.epoch("utc")
 local account=B.accountFor(db,d)
 if kind=="bank_status" then
  if account then
   accrue(account,now,db.bank.cdiRate); ctx.save()
   reply(true,"Account loaded.",{account=cleanAccount(account),cdiRate=db.bank.cdiRate})
  else
   -- Ignore old local bank flags. An unlinked legacy device may always create or link an account.
   reply(true,"No account linked to this computer.",{account=nil,legacyBalance=tonumber(d.wallet) or 0,cdiRate=db.bank.cdiRate})
  end
 elseif kind=="bank_create" then
  if account then reply(false,"This computer is already linked to an account."); return end
  local name=tostring(data.name or ""):gsub("[%c]"," "):sub(1,24)
  local password=tostring(data.password or "")
  if name=="" or #password<4 or #password>32 then reply(false,"Enter an account name and a password with 4 to 32 characters."); return end
  local id=makeId(db); if not id then reply(false,"Could not generate an account number."); return end
  local a={id=id,name=name,password=password,balance=0,createdAt=now,devices={},savings={},nextSaving=0}
  db.bank.accounts[id]=a
  attach(d,a)
  ctx.save()
  reply(true,"Account created. Save your account number and password.",{account=cleanAccount(a),created=true,cdiRate=db.bank.cdiRate})
 elseif kind=="bank_link" then
  if account then reply(false,"This computer is already linked to an account."); return end
  local id=tostring(data.accountId or "")
  local password=tostring(data.password or "")
  local target=findAccount(db,id)
  if not target or target.password~=password then reply(false,"Account number or password is incorrect."); return end
  attach(d,target); accrue(target,now,db.bank.cdiRate); ctx.save()
  reply(true,"Computer linked to the account.",{account=cleanAccount(target),cdiRate=db.bank.cdiRate})
 elseif kind=="bank_saving_create" then
  if not account then reply(false,"Create or link an account first."); return end
  local amount=tonumber(data.amount)
  local days=math.floor(tonumber(data.days) or 0)
  if not amount or amount<=0 or amount>account.balance then reply(false,"Invalid amount or insufficient available balance."); return end
  if days~=30 and days~=90 and days~=180 and days~=365 then reply(false,"Choose a supported term."); return end
  account.nextSaving=(tonumber(account.nextSaving) or 0)+1
  local s={id=account.nextSaving,name=tostring(data.name or ("Goal "..account.nextSaving)):sub(1,24),principal=amount,balance=amount,createdAt=now,lastAccruedAt=now,maturityAt=now+days*DAY,annualRate=tonumber(db.bank.cdiRate) or 10.65,redeemed=false}
  account.balance=account.balance-amount
  account.savings=account.savings or {}; account.savings[#account.savings+1]=s
  ctx.save(); reply(true,"Savings goal created.",{account=cleanAccount(account),cdiRate=db.bank.cdiRate})
 elseif kind=="bank_saving_redeem" then
  if not account then reply(false,"No account linked."); return end
  local target=tonumber(data.id); local saving
  for _,s in ipairs(account.savings or {}) do if s.id==target and not s.redeemed then saving=s; break end end
  if not saving then reply(false,"Savings goal not found."); return end
  accrue(account,now,db.bank.cdiRate)
  if now<(tonumber(saving.maturityAt) or now) then reply(false,"This savings goal is locked until its maturity date."); return end
  saving.redeemed=true
  account.balance=(tonumber(account.balance) or 0)+(tonumber(saving.balance) or 0)
  ctx.save(); reply(true,"Savings redeemed to the account balance.",{account=cleanAccount(account),cdiRate=db.bank.cdiRate})
 else
  reply(false,"Unknown bank operation.")
 end
end
return B
