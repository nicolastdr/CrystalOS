local U={}
local G=dofile("/CrystalOS/common/graphics.lua")
local visual={enabled=false,animation="off",theme="classic",density="comfortable",windowMode="hybrid"}
local displayTier=1
function U.setVisualConfig(config)
 if type(config)=="table" then
  visual.enabled=config.enabled==true
  visual.animation=config.animation or "off"
  visual.theme=config.theme or "classic"
  visual.density=config.density or "comfortable"
  visual.windowMode=config.windowMode or "hybrid"
 end
end
function U.setDisplayProfile(tier) displayTier=math.max(1,math.min(4,tonumber(tier) or 1)) end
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
 term.setBackgroundColor(bg)
 for row=y,y+h-1 do term.setCursorPos(x,row); write(string.rep(" ",w)) end
end
function U.animate() return os.clock() end
function U.frame(title,subtitle)
 local w,h=term.getSize()
 term.setBackgroundColor(colors.black); term.clear()
 -- Flat header: deliberately no gradients, highlight strips or shadow rows.
 fill(1,1,w,2,colors.gray)
 local bar=accent()
 if visual.enabled and visual.animation~="off" then
  local pulse=math.floor(os.clock()*(visual.animation=="intense" and 5 or 2))%4
  bar=({colors.cyan,colors.blue,colors.purple,colors.lime})[pulse+1]
 end
 fill(1,1,1,2,bar)
 term.setCursorPos(2,1); term.setTextColor(colors.white); term.setBackgroundColor(colors.gray)
 write("CRYSTAL")
 term.setCursorPos(2,2); term.setTextColor(colors.white); write(fit(title,w-9))
 if subtitle and w>#subtitle+8 then
  term.setCursorPos(w-#subtitle-5,2); term.setTextColor(colors.lightGray); write(subtitle)
 end
 U.button(w-5,1,4,"X","back",colors.red,1)
 term.setTextColor(colors.white); term.setBackgroundColor(colors.black)
 return w,h
end
function U.button(x,y,w,label,action,color,height)
 local tw,th=term.getSize()
 x=clamp(math.floor(x),1,tw); y=clamp(math.floor(y),1,th)
 w=clamp(math.floor(w),1,tw-x+1)
 local requested=height or 2
 if requested>=2 and displayTier>=2 then requested=requested+math.min(2,displayTier-1) end
 local h=math.min(requested,th-y+1); local bg=color or accent()
 fill(x,y,w,h,bg)
 local text=fit(label,math.max(1,w-2))
 local tx=x+math.max(0,math.floor((w-#text)/2))
 local ty=y+math.floor((h-1)/2)
 term.setCursorPos(tx,ty); term.setTextColor(colors.white); term.setBackgroundColor(bg); write(text)
 return {x=x,y=y,w=w,h=h,action=action,label=tostring(label or ""),baseColor=bg}
end
function U.label(x,y,s,color)
 local w,h=term.getSize()
 if y<1 or y>h or x<1 or x>w then return end
 term.setCursorPos(x,y); term.setTextColor(color or colors.white); term.setBackgroundColor(colors.black)
 write(fit(s,w-x+1))
end
function U.animateButtons(buttons)
 if type(buttons)~="table" then return end
 local palette={colors.cyan,colors.blue,colors.purple,colors.teal}
 local phase=math.floor(os.clock()*4)%#palette
 for _,b in ipairs(buttons) do
  if type(b)=="table" and b.x and b.y and b.w and b.h then
   local bg=palette[(phase+(b.x%#palette))%#palette+1]
   fill(b.x,b.y,b.w,b.h,bg)
   local label=fit(b.label or "",math.max(1,b.w-2))
   local tx=b.x+math.max(0,math.floor((b.w-#label)/2))
   local ty=b.y+math.floor((b.h-1)/2)
   term.setCursorPos(tx,ty); term.setTextColor(colors.white); term.setBackgroundColor(bg); write(label)
  end
 end
end
function U.hit(buttons,x,y)
 if type(buttons)~="table" or type(x)~="number" or type(y)~="number" then return nil end
 for _,b in ipairs(buttons) do if type(b)=="table" and x>=b.x and x<b.x+b.w and y>=b.y and y<b.y+b.h then return b.action end end
end
local accessGuard=nil
function U.setAccessGuard(fn) accessGuard=fn end
local pointerX,pointerY
local function movePointer(x,y)
 if type(x)=="number" and type(y)=="number" then
  pointerX,pointerY=x,y
  pcall(term.setCursorPos,x,y)
  pcall(term.setCursorBlink,true)
 end
end
local function pressFeedback(button)
 if not button then return end
 local bg=button.baseColor or accent()
 pcall(function() dofile("/CrystalOS/common/audio.lua").system("click") end)
 fill(button.x,button.y,button.w,button.h,colors.white)
 local label=fit(button.label or "",math.max(1,button.w-2))
 local tx=button.x+math.max(0,math.floor((button.w-#label)/2))
 local ty=button.y+math.floor((button.h-1)/2)
 term.setCursorPos(tx,ty); term.setTextColor(colors.black); term.setBackgroundColor(colors.white); write(label)
 sleep(0.045)
end
function U.click(buttons,onTick)
 local animate=visual.enabled and visual.animation~="off"
 local animationTimer=(onTick or animate) and os.startTimer(0.18) or nil
 while true do
  if accessGuard and not accessGuard() then
   U.frame("ACCESS LOCKED","SERVER")
   local w,h=term.getSize()
   U.label(2,5,"Server connection lost or access disabled.",colors.red)
   U.label(2,7,"This computer is temporarily blocked.",colors.orange)
   U.label(2,9,"Waiting for server authorization...",colors.lightGray)
   local rw,rh=term.getSize()
   local retry=U.button(2,math.max(1,rh-3),math.min(18,rw-2),"RECONNECT","reconnect",colors.blue,2)
   local e,a,b,c=os.pullEventRaw()
   if e=="timer" and a==animationTimer then
    if onTick then pcall(onTick) elseif animate then U.animateButtons(buttons) end
    if pointerX and pointerY then movePointer(pointerX,pointerY) end
    animationTimer=os.startTimer(0.18)
   end
   local x,y
   if e=="mouse_click" or e=="monitor_touch" or e=="mouse_drag" then x,y=b,c end
   if x and y then movePointer(x,y) end
   if x and y and y==1 and x>=rw-5 then return "back" end
   if x and y and U.hit({retry},x,y)=="reconnect" then pressFeedback(retry); return "reconnect" end
  else
   local e,a,b,c=os.pullEvent()
   if e=="timer" and a==animationTimer then
    if onTick then pcall(onTick) elseif animate then U.animateButtons(buttons) end
    if pointerX and pointerY then movePointer(pointerX,pointerY) end
    animationTimer=os.startTimer(0.18)
   end
   if e=="peripheral" or e=="peripheral_detach" or e=="monitor_resize" then return "display_event" end
   local x,y
   if e=="mouse_click" or e=="monitor_touch" or e=="mouse_drag" then x,y=b,c end
   if x and y then
    movePointer(x,y)
    local tw=term.getSize()
    if y==1 and x>=tw-5 then return "back" end
    local hit
    for _,button in ipairs(buttons or {}) do
     if x>=button.x and x<button.x+button.w and y>=button.y and y<button.y+button.h then hit=button; break end
    end
    local action=hit and hit.action
    if e=="mouse_drag" and hit then G.border(hit.x,hit.y,hit.w,hit.h,colors.white) end
    if action~=nil and e~="mouse_drag" then pressFeedback(hit); return action end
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
