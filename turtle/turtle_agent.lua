-- Crystal Turtles agent for CC:Tweaked turtles
local PROTO="crystal_turtles_v1"
local HOST=nil
local busy=false
local function send(id,kind,data) rednet.send(id,{kind=kind,data=data or {}},PROTO) end
local function beacon()
 rednet.broadcast({kind="hello",data={name=os.getComputerLabel() or ("Turtle "..os.getComputerID()),fuel=turtle.getFuelLevel(),busy=busy}},PROTO)
end
local function turnTo(dir)
 if dir=="LEFT" then return turtle.turnLeft() elseif dir=="RIGHT" then return turtle.turnRight() elseif dir=="BACK" then return turtle.turnRight() and turtle.turnRight() end
 return true
end
local function tunnel(host,data)
 local len=math.max(1,math.min(256,math.floor(tonumber(data.length) or 20)))
 local dir=tostring(data.direction or "FORWARD")
 if dir=="LEFT" or dir=="RIGHT" or dir=="BACK" then turnTo(dir) end
 for i=1,len do
  if turtle.detect() then turtle.dig() end
  if not turtle.forward() then return false,"Blocked at block "..i end
  if turtle.detectUp() then turtle.digUp() end
  if turtle.detectDown() then turtle.digDown() end
 end
 return true,"Tunnel completed: "..len.." blocks."
end
local function suckChest()
 for _,side in ipairs({"front","left","right","back","top","bottom"}) do
  local ok,n=pcall(function()
   if side=="front" then return turtle.suck(64)
   elseif side=="left" then turtle.turnLeft(); local v=turtle.suck(64); turtle.turnRight(); return v
   elseif side=="right" then turtle.turnRight(); local v=turtle.suck(64); turtle.turnLeft(); return v
   elseif side=="back" then turtle.turnRight(); turtle.turnRight(); local v=turtle.suck(64); turtle.turnRight(); turtle.turnRight(); return v
   elseif side=="top" then return turtle.suckUp(64) else return turtle.suckDown(64) end
  end)
  if ok and n and n>0 then return true end
 end
 return false
end
local function inventory()
 local counts={}
 for slot=1,16 do local d=turtle.getItemDetail(slot); if d then counts[d.name]=(counts[d.name] or 0)+d.count end end
 return counts
end
local function houseCheck()
 suckChest()
 local counts=inventory()
 local total=0; for _,v in pairs(counts) do total=total+v end
 -- Starter blueprint uses any solid blocks; the first 50 blocks are used as structure.
 return {ready=total>=50,items=counts,total=total,required=50}
end
local function houseBuild()
 -- Simple 5x5 starter shell. Turtle starts on the front-door block, facing outward.
 local function selectBlock()
  for s=1,16 do local d=turtle.getItemDetail(s); if d and d.count>0 then turtle.select(s); return true end end
  return false
 end
 local function placeDown()
  if not selectBlock() then return false end
  if turtle.detectDown() then return true end
  return turtle.placeDown()
 end
 local function move()
  if turtle.detect() then turtle.dig() end
  return turtle.forward()
 end
 -- Move one block inside the footprint, turn around to establish a 5x5 floor.
 turtle.turnRight(); turtle.turnRight()
 if not move() then return false,"Could not enter the house footprint." end
 for row=1,5 do
  for col=1,5 do
   if not placeDown() then return false,"Missing floor blocks." end
   if col<5 and not move() then return false,"Floor path blocked." end
  end
  if row<5 then
   if row%2==1 then turtle.turnRight(); if not move() then return false,"Cannot move across floor." end; turtle.turnRight()
   else turtle.turnLeft(); if not move() then return false,"Cannot move across floor." end; turtle.turnLeft() end
  end
 end
 return true,"Starter floor laid. For safety, this basic version stops after the floor; wall and roof construction are not yet automated."
end
local function handle(host,msg)
 local d=msg.data or {}
 if msg.kind=="discover" then beacon()
 elseif msg.kind=="tunnel" then
  if busy then send(host,"result",{message="Turtle is busy."}); return end
  busy=true; local ok,why=pcall(tunnel,host,d); busy=false
  send(host,"result",{message=ok and why or tostring(why),success=ok})
 elseif msg.kind=="house_check" then
  local result=houseCheck(); send(host,"materials",result)
 elseif msg.kind=="house_start" then
  if busy then send(host,"result",{message="Turtle is busy."}); return end
  busy=true; local ok,a,b=pcall(houseBuild); busy=false
  send(host,"result",{message=ok and (b or a) or tostring(a),success=ok and a==true})
 end
end
local modem=false
for _,side in ipairs(peripheral.getNames()) do if peripheral.getType(side)=="modem" then rednet.open(side); modem=true end end
if not modem then error("Connect a modem to the turtle.") end
local last=0
while true do
 if os.clock()-last>2 then beacon(); last=os.clock() end
 local id,msg=rednet.receive(PROTO,0.5)
 if id and type(msg)=="table" then handle(id,msg) end
end
