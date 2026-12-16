-- Crystal OS application runtime API v1
local R={}
function R.run(source,id,UI)
 if type(source)~="string" or #source>48000 then return false,"Invalid application package." end
 local api={colors=colors,ui={
  frame=function(...) return UI.frame(...) end,
  label=function(...) return UI.label(...) end,
  button=function(...) return UI.button(...) end,
  click=function(...) return UI.click(...) end,
  ask=function(...) return UI.ask(...) end
 }}
 local env={crystal=api,math=math,string=string,table=table,pairs=pairs,ipairs=ipairs,next=next,type=type,tostring=tostring,tonumber=tonumber,select=select,assert=assert,error=error,pcall=pcall,xpcall=xpcall,unpack=table.unpack}
 local chunk,err=load(source,"@"..tostring(id),"t",env)
 if not chunk then return false,err end
 local ok,entry=pcall(chunk)
 if not ok then return false,entry end
 if type(entry)~="function" then return false,"App must return a function(crystal)." end
 local ran,result=pcall(entry,api)
 if not ran then return false,result end
 return true
end
return R
