-- Tom's Peripherals GPU bridge for Crystal OS Screen Mode.
local GPU={}
local function findGPU()
 for _,name in ipairs(peripheral.getNames()) do
  local ok,methods=pcall(peripheral.getMethods,name)
  if ok and type(methods)=="table" then
   local found={}
   for _,method in ipairs(methods) do found[method]=true end
   if found.refreshSize and found.setSize and found.createWindow3D and found.sync and found.getSize then
    local wrapped,device=pcall(peripheral.wrap,name)
    if wrapped and device then return name,device end
   end
  end
 end
end
function GPU.attach()
 local name,device=findGPU()
 if not device then return nil end
 local ok,result=pcall(function()
  device.refreshSize(); device.setSize(64); sleep(0.25)
  local pw,ph=device.getSize(); pw=tonumber(pw) or 0; ph=tonumber(ph) or 0
  local width,height=math.floor(pw/6),math.floor(ph/9)
  if width<28 or height<15 then error("GPU display too small: "..pw.."x"..ph) end
  local emulator=dofile("/CrystalOS/screen/term_emu.lua")
  local driver=emulator.create(device,function() device.sync() end,width,height,true,1)
  driver.manual_update()
  return {name=name,gpu=device,terminal=driver.term,driver=driver,width=width,height=height,pixelWidth=pw,pixelHeight=ph}
 end)
 if not ok then return nil,name,tostring(result) end
 return result
end
function GPU.events(session)
 local e,per,x,y,button=os.pullEventRaw()
 if per==session.name then
  if e=="tm_monitor_touch" then local tx,ty=session.driver.mapPixel(x,y); os.queueEvent("monitor_touch",per,tx,ty)
  elseif e=="tm_monitor_mouse_click" then local tx,ty=session.driver.mapPixel(x,y); os.queueEvent("mouse_click",button,tx,ty)
  elseif e=="tm_monitor_mouse_up" then local tx,ty=session.driver.mapPixel(x,y); os.queueEvent("mouse_up",button,tx,ty)
  elseif e=="tm_monitor_mouse_drag" then local tx,ty=session.driver.mapPixel(x,y); os.queueEvent("mouse_drag",button,tx,ty)
  elseif e=="tm_monitor_mouse_scroll" then local tx,ty=session.driver.mapPixel(x,y); os.queueEvent("mouse_scroll",button,tx,ty) end
 end
 if e=="peripheral_detach" and per==session.name then os.queueEvent("screen_gpu_detached",session.name) end
end
return GPU
