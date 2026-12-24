-- Crystal Market - server-owned wallet and player listings
local M={}
local function waitReply(Net,state,kind,data)
 if not state.serverId then return nil,"No server connection." end
 Net.send(state.serverId,kind,data or {})
 local timer=os.startTimer(5)
 while true do
  local e,a,b=os.pullEventRaw()
  if e=="crystal_app_message" and a=="market_reply" then
   local reply=b or {}
   if reply.wallet~=nil then state.wallet=tonumber(reply.wallet) or state.wallet end
   return reply
  elseif e=="timer" and a==timer then return nil,"Server did not answer in time." end
 end
end
local function message(UI,title,lines)
 local w,h=UI.frame(title,"CRYSTAL MARKET")
 for i,v in ipairs(lines) do if i<h-5 then UI.label(2,3+i,tostring(v),colors.lightGray) end end
 UI.click({UI.button(2,h-2,12,"BACK","back",colors.gray,1)})
end
local function sync(Net,state)
 local r,err=waitReply(Net,state,"market_sync",{})
 if not r then return nil,err end
 if not r.ok then return nil,r.message end
 state.wallet=tonumber(r.wallet) or 0
 return r
end
local function createListing(UI,Net,state)
 local title=UI.ask("Product name","")
 if not title or title=="" then return end
 local desc=UI.ask("Description","")
 local price=tonumber(UI.ask("Price",10))
 local stock=tonumber(UI.ask("Quantity",1))
 if not price or not stock then message(UI,"INVALID LISTING",{"Price and quantity must be numbers."}); return end
 local r,err=waitReply(Net,state,"market_create",{title=title,description=desc or "",price=price,stock=stock})
 if not r then message(UI,"MARKET ERROR",{err}); return end
 message(UI,r.ok and "PRODUCT PUBLISHED" or "LISTING REJECTED",{r.message or "No response."})
end
local function browse(UI,Net,state,ownOnly)
 local r,err=sync(Net,state)
 if not r then message(UI,"MARKET OFFLINE",{tostring(err)}); return end
 local listings=r.listings or {}
 if ownOnly then
  local own={}
  for _,v in ipairs(listings) do if tonumber(v.sellerId)==os.getComputerID() then own[#own+1]=v end end
  listings=own
 end
 local page=1
 while true do
  local w,h=UI.frame(ownOnly and "MY PRODUCTS" or "PLAYER MARKET","BALANCE $"..string.format("%.2f",state.wallet or 0))
  local per=math.max(1,math.min(4,math.floor((h-9)/3)))
  local pages=math.max(1,math.ceil(#listings/per)); page=math.max(1,math.min(page,pages))
  UI.label(2,4,"Available products: "..#listings,colors.cyan)
  local buttons={}
  for i=(page-1)*per+1,math.min(#listings,page*per) do
   local v=listings[i]; local y=6+((i-1)%per)*3
   UI.label(2,y,tostring(v.title).."  $"..string.format("%.2f",tonumber(v.price) or 0),colors.white)
   UI.label(2,y+1,"By "..tostring(v.seller).." | Qty "..tostring(v.stock),colors.lightGray)
   if ownOnly then buttons[#buttons+1]=UI.button(math.max(2,w-13),y,12,"REMOVE","remove:"..v.id,colors.red,1)
   else buttons[#buttons+1]=UI.button(math.max(2,w-13),y,12,"BUY","buy:"..v.id,colors.green,1) end
  end
  buttons[#buttons+1]=UI.button(2,h-2,9,"PREV","prev",colors.gray,1)
  buttons[#buttons+1]=UI.button(12,h-2,9,"NEXT","next",colors.gray,1)
  buttons[#buttons+1]=UI.button(math.max(2,w-12),h-2,10,"BACK","back",colors.gray,1)
  local a=UI.click(buttons)
  if a=="back" then return
  elseif a=="prev" then page=math.max(1,page-1)
  elseif a=="next" then page=math.min(pages,page+1)
  elseif type(a)=="string" and a:match("^buy:") then
   local id=tonumber(a:sub(5))
   local confirm=UI.ask("Confirm purchase? Type YES","NO")
   if confirm=="YES" then
    local reply,why=waitReply(Net,state,"market_buy",{id=id})
    if not reply then message(UI,"PURCHASE ERROR",{tostring(why)})
    else message(UI,reply.ok and "PURCHASE PAID" or "PURCHASE FAILED",{reply.message or "No response."}) end
    local fresh=sync(Net,state); if fresh then listings=fresh.listings or {} end
   end
  elseif type(a)=="string" and a:match("^remove:") then
   local reply,why=waitReply(Net,state,"market_remove",{id=tonumber(a:sub(8))})
   if reply then message(UI,reply.ok and "LISTING REMOVED" or "ERROR",{reply.message}) else message(UI,"ERROR",{tostring(why)}) end
   local fresh=sync(Net,state); if fresh then listings=fresh.listings or {} end
   if ownOnly then local own={}; for _,v in ipairs(listings) do if tonumber(v.sellerId)==os.getComputerID() then own[#own+1]=v end end; listings=own end
  end
 end
end
function M.run(UI,Net,state)
 local r,err=sync(Net,state)
 if not r then message(UI,"MARKET OFFLINE",{tostring(err)}); return end
 while true do
  local w,h=UI.frame("CRYSTAL MARKET","PLAYER ECONOMY")
  UI.label(2,4,"YOUR WALLET",colors.cyan)
  UI.label(2,6,"$ "..string.format("%.2f",state.wallet or 0),colors.lime)
  UI.label(2,8,"Buy from other players or publish your own products.",colors.lightGray)
  local a=UI.click({
   UI.button(2,10,22,"BROWSE PRODUCTS","browse",colors.blue,2),
   UI.button(2,13,22,"CREATE LISTING","create",colors.green,2),
   UI.button(2,16,22,"MY PRODUCTS","mine",colors.orange,2),
   UI.button(math.max(2,w-14),h-2,12,"BACK","back",colors.gray,1)
  })
  if a=="back" then return
  elseif a=="browse" then browse(UI,Net,state,false)
  elseif a=="create" then createListing(UI,Net,state); r=sync(Net,state) or r
  elseif a=="mine" then browse(UI,Net,state,true) end
 end
end
return M
