-- Desktop and display handling
local M = {}
local function chooseDisplay(mode)
  if mode == "terminal" then return term.native() end
  if mode == "monitor" then
    local names = peripheral.getNames()
    for _, name in ipairs(names) do
      if peripheral.getType(name) == "monitor" then
        local ok, obj = pcall(peripheral.wrap, name)
        if ok and obj then return obj end
      end
    end
  end
  if mode == "auto" or mode == nil then
    for _, name in ipairs(peripheral.getNames()) do
      if peripheral.getType(name) == "monitor" then
        local ok, obj = pcall(peripheral.wrap, name)
        if ok and obj then return obj end
      end
    end
  end
  return term.native()
end
function M.start(config, apps, network)
  local display = chooseDisplay(config.monitor or "auto")
  term.redirect(display)
  if display.setTextScale then pcall(display.setTextScale, 0.5) end
  local function draw()
    term.setBackgroundColor(colors.black)
    term.setTextColor(colors.white)
    term.clear()
    local w, h = term.getSize()
    term.setCursorPos(2, 1)
    term.setTextColor(colors.cyan)
    write("CRYSTAL OS")
    term.setTextColor(colors.lightGray)
    term.setCursorPos(2, 2)
    write("v" .. tostring(config.version or "0.1.0") .. " | " .. tostring(config.role))
    term.setCursorPos(2, 4)
    print("Aplicativos")
    local names = apps.list()
    for i, name in ipairs(names) do
      term.setCursorPos(3, 5 + i)
      term.setTextColor(colors.lime)
      write(tostring(i) .. ". ")
      term.setTextColor(colors.white)
      write(name)
    end
    term.setCursorPos(2, h - 2)
    term.setTextColor(colors.gray)
    write("Digite o número do app ou N para rede / S para sair")
    term.setCursorPos(2, h - 1)
    term.setTextColor(colors.white)
    write("> ")
  end
  while true do
    draw()
    local choice = read()
    if choice:lower() == "s" then break
    elseif choice:lower() == "n" then network.menu()
    else
      local index = tonumber(choice)
      local names = apps.list()
      if index and names[index] then
        term.clear()
        local ok, err = pcall(apps.open, names[index], config)
        if not ok then printError(err) end
        print("")
        print("Pressione Enter para voltar.")
        read()
      end
    end
  end
  term.redirect(term.native())
  term.clear()
end
return M
