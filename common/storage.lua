local S = {}
function S.load(path, fallback)
  if not fs.exists(path) then return fallback end
  local h=fs.open(path,"r"); if not h then return fallback end
  local raw=h.readAll(); h.close()
  local ok,data=pcall(textutils.unserialize,raw)
  if ok and type(data)=="table" then return data end
  -- Recover the previous valid copy if the primary file was interrupted.
  local backup=path..".bak"
  if fs.exists(backup) then
    local b=fs.open(backup,"r")
    if b then
      local old=b.readAll(); b.close()
      local valid,restored=pcall(textutils.unserialize,old)
      if valid and type(restored)=="table" then return restored end
    end
  end
  return fallback
end
function S.save(path,data)
  local dir=fs.getDir(path)
  if dir~="" and not fs.exists(dir) then fs.makeDir(dir) end

  -- Serialize before opening any file, so serialization errors cannot truncate saved data.
  local ok,raw=pcall(textutils.serialize,data)
  if not ok then error(raw,0) end

  local temp=path..".tmp"
  local backup=path..".bak"
  local h=assert(fs.open(temp,"w"))
  local wrote,writeError=pcall(h.write,raw)
  h.close()
  if not wrote then
    if fs.exists(temp) then fs.delete(temp) end
    error(writeError,0)
  end

  if fs.exists(backup) then fs.delete(backup) end
  if fs.exists(path) then fs.move(path,backup) end
  local moved,moveError=pcall(fs.move,temp,path)
  if not moved then
    if fs.exists(path) then fs.delete(path) end
    if fs.exists(backup) then fs.move(backup,path) end
    error(moveError,0)
  end
end
return S
