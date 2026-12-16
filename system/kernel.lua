-- Crystal OS kernel
local ROOT = "/CrystalOS"
local function loadConfig()
  local p = ROOT .. "/config.dat"
  if not fs.exists(p) then return { version = "0.1.0", role = "client", monitor = "auto" } end
  local h = fs.open(p, "r")
  local raw = h.readAll()
  h.close()
  local ok, value = pcall(textutils.unserialize, raw)
  if ok and type(value) == "table" then return value end
  return { version = "0.1.0", role = "client", monitor = "auto" }
end
local config = loadConfig()
local function run()
  local ui = dofile(ROOT .. "/system/ui.lua")
  local apps = dofile(ROOT .. "/system/apps.lua")
  local network = dofile(ROOT .. "/system/network.lua")
  network.init(config)
  ui.start(config, apps, network)
end
while true do
  local ok, err = xpcall(run, function(e)
    return tostring(e) .. "\n" .. (debug and debug.traceback and debug.traceback() or "")
  end)
  if ok then break end
  term.redirect(term.native())
  term.setBackgroundColor(colors.black)
  term.setTextColor(colors.white)
  term.clear()
  print("Crystal OS encontrou um erro:")
  printError(err)
  print("")
  print("R - Reiniciar sistema")
  print("Q - Encerrar no terminal")
  local key = read()
  if key:lower() == "q" then break end
end
