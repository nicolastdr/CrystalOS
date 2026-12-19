-- Crystal OS pixel renderer for CC: Graphics (CraftOS-PC graphics API).
local P={}
local glyph={
 [" "]="00000/00000/00000/00000/00000/00000/00000",
 A="01110/10001/10001/11111/10001/10001/10001",
 B="11110/10001/10001/11110/10001/10001/11110",
 C="01111/10000/10000/10000/10000/10000/01111",
 D="11110/10001/10001/10001/10001/10001/11110",
 E="11111/10000/10000/11110/10000/10000/11111",
 F="11111/10000/10000/11110/10000/10000/10000",
 G="01111/10000/10000/10111/10001/10001/01111",
 H="10001/10001/10001/11111/10001/10001/10001",
 I="11111/00100/00100/00100/00100/00100/11111",
 J="00111/00010/00010/00010/10010/10010/01100",
 K="10001/10010/10100/11000/10100/10010/10001",
 L="10000/10000/10000/10000/10000/10000/11111",
 M="10001/11011/10101/10101/10001/10001/10001",
 N="10001/11001/11001/10101/10011/10011/10001",
 O="01110/10001/10001/10001/10001/10001/01110",
 P="11110/10001/10001/11110/10000/10000/10000",
 Q="01110/10001/10001/10001/10101/10010/01101",
 R="11110/10001/10001/11110/10100/10010/10001",
 S="01111/10000/10000/01110/00001/00001/11110",
 T="11111/00100/00100/00100/00100/00100/00100",
 U="10001/10001/10001/10001/10001/10001/01110",
 V="10001/10001/10001/10001/10001/01010/00100",
 W="10001/10001/10001/10101/10101/10101/01010",
 X="10001/10001/01010/00100/01010/10001/10001",
 Y="10001/10001/01010/00100/00100/00100/00100",
 Z="11111/00001/00010/00100/01000/10000/11111",
 ["0"]="01110/10001/10011/10101/11001/10001/01110",
 ["1"]="00100/01100/00100/00100/00100/00100/01110",
 ["2"]="01110/10001/00001/00010/00100/01000/11111",
 ["3"]="11110/00001/00001/01110/00001/00001/11110",
 ["4"]="00010/00110/01010/10010/11111/00010/00010",
 ["5"]="11111/10000/10000/11110/00001/00001/11110",
 ["6"]="01110/10000/10000/11110/10001/10001/01110",
 ["7"]="11111/00001/00010/00100/01000/01000/01000",
 ["8"]="01110/10001/10001/01110/10001/10001/01110",
 ["9"]="01110/10001/10001/01111/00001/00001/01110",
 [":"]="00000/00100/00100/00000/00100/00100/00000",
 ["."]="00000/00000/00000/00000/00000/00110/00110",
 [","]="00000/00000/00000/00000/00110/00100/01000",
 ["-"]="00000/00000/00000/11111/00000/00000/00000",
 ["_"]="00000/00000/00000/00000/00000/00000/11111",
 ["/"]="00001/00010/00010/00100/01000/01000/10000",
 ["\\"]="10000/01000/01000/00100/00010/00010/00001",
 ["["]="01110/01000/01000/01000/01000/01000/01110",
 ["]"]="01110/00010/00010/00010/00010/00010/01110",
 ["("]="00010/00100/01000/01000/01000/00100/00010",
 [")"]="01000/00100/00010/00010/00010/00100/01000",
 ["+"]="00000/00100/00100/11111/00100/00100/00000",
 ["="]="00000/11111/00000/11111/00000/00000/00000",
 ["?"]="01110/10001/00001/00010/00100/00000/00100",
 ["!"]="00100/00100/00100/00100/00100/00000/00100",
 ["#"]="01010/11111/01010/01010/11111/01010/00000",
 ["%"]="11001/11010/00100/01000/10110/00110/00000",
 ["<"]="00010/00100/01000/10000/01000/00100/00010",
 [">"]="01000/00100/00010/00001/00010/00100/01000",
 ["|"]="00100/00100/00100/00100/00100/00100/00100",
 ["'"]="00100/00100/00000/00000/00000/00000/00000",
 ['"']="01010/01010/00000/00000/00000/00000/00000",
 ["*"]="00000/10101/01110/11111/01110/10101/00000"
}
local function idx(c)
 c=tonumber(c) or colors.white
 return math.floor(math.log(c)/math.log(2)+0.5)
end
function P.active()
 local t=term.current()
 if not t or type(t.getGraphicsMode)~="function" then return false end
 local ok,m=pcall(t.getGraphicsMode)
 return ok and m~=false and tonumber(m)~=0
end
function P.enable(mon)
 if type(mon.setGraphicsMode)~="function" or type(mon.getSize)~="function" or type(mon.drawPixels)~="function" then return false,"CC: Graphics API not found" end
 local ok,err=pcall(mon.setGraphicsMode,1)
 if not ok then return false,tostring(err) end
 local good,w,h=pcall(mon.getSize,true)
 if not good or type(w)~="number" or type(h)~="number" then pcall(mon.setGraphicsMode,false); return false,"Cannot read graphics resolution" end
 return true,w,h
end
function P.disable(mon)
 if mon and type(mon.setGraphicsMode)=="function" then pcall(mon.setGraphicsMode,false) end
end
function P.fill(x,y,w,h,color)
 if not P.active() then return false end
 local t=term.current()
 local pw,ph=t.getSize(true)
 local px,py=(math.floor(x)-1)*6,(math.floor(y)-1)*9
 local ww,hh=math.max(0,math.floor(w)*6),math.max(0,math.floor(h)*9)
 if ww==0 or hh==0 then return true end
 t.drawPixels(px,py,color or colors.black,ww,hh)
 return true
end
function P.text(x,y,value,fg,bg)
 if not P.active() then return false end
 local t=term.current()
 local s=tostring(value or ""):upper()
 if s=="" then return true end
 local width=#s*6
 local f,b=idx(fg or colors.white),idx(bg or colors.black)
 local rows={}
 local parsed={}
 for ch in s:gmatch(".") do
  local raw=glyph[ch] or glyph["?"]
  local g={}
  for line in raw:gmatch("[^/]+") do g[#g+1]=line end
  parsed[#parsed+1]=g
 end
 for py=1,7 do
  local line={}
  for _,g in ipairs(parsed) do
   local bits=g[py]
   for px=1,5 do line[#line+1]=string.char(bits:sub(px,px)=="1" and f or b) end
   line[#line+1]=string.char(b)
  end
  rows[#rows+1]=table.concat(line)
 end
 t.drawPixels((math.floor(x)-1)*6,(math.floor(y)-1)*9+1,rows,width,7)
 return true
end
return P
