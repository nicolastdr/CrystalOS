local N={}
N.channel="crystal_os_v1"
function N.open()
  for _,side in ipairs(peripheral.getNames()) do
    if peripheral.getType(side)=="modem" then
      local ok=pcall(rednet.open,side)
      if ok then return side end
    end
  end
  return nil
end
function N.send(id,kind,data)
  rednet.send(id,{channel=N.channel,kind=kind,data=data or {}},N.channel)
end
function N.broadcast(kind,data)
  rednet.broadcast({channel=N.channel,kind=kind,data=data or {}},N.channel)
end
function N.receive(timeout)
  local id,msg=rednet.receive(N.channel,timeout)
  if type(msg)=="table" and msg.channel==N.channel then return id,msg.kind,msg.data or {} end
end
return N
