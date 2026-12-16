-- Built-in applications
local M = {}
local function pause() print(""); write("Enter para voltar..."); read() end
local function files()
  while true do
    term.clear()
    print("GERENCIADOR DE ARQUIVOS")
    write("Caminho (vazio = sair): ")
    local path = read()
    if path == "" then return end
    path = shell.resolve(path)
    if not fs.exists(path) then print("Caminho não encontrado."); pause()
    elseif fs.isDir(path) then
      print("Conteúdo de " .. path)
      for _, name in ipairs(fs.list(path)) do print((fs.isDir(fs.combine(path, name)) and "[+] " or "    ") .. name) end
      pause()
    else
      local h = fs.open(path, "r")
      if h then print(h.readAll()); h.close() else print("Não foi possível abrir."); end
      pause()
    end
  end
end
local function terminal()
  while true do
    write("crystal> ")
    local line = read()
    if line == "exit" then return end
    if line ~= "" then
      local ok, err = pcall(function() shell.run(line) end)
      if not ok then printError(err) end
    end
  end
end
local function settings(config)
  print("CONFIGURAÇÕES")
  print("Papel: " .. tostring(config.role))
  print("Monitor atual: " .. tostring(config.monitor or "auto"))
  print("1 - Alternar terminal/monitor automático")
  print("2 - Alterar papel servidor/cliente")
  print("Enter - voltar")
  local v = read()
  if v == "1" then
    config.monitor = config.monitor == "auto" and "terminal" or "auto"
  elseif v == "2" then
    config.role = config.role == "server" and "client" or "server"
  else return end
  local h = fs.open("/CrystalOS/config.dat", "w")
  h.write(textutils.serialize(config))
  h.close()
  print("Configuração salva.")
  pause()
end
local function systemInfo()
  print("INFORMAÇÕES DO SISTEMA")
  print("Computador: " .. os.getComputerID())
  print("Label: " .. tostring(os.getComputerLabel() or "(sem nome)"))
  print("CC:Tweaked: " .. tostring(_HOST or "desconhecido"))
  print("Memória livre: " .. tostring(collectgarbage("count")) .. " KiB em uso Lua")
  pause()
end
local registry = {
  ["Gerenciador de arquivos"] = files,
  ["Terminal"] = terminal,
  ["Configurações"] = settings,
  ["Monitor do sistema"] = systemInfo
}
function M.list()
  return { "Gerenciador de arquivos", "Terminal", "Configurações", "Monitor do sistema" }
end
function M.open(name, config)
  if registry[name] then registry[name](config) end
end
return M
