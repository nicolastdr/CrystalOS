-- Crystal OS cell graphics engine for CC:Tweaked monitors.
-- CC:Tweaked exposes character cells, not physical pixels. Each cell is drawn as a colored pixel.
local G={}
local pixelOK,Pixel=pcall(dofile,"/CrystalOS/screen/pixel.lua")
if not pixelOK then Pixel=nil end
local function clamp(v,a,b) return math.max(a,math.min(v,b)) end
local function hex(color) return colors.toBlit(color or colors.black) end
function G.pixel(x,y,color)
 local w,h=term.getSize()
 if x<1 or y<1 or x>w or y>h then return end
 if Pixel and Pixel.fill(x,y,1,1,color) then return end
 term.setCursorPos(x,y); term.blit(" ",hex(colors.white),hex(color))
end
function G.rect(x,y,w,h,color)
 local tw,th=term.getSize()
 x=math.floor(x); y=math.floor(y); w=math.floor(w); h=math.floor(h)
 local x2=clamp(x+w-1,1,tw); local y2=clamp(y+h-1,1,th)
 x=clamp(x,1,tw); y=clamp(y,1,th)
 if x2<x or y2<y then return end
 if Pixel and Pixel.fill(x,y,x2-x+1,y2-y+1,color) then return end
 local line=string.rep(" ",x2-x+1)
 for row=y,y2 do
  term.setCursorPos(x,row)
  term.blit(line,string.rep("0",#line),string.rep(hex(color),#line))
 end
end
function G.hline(x,y,w,color) G.rect(x,y,w,1,color) end
function G.vline(x,y,h,color) G.rect(x,y,1,h,color) end
function G.border(x,y,w,h,color)
 if w<2 or h<2 then return end
 G.hline(x,y,w,color); G.hline(x,y+h-1,w,color)
 G.vline(x,y,h,color); G.vline(x+w-1,y,h,color)
end
function G.gradient(x,y,w,palette)
 if type(palette)~="table" or #palette==0 then return end
 for i=1,w do
  local index=math.floor((i-1)*#palette/math.max(1,w))+1
  G.pixel(x+i-1,y,palette[math.min(index,#palette)])
 end
end
function G.text(x,y,value,fg,bg,maxWidth)
 value=tostring(value or "")
 local w,h=term.getSize()
 if y<1 or y>h or x<1 or x>w then return end
 local limit=math.min(maxWidth or (w-x+1),w-x+1)
 value=value:sub(1,math.max(0,limit))
 if Pixel and Pixel.text(x,y,value,fg or colors.white,bg or colors.black) then return end
 if bg then term.setBackgroundColor(bg) end
 term.setTextColor(fg or colors.white); term.setCursorPos(x,y); write(value)
end
function G.panel(x,y,w,h,fillColor,borderColor)
 G.rect(x,y,w,h,fillColor or colors.black)
 if borderColor then G.border(x,y,w,h,borderColor) end
end
return G
