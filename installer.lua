-- Crystal OS Installer 0.1.0
local BASE = "https://raw.githubusercontent.com/nicolastdr/CrystalOS/main/"
local ROOT = "/CrystalOS"
local function say(s) print("[Crystal OS] " .. s) end
local function get(url)
  if not http then error("HTTP está desativado nas configurações do CC:Tweaked.") end
  local r, err = http.get(url, nil, true)
  if not r then error("Falha ao baixar " .. url .. ": " .. tostring(err)) end
  local body = r.readAll()
  r.close()
  return body
end
local function save(path, data)
  local dir = fs.getDir(path)
  if dir ~= "" and not fs.exists(dir) then fs.makeDir(dir) end
  local h = fs.open(path, "w")
  if not h then error("Não foi possível gravar " .. path) end
  h.write(data)
  h.close()
end
local ok, err = pcall(function()
  term.clear()
  term.setCursorPos(1, 1)
  say("Instalador 0.1.0")
  say("Verificando conexão...")
  local manifest = get(BASE .. "manifest.txt")
  local lines = {}
  for line in manifest:gmatch("[^\r\n]+") do
    if line ~= "" and not line:match("^#") then lines[#lines + 1] = line end
  end
  local version = table.remove(lines, 1)
  if not version then error("Manifesto vazio ou inválido.") end
  say("Versão disponível: " .. version)
  print("Tipo deste computador:")
  print("1 - Servidor")
  print("2 - Cliente")
  write("Escolha [1/2]: ")
  local choice = read()
  while choice ~= "1" and choice ~= "2" do
    write("Digite 1 ou 2: ")
    choice = read()
  end
  if fs.exists(ROOT) then
    print("A pasta " .. ROOT .. " já existe.")
    write("Substituir os arquivos do sistema? [s/N]: ")
    local confirm = read()
    if confirm:lower() ~= "s" then error("Instalação cancelada pelo usuário.") end
  end
  fs.makeDir(ROOT)
  for i, path in ipairs(lines) do
    say("Baixando " .. path .. " (" .. i .. "/" .. #lines .. ")")
    save(ROOT .. "/" .. path, get(BASE .. path))
  end
  save(ROOT .. "/config.dat", textutils.serialize({
    version = version,
    role = choice == "1" and "server" or "client",
    serverId = nil,
    monitor = "auto"
  }))
  save("/startup.lua", 'shell.run("/CrystalOS/system/kernel.lua")\n')
  say("Instalação concluída. Reiniciando...")
  sleep(2)
  os.reboot()
end)
if not ok then
  printError(err)
  print("A instalação não foi concluída.")
end
