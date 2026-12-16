local UI=dofile("/CrystalOS/common/ui.lua")
local Store=dofile("/CrystalOS/common/storage.lua")
local Net=dofile("/CrystalOS/common/network.lua")
local db=Store.load("/CrystalOS/server.dat",{devices={},billing={mode="time",timeRate=1,usageRate=1,planCredits=100,planPeriod="daily"},lastTick=os.clock()})
db.devices=db.devices or {}; db.billing=db.billing or {}
local defaults={mode="time",timeRate=1,usageRate=1,planCredits=100,planPeriod="daily"}
for k,v in pairs(defaults) do if db.billing[k]==nil then db.billing[k]=v end end
local modem=Net.open()
local function save() Store.save("/CrystalOS/server.dat",db) end
local function find(id)
  for _,d in pairs(db.devices) do if d.id==id then return d end end
end
local function sendStatus(id,d)
  if modem then Net.send(id,"status",{approved=d.approved,credits=d.credits or 0,blocked=not d.approved or (d.credits or 0)<=0}) end
end
local function processNetwork()
  if not modem then return end
  local id,kind,data=Net.receive(0.1)
  if id and kind=="hello" then
    local d=find(id)
    if not d then
      d={id=id,name=tostring(data.name or ("Computer "..id)),approved=false,credits=0,created=os.epoch("utc"),lastSeen=os.epoch("utc")}
      db.devices[#db.devices+1]=d; save()
    else
      d.name=tostring(data.name or d.name); d.lastSeen=os.epoch("utc")
    end
    sendStatus(id,d)
  elseif id and kind=="usage" then
    local d=find(id)
    if d and d.approved then
      d.credits=math.max(0,(d.credits or 0)-math.max(0,tonumber(data.amount) or 0)); sendStatus(id,d); save()
    end
  end
end
local function billingScreen()
  while true do
    local w,h=UI.frame("Regras de créditos","CONFIGURAÇÃO")
    UI.label(2,4,"Modo ativo: "..db.billing.mode,colors.yellow)
    UI.label(2,6,"Escolha um modelo de cobrança:")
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
        db.billing.usageRate=tonumber(UI.ask("Créditos por ação/uso",db.billing.usageRate)) or db.billing.usageRate
      else
        db.billing.planCredits=tonumber(UI.ask("Créditos por período",db.billing.planCredits)) or db.billing.planCredits
        db.billing.planPeriod=UI.ask("Período (daily/weekly/monthly)",db.billing.planPeriod)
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
    UI.label(2,6,"Créditos: "..tostring(d.credits or 0))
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
    elseif a=="toggle" then d.approved=not d.approved; sendStatus(d.id,d); save()
    elseif a=="add" then d.credits=math.max(0,(d.credits or 0)+(tonumber(UI.ask("Adicionar créditos",10)) or 0)); sendStatus(d.id,d); save()
    elseif a=="set" then d.credits=math.max(0,tonumber(UI.ask("Novo saldo",d.credits or 0)) or 0); sendStatus(d.id,d); save()
    elseif a=="remove" then d.approved=false; d.denied=true; sendStatus(d.id,d); save(); return end
  end
end
local function devicesScreen()
  while true do
    local w,h=UI.frame("Computadores","REDE")
    local buttons={}
    local y=4
    for i,d in ipairs(db.devices) do
      if y+2<h-3 then
        UI.label(2,y,d.name.."  #"..d.id.."  "..(d.approved and "AUTORIZADO" or "PENDENTE"),d.approved and colors.lime or colors.orange)
        buttons[#buttons+1]=UI.button(math.max(2,w-18),y,16,"Detalhes",i,colors.blue)
        y=y+4
      end
    end
    if #db.devices==0 then UI.label(2,5,"Nenhum computador registrado. Aguardando solicitações...",colors.gray) end
    buttons[#buttons+1]=UI.button(2,h-4,18,"Voltar","back",colors.gray)
    local a=UI.click(buttons)
    if a=="back" then return elseif type(a)=="number" then deviceScreen(a) end
  end
end
while true do
  processNetwork()
  local w,h=UI.frame("Painel de administração","SERVIDOR")
  local pending,approved=0,0
  for _,d in ipairs(db.devices) do if d.approved then approved=approved+1 else pending=pending+1 end end
  UI.label(2,4,"Computadores cadastrados: "..#db.devices)
  UI.label(2,5,"Autorizados: "..approved,colors.lime)
  UI.label(2,6,"Aguardando/negados: "..pending,colors.orange)
  UI.label(2,7,"Cobrança: "..db.billing.mode,colors.yellow)
  local b={
    UI.button(2,10,22,"Computadores","devices",colors.blue),
    UI.button(27,10,22,"Créditos e cobrança","billing",colors.purple),
    UI.button(2,14,22,"Salvar dados","save",colors.green),
    UI.button(27,14,22,"Sair","exit",colors.red)
  }
  local timer=os.startTimer(0.2)
  local event,a=os.pullEvent()
  if event=="mouse_click" then
    for _,v in ipairs(b) do
      if a>=v.x and a<v.x+v.w then
        local _,y=term.getCursorPos()
        if y>=v.y and y<v.y+v.h then
          if v.action=="devices" then devicesScreen()
          elseif v.action=="billing" then billingScreen()
          elseif v.action=="save" then save()
          elseif v.action=="exit" then save(); term.setBackgroundColor(colors.black); term.clear(); return end
        end
      end
    end
  elseif event=="monitor_touch" then
    local x,y=a,select(1,...)
  end
end
