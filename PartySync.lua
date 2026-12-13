-- Bounded numeric snapshots. Never transmit character names, quest text, locations or money.
local _, QT = ...
local PAGE, MAX_PAGES = 210, 16
local SEQUENCES, LOG_TTL = 100000, 50
local previous, lastFull, pending, index, generation = nil, -60

function QT.ProgressFresh(peer,now)
  return peer.logAt and now-peer.logAt<LOG_TTL
end
local function count(n)
  if issecretvalue(n) or not n or type(n)~="number" then return 0 end
  return math.min(99999, math.max(0,math.floor(n)))
end

-- Retain numeric breakdowns only for multi-target quests. Single targets
-- already have totals, and the display strings never need to be parsed again.
local function progressFor(ready,multiple)
  local p={left=0,have=0,need=0,counts={},ready=ready}
  if multiple then p.goals,p.remaining={},{} end
  return p
end

local function addCount(p,i,have,need,pair)
  p.counts[i]=pair
  p.have,p.need=p.have+have,p.need+need
  if p.goals then p.goals[i],p.remaining[i]=need,p.ready and 0 or need-have end
end

function QT.PartyProgress(q)
  local progress=progressFor(q.isComplete and true or false,q.objectives and #q.objectives>1)
  for i,o in ipairs(q.objectives or {}) do
    if i>8 then break end
    local need=count(o.need)
    local have=math.min(need,count(o.have))
    addCount(progress,i,have,need,have.."/"..need)
  end
  if not progress.ready then progress.left=math.max(1,progress.need-progress.have) end
  return progress
end

function QT.ResetPartySync()
  previous,pending,lastFull=nil,nil,-60
end

-- Send at most one page per tick. Finish a batch before considering the next change.
function QT.SendProgress(quests)
  if not pending then
    local pages={""}
    for _,q in ipairs(quests) do
      local id=q.questID
      if not issecretvalue(id) and id and id>0 and id<=999999999 then
        local p=QT.PartyProgress(q)
        local entry=id..(p.ready and "=1" or "=0")..table.concat(p.counts,",")..";"
        if #pages[#pages]+#entry>PAGE then
          if #pages==MAX_PAGES then return end -- Never advertise a partial log.
          pages[#pages+1]=""
        end
        pages[#pages]=pages[#pages]..entry
      end
    end
    local signature=table.concat(pages)
    if previous==signature and GetTime()-lastFull<30 then return end
    previous,lastFull=signature,GetTime()
    -- Only our outgoing counter survives a UI reload. No peer data is saved.
    generation=(count(QuestTriageCharDB.partySequence)+1)%SEQUENCES
    QuestTriageCharDB.partySequence=generation
    pending,index=pages,1
  end
  local msg=table.concat({"S",generation,index,#pending,pending[index]},":")
  C_ChatInfo.SendAddonMessage("QTLevel1",msg,"PARTY")
  index=index+1
  if index>#pending then pending=nil end
end

local function decode(body)
  local log={}
  for entry in body:gmatch("([^;]+);") do
    local id,done,list=entry:match("^(%d+)=([01])([%d/,]*)$")
    if not id or #id>9 or tonumber(id)==0 or log[tonumber(id)] then return end
    local p=progressFor(done=="1",list:find(",",1,true))
    if list~="" then
      for pair in list:gmatch("[^,]+") do
        local a,b=pair:match("^(%d+)/(%d+)$")
        if not a or #a>5 or #b>5 or #p.counts>=8 then return end
        local have,need=tonumber(a),tonumber(b)
        if have>need then return end
        addCount(p,#p.counts+1,have,need,pair)
      end
      if table.concat(p.counts,",")~=list then return end
    end
    p.left=p.ready and 0 or math.max(1,p.need-p.have)
    log[tonumber(id)]=p
  end
  return log
end

-- Compare serial numbers on a ring so 0 follows 99999.
local function newer(gen,last)
  local delta=(gen-last)%SEQUENCES
  return delta>0 and delta<SEQUENCES/2
end

-- Out-of-order pages stay private until all pages of one generation arrive.
function QT.ReceiveProgress(peer,msg)
  local gen,i,n,body=msg:match("^S:(%d+):(%d+):(%d+):(.*)$")
  if not gen or #gen>5 or #i>2 or #n>2 or #body>PAGE then return end
  gen,i,n=tonumber(gen),tonumber(i),tonumber(n)
  if i<1 or i>n or n>MAX_PAGES or (body=="" and n~=1)
      or (body~="" and (body:sub(-1)~=";" or body:sub(1,1)==";" or body:find(";;"))) then return end
  local now=GetTime()
  -- Allow an older client with a reset counter to recover after expiry.
  if peer.sequence and (gen==peer.sequence or (QT.ProgressFresh(peer,now) and not newer(gen,peer.sequence))) then return end
  local batch=peer.batch
  if batch and now-batch.at>MAX_PAGES+8 then batch=nil end
  if not batch or batch.gen~=gen then
    if batch and not newer(gen,batch.gen) then return end
    batch={gen=gen,n=n,at=now,pages={},received=0}
    peer.batch=batch
  end
  if batch.n~=n or batch.pages[i] then return end
  batch.pages[i],batch.received=body,batch.received+1
  if batch.received==n then
    peer.batch=nil
    local signature=table.concat(batch.pages)
    local changed=signature~=peer.signature or not QT.ProgressFresh(peer,now)
    local log=signature==peer.signature and peer.log or decode(signature)
    if not log then return end
    peer.sequence,peer.log,peer.logAt,peer.signature=gen,log,now,signature
    return changed
  end
end

function QT.ProgressIncomplete(peer,now)
  local batch=peer.batch
  -- Allow one second per page plus scheduling and network slack.
  return batch and not batch.requested and now-batch.at>=batch.n+4
end

function QT.ProgressDue() return GetTime()-lastFull>=30 end
function QT.ProgressPending() return pending~=nil end
