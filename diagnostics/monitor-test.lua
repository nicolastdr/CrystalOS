-- Crystal OS monitor input diagnostic
-- Run this from the computer's normal terminal.
local native = term.native()
local mon = peripheral.find("monitor")

term.redirect(native)
term.setTextColor(colors.white)
term.setBackgroundColor(colors.black)
term.clear()
term.setCursorPos(1, 1)

print("CRYSTAL OS - MONITOR TEST")
print("------------------------")

if not mon then
  print("ERRO: nenhum monitor encontrado.")
  return
end

local name = peripheral.getName(mon)
print("Monitor: " .. tostring(name))

local ok, err = pcall(function()
  mon.setGraphicsMode(1)
end)

if ok then
  print("CC: Graphics: ativado.")
else
  print("CC: Graphics: FALHOU")
  print(tostring(err))
end

local sizeOK, w, h = pcall(mon.getSize, true)
if sizeOK then
  print("Resolucao: " .. tostring(w) .. " x " .. tostring(h))
else
  print("Nao foi possivel ler a resolucao.")
end

print("")
print("Toque no monitor para testar.")
print("Ctrl+T para interromper.")
print("")

while true do
  local event, side, x, y = os.pullEventRaw()
  if event == "monitor_touch" then
    print("TOQUE DETECTADO!")
    print("Monitor: " .. tostring(side))
    print("X: " .. tostring(x) .. "  Y: " .. tostring(y))
    print("")
  elseif event == "peripheral_detach" then
    print("Monitor desconectado: " .. tostring(side))
  elseif event == "peripheral" then
    print("Periferico conectado: " .. tostring(side))
  end
end
