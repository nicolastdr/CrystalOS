-- Crystal OS application runtime API v1.1
local R={}
function R.run(source,id,UI,context)
 if type(source)~="string" or #source>48000 then return false,"Invalid application package." end
 context=context or {}
 local Utilities=dofile("/CrystalOS/common/utilities.lua")
 local Audio=dofile("/CrystalOS/common/audio.lua")
 local utils=Utilities.new(UI,id)
 local api={colors=colors,utils=utils,audio=Audio,ui={
  frame=function(...) return UI.frame(...) end,
  label=function(...) return UI.label(...) end,
  button=function(...) return UI.button(...) end,
  -- The universal X is a hard navigation action for custom applications too.
  click=function(...)
   local action=UI.click(...)
   if action=="back" then error("__CRYSTAL_UNIVERSAL_BACK__",0) end
   return action
  end,
  ask=function(...) return utils.keyboard(...) end
 }}
 api.device={id=os.getComputerID(),name=context.name or os.getComputerLabel() or ("Computer "..os.getComputerID()),code=context.code}
 api.net={}
 function api.net.request(kind,data,expected,timeout)
  if not context.serverId then return nil,"No server is linked." end
  if not rednet then return nil,"Rednet is unavailable." end
  rednet.send(context.serverId,{channel="crystal_os_v1",kind=kind,data=data or {}},"crystal_os_v1")
  local deadline=os.clock()+(timeout or 5)
  while os.clock()<deadline do
   local remaining=math.max(0.1,deadline-os.clock())
   local sender,msg=rednet.receive("crystal_os_v1",remaining)
   if sender and type(msg)=="table" and msg.channel=="crystal_os_v1" then
    if sender==context.serverId and msg.kind==expected then return msg.data or {} end
    if sender==context.serverId and msg.kind=="standalone_chat_error" then return nil,tostring((msg.data or {}).message or "Server rejected the request.") end
    os.queueEvent("rednet_message",sender,msg,"crystal_os_v1")
   end
  end
  return nil,"The server did not respond before the timeout."
 end
 local env={crystal=api,rednet=rednet,os=os,dofile=dofile,peripheral=peripheral,math=math,string=string,table=table,pairs=pairs,ipairs=ipairs,next=next,type=type,tostring=tostring,tonumber=tonumber,select=select,assert=assert,error=error,pcall=pcall,xpcall=xpcall,unpack=table.unpack}
 local chunk,err=load(source,"@"..tostring(id),"t",env)
 if not chunk then return false,err end
 local ok,entry=pcall(chunk)
 if not ok then return false,entry end
 if type(entry)~="function" then return false,"App must return a function(crystal)." end
 local ran,result=pcall(entry,api)
 if not ran and tostring(result):find("__CRYSTAL_UNIVERSAL_BACK__",1,true) then return true,"back" end
 if not ran then return false,result end
 return true
end
return R
