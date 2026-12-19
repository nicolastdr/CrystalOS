local U={}
local G=dofile("/CrystalOS/common/graphics.lua")
local pixelOK,Pixel=pcall(dofile,"/CrystalOS/screen/pixel.lua")
if not pixelOK then Pixel=nil end
local function writeAt(x,y,s,fg,bg)
 if Pixel and Pixel.text(x,y,s,fg,bg) then return end
 term.setCursorPos(x,y); term.setTextColor(fg or colors.white); term.setBackgroundColor(bg or colors.black); write(s)
end
local visual={enabled=false,animation="off",theme="classic",density="comfortable",windowMode="hybrid"}
function U.setVisualConfig(config)
 if type(config)=="table" then
  visual.enabled=config.enabled==true
  visual.animation=config.animation or "off"
  visual.theme=config.theme or "classic"
  visual.density=config.density or "comfortable"
  visual.windowMode=config.windowMode or "hybrid"
 end
end
function U.getGraphics() return G end
function U.getVisualConfig()
 local copy={}
 for k,v in pairs(visual) do copy[k]=v end
 return copy
end
local function accent()
 if visual.theme=="industrial" then return colors.orange end
 if visual.theme=="violet" then return colors.purple end
 if visual.theme=="emerald" then return colors.lime end
 return colors.cyan
end
local function clamp(v,a,b) return math.max(a,math.min(v,b)) end
local function fit(s,n)
 s=tostring(s or "")
 if #s>n then return s:sub(1,math.max(0,n-3)).."..." end
 return s
end
local function fill(x,y,w,h,bg)
 local tw,th=term.getSize()
 x=clamp(math.floor(x),1,tw); y=clamp(math.floor(y),1,th)
 w=math.max(0,math.min(math.floor(w),tw-x+1)); h=math.max(0,math.min(math.floor(h),th-y+1))
 if Pixel and Pixel.fill(x,y,w,h,bg) then return end
 term.setBackgroundColor(bg)
 for row=y,y+h-1 do term.setCursorPos(x,row); write(string.rep(" ",w)) end
end
function U.animate() end
function U.frame(title,subtitle)
 local w,h=term.getSize()
 term.setBackgroundColor(colors.black); term.clear()
 -- Flat header: deliberately no gradients, highlight strips or shadow rows.
 fill(1,1,w,2,colors.gray)
 fill(1,1,1,2,accent())
 writeAt(2,1,"CRYSTAL",colors.white,colors.gray)
 writeAt(2,2,fit(title,w-9),colors.white,colors.gray)
 if subtitle and w>#subtitle+8 then
  writeAt(w-#subtitle-5,2,subtitle,colors.lightGray,colors.gray)
 end
 U.button(w-5,1,4,"X","back",colors.red,1)
 term.setTextColor(colors.white); term.setBackgroundColor(colors.black)
 return w,h
end
function U.button(x,y,w,label,action,color,height)
 local tw,th=term.getSize()
 x=clamp(math.floor(x),1,tw); y=clamp(math.floor(y),1,th)
 w=clamp(math.floor(w),1,tw-x+1)
 local h=math.min(height or 2,th-y+1); local bg=color or accent()
 fill(x,y,w,h,bg)
 local text=fit(label,math.max(1,w-2))
 local tx=x+math.max(0,math.floor((w-#text)/2))
 local ty=y+math.floor((h-1)/2)
 writeAt(tx,ty,text,colors.white,bg)
 return {x=x,y=y,w=w,h=h,action=action}
end
function U.label(x,y,s,color)
 local w,h=term.getSize()
 if y<1 or y>h or x<1 or x>w then return end
 local shown=fit(s,w-x+1)
 if Pixel then Pixel.fill(x,y,#shown,1,colors.black) end
 writeAt(x,y,shown,color or colors.white,colors.black)
end
function U.hit(buttons,x,y)
 if type(buttons)~="table" or type(x)~="number" or type(y)~="number" then return nil end
 for _,b in ipairs(buttons) do if type(b)=="table" and x>=b.x and x<b.x+b.w and y>=b.y and y<b.y+b.h then return b.action end end
end
local accessGuard=nil
function U.setAccessGuard(fn) accessGuard=fn end
function U.flush()
 local current=term.current()
 if current and type(current.flush)=="function" then pcall(current.flush) end
end
function U.click(buttons)
 U.flush()
 while true do
  if accessGuard and not accessGuard() then
   U.frame("ACCESS LOCKED","SERVER")
   local w,h=term.getSize()
   U.label(2,5,"Server connection lost or access disabled.",colors.red)
   U.label(2,7,"This computer is temporarily blocked.",colors.orange)
   U.label(2,9,"Waiting for server authorization...",colors.lightGray)
   local rw,rh=term.getSize()
   local retry=U.button(2,math.max(1,rh-3),math.min(18,rw-2),"RECONNECT","reconnect",colors.blue,2)
   U.flush()
   local e,a,b,c=os.pullEventRaw()
   local x,y
   if e=="mouse_click" then x,y=b,c
   elseif e=="crystal_monitor_touch" then
    x,y=b,c
    -- CC: Graphics reports touch positions in pixels; UI hitboxes use terminal cells.
    if Pixel and Pixel.active() and type(x)=="number" and type(y)=="number" then
     x=math.floor((x-1)/6)+1
     y=math.floor((y-1)/9)+1
    end
   end
   if x and y and y==1 and x>=rw-5 then return "back" end
   if x and y and U.hit({retry},x,y)=="reconnect" then return "reconnect" end
  else
   U.flush()
   local e,a,b,c=os.pullEventRaw()
   if e=="peripheral" or e=="peripheral_detach" or e=="monitor_resize" then return "display_event" end
   local x,y
   if e=="mouse_click" then x,y=b,c
   elseif e=="crystal_monitor_touch" then
    x,y=b,c
    -- CC: Graphics touch positions are pixels; convert them to terminal cells.
    if Pixel and Pixel.active() and type(x)=="number" and type(y)=="number" then
     x=math.floor((x-1)/6)+1
     y=math.floor((y-1)/9)+1
    end
   end
   if x and y then
    local tw=term.getSize()
    if y==1 and x>=tw-5 then return "back" end
    local action=U.hit(buttons,x,y); if action~=nil then return action end
   end
  end
 end
end
function U.ask(prompt,default)
 local w,h=term.getSize()
 term.setBackgroundColor(colors.black); term.setTextColor(colors.white)
 term.setCursorPos(2,math.max(1,h-1)); term.clearLine()
 write(fit(prompt,w-4).." ["..tostring(default or "").."]: ")
 local v=read()
 if v=="" then return default end
 return v
end
return U
