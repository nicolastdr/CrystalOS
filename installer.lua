-- Crystal OS installer 0.3.0
local VERSION="0.3.0"
local BASE="https://raw.githubusercontent.com/nicolastdr/CrystalOS/main/"
local function fetch(path)
  local response,err=http.get(BASE..path.."?v="..VERSION,nil,true)
  if not response then error("Download falhou: "..path.." ("..tostring(err)..")") end
  local data=response.readAll(); response.close(); return data
end
local function save(path,data)
  local dir=fs.getDir(path)
  if dir~="" and not fs.exists(dir) then fs.makeDir(dir) end
  local h=assert(fs.open(path,"w"),"Could not write "..path)
  h.write(data); h.close()
end
if not http then printError("Enable HTTP in CC:Tweaked settings."); return end
local choice
while not choice do
  term.setBackgroundColor(colors.black); term.clear()
  term.setCursorPos(2,2); term.setTextColor(colors.cyan); print("CRYSTAL OS "..VERSION)
  term.setCursorPos(2,4); term.setTextColor(colors.white); print("Escolha o tipo deste computador:")
  term.setCursorPos(3,7); term.setBackgroundColor(colors.blue); write("       CLIENTE       ")
  term.setCursorPos(27,7); term.setBackgroundColor(colors.orange); write("       SERVIDOR      ")
  term.setBackgroundColor(colors.black); term.setTextColor(colors.gray)
  term.setCursorPos(2,10); print("Tap one option.")
  local e,button,x,y=os.pullEvent()
  if e=="mouse_click" and button==1 and y==7 then
    if x>=3 and x<23 then choice="client"
    elseif x>=27 and x<48 then choice="server" end
  elseif e=="monitor_touch" and y==7 then
    if x>=3 and x<23 then choice="client"
    elseif x>=27 and x<48 then choice="server" end
  end
end
local ok,err=pcall(function()
  local manifest=fetch("manifest.txt")
  local list,first={},true
  for line in manifest:gmatch("[^\r\n]+") do
    if first then first=false else list[#list+1]=line end
  end
  local wanted={}
  for _,p in ipairs(list) do
    if p:match("^common/") or p:match("^apps/") or (choice=="client" and p:match("^client/")) or (choice=="server" and p:match("^server/")) then
      wanted[#wanted+1]=p
    end
  end
  fs.makeDir("/CrystalOS")
  fs.makeDir("/CrystalOS/apps")
  fs.makeDir("/CrystalOS/arquivos do usuario")
  for i,p in ipairs(wanted) do
    term.setBackgroundColor(colors.black); term.clear()
    term.setCursorPos(2,3); term.setTextColor(colors.cyan); print("CRYSTAL OS | ATUALIZANDO "..VERSION)
    term.setCursorPos(2,6); term.setTextColor(colors.white); write("Baixando "..p.." ("..i.."/"..#wanted..")")
    save("/CrystalOS/"..p,fetch(p))
  end
  save("/CrystalOS/profile.dat",textutils.serialize({role=choice,version=VERSION}))
  save("/startup.lua",'shell.run("/CrystalOS/'..choice..'/main.lua")\n')
end)
if not ok then printError(err); print("Update incomplete. Saved data was preserved."); return end
term.setBackgroundColor(colors.black); term.clear(); term.setCursorPos(2,4)
print("Crystal OS "..VERSION.." instalado.")
print("Reinicie o computador.")
