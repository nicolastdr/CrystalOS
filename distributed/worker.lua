-- Crystal Distributed Worker 0.1
-- Run on an enrolled computer. No legacy Crystal OS files are modified.
local PROTOCOL="crystal_distributed_v1"
local modem=peripheral.find("modem")
if not modem then error("No modem found. Connect a wired or wireless modem first.") end
rednet.open(peripheral.getName(modem))
local args={...}
local role=tostring(args[1] or "client")
if role~="client" and role~="server" and role~="screen" then role="client" end
local ID=os.getComputerID()
local LABEL=os.getComputerLabel() or ("Computer "..ID)
local running=true
local function send(kind,data,target)
 local packet={protocol=PROTOCOL,kind=kind,from=ID,role=role,data=data or {}}
 if target then rednet.send(target,packet,PROTOCOL) else rednet.broadcast(packet,PROTOCOL) end
end
local function isPrime(n)
 if n<2 then return false end
 if n==2 then return true end
 if n%2==0 then return false end
 local d=3
 while d*d<=n do
  if n%d==0 then return false end
  d=d+2
 end
 return true
end
local function runJob(job)
 if type(job)~="table" or type(job.id)~="string" then return nil,"Invalid job" end
 if job.task=="count_primes" then
  local first=math.max(2,math.floor(tonumber(job.first) or 2))
  local last=math.min(tonumber(job.last) or first,first+250000)
  if last<first then return 0 end
  local count=0
  for n=first,last do
   if isPrime(n) then count=count+1 end
   if n%100==0 then
    os.queueEvent("crystal_worker_yield")
    os.pullEvent("crystal_worker_yield")
   end
  end
  return count
 elseif job.task=="sum_range" then
  local first=math.max(1,math.floor(tonumber(job.first) or 1))
  local last=math.min(tonumber(job.last) or first,first+1000000)
  if last<first then return 0 end
  return (first+last)*(last-first+1)/2
 end
 return nil,"Task is not registered: "..tostring(job.task)
end
print("CRYSTAL DISTRIBUTED WORKER")
print("ID: "..ID.." | role: "..role)
print("Protocol: "..PROTOCOL)
print("Waiting for coordinator...")
send("hello",{label=LABEL,role=role,version="0.1",tasks={"count_primes","sum_range"}})
while running do
 local sender,message=rednet.receive(PROTOCOL,10)
 if not sender then
  send("hello",{label=LABEL,role=role,version="0.1",tasks={"count_primes","sum_range"}})
 elseif type(message)=="table" and message.protocol==PROTOCOL then
  if message.kind=="discover" then
   send("hello",{label=LABEL,role=role,version="0.1",tasks={"count_primes","sum_range"}},sender)
  elseif message.kind=="job" then
   local job=message.data and message.data.job
   local result,err=runJob(job)
   send("result",{jobId=job and job.id,success=err==nil,result=result,error=err},sender)
  elseif message.kind=="shutdown" then
   running=false
  end
 end
end
rednet.close(peripheral.getName(modem))
print("Worker stopped.")
