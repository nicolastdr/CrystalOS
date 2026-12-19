-- Crystal OS 3D Lab: animated real-time 3D scene via Tom's Peripherals.
local Scene={}
local tris={
 {{-1,-1,-1},{1,-1,-1},{1,1,-1},255,70,95},{{-1,-1,-1},{1,1,-1},{-1,1,-1},220,45,85},
 {{-1,-1,1},{1,1,1},{1,-1,1},40,190,255},{{-1,-1,1},{-1,1,1},{1,1,1},30,135,235},
 {{-1,-1,-1},{-1,1,-1},{-1,1,1},125,85,255},{{-1,-1,-1},{-1,1,1},{-1,-1,1},85,65,220},
 {{1,-1,-1},{1,-1,1},{1,1,1},30,225,190},{{1,-1,-1},{1,1,1},{1,1,-1},20,175,155},
 {{-1,1,-1},{1,1,-1},{1,1,1},70,225,255},{{-1,1,-1},{1,1,1},{-1,1,1},45,185,235},
 {{-1,-1,-1},{-1,-1,1},{1,-1,1},255,175,65},{{-1,-1,-1},{1,-1,1},{1,-1,-1},235,125,45}
}
function Scene.run(s)
 local gpu,sx,sy=s.gpu,s.pixelWidth,s.pixelHeight
 local gl
 local ok,err=pcall(function()
  gl=gpu.createWindow3D(16,42,math.max(120,sx-32),math.max(90,sy-62))
  gl.glFrustum(68,0.1,100); gl.glDirLight(0,0,-1)
 end)
 if not ok or not gl then
  gpu.fill(0xFF080D18); gpu.drawText(14,20,"3D ENGINE ERROR",0xFFFF6677,0xFF080D18,2,0)
  gpu.drawText(14,48,tostring(err),0xFFFFFFFF,0xFF080D18,1,0); gpu.sync()
  while true do
   local e,a,b,c=os.pullEventRaw()
   if e=="monitor_touch" and a==s.name and b>=math.floor(sx/6)-5 and c<=2 then return end
   if e=="key" and a==keys.q then return end
  end
 end
 local angle,running=0,true
 while running do
  gl.clear(); gl.glLoadIdentity(); gl.glTranslate(0,0,4.2)
  gl.glRotate(angle,0,1,0); gl.glRotate(angle*0.63,1,0,0); gl.glBegin()
  for _,face in ipairs(tris) do
   gl.glColor(face[4],face[5],face[6])
   gl.glVertex(face[1][1],face[1][2],face[1][3]); gl.glVertex(face[2][1],face[2][2],face[2][3]); gl.glVertex(face[3][1],face[3][2],face[3][3])
  end
  gl.glEnd(); gl.render(); gl.sync()
  gpu.drawText(12,10,"CRYSTAL OS  /  3D LAB",0xFF45DDFB,0xFF07111F,2,0)
  gpu.drawText(math.max(12,sx-74),12,"[ X ]",0xFFFFFFFF,0xFFB8324A,2,0)
  gpu.drawText(14,sy-18,"LIVE 3D RENDER  |  TOM'S GPU",0xFF9BB9D4,0xFF07111F,1,0); gpu.sync()
  angle=(angle+2.4)%360
  local timer=os.startTimer(0.05)
  while true do
   local e,a,b,c=os.pullEventRaw()
   if e=="timer" and a==timer then break end
   if e=="monitor_touch" and a==s.name and b>=sx-90 and c<=32 then running=false; break end
   if e=="key" and a==keys.q then running=false; break end
   if e=="screen_gpu_detached" then running=false; break end
  end
 end
 pcall(function() gl.clear(); gl.sync(); gpu.fill(0xFF000000); gpu.sync() end)
end
return Scene
