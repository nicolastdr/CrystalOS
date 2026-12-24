-- Crystal Market for Screen Mode
local M={}
local function waitReply(Net,state,kind,data)
 if not state.serverId then return nil,"No server connection." end
 Net.send(state.serverId,kind,data or {})
 local timer=os.startTimer(5)
 while true do
  local e,a,b=os.pullEventRaw()
  if e=="screen_net_message" and a=="market_reply" then
   local reply=b or {}
   if reply.wallet~=nil then state.wallet=tonumber(reply.wallet) or state.wallet end
   return reply
  elseif e=="timer" and a==timer then return nil,"Server did not answer in time." end
 end
end
local function notice(UI,title,lines)
 local w,h=UI.frame(title,"CRYSTAL MARKET")
 for i,line in ipairs(lines or {}) do if i<h-5 then UI.label(2,3+i,tostring(line),colors.lightGray) end end
 UI.click({UI.button(2,h-2,12,"BACK","back",colors.gray,1)})
end
local function sync(Net,state)
 local r,err=waitReply(Net,state,"market_sync",{})
 if not r then return nil,err end
 if not r.ok then return nil,r.message end
 state.wallet=tonumber(r.wallet) or 0
 return r
end
local function browse(UI,Net,state,keyboard,own)
 local r,err=sync(Net,state)
 if not r then notice(UI,"MARKET OFFLINE",{tostring(err)}); return end
 local all=r.listings or {}; local items={}
 for _,v in ipairs(all) do if not own or tonumber(v.sellerId)==os.getComputerID() then items[#items+1]=v end end
 local page=1
 while true do
  local w,h=UI.frame(own and "MY PRODUCTS" or "PLAYER MARKET","BALANCE $"..string.format("%.2f",state.wallet or 0))
  local per=math.max(1,math.min(4,math.floor((h-9)/3)))
  local pages=math.max(1,math.ceil(#items/per)); page=math.max(1,math.min(page,pages))
  UI.label(2,4,"Products: "..#items.." | Page "..page.."/"..pages,colors.cyan)
  local buttons={}
  if #items==0 then UI.label(2,7,own and "You have no active listings." or "No products are available.",colors.orange) end
  for i=(page-1)*per+1,math.min(#items,page*per) do
   local v=items[i]; local y=6+((i-1)%per)*3
   UI.label(2,y,tostring(v.title).."  $"..string.format("%.2f",tonumber(v.price) or 0),colors.white)
   UI.label(2,y+1,"By "..tostring(v.seller).." | Qty "..tostring(v.stock),colors.lightGray)
   buttons[#buttons+1]=UI.button(math.max(2,w-13),y,12,own and "REMOVE" or "BUY",(own and "remove:" or "buy:")..v.id,own and colors.red or colors.green,1)
  end
  buttons[#buttons+1]=UI.button(2,h-2,8,"PREV","prev",colors.gray,1)
  buttons[#buttons+1]=UI.button(11,h-2,8,"NEXT","next",colors.gray,1)
  buttons[#buttons+1]=UI.button(math.max(2,w-12),h-2,10,"BACK","back",colors.gray,1)
  local a=UI.click(buttons)
  if a=="back" then return
  elseif a=="prev" then page=math.max(1,page-1)
  elseif a=="next" then page=math.min(pages,page+1)
  elseif type(a)=="string" and a:sub(1,4)=="buy:" then
   local answer=keyboard("Type YES to confirm purchase","NO")
   if answer=="YES" then
    local reply,why=waitReply(Net,state,"market_buy",{id=tonumber(a:sub(5))})
    if reply then notice(UI,reply.ok and "PURCHASE PAID" or "PURCHASE FAILED",{reply.message or "No response."})
    else notice(UI,"PURCHASE ERROR",{tostring(why)}) end
    r=sync(Net,state) or r; all=r.listings or {}; items={}
    for _,v in ipairs(all) do if not own or tonumber(v.sellerId)==os.getComputerID() then items[#items+1]=v end end
   end
  elseif type(a)=="string" and a:sub(1,7)=="remove:" then
   local reply,why=waitReply(Net,state,"market_remove",{id=tonumber(a:sub(8))})
   if reply then notice(UI,reply.ok and "LISTING REMOVED" or "ERROR",{reply.message or ""})
   else notice(UI,"ERROR",{tostring(why)}) end
   r=sync(Net,state) or r; all=r.listings or {}; items={}
   for _,v in ipairs(all) do if not own or tonumber(v.sellerId)==os.getComputerID() then items[#items+1]=v end end
  end
 end
end
local function create(UI,Net,state,keyboard)
 local title=keyboard("Product name","")
 if not title or title=="" then return end
 local desc=keyboard("Short description","")
 local price=tonumber(keyboard("Price","10") or "")
 local stock=tonumber(keyboard("Quantity","1") or "")
 if not price or not stock then notice(UI,"INVALID LISTING",{"Price and quantity must be numbers."}); return end
 local r,err=waitReply(Net,state,"market_create",{title=title,description=desc or "",price=price,stock=stock})
 if r then notice(UI,r.ok and "PRODUCT PUBLISHED" or "LISTING REJECTED",{r.message or ""})
 else notice(UI,"MARKET ERROR",{tostring(err)}) end
end
function M.run(UI,Net,state,keyboard)
 local r,err=sync(Net,state)
 if not r then notice(UI,"MARKET OFFLINE",{tostring(err)}); return end
 while true do
  local w,h=UI.frame("CRYSTAL MARKET","PLAYER ECONOMY")
  UI.label(2,4,"YOUR WALLET",colors.cyan)
  UI.label(2,6,"$ "..string.format("%.2f",state.wallet or 0),colors.lime)
  UI.label(2,8,"Player-to-player sales using server-managed balance.",colors.lightGray)
  local a=UI.click({
   UI.button(2,10,22,"BROWSE PRODUCTS","browse",colors.blue,2),
   UI.button(2,13,22,"CREATE LISTING","create",colors.green,2),
   UI.button(2,16,22,"MY PRODUCTS","mine",colors.orange,2),
   UI.button(math.max(2,w-14),h-2,12,"BACK","back",colors.gray,1)
  })
  if a=="back" then return
  elseif a=="browse" then browse(UI,Net,state,keyboard,false)
  elseif a=="create" then create(UI,Net,state,keyboard); r=sync(Net,state) or r
  elseif a=="mine" then browse(UI,Net,state,keyboard,true) end
 end
end
return M
