-- Voluntary party addon messages contain quest IDs, remaining credits and discovered taxi IDs.
local _, QT = ...
local L = QT.L
local peers, lastSent, lastHello = {}, -10, -5
local replies, retryHello = {}, false
function QT.ResetPartyPlan()
  peers, lastSent = {}, -10
end

-- A bare "H" tells other Quest Triage users in the party to ask their player. Silent after a "no".
function QT.AnnounceParty()
  local db = QuestTriageCharDB
  retryHello=false
  if (db.partyAsked and not db.sharePlan) or not IsInGroup() or IsInRaid() then return end
  if InCombatLockdown() or C_ChatInfo.InChatMessagingLockdown() then retryHello=true; return end
  if GetTime() - lastHello < 5 then return end
  lastHello = GetTime()
  C_ChatInfo.SendAddonMessage("QTLevel1", "H", "PARTY")
end

function QT.SetPartySharing(on)
  QuestTriageCharDB.sharePlan, QuestTriageCharDB.partyAsked = on, true
  QT.ResetPartyPlan()
end

StaticPopupDialogs.QUESTTRIAGE_PARTY = {
  text = L["A party member also uses Quest Triage. Plan together? Your group follows the leader's quest and only takes flights everyone has. This shares your current quest and flight paths with the party. You can change this in the options."],
  button1 = YES, button2 = NO, timeout = 0, whileDead = true, hideOnEscape = true,
  OnAccept = function() QT.SetPartySharing(true) end,
  OnCancel = function()
    if IsInGroup() and not IsInRaid() then QT.SetPartySharing(false) end
  end,
}

local function sharing()
  return QuestTriageCharDB.sharePlan and not InCombatLockdown() and IsInGroup() and not IsInRaid()
    and not C_ChatInfo.InChatMessagingLockdown()
end

local function member(unit)
  local name, realm = UnitFullName(unit)
  if issecretvalue(name) or issecretvalue(realm) or not name then return end
  return name .. "-" .. ((realm and realm ~= "") and realm or GetNormalizedRealmName())
end

function QT.PartyRosterChanged()
  local members={}
  if IsInGroup() and not IsInRaid() then
    for i=1,GetNumSubgroupMembers() do
      local key=member("party"..i)
      if key then members[key]=true end
    end
  end
  for key in pairs(peers) do if not members[key] then peers[key]=nil end end
  for key in pairs(replies) do if not members[key] then replies[key]=nil end end
  if not next(members) then
    lastHello,lastSent=-5,-10
    if not IsInGroup() or IsInRaid() then StaticPopup_Hide("QUESTTRIAGE_PARTY") end
  end
  QT.AnnounceParty()
end

function QT.RetryPartyHello()
  if retryHello then QT.AnnounceParty() end
end

function QT.ReceivePartyPlan(prefix,msg,channel,sender)
  if issecretvalue(prefix) or issecretvalue(msg) or issecretvalue(sender) or issecretvalue(channel)
      or prefix~="QTLevel1" or channel~="PARTY" or type(sender)~="string" or type(msg)~="string" or #msg>250 then return end
  if not IsInGroup() or IsInRaid() then return end
  local greeting=msg=="H" or msg=="A"
  if InCombatLockdown() or C_ChatInfo.InChatMessagingLockdown() then
    if greeting then retryHello=true end
    return
  end
  if not greeting and not QuestTriageCharDB.sharePlan then return end
  for i=1,4 do
    local unit="party"..i
    local key=member(unit)
    if key and (key==sender or key==sender.."-"..GetNormalizedRealmName()) then
      if greeting then
        local db=QuestTriageCharDB
        if db.partyAsked and not db.sharePlan then return end
        -- Acknowledge new members independently of the roster throttle.
        -- An acknowledgement never triggers another reply.
        if msg=="H" and GetTime()-(replies[key] or -5)>=5 then
          replies[key]=GetTime()
          C_ChatInfo.SendAddonMessage("QTLevel1","A","PARTY")
        end
        if not db.partyAsked and not db.sharePlan and not StaticPopup_Visible("QUESTTRIAGE_PARTY") then
          StaticPopup_Show("QUESTTRIAGE_PARTY")
        end
        return
      end
      local peer=peers[key] or {}
      local id,left=msg:match("^Q:(%d+):(%-?%d+)$")
      if id and #id<=9 and #left<=9 and tonumber(left)>=-1 then
        peers[key]=peer
        peer.id,peer.left,peer.at=tonumber(id),tonumber(left),GetTime()
      else
        local from, destinations=msg:match("^R:(%d+):([%d,]*)$")
        if from and #from<=9 and not destinations:find("^,") and not destinations:find(",$") and not destinations:find(",,") then
          local route={at=GetTime()}
          for n in destinations:gmatch("%d+") do
            if #n>9 then return end
            route[tonumber(n)]=true
          end
          peers[key]=peer
          peer.routes=peer.routes or {}
          peer.routes[tonumber(from)]=route
        end
      end
      return
    end
  end
end

function QT.PartyCanFly(from,to)
  if not sharing() then return false end
  for i=1,GetNumSubgroupMembers() do
    local peer=peers[member("party"..i)]
    local route=peer and peer.routes and peer.routes[from]
    if not route or not route[to] or GetTime()-route.at>45 then return false end
  end
  return true
end

function QT.PartyFocus()
  if not sharing() then return end
  for i=1,GetNumSubgroupMembers() do
    local unit="party"..i
    if UnitIsGroupLeader(unit) then
      local p=peers[member(unit)]
      if p and p.id~=0 and p.at and GetTime()-p.at<30 then return p.id end
    end
  end
end

function QT.UpdatePartyPlan(plan,quests,travel)
  if not sharing() then return end
  local first=plan and plan.steps[1]
  local id=first and first.questID or (plan and plan.jobs[1].id)
  local left=-1
  for _,q in ipairs(quests) do
    if q.questID==id then
      left=0
      for _,o in ipairs(q.objectives) do left=left+math.max(0,(o.need or 0)-(o.have or 0)) end
      if not q.isComplete then left=math.max(1,left) end
      break
    end
  end
  if id and left==0 and first and first.questID==id and first.icon=="turnin" then
    for i=1,GetNumSubgroupMembers() do
      local unit="party"..i
      local key=member(unit)
      local p=peers[key]
      local near,checked=UnitInRange(unit)
      if p and p.id==id and p.left>0 and GetTime()-p.at<30 and not issecretvalue(near) and not issecretvalue(checked)
          and checked and near then
        table.insert(plan.steps,1,{text=L["Help %s finish %s"]:format(key,QT.RouteQuests[id] and QT.RouteQuests[id].title or first.text),
          key="wait:"..id, work=0, icon="group", questID=id, reason=L["Party member still needs %d credits."]:format(p.left)})
        break
      end
    end
  end
  if GetTime()-lastSent<10 then return end
  lastSent=GetTime()
  C_ChatInfo.SendAddonMessage("QTLevel1","Q:"..(id or 0)..":"..left,"PARTY")
  -- Peers need a recently confirmed, affordable departure near the group.
  local routes=QuestTriageCharDB.travel.routes
  local nearest, distance=nil,math.huge
  for _,station in ipairs(travel.stations) do
    local yards=QT.LegDistance(plan and plan.origin or travel.origin,station.loc)
    if routes[station.id] and yards<distance then nearest,distance=station.id,yards end
  end
  if nearest then
    local destinations={}
    for node,fare in pairs(routes[nearest]) do
      if fare<=travel.money then table.insert(destinations,tostring(node)) end
    end
    local msg="R:"..nearest..":"..table.concat(destinations,",")
    if #msg<=250 then C_ChatInfo.SendAddonMessage("QTLevel1",msg,"PARTY") end
  end
end
