-- Crystal OS cell graphics engine for CC:Tweaked monitors.
-- CC:Tweaked exposes character cells, not physical pixels. Each cell is drawn as a colored pixel.
local G={}
local function clamp(v,a,b) return math.max(a,math.min(v,b)) end
local function hex(color) return colors.toBlit(color or colors.black) end
function G.pixel(x,y,color)
 local w,h=term.getSize()
 if x<1 or y<1 or x>w or y>h then return end
 term.setCursorPos(x,y); term.blit(" ",hex(colors.white),hex(color))
end
function G.rect(x,y,w,h,color)
 local tw,th=term.getSize()
 x=math.floor(x); y=math.floor(y); w=math.floor(w); h=math.floor(h)
 local x2=clamp(x+w-1,1,tw); local y2=clamp(y+h-1,1,th)
 x=clamp(x,1,tw); y=clamp(y,1,th)
 if x2<x or y2<y then return end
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
 if bg then term.setBackgroundColor(bg) end
 term.setTextColor(fg or colors.white); term.setCursorPos(x,y); write(value)
end
function G.line(x1,y1,x2,y2,color)
 x1=math.floor(x1); y1=math.floor(y1); x2=math.floor(x2); y2=math.floor(y2)
 local dx=math.abs(x2-x1); local sx=x1<x2 and 1 or -1
 local dy=-math.abs(y2-y1); local sy=y1<y2 and 1 or -1
 local err=dx+dy
 while true do
  G.pixel(x1,y1,color)
  if x1==x2 and y1==y2 then break end
  local e2=2*err
  if e2>=dy then err=err+dy; x1=x1+sx end
  if e2<=dx then err=err+dx; y1=y1+sy end
 end
end
function G.pieChart(cx,cy,r,percent,phase)
 percent=clamp(tonumber(percent) or 0,0,100)
 phase=tonumber(phase) or 0
 local angleLimit=(percent/100)*math.pi*2
 for y=-r,r do
  for x=-r,r do
   local d=(x*x)/(r*r)+(y*y)/(r*r)
   if d<=1 then
    local angle
    if x>0 then angle=math.atan(y/x)
    elseif x<0 then angle=math.atan(y/x)+(y>=0 and math.pi or -math.pi)
    elseif y>0 then angle=math.pi/2 else angle=-math.pi/2 end
    if angle<0 then angle=angle+math.pi*2 end
    local shifted=(angle+phase)%(math.pi*2)
    local c=shifted<=angleLimit and colors.lime or colors.blue
    G.pixel(cx+x,cy+y,c)
   end
  end
 end
 G.text(cx-2,cy,tostring(math.floor(percent)).."%",colors.white,colors.black,5)
end
function G.lineChart(x,y,w,h,phase)
 if w<4 or h<3 then return end
 G.border(x,y,w,h,colors.gray)
 local points={}
 for i=0,w-3 do
  local v=(math.sin((i/(w-3))*math.pi*2+phase)+1)/2
  points[#points+1]={x+1+i,y+h-2-math.floor(v*(h-3))}
 end
 for i=2,#points do
  G.line(points[i-1][1],points[i-1][2],points[i][1],points[i][2],colors.cyan)
 end
 for _,p in ipairs(points) do G.pixel(p[1],p[2],colors.lime) end
end
function G.panel(x,y,w,h,fillColor,borderColor)
 G.rect(x,y,w,h,fillColor or colors.black)
 if borderColor then G.border(x,y,w,h,borderColor) end
end
return G
