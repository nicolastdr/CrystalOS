-- Crystal Turtles control application
local M={}
local PROTO="crystal_turtles_v1"
local function waitReply(id,kind,timeout)
 local timer=os.startTimer(timeout or 5)
 while true do
  local e,a,b,c=os.pullEventRaw()
  if e=="crystal_turtle_message" and a==id and type(b)=="table" and b.kind==kind then return b.data or {} end
  if e=="timer" and a==timer then return nil,"Timeout waiting for turtle." end
 end
end
local function send(id,kind,data)
 rednet.send(id,{kind=kind,data=data or {}},PROTO)
end
local function scan()
 rednet.broadcast({kind="discover",data={}},PROTO)
 local found={}
 local timer=os.startTimer(2)
 while true do
  local e,a,b=os.pullEventRaw()
  if e=="crystal_turtle_message" and type(b)=="table" and b.kind=="hello" then
   found[a]={id=a,name=(b.data or {}).name or ("Turtle "..a),fuel=(b.data or {}).fuel or "?",busy=(b.data or {}).busy==true}
  elseif e=="timer" and a==timer then break end
 end
 return found
end
local function back(msg)
 local w,h=crystal.ui.frame("CRYSTAL TURTLES","NOTICE")
 crystal.ui.label(2,4,tostring(msg),crystal.colors.orange)
 local b=crystal.ui.button(2,h-2,14,"BACK","back",crystal.colors.gray,2)
 crystal.ui.click({b})
end
local function tunnel(id)
 local dirs={"FORWARD","BACK","LEFT","RIGHT"}
 local w,h=crystal.ui.frame("TUNNEL","DIRECTION")
 local b={}
 for i,d in ipairs(dirs) do b[#b+1]=crystal.ui.button(2,4+(i-1)*3,18,d,"d:"..d,crystal.colors.blue,2) end
 b[#b+1]=crystal.ui.button(2,h-2,14,"CANCEL","cancel",crystal.colors.gray,2)
 local a=crystal.ui.click(b); if not a or a=="cancel" then return end
 local dir=a:sub(3)
 local len=tonumber(crystal.ui.ask("Tunnel length (blocks)","20"))
 if not len or len<1 or len>256 then back("Length must be between 1 and 256."); return end
 send(id,"tunnel",{direction=dir,length=math.floor(len)})
 local reply,err=waitReply(id,"result",8); back(reply and (reply.message or "Command accepted.") or err)
end
local function house(id)
 local w,h=crystal.ui.frame("BUILD A HOUSE","BLUEPRINT")
 crystal.ui.label(2,4,"Starter house floor prototype - 5 x 5",crystal.colors.cyan)
 crystal.ui.label(2,6,"Materials for current prototype:",crystal.colors.white)
 crystal.ui.label(2,7,"25 floor blocks",crystal.colors.lightGray)
 crystal.ui.label(2,8,"Walls are not automated yet",crystal.colors.lightGray)
 crystal.ui.label(2,9,"Roof is not automated yet",crystal.colors.lightGray)
 crystal.ui.label(2,10,"Door and windows are not automated yet",crystal.colors.lightGray)
 crystal.ui.label(2,12,"Place a filled chest beside the turtle.",crystal.colors.orange)
 local b={crystal.ui.button(2,h-2,14,"CHECK ITEMS","check",crystal.colors.green,2),crystal.ui.button(19,h-2,14,"CANCEL","cancel",crystal.colors.gray,2)}
 if crystal.ui.click(b)~="check" then return end
 send(id,"house_check",{blueprint="starter_5x5"})
 local reply,err=waitReply(id,"materials",8)
 if not reply then back(err); return end
 local lines={"Materials in turtle inventory:"}
 for name,count in pairs(reply.items or {}) do lines[#lines+1]=tostring(name)..": "..tostring(count) end
 lines[#lines+1]=reply.ready and "All required materials found." or "Missing materials. Refill chest and check again."
 local rw,rh=crystal.ui.frame("MATERIAL CHECK","STARTER HOUSE")
 for i=1,math.min(#lines,rh-7) do crystal.ui.label(2,3+i,lines[i],reply.ready and crystal.colors.lime or crystal.colors.orange) end
 if not reply.ready then
  local bb=crystal.ui.button(2,rh-2,14,"BACK","back",crystal.colors.gray,2); crystal.ui.click({bb}); return
 end
 crystal.ui.label(2,rh-5,"Place turtle at the FRONT DOOR position.",crystal.colors.cyan)
 crystal.ui.label(2,rh-4,"Face toward the outside, then confirm.",crystal.colors.lightGray)
 local yes=crystal.ui.button(2,rh-2,14,"START BUILD","start",crystal.colors.green,2)
 local no=crystal.ui.button(19,rh-2,14,"CANCEL","cancel",crystal.colors.gray,2)
 if crystal.ui.click({yes,no})=="start" then
  send(id,"house_start",{blueprint="starter_5x5"})
  local done,why=waitReply(id,"result",12); back(done and (done.message or "Construction started.") or why)
 end
end
return function(crystal)
 while true do
  local list=scan()
  local w,h=crystal.ui.frame("CRYSTAL TURTLES","CONNECTED DEVICES")
  local buttons={}
  local n=0
  for id,t in pairs(list) do
   n=n+1
   local y=4+(n-1)*3
   crystal.ui.label(2,y,t.name.."  ID "..id,crystal.colors.lime)
   crystal.ui.label(2,y+1,"Fuel: "..tostring(t.fuel)..(t.busy and "  BUSY" or "  READY"),crystal.colors.lightGray)
   buttons[#buttons+1]=crystal.ui.button(math.max(2,w-14),y,12,"CONTROL","t:"..id,crystal.colors.green,2)
  end
  if n==0 then crystal.ui.label(2,6,"No turtles found. Install turtle_agent.lua",crystal.colors.orange) end
  buttons[#buttons+1]=crystal.ui.button(2,h-2,14,"SCAN AGAIN","scan",crystal.colors.blue,2)
  buttons[#buttons+1]=crystal.ui.button(math.max(18,w-14),h-2,12,"CLOSE","close",crystal.colors.gray,2)
  local a=crystal.ui.click(buttons)
  if a=="close" then return
  elseif type(a)=="string" and a:sub(1,2)=="t:" then
   local id=tonumber(a:sub(3))
   local sw,sh=crystal.ui.frame("TURTLE CONTROL","SELECT TASK")
   local b={crystal.ui.button(2,5,20,"DIG TUNNEL","tunnel",crystal.colors.blue,2),crystal.ui.button(2,9,20,"BUILD HOUSE","house",crystal.colors.green,2),crystal.ui.button(2,sh-2,14,"BACK","back",crystal.colors.gray,2)}
   local choice=crystal.ui.click(b)
   if choice=="tunnel" then tunnel(id) elseif choice=="house" then house(id) end
  end
 end
end
end
