-- Crystal Social shared interface
local S={}
local presets={"sun","heart","star","smile","planet","cat","flower","coffee"}
local function ask(UI,p,d) return UI.ask(p,d or "") end
local function wait(Net,state,eventName)
 eventName=eventName or "crystal_app_message"
 if not state.serverId then return nil,"No server connection." end
 Net.send(state.serverId,"social_sync",{})
 local timer=os.startTimer(6)
 while true do
  local e,a,b=os.pullEventRaw()
  if e==eventName and a=="social_reply" then
   if b and b.posts then state.socialPosts=b.posts end
   return b
  elseif e=="timer" and a==timer then return nil,"Server did not answer." end
 end
end
local function send(Net,state,kind,data,eventName)
 eventName=eventName or "crystal_app_message"
 if not state.serverId then return nil,"No server connection." end
 Net.send(state.serverId,kind,data)
 local timer=os.startTimer(6)
 while true do
  local e,a,b=os.pullEventRaw()
  if e==eventName and a=="social_reply" then
   if b and b.posts then state.socialPosts=b.posts end
   return b
  elseif e=="timer" and a==timer then return nil,"Server did not answer." end
 end
end
local function note(UI,title,msg)
 local w,h=UI.frame(title,"CRYSTAL SOCIAL")
 UI.label(2,5,tostring(msg or ""),colors.lightGray)
 UI.click({UI.button(2,h-2,12,"BACK","back",colors.gray,1)})
end
local function draw(UI)
 local palette={colors.white,colors.red,colors.orange,colors.yellow,colors.lime,colors.green,colors.cyan,colors.blue}
 local pixels={}; for i=1,48 do pixels[i]=1 end
 local selected=5
 while true do
  local w,h=UI.frame("DRAW A PICTURE","TOUCH CANVAS")
  UI.label(2,3,"Choose a color, then tap the pixels.",colors.lightGray)
  local buttons={}
  for c,col in ipairs(palette) do
   buttons[#buttons+1]=UI.button(2+(c-1)*3,5,3," "..c,"color:"..c,col,1)
  end
  local cw=math.max(2,math.min(4,math.floor((w-4)/8)))
  local x0=2; local y0=7
  for y=1,6 do for x=1,8 do
   local idx=(y-1)*8+x
   buttons[#buttons+1]=UI.button(x0+(x-1)*cw,y0+(y-1),cw," ","pixel:"..idx,palette[pixels[idx]],1)
  end end
  buttons[#buttons+1]=UI.button(2,h-2,10,"CLEAR","clear",colors.red,1)
  buttons[#buttons+1]=UI.button(14,h-2,10,"USE IMAGE","done",colors.green,1)
  buttons[#buttons+1]=UI.button(math.max(2,w-12),h-2,10,"CANCEL","cancel",colors.gray,1)
  local a=UI.click(buttons)
  if a=="done" then local out=""; for i=1,48 do out=out..string.format("%X",pixels[i]) end; return out
  elseif a=="cancel" or a=="back" then return nil
  elseif a=="clear" then for i=1,48 do pixels[i]=1 end
  elseif type(a)=="string" and a:match("^color:") then selected=tonumber(a:sub(7)) or 1
  elseif type(a)=="string" and a:match("^pixel:") then local idx=tonumber(a:sub(7)); if idx then pixels[idx]=selected end end
 end
end
local function create(UI,Net,state,allowDraw,eventName)
 local text=ask(UI,"What do you want to post?","")
 if not text or text=="" then return end
 local image,drawing
 local w,h=UI.frame("ADD AN IMAGE","OPTIONAL")
 UI.label(2,4,"Choose an illustration for your post.",colors.lightGray)
 local buttons={}
 for i,name in ipairs(presets) do
  local col=(i-1)%2; local row=math.floor((i-1)/2)
  buttons[#buttons+1]=UI.button(2+col*18,6+row*3,16,name,"preset:"..name,({colors.yellow,colors.red,colors.orange,colors.lime,colors.blue,colors.purple,colors.pink,colors.brown})[i],2)
 end
 if allowDraw then buttons[#buttons+1]=UI.button(2,h-2,18,"DRAW WITH TOUCH","draw",colors.cyan,1) end
 buttons[#buttons+1]=UI.button(math.max(2,w-12),h-2,10,"NO IMAGE","none",colors.gray,1)
 local a=UI.click(buttons)
 if type(a)=="string" and a:sub(1,7)=="preset:" then image=a:sub(8)
 elseif a=="draw" then drawing=draw(UI) end
 local r,err=send(Net,state,"social_post",{text=text,image=image,drawing=drawing},eventName)
 if r then note(UI,r.ok and "POST PUBLISHED" or "POST FAILED",r.message) else note(UI,"SOCIAL OFFLINE",err) end
end
local art={
 sun="000220000022220002222220022222200022220000022000",
 heart="044004404444444444444444044444400044440000044000",
 star="000200000022200002222220222222220002220000022000",
 smile="000000000600006006000060000000000600006000666000",
 planet="000660000066666002222220222222200066660000066000",
 cat="600000066600006066666660606006060660606000600060",
 flower="000200000022200002222220022222200002220000022000",
 coffee="000000003333333033333330033333300033330000333300"
}
local palette={colors.black,colors.white,colors.yellow,colors.orange,colors.red,colors.green,colors.blue,colors.pink}
local function preview(image,drawing,x,y)
 local data=drawing
 if not data and image then data=art[image] end
 if type(data)~="string" or #data<48 then return end
 for row=1,6 do
  term.setCursorPos(x,y+row-1)
  for col=1,8 do
   local n=tonumber(data:sub((row-1)*8+col,(row-1)*8+col),16) or 0
   term.setBackgroundColor(palette[n+1] or colors.black)
   write(" ")
  end
 end
 term.setBackgroundColor(colors.black)
 term.setTextColor(colors.white)
end
local function wrapText(value,width)
 local lines={}
 value=tostring(value or "")
 for paragraph in (value.."\n"):gmatch("(.-)\n") do
  local line=""
  for word in paragraph:gmatch("%S+") do
   if line=="" then line=word
   elseif #line+#word+1<=width then line=line.." "..word
   else lines[#lines+1]=line; line=word end
   while #line>width do lines[#lines+1]=line:sub(1,width); line=line:sub(width+1) end
  end
  if line~="" then lines[#lines+1]=line end
 end
 return lines
end
local function feed(UI,Net,state,eventName)
 local r,err=wait(Net,state,eventName)
 if not r or not r.ok then note(UI,"FEED UNAVAILABLE",err or (r and r.message)); return end
 local posts=state.socialPosts or {}
 local index=1
 while true do
  local p=posts[index]
  if not p then
   local w,h=UI.frame("SOCIAL FEED","COMMUNITY")
   UI.label(2,6,"No posts yet. Be the first to publish!",colors.lightGray)
   if UI.click({UI.button(math.max(2,w-12),h-2,10,"BACK","back",colors.gray,1)})=="back" then return end
  else
   local textPage=1
   local finished=false
   while not finished do
    -- Redraw the whole screen on every step so previous text cannot remain underneath.
    local w,h=UI.frame("SOCIAL FEED","POST "..index.."/"..math.max(1,#posts))
    -- Clear the complete content area before drawing this text segment.
    term.setBackgroundColor(colors.black)
    for yy=3,h do term.setCursorPos(1,yy); write(string.rep(" ",w)) end
    UI.label(2,4,tostring(p.author or "Player").."  #"..tostring(p.id),colors.cyan)
    local textY=5
    if p.image or p.drawing then preview(p.image,p.drawing,2,5); textY=12 end
    local room=math.max(1,h-textY-6)
    local lines=wrapText(p.text or "",math.max(8,w-3))
    local pages=math.max(1,math.ceil(#lines/room))
    local first=(textPage-1)*room+1
    for j=1,room do
     local line=lines[first+j-1]
     if line then UI.label(2,textY+j-1,line,colors.white) end
    end
    UI.label(2,h-4,"Likes: "..tostring(p.likes or 0),colors.lightGray)
    local controls={
     UI.button(2,h-2,math.max(16,w-4),textPage<pages and "CONTINUE DOWN" or (index<#posts and "NEXT POST" or "END OF POST"),"continue",colors.blue,2),
     UI.button(math.max(2,w-12),h-5,10,"BACK","back",colors.gray,1),
     UI.button(2,h-5,10,p.liked and "UNLIKE" or "LIKE","like:"..p.id,colors.green,1)
    }
    if tonumber(p.authorId)==os.getComputerID() then controls[#controls+1]=UI.button(14,h-5,10,"DELETE","delete:"..p.id,colors.red,1) end
    local a=UI.click(controls)
    if a=="back" then return
    elseif a=="continue" then
     if textPage<pages then
      textPage=textPage+1
     elseif index<#posts then
      index=index+1
      finished=true
     else
      return
     end
    elseif type(a)=="string" and a:sub(1,5)=="like:" then
     local rr=send(Net,state,"social_like",{id=tonumber(a:sub(6))},eventName)
     if rr and rr.posts then posts=rr.posts end
     p=posts[index] or p
    elseif type(a)=="string" and a:sub(1,7)=="delete:" then
     local rr=send(Net,state,"social_delete",{id=tonumber(a:sub(8))},eventName)
     if rr and rr.posts then posts=rr.posts end
     index=math.min(index,#posts)
     finished=true
    end
   end
  end
  if index>#posts then
   local w,h=UI.frame("SOCIAL FEED","COMMUNITY")
   UI.label(2,6,"You have reached the end of the feed.",colors.lightGray)
   if UI.click({UI.button(math.max(2,w-12),h-2,10,"BACK","back",colors.gray,1)})=="back" then return end
   return
  end
 end
end
function S.run(UI,Net,state,allowDraw,eventName)
 while true do
  local w,h=UI.frame("CRYSTAL SOCIAL","COMMUNITY")
  UI.label(2,4,"Share ideas, moments and drawings with your server.",colors.lightGray)
  local a=UI.click({
   UI.button(2,7,math.max(16,w-4),"OPEN FEED","feed",colors.blue,2),
   UI.button(2,11,math.max(16,w-4),"CREATE POST","create",colors.green,2),
   UI.button(math.max(2,w-14),h-2,12,"BACK","back",colors.gray,1)
  })
  if a=="back" then return
  elseif a=="feed" then feed(UI,Net,state,eventName)
  elseif a=="create" then create(UI,Net,state,allowDraw,eventName) end
 end
end
return S
