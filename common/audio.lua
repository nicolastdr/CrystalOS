-- Crystal Audio Engine 1.0
-- Shared sound engine for system UI and independent applications.
local A={}
local instruments={"harp","basedrum","snare","hat","bass","flute","bell","guitar","chime","xylophone","iron_xylophone","cow_bell","didgeridoo","bit","banjo","pling"}
local function settings()
 local defaults={master=0.65,system=0.55,apps=0.7,enabled=true,clicks=true,alerts=true,boot=true}
 if not fs or not fs.exists("/CrystalOS/audio.dat") then return defaults end
 local ok,data=pcall(dofile,"/CrystalOS/audio.dat")
 if ok and type(data)=="table" then for k,v in pairs(defaults) do if data[k]==nil then data[k]=v end end; return data end
 return defaults
end
local config=settings()
local function save()
 if not fs then return end
 fs.makeDir("/CrystalOS")
 local f=fs.open("/CrystalOS/audio.dat","w")
 if f then f.write("return "..textutils.serialize(config)); f.close() end
end
local function speakers()
 local out={}
 if peripheral then
  for _,name in ipairs(peripheral.getNames()) do
   if peripheral.getType(name)=="speaker" then
    local ok,sp=pcall(peripheral.wrap,name)
    if ok and sp then out[#out+1]={name=name,device=sp} end
   end
  end
 end
 return out
end
local function volume(kind,v)
 local base=kind=="system" and config.system or config.apps
 return math.max(0,math.min(3,base*config.master*(tonumber(v) or 1)))
end
function A.available() return #speakers()>0 end
function A.list() local r={}; for _,s in ipairs(speakers()) do r[#r+1]=s.name end; return r end
function A.settings() local r={}; for k,v in pairs(config) do r[k]=v end; return r end
function A.configure(values)
 if type(values)~="table" then return false end
 for _,k in ipairs({"master","system","apps"}) do if values[k]~=nil then config[k]=math.max(0,math.min(1,tonumber(values[k]) or config[k])) end end
 for _,k in ipairs({"enabled","clicks","alerts","boot"}) do if values[k]~=nil then config[k]=values[k]==true end end
 save(); return true
end
function A.playNote(instrument,pitch,vol,kind)
 if not config.enabled then return false end
 local list=speakers(); if #list==0 then return false,"No Speaker connected." end
 instrument=tostring(instrument or "harp")
 local valid=false; for _,v in ipairs(instruments) do if v==instrument then valid=true end end
 if not valid then instrument="harp" end
 pitch=math.max(0,math.min(24,tonumber(pitch) or 12))
 local amount=volume(kind or "app",vol or 1)
 local played=false
 for _,s in ipairs(list) do local ok,result=pcall(s.device.playNote,instrument,amount,pitch); if ok and result~=false then played=true end end
 return played
end
function A.playSound(sound,vol,pitch,kind)
 if not config.enabled then return false end
 local list=speakers(); if #list==0 then return false,"No Speaker connected." end
 local played=false
 for _,s in ipairs(list) do local ok,result=pcall(s.device.playSound,tostring(sound),volume(kind or "app",vol or 1),math.max(.5,math.min(2,tonumber(pitch) or 1))); if ok and result~=false then played=true end end
 return played
end
function A.sequence(notes,tempo,instrument,kind)
 if type(notes)~="table" then return false,"Notes must be a table." end
 tempo=math.max(40,math.min(240,tonumber(tempo) or 120))
 for _,n in ipairs(notes) do
  if type(n)=="table" then
   if n.rest then sleep(60/tempo*(tonumber(n.duration) or 1))
   else
    A.playNote(n.instrument or instrument or "harp",n.pitch or n[1] or 12,n.volume or 1,kind or "app")
    sleep(60/tempo*(tonumber(n.duration) or 1))
   end
  end
 end
 return true
end
function A.stop()
 for _,s in ipairs(speakers()) do pcall(s.device.stop) end
end
function A.system(event)
 if not config.enabled then return false end
 if event=="click" and not config.clicks then return false end
 if event~="click" and not config.alerts and event~="boot" then return false end
 if event=="boot" and not config.boot then return false end
 local patterns={
  boot={{"chime",12,.7},{"pling",17,.8}},
  click={{"hat",8,.16}},
  open={{"pling",15,.35}},
  close={{"pling",9,.3}},
  notify={{"bell",17,.8},{"chime",20,.7}},
  error={{"basedrum",5,.65},{"snare",3,.55}},
  warning={{"bit",11,.55},{"bit",8,.55}},
  success={{"harp",12,.55},{"harp",16,.6}}
 }
 local p=patterns[event]; if not p then return false end
 for _,n in ipairs(p) do A.playNote(n[1],n[2],n[3],"system"); sleep(.055) end
 return true
end
A.instruments=instruments
return A
