-- Opt-in party state. All peer data is session-only.
local _, QT = ...
local L = QT.L
local peers, lastSent, lastHello = {}, -10, -5
local replies, retryHello = {}, false
local withdrawn, retrySync, retryJoinAt = {}, false, nil
local skipped, lastRequest, lastResponse, leavePending, lastRepair
local heard, dirty, roster = {}, true, {}
local fieldWork, pauseUntil
local nextPinCheck=0
local function checkMeetingPin(force)
  local pin=QT.PinInfo and QT.PinInfo()
  if not pin or not pin.meeting or InCombatLockdown() then return end
  if not force and GetTime()<nextPinCheck then return end
  nextPinCheck=GetTime()+3
  local current=QT.MeetingPoint(QT.lastQuests,QT.PartyMembers(),pin.meeting.chosenID)
  if not current or current.id~=pin.meeting.id or current.spot~=pin.meeting.spot then
    QT.ClearWaypoint()
  end
end

local lastBind,bindSent
local reportedFocus,reportedAt,withdrawPending
local function restricted()
  return InCombatLockdown() or C_ChatInfo.InChatMessagingLockdown()
    or (C_ChatInfo.AreOutgoingAddonChatMessagesRestricted and C_ChatInfo.AreOutgoingAddonChatMessagesRestricted())
end
local function refresh()
  if QT.RequestPartyRefresh then QT.RequestPartyRefresh() end
end
function QT.ResetPartyPlan()
  fieldWork=nil
  QT.partyChoices,QT.partyPriority,QT.partySteps=nil,nil,nil
  peers, heard, lastSent, skipped = {}, {}, -10, nil
  lastRepair,retrySync,retryJoinAt=nil,false,nil
  QT.ResetPartyView()
  checkMeetingPin(true)
  QT.catchTarget,QT.catchUp=nil,nil
  lastBind,bindSent=nil,nil
  reportedFocus,reportedAt,withdrawPending=nil,nil,nil
  QT.ResetPartySync()
end

-- A bare "H" tells other Quest Triage users in the party to ask their player. Silent after a "no".
function QT.AnnounceParty()
  local db = QuestTriageCharDB
  retryHello=false
  if pauseUntil or (db.partyAsked and not db.sharePlan) or not IsInGroup() or IsInRaid() then return end
  if restricted() then retryHello=true; return end
  if GetTime() - lastHello < 5 then return end
  lastHello = GetTime()
  C_ChatInfo.SendAddonMessage("QTLevel1", "H", "PARTY")
  -- After /reload the other members may still remember us and only reply "A".
  if db.sharePlan and not lastRequest and not next(heard) then QT.ResyncParty() end
end

function QT.SetPartySharing(on)
  local db=QuestTriageCharDB
  if not on and not pauseUntil and db.partyConsent==2 and IsInGroup() and not IsInRaid() then
    leavePending=true
    if not restricted() then
      C_ChatInfo.SendAddonMessage("QTLevel1","X","PARTY")
      leavePending=nil
    end
  elseif on then leavePending=nil end
  pauseUntil=nil
  db.sharePlan, db.partyAsked, db.partyConsent = on, true, on and 2 or nil
  QT.ResetPartyPlan()
  if on then
    lastRequest=nil
    if IsInGroup() and not IsInRaid() and restricted() then
      retrySync=true
    else
      QT.ResyncParty()
    end
  end
  refresh()
end

StaticPopupDialogs.QUESTTRIAGE_PARTY = {
  text = L["Plan together? Shares your active quest IDs, objective counts and affordable flight routes with the party. Change this anytime in Options."],
  button1 = YES, button2 = NO, timeout = 0, whileDead = true, hideOnEscape = true,
  OnAccept = function() QT.SetPartySharing(true) end,
  OnCancel = function()
    if IsInGroup() and not IsInRaid() then QT.SetPartySharing(false) end
  end,
}

local function sharing()
  return not pauseUntil and QuestTriageCharDB.sharePlan and IsInGroup() and not IsInRaid()
    and not restricted()
end

-- A short solo errand uses the same withdrawal as opting out. Keep consent
-- and mode intact, discard queued progress and start fresh on return.
function QT.PartyPauseRemaining()
  if pauseUntil then return math.max(0,pauseUntil-GetTime()) end
end

function QT.PauseParty()
  if QT.partyDemo or not sharing() or not next(heard) then return end
  pauseUntil=GetTime()+300
  retryHello,lastRequest,lastResponse=false,nil,nil
  QT.ResetPartyPlan()
  C_ChatInfo.SendAddonMessage("QTLevel1","X","PARTY")
  refresh()
  return true
end

function QT.RejoinParty()
  if not pauseUntil or not QuestTriageCharDB.sharePlan or not IsInGroup() or IsInRaid() or restricted() then return end
  pauseUntil=nil
  QT.AnnounceParty()
  if not lastRequest then QT.ResyncParty() end
  -- Confirm once as well. If only one teammate misses our request, the
  -- other replies can mask that loss and leave us withdrawn on their end.
  C_ChatInfo.SendAddonMessage("QTLevel1","Y","PARTY")
  refresh()
  return true
end

local function member(unit)
  local name, realm = UnitFullName(unit)
  if issecretvalue(name) or issecretvalue(realm) or not name then return end
  return name .. "-" .. ((realm and realm ~= "") and realm or GetNormalizedRealmName())
end

-- A fast reconnect can happen inside every report's freshness window.
-- Keep the sequence boundary (including unfinished pages), never the old
-- objectives or travel confirmations. An unreadable flag is not a logout.
local function connected(unit,peer)
  if not UnitIsConnected then return true end
  local online=UnitIsConnected(unit)
  if issecretvalue(online) or online==nil then return false end
  if peer then
    if not online and not peer.offline then
      QT.DiscardPeerProgress(peer)
      peer.id,peer.left,peer.at,peer.route=nil,nil,nil,nil
      peer.inn,peer.wait,peer.bindAt=nil,nil,nil
      peer.syncAt,peer.offline=nil,true
    elseif online and peer.offline then
      peer.offline,peer.syncAt=nil,GetTime()
      -- Normal traffic can fill the gap before the existing repair tick.
      peer.firstDue=peer.syncAt+4
    end
  end
  return online
end

-- Observe all confirmed peers even while the tracker is hidden.
local function onlinePeers()
  if not UnitIsConnected then return next(heard)~=nil end
  local any=false
  for i=1,GetNumSubgroupMembers() do
    local unit="party"..i
    local key=member(unit)
    if heard[key] and connected(unit,peers[key]) then any=true end
  end
  return any
end

local function checkDirections()
  if QT.catchTarget and QT.PartyFocus()~=QT.catchTarget then QT.catchTarget,QT.catchUp=nil,nil end
  checkMeetingPin(true)
end

function QT.PartyRosterChanged()
  local members={}
  if IsInGroup() then QT.partyDemo=nil end
  if IsInGroup() and not IsInRaid() then
    for i=1,GetNumSubgroupMembers() do
      local unit="party"..i
      local key=member(unit)
      if key then
        members[key]=true
        if peers[key] then connected(unit,peers[key]) end
      end
    end
  end
  for key in pairs(peers) do if not members[key] then peers[key]=nil end end
  for key in pairs(heard) do if not members[key] then heard[key]=nil end end
  for key in pairs(replies) do if not members[key] then replies[key]=nil end end
  for key in pairs(withdrawn) do if not members[key] then withdrawn[key]=nil end end
  if not next(members) then
    fieldWork=nil
    QT.partyChoices,QT.partyPriority,QT.partySteps=nil,nil,nil
    retrySync,retryJoinAt=false,nil
    lastHello,lastSent,leavePending,skipped=-5,-10,nil,nil
    reportedFocus,reportedAt,withdrawPending=nil,nil,nil
    QT.ResetPartyView()
    lastResponse,lastRequest,lastRepair=nil,nil,nil
    lastBind,bindSent=nil,nil
    QT.ResetPartySync()
    if not IsInGroup() or IsInRaid() then
      pauseUntil=nil
      StaticPopup_Hide("QUESTTRIAGE_PARTY")
    end
  end
  local joined=false
  for key in pairs(members) do if not roster[key] then joined=true end end
  roster=members
  checkDirections()
  if joined then fieldWork=nil; QT.AnnounceParty() end
end

function QT.RetryPartyHello()
  checkMeetingPin(false)
  if retryHello then QT.AnnounceParty() end
  if retrySync and sharing() then QT.ResyncParty() end
  if leavePending and not restricted() and IsInGroup() and not IsInRaid() then
    C_ChatInfo.SendAddonMessage("QTLevel1","X","PARTY")
    leavePending=nil
  end
end

-- A single party-wide request covers all incomplete logs, including those
-- seen by other receivers. Never request twice for the same batch.
local function coverIncomplete()
  local now=GetTime()
  for _,peer in pairs(peers) do
    if peer.batch then peer.batch.requested=true end
    if peer.firstDue and (peer.syncAt or now>=peer.firstDue) then peer.firstDue=nil end
  end
end

function QT.ReceivePartyPlan(prefix,msg,channel,sender)
  if issecretvalue(prefix) or issecretvalue(msg) or issecretvalue(sender) or issecretvalue(channel)
      or prefix~="QTLevel1" or channel~="PARTY" or type(sender)~="string" or type(msg)~="string" or #msg>250 then return end
  -- Remember opt-outs even during a break so a late report after
  -- rejoining cannot bring a withdrawn member back.
  if (pauseUntil and msg~="X") or not IsInGroup() or IsInRaid() then return end
  local greeting=msg=="H" or msg=="A"
  if not greeting and not QuestTriageCharDB.sharePlan then return end
  for i=1,4 do
    local unit="party"..i
    local key=member(unit)
    if key and (key==sender or key==sender.."-"..GetNormalizedRealmName()) then
      if msg~="X" and msg~="Q:0:-1" and not connected(unit,peers[key]) then return end
      -- Discard withdrawals immediately, even during combat. For missed
      -- handshakes request fresh confirmation once sending is allowed.
      if msg~="X" and msg~="Q:0:-1" and restricted() then
        if greeting then retryHello=true end
        if msg=="?" or msg=="Y" then retrySync=true end
        return
      end
      if greeting then
        local db=QuestTriageCharDB
        if db.partyAsked and not db.sharePlan then return end
        -- Acknowledge new members independently of the roster throttle.
        -- An acknowledgement never triggers another reply.
        if msg=="H" and GetTime()-(replies[key] or -5)>=5 then
          replies[key]=GetTime()
          C_ChatInfo.SendAddonMessage("QTLevel1","A","PARTY")
          if db.sharePlan and not heard[key] then C_ChatInfo.SendAddonMessage("QTLevel1","Y","PARTY") end
        end
        if not db.partyAsked and not db.sharePlan and not StaticPopup_Visible("QUESTTRIAGE_PARTY") then
          StaticPopup_Show("QUESTTRIAGE_PARTY")
        end
        return
      end
      if msg=="X" then
        peers[key],heard[key],withdrawn[key]=nil,nil,true
        if pauseUntil then return end
        retryJoinAt=nil
        checkDirections()
        refresh()
        return
      end
      -- Data already in flight cannot undo an explicit opt-out. Only a
      -- new sharing handshake or a change of membership ends the block.
      if msg=="Y" or msg=="?" then
        withdrawn[key]=nil
        if not heard[key] then
          -- A completely lost first report has no batch to time out.
          -- Only arm recovery once per confirmed participant.
          peers[key]=peers[key] or {}
          peers[key].firstDue=GetTime()+8
        end
      end
      if withdrawn[key] then return end
      if msg=="Y" then
        if not heard[key] then
          heard[key]=true
          QT.RequestPartySnapshot()
          refresh()
        end
        return
      end
      if msg=="?" then
        -- Older clients can restart their counter after a reload. Require
        -- a fresh handshake and an expired log before accepting a reset.
        peers[key].restartAt=GetTime()
        coverIncomplete()
        local newcomer=not heard[key]
        heard[key]=true
        if newcomer or not lastResponse or GetTime()-lastResponse>=5 then
          C_ChatInfo.SendAddonMessage("QTLevel1","Y","PARTY")
          lastResponse,lastSent,bindSent=GetTime(),-10,nil
          QT.RequestPartySnapshot()
        end
        return
      end
      local peer=peers[key] or {}
      if msg:sub(1,2)=="B:" then
        if not heard[key] then return end
        local inn,seconds=msg:match("^B:(%d+):(%d+)$")
        if not inn or #inn>8 or #seconds>4 then return end
        inn,seconds=tonumber(inn),tonumber(seconds)
        local changed=peer.inn~=inn or (peer.wait==0)~=(seconds==0)
        peer.inn,peer.wait,peer.bindAt=inn,seconds,GetTime()
        peers[key]=peer
        if changed then refresh() end
        return
      end
      if msg:sub(1,2)=="S:" then
        peers[key]=peer
        if QT.ReceiveProgress(peer,msg) then
          peer.syncAt=nil
          heard[key]=true
          refresh()
        end
        return
      end
      local id,left=msg:match("^Q:(%d+):(%-?%d+)$")
      if id and #id<=9 and #left<=9 and tonumber(left)>=-1 then
        id,left=tonumber(id),tonumber(left)
        if id==0 then
          if left~=-1 or not (peer.at or peer.route) then return end
          peer.id,peer.left,peer.at,peer.route=nil,nil,nil,nil
          checkDirections()
          refresh()
          return
        end
        peers[key]=peer
        heard[key]=true
        local changed=peer.id~=id or peer.left~=left or not peer.at or GetTime()-peer.at>=30
        -- A route only applies to the current report. A sender without a
        -- nearby departure sends no R, so retire the previous confirmation.
        peer.id,peer.left,peer.at,peer.route=id,left,GetTime(),nil
        peer.firstDue,peer.syncAt=nil,nil -- older clients can report only a focus
        if changed then checkDirections(); refresh() end
      else
        if not peer.at or GetTime()-peer.at>=30 then return end
        local from, destinations=msg:match("^R:(%d+):([%d,]*)$")
        if from and #from<=9 and not destinations:find("^,") and not destinations:find(",$") and not destinations:find(",,") then
          local route={at=GetTime(),from=tonumber(from),signature=msg}
          for n in destinations:gmatch("%d+") do
            if #n>9 then return end
            route[tonumber(n)]=true
          end
          peers[key]=peer
          -- Each client advertises only one departure at a time.
          peer.route=route
        end
      end
      return
    end
  end
end

function QT.ResyncParty(members)
  if not sharing() or (lastRequest and GetTime()-lastRequest<5) then return end
  -- Only manual requests carry a roster. Give silent peers time to reply
  -- without changing the status of anyone already providing fresh data.
  if members then
    for _,m in ipairs(members) do
      local peer=peers[m.name]
      if peer and m.participating and m.online and not m.active then peer.syncAt=GetTime() end
    end
  end
  coverIncomplete()
  if not lastRequest and not next(heard) then retryJoinAt=GetTime()+6 end
  lastRequest,lastSent,retrySync=GetTime(),-10,false
  QT.RequestPartySnapshot()
  C_ChatInfo.SendAddonMessage("QTLevel1","?","PARTY")
end

function QT.PartyMode()
  return QuestTriageCharDB.partyMode or "together"
end

-- Range and connection changes need not produce an addon message. Use
-- the same checks when drawing the party and when polling the visible UI.
local function presence(unit,peer,now)
  local online=connected(unit,peer)
  if not online or not peer then return online end
  local near,checked=UnitInRange(unit)
  if issecretvalue(near) or issecretvalue(checked) or not checked then near=nil end
  local log=QT.ProgressFresh(peer,now) and peer.log or nil
  local id=peer.at and now-peer.at<30 and peer.id or nil
  local inn=peer.bindAt and now-peer.bindAt<25 and peer.inn>0 and peer.inn or nil
  local route=peer.route and now-peer.route.at<=45 and peer.route.signature or nil
  -- Only use a locally visible level alongside a current report.
  local level
  if log or id then
    local value=UnitLevel(unit)
    if not issecretvalue(value) and type(value)=="number" and value>0 then level=value end
  end
  local syncing=peer.syncAt and (now-peer.syncAt<10 or
    (peer.batch and now-peer.batch.at<peer.batch.n+4))
  return online,near,log,id,inn,route,level,syncing
end

-- Compare the last drawn flags, IDs and flight confirmation. Never keep a
-- second quest log or trigger a refresh just because a heartbeat arrived.
function QT.PartyStateChanged()
  if not next(heard) or not sharing() then return false end
  local now=GetTime()
  for i=1,GetNumSubgroupMembers() do
    local unit="party"..i
    local peer=peers[member(unit)]
    if peer and peer.display then
      local view=peer.display
      local online,near,log,id,inn,route,level,syncing=presence(unit,peer,now)
      if view.online~=online or view.syncing~=syncing or view.log~=(log~=nil) or view.id~=id or view.inn~=inn or view.route~=route
          or view.level~=level or ((log or id) and view.near~=near) then return true end
    end
  end
  return false
end

-- Missing, offline and stale members are never treated as ready or allowed to block progress.
function QT.PartyMembers(remember)
  if not sharing() then return end
  local list={}
  local now=GetTime()
  for i=1,GetNumSubgroupMembers() do
    local unit="party"..i
    local key=member(unit)
    local peer=peers[key]
    local online,near,log,id,inn,route,level,syncing=presence(unit,peer,now)
    local leader=UnitIsGroupLeader(unit)
    local m={name=key or unit,online=online,participating=heard[key],withdrawn=withdrawn[key],leader=not issecretvalue(leader) and leader,near=near}
    if remember and peer then
      local view=peer.display or {}
      view.online,view.near,view.log,view.id,view.inn=online,near,log~=nil,id,inn
      view.route,view.level,view.syncing=route,level,syncing
      peer.display=view
    end
    if online and peer then
      m.log,m.id,m.active,m.level=log,id,log or id,level
      if id then m.left=peer.left end
      if inn then
        m.inn=inn
        -- Never infer readiness from a countdown reaching zero. Require a new confirmation.
        m.wait=peer.wait==0 and 0 or math.max(1,math.ceil(peer.wait-(now-peer.bindAt)))
      end
      m.syncing=syncing
      m.stale=not m.active and not syncing and (peer.at or peer.sequenceAt or peer.syncAt)
    end
    list[i]=m
  end
  return list
end

-- Resolve names locally and only for visible entries or prerequisites.
function QT.PartyQuestTitle(id)
  local catalog=QT.RouteQuests[id]
  if catalog and catalog.title then return catalog.title end
  local title=C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(id)
  if not issecretvalue(title) and type(title)=="string" and title~="" then return title end
end

-- The NPC's actual offer list is authoritative here. A current route
-- alone never establishes that someone has accepted an offered quest.
function QT.PartyGiverChoices(offered,quests,members)
  if not offered or not members or QT.partyDemo or QT.PartyMode()=="independent" or not sharing() then return end
  local held,list={},{}
  for _,q in ipairs(quests or {}) do
    if q.questID then held[q.questID]=true end
  end
  local db=QuestTriageCharDB
  local api=C_QuestLog
  for id,title in pairs(offered) do
    if not held[id] and not db.hidden[id] and not db.deferred[id] then
      local index=api.GetLogIndexForQuestID and api.GetLogIndexForQuestID(id)
      if not issecretvalue(index) and not index then
        local item
        for _,m in ipairs(members) do
          if m.near and m.log and m.log[id] then
            if not item then
              item={id=id,title=title or QT.PartyQuestTitle(id) or "#"..id,names={}}
              list[#list+1]=item
            end
            item.names[#item.names+1]=m.name
            if m.leader and m.id==id then item.leader=true end
          end
        end
      end
    end
  end
  if not list[1] then return end
  table.sort(list,function(a,b)
    if #a.names~=#b.names then return #a.names>#b.names end
    if a.leader~=b.leader then return a.leader==true end
    return a.id<b.id
  end)
  local _,count=api.GetNumQuestLogEntries()
  local limit=api.GetMaxNumQuestsCanAccept()
  if issecretvalue(count) or issecretvalue(limit) or not count or not limit then return end
  if count>=limit then return list,L["Your quest log is full."] end
  return list
end

-- Known reasons on this character only. No reason means unknown, never
-- a promise that the NPC will offer the quest or a share will succeed.
function QT.PartyPickupBlocker(id,byID)
  if QuestTriageCharDB.hidden[id] then return L["Hidden on this character."] end
  if InCombatLockdown() then return end
  local completed=C_QuestLog.IsQuestFlaggedCompleted
  local done=completed and completed(id)
  if issecretvalue(done) then return end
  if done then return L["Already completed on this character."],true end
  local q=QT.RouteQuests[id]
  if q and q.min and q.min>UnitLevel("player") then return L["Requires level %d"]:format(q.min) end
  if q and completed then
    for _,req in ipairs(q.all or {}) do
      local met=completed(req)
      if issecretvalue(met) then return end
      if not met then
        local held=byID and byID[req]
        return L["First finish %s"]:format(held and held.title or QT.PartyQuestTitle(req) or "#"..req)
      end
    end
    if q.any and #q.any>0 then
      local met
      for _,req in ipairs(q.any) do
        met=completed(req)
        if issecretvalue(met) then return end
        if met then break end
      end
      if not met then return L["Complete one of the prerequisite quests first."] end
    end
  end
  local _,count=C_QuestLog.GetNumQuestLogEntries()
  if not issecretvalue(count) and count and count>=C_QuestLog.GetMaxNumQuestsCanAccept() then
    return L["Your quest log is full."]
  end
end

-- This is the same difficulty guideline as solo triage. It says nothing
-- about pickup eligibility and stops mattering once only the hand-in remains.
function QT.PartyAboveRange(level,questLevel,progress)
  return level and questLevel and progress and not progress.ready and questLevel>level+QT.MAX_LEVELS_ABOVE
end

-- A personal, session-only choice. Require a fresh full report, even
-- if the button was drawn before a withdrawal or a mode change.
function QT.PartyChoice(id,members)
  local choice=QT.partyChoices and QT.partyChoices[id]
  if not id or QT.partyDemo or QT.PartyMode()~="together" or QuestTriageDB.opts.style~="power"
      or QuestTriageCharDB.hidden[id] or QuestTriageCharDB.deferred[id] then return end
  for _,m in ipairs(members or {}) do
    if m.log and m.log[id] then return choice or QT.PartyPrerequisite(id) end
  end
end

function QT.SetPartyPriority(id,expectedStep)
  if not id then QT.partyPriority=nil; return true end
  local choice=QT.PartyChoice(id,QT.PartyMembers())
  if not choice then return false end
  local step=choice.step or choice
  if expectedStep and step.id~=expectedStep then return false end
  if step.pickup and QT.PartyPickupBlocker(step.id) then return false end
  QT.partyPriority=choice
  QT.catchTarget,QT.catchUp=nil,nil
  return true
end

function QT.HasPartyPeer()
  return next(heard)~=nil
end

-- Only count this player's observed hand-ins while another participant's
-- report is fresh. The recap never leaves memory or enters party messages.
local session={done=0,xp=0,shared=0,ready=0,seen={}}
-- Count transitions observed on the tracker, once per quest per session.
function QT.NotePartyReady(id)
  if not id or QT.partyDemo or not sharing() or session.seen[id] or QuestTriageCharDB.hidden[id] then return end
  session.seen[id]=true
  session.ready=session.ready+1
end
function QT.NotePartyHandIn(id,xp)
  if not QuestTriageCharDB.sharePlan or QT.partyDemo or issecretvalue(id) or not id then return end
  if QT.partyPriority and QT.partyPriority.id==id then QT.partyPriority=nil end
  local synced,shared=false,false
  for _,m in ipairs(QT.PartyMembers() or {}) do
    if m.active then
      synced=true
      if QT.PeerProgress(m,id) then shared=true end
    end
  end
  if not synced then return end
  session.done=session.done+1
  if shared then session.shared=session.shared+1 end
  if not issecretvalue(xp) and type(xp)=="number" and xp>0 then session.xp=session.xp+xp end
end

function QT.PartyRecap()
  local summary
  if session.done>0 then
    summary=L["While synced · %d hand-ins · %s quest XP · %d also in a teammate's log"]:format(
      session.done,QT.Commas(session.xp),session.shared)
  end
  if session.ready>0 then
    local ready=L["Quests ready together · %d"]:format(session.ready)
    return summary and (summary.."\n"..ready) or ready
  end
  return summary
end

function QT.PartyTravel()
  if QT.PartyMode()=="independent" or not sharing() then return false end
  for _,m in ipairs(QT.PartyMembers() or {}) do
    if m.active then return true end
  end
  return false
end

function QT.PartyCanHearth(inn)
  if not inn or not QuestTriageCharDB.shareHearth or QT.PartyMode()=="independent" then return false end
  local any=false
  for _,m in ipairs(QT.PartyMembers() or {}) do
    if m.active then
      if m.inn~=inn or m.wait~=0 then return false end
      any=true
    end
  end
  return any
end

local function sendBind(now)
  local enabled=QuestTriageCharDB.shareHearth and QT.PartyMode()~="independent"
  if not enabled and not lastBind then return end
  if bindSent and now-bindSent<3 then return end
  local inn,wait
  if enabled then inn,wait=QT.HearthState() end
  local state=inn and (inn..(wait==0 and ":ready" or ":waiting")) or nil
  if state==lastBind and (not state or (bindSent and now-bindSent<10)) then return end
  lastBind,bindSent=state,now
  C_ChatInfo.SendAddonMessage("QTLevel1","B:"..(inn or 0)..":"..(inn and math.min(wait,9999) or 0),"PARTY")
end

function QT.PartyCanFly(from,to)
  if not sharing() then return false end
  local any=false
  for i=1,GetNumSubgroupMembers() do
    local unit="party"..i
    local peer=peers[member(unit)]
    if peer and connected(unit,peer) then
      local route=peer.route
      local now=GetTime()
      local confirmed=route and route.from==from and now-route.at<=45
      if (peer.at and now-peer.at<30) or QT.ProgressFresh(peer,now) or confirmed then
        if not confirmed or not route[to] then return false end
        any=true
      end
    end
  end
  return any
end

function QT.PartyFocus()
  if not sharing() then return end
  for i=1,GetNumSubgroupMembers() do
    local unit="party"..i
    local leader=UnitIsGroupLeader(unit)
    if not issecretvalue(leader) and leader then
      local p=peers[member(unit)]
      if p and connected(unit,p) and p.id~=0 and p.at and GetTime()-p.at<30 then return p.id end
    end
  end
end

function QT.PeerProgress(m,id)
  if m.log then return m.log[id] end
  if m.id==id and m.left and m.left>=0 then return {left=m.left,ready=m.left==0,counts={}} end
end

-- Derive a common landmark from the same focus and quest reports on each
-- client. Do not send positions or infer which of several camps is in use.
function QT.MeetingPoint(quests,members,chosenID)
  local mode=QT.PartyMode()
  if QT.partyDemo or not members or mode=="independent" then return end
  if chosenID and mode~="together" then return end
  local separated,focus=false,chosenID
  for _,m in ipairs(members) do
    -- A deliberate choice can differ from everyone's active route. Require
    -- full reports from all participants, even if one has just gone stale.
    if chosenID and (m.participating or m.active) and not m.log then return end
    if m.active and m.near==false then separated=true end
    if not chosenID and m.leader and m.active then focus=m.id end
  end
  if not separated then return end
  if not chosenID then
    local leader=UnitIsGroupLeader("player")
    if issecretvalue(leader) then return end
    if leader and reportedAt and GetTime()-reportedAt<30 then focus=reportedFocus end
  end
  if QuestTriageCharDB.hidden[focus] then return end
  local catalog=focus and QT.RouteQuests[focus]
  if not catalog then return end
  local mine
  for _,q in ipairs(quests or {}) do
    if q.questID==focus then mine=q; break end
  end
  if not mine or mine.isFailed then return end
  local ready=mine.isComplete
  for _,m in ipairs(members) do
    if m.active then
      local p=QT.PeerProgress(m,focus)
      if not p then return end
      ready=ready and p.ready
    end
  end
  local spot
  if ready then spot=catalog.finish
  elseif catalog.camps and #catalog.camps==1 then spot=catalog.camps[1] end
  if not spot or not spot[4] then return end
  return {id=focus,chosenID=chosenID,spot=spot,title=mine.title or catalog.title,ready=ready}
end

-- Match numeric reports to this client's quest text only when every
-- objective agrees. Without a full match keep the ordinary player totals.
local function objectiveLabel(o)
  local text=o.text
  if issecretvalue(text) or type(text)~="string" then return end
  -- The client can put counts before or after the localized description.
  text=text:gsub("^%s*%d+%s*/%s*%d+%s*[:%-]?%s*","")
           :gsub("%s*[:%-]?%s*%d+%s*/%s*%d+%s*$","")
  if text:find("%S") then return text end
end

-- Validate the whole report before using even one target.
function QT.SameObjectives(objectives,p)
  if not p.counts or #p.counts~=#objectives then return false end
  for i,o in ipairs(objectives) do
    if issecretvalue(o.need) or (p.goals and p.goals[i] or p.need)~=o.need then return false end
  end
  return true
end

-- Remember only work observed during this group. The client can drop
-- objective text on completion, before the last teammate earns credit.
local HELP_SECONDS,HELP_RADIUS=90,100
function QT.ObservePartyLog(quests,here)
  if not next(heard) or QT.PartyMode()=="independent" or QT.partyDemo then
    fieldWork=nil
    return
  end
  local current,now={},GetTime()
  for _,q in ipairs(quests) do
    local id=q.questID
    if id and not q.isFailed and not q.deferred and not QuestTriageCharDB.hidden[id] then
      local old=fieldWork and fieldWork[id]
      if not q.isComplete then
        if q.objectives and q.objectives[1] then current[id]=q.objectives end
      elseif old then
        if not old.at then old={at=now,origin=here,objectives=old} end
        if now-old.at<HELP_SECONDS and QT.LegDistance(old.origin,here)<=HELP_RADIUS then
          current[id]=old
        end
      end
    end
  end
  fieldWork=current
end

function QT.PartyNeeds(q,me,members,nearbyOnly)
  local objectives=q and q.objectives
  if q and q.isComplete and not (objectives and objectives[1]) then
    local recent=fieldWork and fieldWork[q.questID]
    objectives=recent and recent.objectives
  end
  if not objectives or #objectives==0 or #objectives>8 then return end
  local groups={}
  local function record(name,p,mine)
    if not p or p.ready then return true end
    if not QT.SameObjectives(objectives,p) then return false end
    local any=false
    for i,o in ipairs(objectives) do
      local left=p.remaining and p.remaining[i] or p.need-p.have
      if left>0 then
        local group=groups[i]
        if not group then
          local label=objectiveLabel(o)
          if not label then return false end
          group={label=label,index=i,firstLeft=left}
          groups[i]=group
        end
        if mine then group.mine=true end
        group[#group+1]=name.." ("..left..")"
        any=true
      end
    end
    return any
  end
  if not record(L["You"],me,true) then return end
  for _,m in ipairs(members) do
    if m.active and (not nearbyOnly or m.near) then
      local p=QT.PeerProgress(m,q.questID)
      if not record(m.name:match("^[^-]+"),p) then return end
    end
  end
  -- While still questing, pick only work that the player and a confirmed
  -- nearby teammate both need. Leave the complete breakdown for the panel.
  if nearbyOnly and me and not me.ready then
    local best
    for _,group in pairs(groups) do
      if group.mine and #group>1 and (not best or #group>#best or #group==#best and group.index<best.index) then
        best=group
      end
    end
    if best then
      local line=best.label.." · "..best[1]..", "..best[2]
      if #best>2 then line=line.." · "..L["+%d more"]:format(#best-2) end
      return {line}
    end
    return
  end
  local ordered={}
  for _,group in pairs(groups) do ordered[#ordered+1]=group end
  if #ordered==0 then return end
  table.sort(ordered,function(a,b) return #a>#b or (#a==#b and a.index<b.index) end)
  local first=ordered[1]
  for i,group in ipairs(ordered) do
    ordered[i]=group.label.." · "..table.concat(group,", ")
  end
  return ordered,first
end

-- Shared by the real planner and the isolated preview. Only confirmed nearby
-- participants can hold a hand-in. A missing report is never a ready vote.
function QT.PartyAdvice(id,me,members,quest)
  local pending,near,ready,helper={},0,0,nil
  if not id or not me then return end
  for _,m in ipairs(members) do
    local p=m.active and QT.PeerProgress(m,id)
    if p then
      if p.ready then ready=ready+1 end
      if m.near then
        near=near+1
        if not p.ready then
          local name=m.name:match("^[^-]+")
          helper=name
          pending[#pending+1]=p.need==0 and name or name.." ("..p.left..")"
        end
      end
    end
  end
  if me.ready and #pending>0 then
    local lines,first=QT.PartyNeeds(quest,me,members,true)
    if lines then
      local more=#lines>1 and " · "..L["+%d more"]:format(#lines-1) or ""
      if #pending==1 then
        return L["%s · %d left"]:format(first.label,first.firstLeft)..more,true,lines,helper
      end
      return L["Remaining · %s"]:format(lines[1])..more,true,lines
    end
    return L["Remaining · %s"]:format(table.concat(pending,", ")),true
  end
  if #members>0 and ready==#members then
    if me.ready then return L["Everyone is ready."] end
    if near>0 then return L["Your party is ready · %d left for you"]:format(me.left) end
  elseif near>0 and not me.ready then
    if #pending>0 then
      local lines=QT.PartyNeeds(quest,me,members,true)
      if lines then return L["Remaining · %s"]:format(lines[1]),false,lines end
    end
    return L["Working together · %d nearby"]:format(near)
  end
end

function QT.SkipPartyWait(id,helpID)
  skipped=id
  if fieldWork and helpID then fieldWork[helpID]=nil end
end

function QT.PartyLogChanged()
  if reportedFocus and QuestTriageCharDB.hidden[reportedFocus] then QT.RetirePartyPlan() end
  dirty=true
end

function QT.PartyTimerNeeded()
  local db=QuestTriageCharDB
  return IsInGroup() and not IsInRaid() and (leavePending or retryHello or db.sharePlan)
end

-- The background ticker still reports objectives when the planner is closed.
-- Coalesce rapid toggles and defer the withdrawal through combat or chat locks.
function QT.RetirePartyPlan()
  fieldWork=nil
  QT.partyChoices,QT.partyPriority,QT.partySteps=nil,nil,nil
  QT.catchTarget,QT.catchUp=nil,nil
  if not reportedAt then return end
  reportedFocus,reportedAt,withdrawPending=nil,nil,reportedFocus
  checkMeetingPin(true)
end

function QT.PartyTick()
  if not IsInGroup() or IsInRaid() then return end
  if pauseUntil then
    if GetTime()>=pauseUntil then QT.RejoinParty() end
    return
  end
  local participating=next(heard)~=nil
  local online=participating and onlinePeers()
  QT.RetryPartyHello()
  if not sharing() then return end
  local now=GetTime()
  if not participating then
    -- If discovery succeeded but the first request went missing, retry
    -- only the handshake. A greeting alone never permits a log broadcast.
    if retryJoinAt and now>=retryJoinAt then
      retryJoinAt=nil
      if next(replies) then QT.ResyncParty() end
    end
    return
  end
  retryJoinAt=nil
  if not online then
    -- Don't resume an obsolete multi-page transfer when the last peer returns.
    if QT.ProgressPending() then QT.ResetPartySync() end
    return
  end
  if withdrawPending then
    withdrawPending,lastSent=nil,-10
    C_ChatInfo.SendAddonMessage("QTLevel1","Q:0:-1","PARTY")
  end
  if (not lastRepair or now-lastRepair>=15) and (not lastRequest or now-lastRequest>=5) then
    for key,peer in pairs(peers) do
      if heard[key] and QT.ProgressIncomplete(peer,now) then
        lastRepair=now
        QT.ResyncParty()
        break
      end
    end
  end
  if not QT.lastQuests then return end
  sendBind(now)
  if QT.ProgressPending() or QT.ProgressDue()
      or (dirty and (not QT.nextPartyCheck or now>=QT.nextPartyCheck)) then
    if not QT.ProgressPending() then dirty=false end
    QT.nextPartyCheck=now+3
    QT.SendProgress(QT.lastQuests)
  end
end

local function progressFor(quests,id)
  for _,q in ipairs(quests) do
    if q.questID==id then return QT.PartyProgress(q),q end
  end
end

-- Recheck the current area even when the next trip starts with a different
-- quest. A short walk, an unknown distance or a manual detour stays quiet.
local function beforeLeaving(first,origin,quests,members)
  if not fieldWork or QT.partyPriority or QT.catchTarget or QT.PartyMode()~="together" then return end
  local distance=QT.LegDistance(origin,first.loc)
  if not (first.travel and first.icon=="goto") and (distance<150 or distance==math.huge) then return end
  for _,q in ipairs(quests) do
    local id=q.questID
    local recent=fieldWork[id]
    if q.isComplete and recent and recent.at and not q.timeLeft and not QuestTriageCharDB.hidden[id] then
      local me=QT.PartyProgress(q)
      local note,help,lines,name=QT.PartyAdvice(id,me,members,q)
      if help then return q,me,note,lines,name end
    end
  end
end

function QT.UpdatePartyPlan(plan,quests,travel)
  QT.catchUp,QT.partyChoices,QT.partySteps=nil,nil,nil
  if not sharing() then return end
  if QT.PartyMode()=="together" then
    QT.partyChoices,QT.partySteps=travel.partyChoices,travel.partySteps
  end
  QT.partyPriority=plan and QT.partyChoices and QT.partyChoices[plan.partyPriority] or nil
  if travel.catchUp and travel.catchUp.target==QT.PartyFocus() then QT.catchUp=travel.catchUp end
  if not (plan and plan.catchingUp and QT.catchUp) then QT.catchTarget=nil end
  local first=plan and plan.steps[1]
  -- A flight or other travel leg may appear before the hand-in.
  local task,index=first,1
  if first and first.travel then
    for i,step in ipairs(plan.steps) do
      if not step.travel then task,index=step,i; break end
    end
  end
  local id=task and task.questID or (plan and plan.jobs[1] and plan.jobs[1].id)
  if not id or QuestTriageCharDB.hidden[id] then QT.RetirePartyPlan(); return end
  local me,quest=progressFor(quests,id)
  if skipped~=id then skipped=nil end
  if task and (me or fieldWork) and skipped~=id and QT.PartyMode()~="independent" then
    local members=QT.PartyMembers()
    local hint,wait,needs,helper=QT.PartyAdvice(id,me,members,quest)
    -- Match the displayed stop exactly. A different NPC, objective or travel
    -- step ends this check, even if the route contains more hand-ins later.
    if task.icon=="turnin" and not wait then
      for i=index+1,#plan.steps do
        local step=plan.steps[i]
        if step.icon~="turnin" or not QT.SameRouteStop(task.loc,step.loc) then break end
        local other,q=progressFor(quests,step.questID)
        if other and other.ready then
          local note,help,lines,name=QT.PartyAdvice(step.questID,other,members,q)
          if help then
            id,me,quest=step.questID,other,q
            hint,wait,needs,helper=note,help,lines,name
            break
          end
          if not note then hint=nil end
        else
          hint=nil
        end
      end
    end
    local departure
    if not wait and not (quest and quest.timeLeft) and not plan.catchingUp then
      local recent,progress,note,lines,name=beforeLeaving(first,travel.origin,quests,members)
      if recent then
        id,me,quest=recent.questID,progress,recent
        hint,departure,needs,helper=note,true,lines,name
      end
    end
    if departure or (wait and task.icon=="turnin") then
      local title=quest.title or (QT.RouteQuests[id] and QT.RouteQuests[id].title) or task.text
      local action=helper and L["Help %s · %s"]:format(helper,title) or L["Help your party · %s"]:format(title)
      table.insert(plan.steps,1,{text=action,
        key="wait:"..id,work=0,icon="group",questID=id,reason=hint,partyNeeds=needs,skipID=task.questID,departure=departure})
      plan.partyHint=L["Then · %s"]:format(first.text)
    else
      plan.partyHint=hint
    end
  end
  if withdrawPending==id then
    reportedFocus,reportedAt,withdrawPending=id,lastSent,nil
  end
  local left=me and me.left or -1
  if not next(heard) or GetTime()-lastSent<10 or not onlinePeers() then return end
  lastSent=GetTime()
  reportedFocus,reportedAt,withdrawPending=id,lastSent,nil
  C_ChatInfo.SendAddonMessage("QTLevel1","Q:"..id..":"..left,"PARTY")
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
      if fare<=travel.money and QuestTriageCharDB.travel.known[node] then table.insert(destinations,tostring(node)) end
    end
    local msg="R:"..nearest..":"..table.concat(destinations,",")
    if #msg<=250 then C_ChatInfo.SendAddonMessage("QTLevel1",msg,"PARTY") end
  end
end
