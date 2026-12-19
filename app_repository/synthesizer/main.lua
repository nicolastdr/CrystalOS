-- Crystal Audio Synthesizer 1.0
return function(crystal)
 local ui=crystal.ui; local c=crystal.colors; local audio=crystal.audio
 local notes={}; local instrumentIndex=1; local tempo=120; local page="keys"; local status=""
 local names={"C","C#","D","D#","E","F","F#","G","G#","A","A#","B"}
 local function instrument() return audio.instruments[instrumentIndex] or "harp" end
 local function draw()
  local w,h=ui.frame("CRYSTAL AUDIO","SYNTHESIZER")
  ui.label(2,4,"OUTPUT: "..(audio.available() and "SPEAKER CONNECTED" or "NO SPEAKER"),audio.available() and c.lime or c.orange)
  ui.label(2,5,"INSTRUMENT: "..string.upper(instrument()),c.cyan)
  ui.label(2,6,"TEMPO: "..tempo.." BPM  |  NOTES: "..#notes,c.lightGray)
  if status~="" then ui.label(2,7,status,c.yellow) end
  local bs={}
  if page=="keys" then
   for i=1,12 do
    local col=(i-1)%6; local row=math.floor((i-1)/6)
    local bw=math.max(4,math.floor((w-4)/6))
    bs[#bs+1]=ui.button(2+col*(bw+1),9+row*3,bw,names[i],"note:"..i,i%2==0 and c.purple or c.blue,2)
   end
   bs[#bs+1]=ui.button(2,16,math.max(9,math.floor((w-5)/3)),"INSTRUMENT","instrument",c.teal,2)
   bs[#bs+1]=ui.button(math.floor(w*.36),16,math.max(8,math.floor((w-5)/3)),"PLAY SONG","play",c.green,2)
   bs[#bs+1]=ui.button(math.max(2,w-math.max(9,math.floor((w-5)/3))-1),16,math.max(9,math.floor((w-5)/3)),"CLEAR","clear",c.orange,2)
  else
   ui.label(2,9,"MASTER VOLUME: "..math.floor(audio.settings().master*100).."%",c.white)
   ui.label(2,11,"SYSTEM VOLUME: "..math.floor(audio.settings().system*100).."%",c.white)
   ui.label(2,13,"APP VOLUME: "..math.floor(audio.settings().apps*100).."%",c.white)
   bs[#bs+1]=ui.button(2,15,math.max(8,w-4),"MASTER -","masterdown",c.gray,1)
   bs[#bs+1]=ui.button(2,17,math.max(8,w-4),"MASTER +","masterup",c.gray,1)
  end
  bs[#bs+1]=ui.button(2,h-3,math.max(8,math.floor((w-5)/2)),"KEYBOARD","keys",c.blue,1)
  bs[#bs+1]=ui.button(math.floor(w*.52),h-3,math.max(8,math.floor((w-5)/2)),"SETTINGS","settings",c.gray,1)
  bs[#bs+1]=ui.button(math.max(2,w-12),h-1,10,"STOP","stop",c.red,1)
  return ui.click(bs)
 end
 while true do
  local a=draw()
  if a=="back" then audio.stop(); return
  elseif a=="stop" then audio.stop(); status="PLAYBACK STOPPED"
  elseif a=="instrument" then instrumentIndex=instrumentIndex%#audio.instruments+1; status="Instrument changed."
  elseif a=="clear" then notes={}; status="Melody cleared."
  elseif a=="play" then
   if #notes==0 then status="Add notes first."
   else status="Playing melody..."; audio.sequence(notes,tempo,instrument(),"app"); status="Playback finished." end
  elseif a=="keys" then page="keys"
  elseif a=="settings" then page="settings"
  elseif a=="masterup" or a=="masterdown" then
   local s=audio.settings(); audio.configure({master=math.max(0,math.min(1,s.master+(a=="masterup" and .1 or -.1)))}); status="Volume updated."
  elseif type(a)=="string" and a:match("^note:") then
   local i=tonumber(a:sub(6)); local pitch=11+i
   audio.playNote(instrument(),pitch,.85,"app")
   notes[#notes+1]={pitch=pitch,instrument=instrument(),duration=1}
   status="Added "..names[i].." to melody."
  end
 end
end
