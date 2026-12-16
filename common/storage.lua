local S = {}
function S.load(path, fallback)
  if not fs.exists(path) then return fallback end
  local h=fs.open(path,"r"); if not h then return fallback end
  local raw=h.readAll(); h.close()
  local ok,data=pcall(textutils.unserialize,raw)
  if ok and type(data)=="table" then return data end
  return fallback
end
function S.save(path,data)
  local dir=fs.getDir(path); if dir~="" and not fs.exists(dir) then fs.makeDir(dir) end
  local h=assert(fs.open(path,"w")); h.write(textutils.serialize(data)); h.close()
end
return S
