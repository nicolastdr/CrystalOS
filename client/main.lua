local UI=dofile("/CrystalOS/common/ui.lua")
local Store=dofile("/CrystalOS/common/storage.lua")
local Net=dofile("/CrystalOS/common/network.lua")
local profile=Store.load("/CrystalOS/profile.dat",{role="client"})
local state=Store.load("/CrystalOS/client.dat",{name=os.getComputerLabel() or ("Computador "..os.getComputerID()),serverId=nil,approved=false,credits=0,blocked=true})
local modem=Net.open()
local function sendHello()
  if modem then
    if state.serverId then Net.send(state.serverId,"hello",{id=os.getComputerID(),name=state.name,version=profile.version})
    else Net.broadcast("hello",{id=os.getComputerID(),name=state.name,version=profile.version}) end
  end
end
local function refresh()
  if not modem then return end
  sendHello()
  local id,kind,data=Net.receive(2)
  if kind=="status" and (not state.serverId or id==state.serverId) then
    state.serverId=id; state.approved=data.approved==true; state.credits=tonumber(data.credits) or 0
    state.blocked=data.blocked==true or not state.approved or state.credits<=0
    Store.save("/CrystalOS/client.dat",state)
  end
end
local function apps()
  local w,h=UI.frame("Aplicativos","CLIENTE")
  local buttons={}
  local names={"Arquivos","Informações","Configurações"}
  for i,n in ipairs(names) do buttons[#buttons+1]=UI.button(3,5+(i-1)*4,math.min(w-4,22),n,n,colors.blue) end
  buttons[#buttons+1]=UI.button(3,h-4,18,"Voltar","back",colors.gray)
  local action=UI.click(buttons)
  if action=="Arquivos" then
    local _,hh=UI.frame("Arquivos")
    local row=4
    for _,f in ipairs(fs.list("/")) do
      if row<hh-4 then UI.label(2,row,f); row=row+1 end
    end
    local p=UI.ask("Nome do arquivo para abrir","")
    if p~="" and fs.exists("/"..p) and not fs.isDir("/"..p) then shell.run("edit","/"..p) end
  elseif action=="Informações" then
    local _,hh=UI.frame("Informações")
    UI.label(2,5,"Computador: "..os.getComputerID())
    UI.label(2,6,"Acesso: "..(state.approved and "Autorizado" or "Pendente"))
    UI.label(2,7,"Créditos: "..tostring(state.credits))
    UI.label(2,8,"Servidor: "..tostring(state.serverId or "não vinculado"))
    UI.button(2,hh-4,18,"Voltar","back",colors.gray)
    UI.click({{x=2,y=hh-4,w=18,h=3,action="back"}})
  elseif action=="Configurações" then
    state.name=UI.ask("Nome deste computador",state.name)
    Store.save("/CrystalOS/client.dat",state); sendHello()
  end
end
while true do
  refresh()
  local w,h=UI.frame("Desktop","v"..profile.version)
  UI.label(3,4,"Olá, "..state.name)
  UI.label(3,5,"Conexão: "..(modem and "Modem detectado" or "Sem modem"),colors.lightBlue)
  UI.label(3,6,"Créditos: "..string.format("%.2f",state.credits),colors.yellow)
  if not state.approved then UI.label(3,8,"Acesso aguardando autorização do servidor.",colors.orange)
  elseif state.blocked then UI.label(3,8,"Acesso bloqueado: créditos insuficientes.",colors.red)
  else UI.label(3,8,"Sistema autorizado.",colors.lime) end
  local buttons={}
  if state.approved and not state.blocked then buttons[#buttons+1]=UI.button(3,10,20,"Aplicativos","apps",colors.blue) end
  buttons[#buttons+1]=UI.button(3,h-4,20,"Atualizar conexão","refresh",colors.gray)
  buttons[#buttons+1]=UI.button(25,h-4,14,"Desligar","exit",colors.red)
  local action=UI.click(buttons)
  if action=="apps" then
    if state.serverId then Net.send(state.serverId,"usage",{}) end
    apps()
  elseif action=="refresh" then refresh()
  elseif action=="exit" then term.setBackgroundColor(colors.black); term.clear(); return end
end
