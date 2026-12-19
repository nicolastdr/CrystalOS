-- Crystal Distributed Turtle Coordinator 0.1
-- Run with: wget run https://raw.githubusercontent.com/nicolastdr/CrystalOS/crystal-distributed-preview/distributed/turtle.lua
local PROTOCOL="crystal_distributed_v1"
if not turtle then error("This program must run on a turtle.") end
local modem=peripheral.find("modem")
if not modem then error("Connect a modem to the turtle before starting.") end
rednet.open(peripheral.getName(modem))
local workers={}
local sequence=0
local function send(id,kind,data)
 rednet.send(id,{protocol=PROTOCOL,kind=kind,from=os.getComputerID(),data=data or {}},PROTOCOL)
end
local function discover()
 workers={}
 rednet.broadcast({protocol=PROTOCOL,kind="discover",from=os.getComputerID(),data={}},PROTOCOL)
 local deadline=os.clock()+3
 while os.clock()<deadline do
  local sender,msg=rednet.receive(PROTOCOL,math.max(0,deadline-os.clock()))
  if sender and type(msg)=="table" and msg.protocol==PROTOCOL and msg.kind=="hello" then
   local d=msg.data or {}
   workers[sender]={id=sender,label=tostring(d.label or ("Computer "..sender)),role=tostring(d.role or msg.role or "client"),tasks=d.tasks or {},lastSeen=os.clock()}
  end
 end
end
local function listWorkers()
 print("\nCONNECTED WORKERS")
 local count=0
 for id,w in pairs(workers) do
  count=count+1
  print(("#%d  %s  [%s]"):format(id,w.label,w.role))
 end
 if count==0 then print("No workers found. Start distributed/worker.lua on other computers.") end
end
local function runDistributed(task,limit)
 local available={}
 for id,w in pairs(workers) do
  local supports=false
  for _,name in ipairs(w.tasks) do if name==task then supports=true end end
  if supports then available[#available+1]=id end
 end
 table.sort(available)
 if #available==0 then print("No available worker supports "..task); return end
 local maxValue=math.floor(tonumber(limit) or 0)
 if maxValue<2 then print("Use a limit of at least 2."); return end
 local chunks=math.min(#available,maxValue-1)
 local rangeStart=(task=="sum_range") and 1 or 2
 local width=math.ceil((maxValue-rangeStart+1)/chunks)
 sequence=sequence+1
 local jobId=tostring(os.getComputerID()).."-"..tostring(sequence).."-"..tostring(math.floor(os.clock()*1000))
 local pending={}
 local total=0
 local started=os.clock()
 for i=1,chunks do
  local first=rangeStart+(i-1)*width
  local last=math.min(maxValue,first+width-1)
  if first<=last then
   local id=available[i]
   pending[id]=true
   send(id,"job",{job={id=jobId.."-"..i,task=task,first=first,last=last}})
   print(("Dispatched %s: %d..%d to %s"):format(task,first,last,workers[id].label))
  end
 end
 local deadline=os.clock()+120
 while next(pending) and os.clock()<deadline do
  local sender,msg=rednet.receive(PROTOCOL,math.min(1,math.max(0,deadline-os.clock())))
  if sender and pending[sender] and type(msg)=="table" and msg.kind=="result" then
   local d=msg.data or {}
   if d.success then total=total+(tonumber(d.result) or 0); print("Worker "..sender.." completed.")
   else print("Worker "..sender.." error: "..tostring(d.error)) end
   pending[sender]=nil
  end
 end
 local missing=0
 for _ in pairs(pending) do missing=missing+1 end
 print("\nRESULT")
 print("Task: "..task)
 print("Result from completed chunks: "..total)
 print("Unfinished workers: "..missing)
 print(("Elapsed: %.2fs"):format(os.clock()-started))
end
local function menu()
 term.clear(); term.setCursorPos(1,1)
 print("CRYSTAL DISTRIBUTED - TURTLE COORDINATOR")
 print("Computer ID: "..os.getComputerID())
 print("")
 print("1. Discover workers")
 print("2. List workers")
 print("3. Count primes up to N (distributed)")
 print("4. Sum 1..N (distributed test)")
 print("5. Exit")
 write("\nSelect: ")
 local choice=read()
 if choice=="1" then discover(); print("Discovery complete.")
 elseif choice=="2" then listWorkers()
 elseif choice=="3" or choice=="4" then
  write("N: "); local n=tonumber(read())
  if not n then print("Invalid number.")
  elseif choice=="3" then runDistributed("count_primes",math.min(n,250000))
  else runDistributed("sum_range",math.min(n,1000000)) end
 elseif choice=="5" then return false
 else print("Unknown option.") end
 print("\nPress Enter...")
 read()
 return true
end
while menu() do end
rednet.close(peripheral.getName(modem))
print("Coordinator closed.")
