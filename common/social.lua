-- Crystal Social shared interface
local S={}
local presets={"sun","heart","star","smile","planet","cat","flower","coffee"}
local function ask(UI,p,d) return UI.ask(p,d or "") end
local function wait(Net,state,eventName,request)
 request=request or {}
 eventName=eventName or "crystal_app_message"
 if not state.serverId then return nil,"No server connection." end
 Net.send(state.serverId,"social_sync",request)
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
 local palette={colors.white,colors.yellow,colors.orange,colors.red,colors.green,colors.blue,colors.pink}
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
 local posts={}
 local hasMore=true
 local offset=0
 local scroll=1
 local function fetchMore()
  local r,err=wait(Net,state,eventName,{offset=offset,limit=25})
  if not r or not r.ok then return nil,err or (r and r.message) end
  for _,p in ipairs(r.posts or {}) do posts[#posts+1]=p end
  offset=offset+#(r.posts or {})
  hasMore=r.hasMore==true
  return true
 end
 local ok,err=fetchMore()
 if not ok then note(UI,"FEED UNAVAILABLE",err); return end
 local function makeRows()
  local rows={}
  for _,p in ipairs(posts) do
   rows[#rows+1]={kind="header",text=tostring(p.author or "Player").."  #"..tostring(p.id),post=p}
   if p.image or p.drawing then
    for n=1,6 do rows[#rows+1]={kind="image",post=p,row=n} end
   end
   local lines=wrapText(p.text or "",math.max(8,term.getSize()-3))
   for _,line in ipairs(lines) do rows[#rows+1]={kind="text",text=line,post=p} end
   rows[#rows+1]={kind="meta",text="Likes: "..tostring(p.likes or 0),post=p}
   rows[#rows+1]={kind="space",text=""}
  end
  return rows
 end
 while true do
  local rows=makeRows()
  local w,h=UI.frame("SOCIAL FEED","COMMUNITY")
  local viewTop=4
  local viewBottom=h-4
  local viewHeight=math.max(1,viewBottom-viewTop+1)
  if #rows==0 then UI.label(2,6,"No posts yet. Be the first to publish!",colors.lightGray) end
  if scroll>#rows and hasMore then
   local ok2=fetchMore()
   if ok2 then rows=makeRows() end
  end
  for n=0,viewHeight-1 do
   local item=rows[scroll+n]
   if item then
    local y=viewTop+n
    if item.kind=="header" then UI.label(2,y,item.text,colors.cyan)
    elseif item.kind=="text" then UI.label(2,y,item.text,colors.white)
    elseif item.kind=="meta" then UI.label(2,y,item.text,colors.lightGray)
    elseif item.kind=="image" then
     local data=item.post.drawing or art[item.post.image]
     if type(data)=="string" and #data>=48 then
      term.setCursorPos(2,y)
      for col=1,8 do
       local digit=data:sub((item.row-1)*8+col,(item.row-1)*8+col)
       local ncol=tonumber(digit,16) or 0
       term.setBackgroundColor(palette[ncol+1] or colors.black); write(" ")
      end
      term.setBackgroundColor(colors.black); term.setTextColor(colors.white)
     end
    end
   end
  end
  local controls={
   UI.button(math.max(2,w-9),h-3,4,"^","up",colors.gray,1),
   UI.button(math.max(2,w-9),h-2,4,"v","down",colors.blue,1),
   UI.button(2,h-2,10,"BACK","back",colors.gray,1)
  }
  local a=UI.click(controls)
  if a=="back" then return
  elseif a=="up" then scroll=math.max(1,scroll-1)
  elseif a=="down" then
   if scroll+viewHeight<=#rows then scroll=scroll+1
   elseif hasMore then
    local oldCount=#rows
    local ok2,err2=fetchMore()
    if not ok2 then note(UI,"FEED UPDATE FAILED",err2); return end
    rows=makeRows()
    if #rows>oldCount then scroll=scroll+1 end
   else
    scroll=math.max(1,#rows-viewHeight+1)
   end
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
