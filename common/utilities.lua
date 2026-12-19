-- Crystal Utilities API 1.0
-- Shared helpers for Screen Mode applications.
local function create(UI, appId)
 local U={}
 local function clamp(v,a,b) return math.max(a,math.min(b,v)) end
 local function fit(s,n)
  s=tostring(s or "")
  if #s>n then return s:sub(1,math.max(0,n-3)).."..." end
  return s
 end
 local function safeCall(fn,...)
  if type(fn)~="function" then return false,"Expected a function." end
  return pcall(fn,...)
 end

 -- VIRTUAL KEYBOARD
 -- keyboard(title, prefilledText, options) -> string | nil
 function U.keyboard(title,prefilled,options)
  options=type(options)=="table" and options or {}
  local value=tostring(prefilled or "")
  local maxLength=math.max(1,tonumber(options.maxLength) or 120)
  local numeric=options.numeric==true
  local allowSpace=options.allowSpace~=false and not numeric
  local shift=false
  local rows=numeric and {"123","456","789","0.-"} or {"1234567890","qwertyuiop","asdfghjkl","zxcvbnm"}
  while true do
   local w,h=UI.frame(tostring(title or "TEXT INPUT"),options.subtitle or "KEYBOARD")
   UI.label(2,4,fit(options.label or "Type below:",w-3),colors.cyan)
   local boxWidth=math.max(1,w-4)
   UI.label(2,6,fit(value=="" and (options.placeholder or "_") or value,boxWidth),colors.white)
   local buttons={}
   local keyTop=8
   if h<15 then keyTop=math.max(5,h-8) end
   for row,line in ipairs(rows) do
    local count=#line
    local gap=w>=36 and 1 or 0
    local bw=math.max(1,math.floor((w-4-(count-1)*gap)/count))
    local total=count*bw+(count-1)*gap
    local start=math.max(2,math.floor((w-total)/2)+1)
    for i=1,count do
     local ch=line:sub(i,i)
     if shift and ch:match("%a") then ch=ch:upper() end
     buttons[#buttons+1]=UI.button(start+(i-1)*(bw+gap),keyTop+row-1,bw,ch,"key:"..ch,colors.blue,1)
    end
   end
   local controlY=math.min(h-4,keyTop+#rows)
   if numeric then
    buttons[#buttons+1]=UI.button(2,controlY,math.max(6,math.floor(w*.25)),"DELETE","delete",colors.orange,1)
    buttons[#buttons+1]=UI.button(math.floor(w*.38),controlY,math.max(6,math.floor(w*.22)),"CLEAR","clear",colors.gray,1)
   else
    buttons[#buttons+1]=UI.button(2,controlY,math.max(6,math.floor(w*.20)),shift and "LOWER" or "SHIFT","shift",colors.purple,1)
    if allowSpace then buttons[#buttons+1]=UI.button(math.floor(w*.28),controlY,math.max(7,math.floor(w*.27)),"SPACE","space",colors.gray,1) end
    buttons[#buttons+1]=UI.button(math.max(2,w-math.max(6,math.floor(w*.20))-1),controlY,math.max(6,math.floor(w*.20)),"DELETE","delete",colors.orange,1)
   end
   local actionY=h-2
   buttons[#buttons+1]=UI.button(2,actionY,math.max(7,math.floor((w-6)*.30)),"CANCEL","cancel",colors.gray,1)
   buttons[#buttons+1]=UI.button(math.max(2,w-math.max(8,math.floor((w-6)*.38))-1),actionY,math.max(8,math.floor((w-6)*.38)),"DONE","done",colors.green,1)
   local action=UI.click(buttons)
   if action=="cancel" or action=="back" then return nil
   elseif action=="done" then
    if options.allowEmpty==false and value=="" then
     UI.label(2,h-4,options.emptyMessage or "Please enter a value.",colors.red)
     sleep(0.6)
    else return value end
   elseif action=="shift" then shift=not shift
   elseif action=="space" then if #value<maxLength then value=value.." " end
   elseif action=="delete" then value=value:sub(1,-2)
   elseif action=="clear" then value=""
   elseif type(action)=="string" and action:sub(1,4)=="key:" then
    local ch=action:sub(5)
    if #value<maxLength and (not numeric or ch:match("^[%d%.%-]$")) then value=value..ch end
   end
  end
 end
 U.input=U.keyboard
 function U.number(title,initial,options)
  options=type(options)=="table" and options or {}; options.numeric=true
  local value=U.keyboard(title,tostring(initial or ""),options)
  if value==nil then return nil end
  local n=tonumber(value)
  if not n then return nil,"Invalid number." end
  if options.min then n=math.max(n,options.min) end
  if options.max then n=math.min(n,options.max) end
  return n
 end

 -- ANIMATION HELPERS
 function U.clamp(v,a,b) return clamp(v,a,b) end
 function U.lerp(a,b,t) return a+(b-a)*clamp(t,0,1) end
 function U.ease(t,kind)
  t=clamp(t,0,1)
  if kind=="in" then return t*t end
  if kind=="out" then return 1-(1-t)*(1-t) end
  if kind=="inOut" then return t<.5 and 2*t*t or 1-((-2*t+2)^2)/2 end
  if kind=="smooth" then return t*t*(3-2*t) end
  return t
 end
 function U.pulse(minimum,maximum,speed)
  minimum=tonumber(minimum) or 0; maximum=tonumber(maximum) or 1; speed=tonumber(speed) or 1
  local wave=(math.sin(os.clock()*speed*math.pi*2)+1)/2
  return U.lerp(minimum,maximum,wave)
 end
 function U.colorCycle(palette,speed)
  if type(palette)~="table" or #palette==0 then return colors.white end
  speed=tonumber(speed) or 1
  return palette[(math.floor(os.clock()*speed)%#palette)+1]
 end
 function U.animate(duration,fps,callback,easing)
  if type(callback)~="function" then return false,"Animation callback required." end
  duration=math.max(.01,tonumber(duration) or .5)
  fps=clamp(tonumber(fps) or 20,1,30)
  local started=os.clock()
  while true do
   local t=clamp((os.clock()-started)/duration,0,1)
   local ok,err=pcall(callback,t,U.ease(t,easing))
   if not ok then return false,err end
   if t>=1 then break end
   sleep(1/fps)
  end
  return true
 end
 function U.tween(from,to,duration,callback,easing,fps)
  return U.animate(duration,fps,function(t,eased)
   callback(U.lerp(from,to,eased),t)
  end,easing)
 end
 function U.typewriter(text,x,y,speed,color)
  text=tostring(text or ""); speed=math.max(0,tonumber(speed) or .025)
  local shown=""
  for i=1,#text do
   shown=shown..text:sub(i,i)
   UI.label(x,y,shown,color or colors.white)
   if speed>0 then sleep(speed) end
  end
  return shown
 end
 function U.progress(x,y,width,value,caption,fillColor)
  width=math.max(3,math.floor(width or 10))
  local pct=clamp(tonumber(value) or 0,0,100)
  local inner=math.max(1,width-2); local filled=math.floor(inner*pct/100)
  UI.label(x,y,"["..string.rep("#",filled)..string.rep("-",inner-filled).."] "..math.floor(pct).."%",fillColor or colors.cyan)
  if caption then UI.label(x,y+1,tostring(caption),colors.lightGray) end
  return pct
 end
 function U.spinner(x,y,label,frame)
  local glyphs={"|","/","-","\\"}
  local i=(math.floor((frame or os.clock()*8))%4)+1
  UI.label(x,y,glyphs[i].." "..tostring(label or "Loading"),colors.cyan)
  return i
 end

 -- DEBUGGING / LOGGING
 local D={}
 local logPath="/CrystalOS/logs/apps/"..tostring(appId or "unknown")..".log"
 local function stringify(v)
  if type(v)=="table" then
   local ok,s=pcall(textutils.serialize,v)
   if ok then return s end
  end
  return tostring(v)
 end
 function D.log(level,...)
  local parts={}
  for i=1,select("#",...) do parts[#parts+1]=stringify(select(i,...)) end
  local line="["..textutils.formatTime(os.time(),true).."] ["..string.upper(tostring(level or "INFO")).."] "..table.concat(parts," ")
  if fs then
   pcall(function()
    fs.makeDir("/CrystalOS/logs/apps")
    local f=fs.open(logPath,"a")
    if f then f.writeLine(line); f.close() end
   end)
  end
  return line
 end
 function D.info(...) return D.log("INFO",...) end
 function D.warn(...) return D.log("WARN",...) end
 function D.error(...) return D.log("ERROR",...) end
 function D.clear()
  if fs and fs.exists(logPath) then fs.delete(logPath) end
  return true
 end
 function D.read()
  if not fs or not fs.exists(logPath) then return "" end
  local f=fs.open(logPath,"r"); if not f then return "" end
  local s=f.readAll(); f.close(); return s
 end
 function D.inspect(value)
  if type(value)=="table" then
   local ok,s=pcall(textutils.serialize,value)
   if ok then return s end
  end
  return tostring(value)
 end
 function D.dump(label,value) return D.info(label or "DUMP",D.inspect(value)) end
 function D.assert(condition,message)
  if not condition then D.error(message or "Assertion failed"); error(message or "Assertion failed",2) end
  return condition
 end
 function D.try(fn,...)
  local start=os.clock(); local result={pcall(fn,...)}
  local elapsed=os.clock()-start
  if not result[1] then D.error(result[2]); return false,result[2],elapsed end
  table.remove(result,1)
  return true,unpack(result),elapsed
 end
 function D.benchmark(fn,...)
  local start=os.clock(); local result={pcall(fn,...)}; local elapsed=os.clock()-start
  if not result[1] then return nil,result[2],elapsed end
  table.remove(result,1)
  return unpack(result),nil,elapsed
 end
 U.debug=D
 U.version="1.0"
 U.appId=appId
 return U
end
return {new=create,version="1.0"}
