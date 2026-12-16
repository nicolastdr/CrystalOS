-- Crystal OS NEW installer
local BASE = "https://raw.githubusercontent.com/nicolastdr/CrystalOS/main/"
local function fetch(path)
  local response, err = http.get(BASE .. path, nil, true)
  if not response then error("Download falhou: " .. path .. " (" .. tostring(err) .. ")") end
  local data = response.readAll()
  response.close()
  return data
end
local function save(path, data)
  local dir = fs.getDir(path)
  if dir ~= "" and not fs.exists(dir) then fs.makeDir(dir) end
  local h = assert(fs.open(path, "w"), "Não foi possível gravar " .. path)
  h.write(data)
  h.close()
end
if not http then printError("Ative HTTP nas configurações do CC:Tweaked."); return end
term.clear()
term.setCursorPos(2, 2)
print("CRYSTAL OS | INSTALADOR")
print("Uma instalação nova, independente dos sistemas anteriores.")
print("")
print("Escolha o perfil:")
print("[ CLIENTE ]   [ SERVIDOR ]")
print("Clique em um botão ou use C/S.")
local choice
while not choice do
  local e, a = os.pullEvent()
  if e == "mouse_click" then
    if a == 1 then
      local _, y = term.getCursorPos()
      if y <= 6 then choice = "client" end
    end
  elseif e == "char" then
    if a:lower() == "c" then choice = "client" elseif a:lower() == "s" then choice = "server" end
  end
  if not choice then
    term.setCursorPos(2, 6); term.clearLine()
    term.setTextColor(colors.cyan); write("[ CLIENTE ]")
    term.setCursorPos(18, 6); term.setTextColor(colors.orange); write("[ SERVIDOR ]")
    term.setTextColor(colors.white)
    local ev, x, y = os.pullEvent("mouse_click")
    if y == 6 then choice = x < 17 and "client" or "server" end
  end
end
local ok, err = pcall(function()
  local manifest = fetch("manifest.txt")
  local list, first = {}, true
  for line in manifest:gmatch("[^\r\n]+") do
    if first then first = false else list[#list + 1] = line end
  end
  local wanted = {}
  for _, p in ipairs(list) do
    if p:match("^common/") or (choice == "client" and p:match("^client/")) or (choice == "server" and p:match("^server/")) then
      wanted[#wanted + 1] = p
    end
  end
  if fs.exists("/CrystalOS") then
    print("A pasta /CrystalOS existe.")
    print("Os arquivos do sistema serão substituídos; dados antigos serão mantidos.")
  end
  fs.makeDir("/CrystalOS")
  for i, p in ipairs(wanted) do
    term.setCursorPos(2, 9)
    term.clearLine()
    write("Baixando " .. p .. " (" .. i .. "/" .. #wanted .. ")")
    save("/CrystalOS/" .. p, fetch(p))
  end
  save("/CrystalOS/profile.dat", textutils.serialize({ role = choice, version = "0.2.0" }))
  save("/startup.lua", 'shell.run("/CrystalOS/' .. choice .. '/main.lua")\n')
end)
if not ok then printError(err); print("Instalação incompleta. Nenhum reboot foi executado."); return end
print("")
print("Instalação concluída. Reinicie o computador para iniciar o Crystal OS.")
