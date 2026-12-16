local UI=dofile("/CrystalOS/common/ui.lua")
-- Compatibility guard: older installed common/ui.lua versions may not expose hit().
-- Keep server input working even if an old shared UI module remains on disk.
if type(UI.hit) ~= "function" then
  UI.hit = function(buttons, x, y)
    if type(buttons) ~= "table" or type(x) ~= "number" or type(y) ~= "number" then return nil end
    for _, item in ipairs(buttons) do
      if type(item) == "table" and type(item.x) == "number"
        and type(item.y) == "number" and type(item.w) == "number"
        and type(item.h) == "number"
        and x >= item.x and x < item.x + item.w
        and y >= item.y and y < item.y + item.h then
        return item.action
      end
    end
    return nil
  end
end
local Store=dofile("/CrystalOS/common/storage.lua")
local Net=dofile("/CrystalOS/common/network.lua")
local db=Store.load("/CrystalOS/server.dat",{devices={},billing={mode="time",timeRate=1,usageRate=1,planCredits=100,planPeriod="daily"},lastTick=os.epoch("utc"),nextPlanAt=os.epoch("utc")+86400000})
db.devices=db.devices or {}; db.billing=db.billing or {}
local defaults={mode="time",timeRate=1,usageRate=1,planCredits=100,planPeriod="daily"}
for k,v in pairs(defaults) do if db.billing[k]==nil then db.billing[k]=v end end
local modem=Net.open()
local online={}
local function save() Store.save("/CrystalOS/server.dat",db) end
local function find(id)
  for _,d in ipairs(db.devices) do if d.id==id then return d end end
end
local function sendStatus(id,d)
  if modem then Net.send(id,"status",{approved=d.approved==true,credits=d.credits or 0,blocked=not d.approved or (d.credits or 0)<=0}) end
end
local function processNetwork()
  if not modem then return end
  local id,kind,data=Net.receive(0.05)
  if id and kind=="hello" then
    local d=find(id)
    if not d then
      d={id=id,name=tostring(data.name or ("Computer "..id)),approved=false,credits=0,created=os.epoch("utc"),lastSeen=os.epoch("utc")}
      db.devices[#db.devices+1]=d
    else
      d.name=tostring(data.name or d.name); d.lastSeen=os.epoch("utc")
    end
    online[id]=os.clock(); sendStatus(id,d); save()
  elseif id and kind=="usage" then
    local d=find(id)
    if d and d.approved and db.billing.mode=="usage" then
      d.credits=math.max(0,(d.credits or 0)-(tonumber(db.billing.usageRate) or 0))
      sendStatus(id,d); save()
    end
  end
end
local function accountTick()
  local now=os.epoch("utc")
  local elapsed=math.max(0,math.min(5,(now-(db.lastTick or now))/1000))
  db.lastTick=now
  if db.billing.mode=="time" then
    for _,d in ipairs(db.devices) do
      if d.approved and online[d.id] and os.clock()-online[d.id]<8 then
        d.credits=math.max(0,(d.credits or 0)-(tonumber(db.billing.timeRate) or 0)*elapsed/60)
        sendStatus(d.id,d)
      end
    end
  elseif db.billing.mode=="plan" then
    local period=db.billing.planPeriod
    local days=period=="weekly" and 7 or (period=="monthly" and 30 or 1)
    if now>=(db.nextPlanAt or now+days*86400000) then
      for _,d in ipairs(db.devices) do
        if d.approved then d.credits=tonumber(db.billing.planCredits) or 0; sendStatus(d.id,d) end
      end
      db.nextPlanAt=now+days*86400000
    end
  end
  save()
end
local function billingScreen()
  while true do
    local w,h=UI.frame("Regras de créditos","CONFIGURAÇÃO")
    UI.label(2,4,"Modo ativo: "..db.billing.mode,colors.yellow)
    UI.label(2,6,"Escolha o modelo de cobrança:")
    local b={
      UI.button(2,8,math.min(18,w-3),"Por tempo","time",colors.blue),
      UI.button(22,8,math.min(18,w-23),"Por utilização","usage",colors.purple),
      UI.button(2,12,math.min(18,w-3),"Por plano","plan",colors.green),
      UI.button(22,12,math.min(18,w-23),"Editar valores","edit",colors.orange),
      UI.button(2,h-4,18,"Voltar","back",colors.gray)
    }
    local a=UI.click(b)
    if a=="back" then return end
    if a=="time" or a=="usage" or a=="plan" then db.billing.mode=a; save()
    elseif a=="edit" then
      if db.billing.mode=="time" then
        db.billing.timeRate=tonumber(UI.ask("Créditos por minuto",db.billing.timeRate)) or db.billing.timeRate
      elseif db.billing.mode=="usage" then
        db.billing.usageRate=tonumber(UI.ask("Créditos por aplicativo",db.billing.usageRate)) or db.billing.usageRate
      else
        db.billing.planCredits=tonumber(UI.ask("Créditos por período",db.billing.planCredits)) or db.billing.planCredits
        db.billing.planPeriod=UI.ask("Período: daily/weekly/monthly",db.billing.planPeriod)
        local days=db.billing.planPeriod=="weekly" and 7 or (db.billing.planPeriod=="monthly" and 30 or 1)
        db.nextPlanAt=os.epoch("utc")+days*86400000
      end
      save()
    end
  end
end
local function deviceScreen(index)
  local d=db.devices[index]; if not d then return end
  while true do
    local w,h=UI.frame(d.name,"COMPUTADOR "..d.id)
    UI.label(2,4,"ID: "..d.id)
    UI.label(2,5,"Estado: "..(d.approved and "AUTORIZADO" or "PENDENTE"))
    UI.label(2,6,"Créditos: "..string.format("%.2f",d.credits or 0))
    UI.label(2,7,"Último contato: "..tostring(d.lastSeen or "nunca"))
    local b={
      UI.button(2,9,18,d.approved and "Revogar acesso" or "Autorizar","toggle",d.approved and colors.red or colors.green),
      UI.button(22,9,18,"Adicionar créditos","add",colors.blue),
      UI.button(2,13,18,"Definir saldo","set",colors.orange),
      UI.button(22,13,18,"Negar/remover","remove",colors.red),
      UI.button(2,h-4,18,"Voltar","back",colors.gray)
    }
    local a=UI.click(b)
    if a=="back" then return
    elseif a=="toggle" then d.approved=not d.approved; d.denied=false; sendStatus(d.id,d); save()
    elseif a=="add" then d.credits=math.max(0,(d.credits or 0)+(tonumber(UI.ask("Adicionar créditos",10)) or 0)); sendStatus(d.id,d); save()
    elseif a=="set" then d.credits=math.max(0,tonumber(UI.ask("Novo saldo",d.credits or 0)) or 0); sendStatus(d.id,d); save()
    elseif a=="remove" then d.approved=false; d.denied=true; sendStatus(d.id,d); save(); return end
  end
end
local function devicesScreen()
  while true do
    local w,h=UI.frame("Computadores","REDE")
    local buttons={}; local y=4
    for i,d in ipairs(db.devices) do
      if y+2<h-3 then
        local connected=online[d.id] and os.clock()-online[d.id]<8
        UI.label(2,y,d.name.."  #"..d.id.."  "..(connected and "ONLINE" or "OFFLINE").."  "..(d.approved and "AUTORIZADO" or (d.denied and "NEGADO" or "PENDENTE")),d.approved and colors.lime or colors.orange)
        buttons[#buttons+1]=UI.button(math.max(2,w-18),y,16,"Detalhes",i,colors.blue)
        y=y+4
      end
    end
    if #db.devices==0 then UI.label(2,5,"Nenhum computador registrado.",colors.gray) end
    buttons[#buttons+1]=UI.button(2,h-4,18,"Voltar","back",colors.gray)
    local a=UI.click(buttons)
    if a=="back" then return elseif type(a)=="number" then deviceScreen(a) end
  end
end
while true do
  processNetwork(); accountTick()
  local w,h=UI.frame("Painel de administração","SERVIDOR")
  local pending,approved=0,0
  for _,d in ipairs(db.devices) do if d.approved then approved=approved+1 else pending=pending+1 end end
  UI.label(2,4,"Computadores cadastrados: "..#db.devices)
  UI.label(2,5,"Autorizados: "..approved,colors.lime)
  UI.label(2,6,"Pendentes/negados: "..pending,colors.orange)
  UI.label(2,7,"Cobrança: "..db.billing.mode,colors.yellow)
  local b={
    UI.button(2,10,22,"Computadores","devices",colors.blue),
    UI.button(27,10,22,"Créditos e cobrança","billing",colors.purple),
    UI.button(2,14,22,"Salvar dados","save",colors.green),
    UI.button(27,14,22,"Sair","exit",colors.red)
  }
  os.startTimer(0.5)
  local event,button,x,y=os.pullEvent()
  local action=nil
  if event=="mouse_click" or event=="monitor_touch" then action=UI.hit(b,x,y) end
  if action=="devices" then devicesScreen()
  elseif action=="billing" then billingScreen()
  elseif action=="save" then save()
  elseif action=="exit" then save(); term.setBackgroundColor(colors.black); term.clear(); return end
end
