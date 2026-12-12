-- Bounded numeric snapshots. Never transmit character names, quest text, locations or money.
local _, QT = ...
local PAGE, MAX_PAGES = 210, 16
local generation, previous, lastFull, pending, index = 0, nil, -60
local function count(n)
  if issecretvalue(n) or not n or type(n)~="number" then return 0 end
  return math.min(99999, math.max(0,math.floor(n)))
end

function QT.PartyProgress(q)
  local progress={left=0, have=0, need=0, counts={}, ready=q.isComplete and true or false}
  for i,o in ipairs(q.objectives or {}) do
    if i>8 then break end
    local need=count(o.need)
    local have=math.min(need,count(o.have))
    progress.have=progress.have+have
    progress.need=progress.need+need
    progress.counts[i]=have.."/"..need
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
    generation=(generation+1)%100000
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
    local p={ready=done=="1",counts={},have=0,need=0}
    if list~="" then
      for pair in list:gmatch("[^,]+") do
        local a,b=pair:match("^(%d+)/(%d+)$")
        if not a or #a>5 or #b>5 or tonumber(a)>tonumber(b) or #p.counts>=8 then return end
        p.counts[#p.counts+1]=pair
        p.have,p.need=p.have+tonumber(a),p.need+tonumber(b)
      end
      if table.concat(p.counts,",")~=list then return end
    end
    p.left=p.ready and 0 or math.max(1,p.need-p.have)
    log[tonumber(id)]=p
  end
  return log
end

-- Out-of-order pages stay private until all pages of one generation arrive.
function QT.ReceiveProgress(peer,msg)
  local gen,i,n,body=msg:match("^S:(%d+):(%d+):(%d+):(.*)$")
  if not gen or #gen>5 or #i>2 or #n>2 or #body>PAGE then return end
  i,n=tonumber(i),tonumber(n)
  if i<1 or i>n or n>MAX_PAGES or (body=="" and n~=1)
      or (body~="" and (body:sub(-1)~=";" or body:sub(1,1)==";" or body:find(";;"))) then return end
  local batch=peer.batch
  if not batch or batch.gen~=gen or GetTime()-batch.at>15 then
    batch={gen=gen,n=n,at=GetTime(),pages={},received=0}
    peer.batch=batch
  end
  if batch.n~=n or batch.pages[i] then return end
  batch.pages[i],batch.received=body,batch.received+1
  if batch.received==n then
    local signature=table.concat(batch.pages)
    local log=decode(signature)
    if not log then return end
    local changed=signature~=peer.signature
    peer.log,peer.logAt,peer.signature=log,GetTime(),signature
    return changed
  end
end

function QT.ProgressDue() return GetTime()-lastFull>=30 end
function QT.ProgressPending() return pending~=nil end
