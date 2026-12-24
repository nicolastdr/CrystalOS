-- Crystal OS Market - Lightman's Currency ComputerCraft integration
local M={}
local function call(obj,name,...)
 if type(obj)~="table" or type(obj[name])~="function" then return false,"Method unavailable: "..name end
 return pcall(obj[name],...)
end
local function peripherals(kind)
 local out={}
 for _,side in ipairs(peripheral.getNames()) do
  local ok,t=pcall(peripheral.getType,side)
  if ok and t==kind then out[#out+1]=side end
 end
 return out
end
local function text(v)
 if type(v)=="table" then return tostring(v.text or v.arg or v.numeric or "?") end
 return tostring(v or "?")
end
local function wait(UI,title,lines)
 local w,h=UI.frame(title,"CRYSTAL MARKET")
 for i,line in ipairs(lines) do if i<h-5 then UI.label(2,3+i,tostring(line),colors.lightGray) end end
 UI.click({UI.button(2,h-2,12,"BACK","back",colors.gray,1)})
end
local function getTrader(terminal,id)
 local ok,result=call(terminal,"getTrader",id)
 if not ok then return nil,result end
 if type(result)=="table" and type(result[1])=="table" then return result[1] end
 return result
end
local function getNode(trader)
 if type(trader)~="table" then return nil end
 return trader.lc_node_item_trades or trader.item_trades or trader.lc_node_item_trade
end
local function listNetwork(terminal)
 local ok,info=call(terminal,"getBasicTraderInfo")
 if not ok or type(info)~="table" then return {},tostring(info or "Could not read network traders.") end
 local out={}
 for id,data in pairs(info) do
  if type(data)=="table" then out[#out+1]={id=id,name=tostring(data.name or ("Trader "..id)),owner=tostring(data.owner or "Unknown"),types=data.types} end
 end
 table.sort(out,function(a,b) return a.name:lower()<b.name:lower() end)
 return out
end
local function chooseTrader(UI,terminal)
 local list,err=listNetwork(terminal)
 if #list==0 then wait(UI,"NO SHOPS FOUND",{err,"Connect an LC Trading Terminal and add traders to its network."}); return nil end
 local page=1
 while true do
  local w,h=UI.frame("NETWORK SHOPS","LIGHTMAN'S CURRENCY")
  local per=math.max(1,math.min(5,math.floor((h-9)/2)))
  local pages=math.max(1,math.ceil(#list/per)); page=math.max(1,math.min(page,pages))
  UI.label(2,4,"Network traders: "..#list,colors.cyan)
  local buttons={}
  for i=(page-1)*per+1,math.min(#list,page*per) do
   local item=list[i]; local y=6+((i-1)%per)*2
   UI.label(2,y,item.name.." / "..item.owner,colors.white)
   buttons[#buttons+1]=UI.button(math.max(2,w-13),y,12,"OPEN","pick:"..tostring(item.id),colors.blue,1)
  end
  buttons[#buttons+1]=UI.button(2,h-2,9,"PREV","prev",colors.gray,1)
  buttons[#buttons+1]=UI.button(12,h-2,9,"NEXT","next",colors.gray,1)
  buttons[#buttons+1]=UI.button(math.max(2,w-12),h-2,10,"BACK","back",colors.gray,1)
  local a=UI.click(buttons)
  if a=="back" then return nil
  elseif a=="prev" then page=math.max(1,page-1)
  elseif a=="next" then page=math.min(pages,page+1)
  elseif type(a)=="string" and a:sub(1,5)=="pick:" then
   local id=a:sub(6)
   for _,item in ipairs(list) do if tostring(item.id)==id then return item end end
  end
 end
end
local function showTrades(UI,trader,editable)
 local node=getNode(trader)
 if not node then wait(UI,"TRADER NOT READY",{"This trader does not expose item-trade controls.","Use an item trading machine with an item-trades node."}); return end
 local ok,count=call(node,"tradeCount")
 if not ok then wait(UI,"TRADER ERROR",{tostring(count)}); return end
 count=tonumber(count) or 0
 if count<1 then wait(UI,"EMPTY SHOP",{"Create at least one trade in the Lightman's Currency machine first.","Then reopen Market to edit and publish its offer."}); return end
 local offers={}
 local got,raw=call(node,"getTrades")
 if got and type(raw)=="table" then
  for i=1,count do
   local trade=raw[i]
   if type(trade)=="table" then
    local iok,items=call(trade,"getItems")
    local pok,price=call(trade,"getPrice")
    local sok,stock=call(trade,"getStock")
    local dok,direction=call(trade,"getDirection")
    local product="Trade slot "..i
    if iok and type(items)=="table" and type(items[1])=="table" then product=tostring(items[1].displayName or items[1].name or product) end
    offers[#offers+1]={slot=i,trade=trade,product=product,price=pok and text(price) or "Unknown",stock=sok and tostring(stock) or "?",direction=dok and tostring(direction) or "?"}
   end
  end
 end
 if #offers==0 then wait(UI,"TRADES UNAVAILABLE",{"The terminal found this trader, but its item offers could not be read.","Check that the computer has permission to access this machine."}); return end
 local page=1
 while true do
  local traderName="Network trader"\n  local nameOK,nameValue=call(trader,"getName")\n  if nameOK then traderName=tostring(nameValue) end\n  local w,h=UI.frame("SHOP OFFERS",traderName)
  local per=math.max(1,math.min(4,math.floor((h-9)/3)))
  local pages=math.max(1,math.ceil(#offers/per)); page=math.max(1,math.min(page,pages))
  local buttons={}
  for i=(page-1)*per+1,math.min(#offers,page*per) do
   local v=offers[i]; local y=5+((i-1)%per)*3
   UI.label(2,y,"#"..v.slot.." "..v.product,colors.white)
   UI.label(2,y+1,"Price: "..v.price.." | Stock: "..v.stock.." | "..v.direction,colors.lightGray)
   if editable then buttons[#buttons+1]=UI.button(math.max(2,w-13),y,12,"EDIT","edit:"..i,colors.blue,2) end
  end
  buttons[#buttons+1]=UI.button(2,h-2,9,"PREV","prev",colors.gray,1)
  buttons[#buttons+1]=UI.button(12,h-2,9,"NEXT","next",colors.gray,1)
  buttons[#buttons+1]=UI.button(math.max(2,w-12),h-2,10,"BACK","back",colors.gray,1)
  local a=UI.click(buttons)
  if a=="back" then return
  elseif a=="prev" then page=math.max(1,page-1)
  elseif a=="next" then page=math.min(pages,page+1)
  elseif editable and type(a)=="string" and a:sub(1,5)=="edit:" then
   local v=offers[tonumber(a:sub(6))]
   if v then
    local itemId=UI.ask("Item ID to sell","minecraft:diamond")
    if itemId and itemId~="" then
     local amount=tonumber(UI.ask("Item amount","1"))
     local price=UI.ask("Lightman's Currency price","coin;1-lightmanscurrency:coin_copper")
     if amount and amount>=1 and amount<=64 and price and price~="" then
      local a1,r1=call(v.trade,"setItem",1,itemId,math.floor(amount))
      local dirOK,currentDir=call(v.trade,"getDirection")\n      local a2,r2=true,true\n      if not dirOK or tostring(currentDir)~="SALE" then a2,r2=call(v.trade,"setDirection","SALE") end\n      local a3,r3=call(v.trade,"setPrice",price)
      if a1 and r1==true and a2 and r2==true and a3 and r3==true then
       wait(UI,"OFFER UPDATED",{"The Lightman's Currency trade was updated.","Item: "..itemId,"Amount: "..math.floor(amount),"Price: "..price,"The machine still controls the actual purchase and stock."})
      else
       wait(UI,"UPDATE NOT CONFIRMED",{"At least one change was rejected by the trader.","Check that this computer has edit-trades permission.",tostring(r1),tostring(r2),tostring(r3)})
      end
     else wait(UI,"INVALID OFFER",{"Use an amount from 1 to 64 and a valid LC money value."}) end
    end
   end
  end
 end
end
function M.run(UI)
 local terminals=peripherals("lc_terminal")
 if #terminals==0 then
  wait(UI,"MARKET OFFLINE",{"No Lightman's Currency Trading Terminal peripheral was found.","Connect a Trading Terminal block to this computer with a wired modem,","or use a computer with the Lightman's Currency integration."})
  return
 end
 local selected=terminals[1]
 if #terminals>1 then
  local w,h=UI.frame("CHOOSE TERMINAL","MARKET NETWORK")
  local buttons={}
  for i,side in ipairs(terminals) do buttons[#buttons+1]=UI.button(2,5+(i-1)*3,math.max(12,w-3),side,"terminal:"..side,colors.blue,2) end
  buttons[#buttons+1]=UI.button(2,h-2,12,"CANCEL","back",colors.gray,1)
  local a=UI.click(buttons)
  if a=="back" then return end
  selected=a:sub(10)
 end
 local ok,terminal=pcall(peripheral.wrap,selected)
 if not ok or type(terminal)~="table" then wait(UI,"TERMINAL ERROR",{"Could not connect to "..selected}); return end
 while true do
  local w,h=UI.frame("CRYSTAL MARKET","LIGHTMAN'S CURRENCY")
  UI.label(2,4,"Connected terminal: "..selected,colors.cyan)
  UI.label(2,6,"Browse live offers or configure your own network trader.",colors.lightGray)
  local a=UI.click({
   UI.button(2,9,math.min(22,w-3),"BROWSE SHOPS","browse",colors.blue,2),
   UI.button(2,12,math.min(22,w-3),"CREATE / EDIT SHOP","manage",colors.green,2),
   UI.button(2,h-2,12,"BACK","back",colors.gray,1)
  })
  if a=="back" then return
  elseif a=="browse" or a=="manage" then
   local item=chooseTrader(UI,terminal)
   if item then
    local trader,err=getTrader(terminal,item.id)
    if trader then showTrades(UI,trader,a=="manage") else wait(UI,"SHOP ERROR",{tostring(err)}) end
   end
  end
 end
end
return M
