-- Crystal UI: mouse/touch button toolkit
local U = {}
local function fill(x,y,w,h,bg)
  term.setBackgroundColor(bg)
  for row=y,y+h-1 do term.setCursorPos(x,row); write(string.rep(" ", math.max(0,w))) end
end
function U.frame(title, subtitle)
  local w,h = term.getSize()
  term.setBackgroundColor(colors.black); term.clear()
  fill(1,1,w,3,colors.gray)
  term.setCursorPos(2,1); term.setTextColor(colors.cyan); write("◆ CRYSTAL")
  term.setCursorPos(2,2); term.setTextColor(colors.white); write(title)
  if subtitle then term.setCursorPos(math.max(2,w-#subtitle-1),2); write(subtitle) end
  term.setTextColor(colors.white); term.setBackgroundColor(colors.black)
  return w,h
end
function U.button(x,y,w,label,action,color)
  local bg=color or colors.blue
  fill(x,y,w,3,bg)
  local text = "[" .. label .. "]"
  term.setCursorPos(x+math.max(0,math.floor((w-#text)/2)),y+1)
  term.setTextColor(colors.white); term.setBackgroundColor(bg); write(text)
  return {x=x,y=y,w=w,h=3,action=action}
end
function U.label(x,y,s,color)
  term.setCursorPos(x,y); term.setTextColor(color or colors.white); term.setBackgroundColor(colors.black); write(s)
end
function U.click(buttons)
  while true do
    local e,a,b = os.pullEvent()
    if e == "mouse_click" then
      for _,v in ipairs(buttons) do
        if a >= v.x and a < v.x+v.w and b >= v.y and b < v.y+v.h then
          if v.action then return v.action end
        end
      end
    elseif e == "monitor_touch" then
      for _,v in ipairs(buttons) do
        if a >= v.x and a < v.x+v.w and b >= v.y and b < v.y+v.h then
          if v.action then return v.action end
        end
      end
    end
  end
end
function U.ask(prompt, default)
  term.setBackgroundColor(colors.black); term.setTextColor(colors.white)
  term.setCursorPos(2, select(2,term.getSize())-1); term.clearLine()
  write(prompt .. " [" .. tostring(default or "") .. "]: ")
  local v = read()
  if v == "" then return default end
  return v
end
return U
