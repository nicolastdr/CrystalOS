-- Rednet bootstrap (basic connectivity only)
local M = {}
local config
local modemSide
function M.init(cfg)
  config = cfg
  for _, name in ipairs(peripheral.getNames()) do
    if peripheral.getType(name) == "modem" then
      local ok, modem = pcall(peripheral.wrap, name)
      if ok and modem then
        modemSide = name
        if not rednet.isOpen(name) then pcall(rednet.open, name) end
        break
      end
    end
  end
end
function M.menu()
  print("REDE CRYSTAL OS")
  print("Papel: " .. tostring(config.role))
  print("ID deste computador: " .. os.getComputerID())
  print("Modem: " .. tostring(modemSide or "não encontrado"))
  print("Rednet: " .. (modemSide and "inicializado" or "indisponível"))
  if config.role == "server" then
    print("Este computador está marcado como servidor.")
    print("Serviços remotos ainda não estão ativos nesta versão.")
  else
    print("Cliente configurado. Pareamento com servidor será adicionado depois.")
  end
  write("Enter para voltar...")
  read()
end
return M
