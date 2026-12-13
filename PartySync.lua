-- Bounded numeric snapshots. Never transmit character names, quest text, locations or money.
local _, QT = ...
local PAGE, MAX_PAGES = 210, 16
local SEQUENCES, LOG_TTL = 100000, 50
local BATCH_TTL = MAX_PAGES+8
local previous, lastFull, pending, index, generation = nil, -60

local function recentSequence(peer,now)
  return peer.sequenceAt and now-peer.sequenceAt<LOG_TTL
end

function QT.ProgressFresh(peer,now)
  return peer.log and recentSequence(peer,now)
end

-- A reconnect handshake must not make a delayed page eligible as a
-- counter reset. Preserve only the latest sequence and its age.
function QT.DiscardPeerProgress(peer)
  if peer.batch then peer.sequence,peer.sequenceAt=peer.batch.gen,peer.batch.at end
  peer.batch,peer.log,peer.signature=nil,nil,nil
  peer.restartAt,peer.firstDue=nil,nil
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

-- A resync during a transfer queues one replacement. Repeated requests
-- must not keep a large log stuck on page one.
function QT.RequestPartySnapshot()
  previous=nil
end

local function pack(quests,compact)
  local pages={""}
  for _,q in ipairs(quests) do
    local id=q.questID
    if not issecretvalue(id) and id and id>0 and id<=999999999 and not QuestTriageCharDB.hidden[id] then
      local p=QT.PartyProgress(q)
      local prefix=id..(p.ready and "=1" or "=0")
      local entry=prefix..table.concat(p.counts,",")..";"
      -- On overflow only, bound each entry to a third of a page. Even 40
      -- unusually large quests then fit. Never truncate a list of targets.
      if compact and #entry>PAGE/3 then
        local totals=p.need<=99999 and (p.have.."/"..p.need) or ""
        entry=prefix..totals..";"
      end
      if #pages[#pages]+#entry>PAGE then
        if #pages==MAX_PAGES then return end
        pages[#pages+1]=""
      end
      pages[#pages]=pages[#pages]..entry
    end
  end
  return pages
end

-- A quest can be hidden after its page was queued. Discard all pages
-- for that generation so the receiver cannot publish a mixed snapshot.
local function containsHidden(pages)
  local hidden=QuestTriageCharDB.hidden
  if not next(hidden) then return false end
  for id in pages.signature:gmatch("(%d+)=") do
    if hidden[tonumber(id)] then return true end
  end
  return false
end

-- Send at most one page per tick. After a long pause receivers will have
-- dropped the partial batch, so start again using the current quest log.
function QT.SendProgress(quests)
  if pending and (GetTime()-lastFull>BATCH_TTL or containsHidden(pending)) then QT.ResetPartySync() end
  if not pending then
    local pages=pack(quests) or pack(quests,true)
    if not pages then return end
    local signature=table.concat(pages)
    if previous==signature and GetTime()-lastFull<30 then return end
    previous,lastFull=signature,GetTime()
    -- Only our outgoing counter survives a UI reload. No peer data is saved.
    generation=(count(QuestTriageCharDB.partySequence)+1)%SEQUENCES
    QuestTriageCharDB.partySequence=generation
    pages.signature=signature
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
  if peer.sequence and not newer(gen,peer.sequence) then
    if gen==peer.sequence or recentSequence(peer,now) or not peer.restartAt
        or now-peer.restartAt>LOG_TTL+30 then return end
  end
  local batch=peer.batch
  if batch and now-batch.at>BATCH_TTL then batch=nil end
  if batch and batch.gen==gen then
    if batch.n~=n or batch.pages[i] then return end
  elseif batch and not newer(gen,batch.gen) then return end

  -- Validate before replacing any in-flight batch. Each page contains
  -- complete entries, and a quest may occur only once in the entire log.
  local page=n==1 and body==peer.signature and peer.log or decode(body)
  if not page then return end
  peer.firstDue=nil
  if not batch or batch.gen~=gen then
    batch={gen=gen,n=n,at=now,pages={},received=0,log=page}
    peer.batch=batch
  else
    for id in pairs(page) do if batch.log[id] then return end end
    for id,p in pairs(page) do batch.log[id]=p end
  end
  batch.pages[i],batch.received=body,batch.received+1
  if batch.received==n then
    peer.batch,peer.restartAt=nil,nil
    local signature=table.concat(batch.pages)
    local changed=signature~=peer.signature or not QT.ProgressFresh(peer,now)
    peer.sequence,peer.log,peer.sequenceAt,peer.signature=gen,batch.log,now,signature
    return changed
  end
end

function QT.ProgressIncomplete(peer,now)
  local batch=peer.batch
  if not batch then return peer.firstDue and now>=peer.firstDue end
  -- Allow one second per page plus scheduling and network slack.
  return not batch.requested and now-batch.at>=batch.n+4
end

function QT.ProgressDue() return not previous or GetTime()-lastFull>=30 end
function QT.ProgressPending() return pending~=nil end
