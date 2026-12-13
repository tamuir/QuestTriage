-- Party rows use the normal panel pool. The demo never enters the planner or the transport.
local _,QT=...
local L=QT.L
local folded,selected,page,compactFolded,returnPage
local details={}
local recentPickups,pickupOrder,nextOfferAt,giver={},0,0,nil
function QT.ResetPartyView()
  recentPickups,pickupOrder,nextOfferAt,giver={},0,0,nil
  folded,selected,page,compactFolded,returnPage=nil,nil,nil,nil,nil
  details={}
end

-- Folding the whole panel should tuck away party details without changing
-- the expanded view, selected quest, overview page or demo position.
function QT.PartyLayoutChanged(compact)
  if compact then
    compactFolded=true
    if QT.partyDemo then QT.partyDemo.compactFolded=true end
  end
end

local function previewFolded(d)
  if QuestTriageDB.opts.compact then return d.compactFolded end
  return d.folded
end
local modes={together=L["Level together"],leader=L["Follow leader"],independent=L["Independent"]}
local nextMode={together="leader",leader="independent",independent="together"}
local scenes={L["In progress"],L["Help a teammate"],L["Ready to turn in"],L["Missing quest"],
  L["Out of range"],L["Offline"],L["Flight unavailable"],L["New leader"],L["Hearthstone check"],L["Catch up"],L["Automatic route"],L["Mixed levels"],L["Before leaving"],L["At the quest giver"],L["Vendor stop"]}
local names={"Arwyn","Thoran","Lin","Vela"}
local trainingLevel=17

-- Use local labels and numeric goals. No simulated values reach the real quest log.
local function demoQuest(d,player,ready)
  if d.scene==13 then
    local complete=player~=1 or d.resolved~=nil
    return {questID=d.id,title=L["Training quest"],isComplete=complete,
      objectives={{text=L["Wolf pelts"],have=complete and 6 or 4,need=6}}}
  end
  local objectives={}
  local focus=d.scene==2 and player>0 and (d.focus+player-2)%#d.goals+1 or d.focus
  for i,need in ipairs(d.goals) do
    local have=need
    if not ready and i==focus then
      have=math.max(0,need-math.max(1,math.ceil(need*(0.15+player*0.12))))
    end
    objectives[i]={have=have,need=need,text=d.labels[i]}
  end
  return {questID=d.id,title=d.title,isComplete=ready,objectives=objectives,level=d.scene==12 and trainingLevel or nil}
end

local function demoGroup(d)
  local list={}
  for i=1,d.size-1 do
    local last=i==d.size-1
    local ready=d.scene==3 or d.scene==6 or (d.scene==2 and ((not last and #d.goals==1) or d.resolved))
    local p=QT.PartyProgress(demoQuest(d,i,ready))
    local returning=d.scene==6 and last
    local online=not returning or d.connection~=nil
    local active=not returning or d.connection=="ready"
    local level
    if d.scene==12 then level=last and (d.practiceLevel and 15 or 14) or 16 end
    list[i]={name=names[i],level=level,showLevel=d.scene==12,near=d.scene~=5 or not last or d.resolved~=nil,online=online,active=active,
      syncing=returning and d.connection=="syncing",stale=returning and d.connection=="stale",
      leader=d.scene==8 and last,log=active and ((d.scene==4 and last and not d.resolved) and {} or {[d.id]=p})}
  end
  return list
end

-- Only describe a prerequisite we can actually see in the shared log.
-- An absent quest alone says nothing about the player's completion history.
local function peerNote(m,id,level,p)
  local q=id and QT.RouteQuests[id]
  level=level or (q and q.level)
  if QT.PartyAboveRange(m.level,level,p) then
    return L["Quest level %d is above the usual range for level %d."]:format(level,m.level)
  end
  if p or not m.log or not q then return end
  if q.min and m.level and m.level<q.min then return L["Requires level %d"]:format(q.min) end
  for _,req in ipairs(q.all or {}) do
    if m.log[req] then
      local title=QT.RouteQuests[req] and QT.RouteQuests[req].title
      if not title or title==q.title then title="#"..req end
      return L["Still on %s"]:format(title)
    end
  end
end

local function unavailableStatus(m)
  if m.withdrawn then return L["Not sharing"] end
  if not m.online then return L["Offline"] end
  if m.syncing then return L["Syncing"] end
  if m.stale then return L["Stale"] end
end

local function connectionTip(status)
  if status==L["Offline"] then return L["Keep going. Progress will refresh when this player returns."] end
  if status==L["Syncing"] then return L["Waiting for fresh progress before using this player's route."] end
  if status==L["Stale"] then return L["Progress expired. Request an update or keep going."] end
end

local function memberRow(name,p,extra,status,member,id,level)
  local detail={name}
  local note=member and peerNote(member,id,level,p)
  if member and member.level then
    local label=L["Level %d"]:format(member.level)
    detail[1]=name.." · "..label
    if (note and p) or member.showLevel then extra=(extra or "").." · "..label end
  end
  if note then detail[#detail+1]=note end
  if member and member.withdrawn then detail[#detail+1]=L["Excluded from ready counts until sharing resumes."] end
  local hint=connectionTip(status)
  if hint then detail[#detail+1]=hint end
  local right=status or L["Unknown"]
  local progress
  if p then
    if p.ready then right=L["Ready"]; progress=1
    elseif p.need and p.need>0 then
      right=p.have.."/"..p.need
      progress=p.have/p.need
    else right=L["Active"] end
    for i,v in ipairs(p.counts) do detail[#detail+1]=L["Objective %d · %s"]:format(i,v) end
  end
  local tone
  if note or status==L["Not listed"] or status==L["Stale"] then tone="amber"
  elseif p and p.ready then tone="mint" end
  return {style="crew",text=name:match("^[^-]+")..(extra or ""),right=right,progress=progress,tip=detail,
    tone=tone,unavailable=status==L["Not sharing"] or status==L["Offline"] or status==L["Stale"]}
end

local function canShare(id)
  if InCombatLockdown() or QuestTriageCharDB.hidden[id] or not (QuestUtil and QuestUtil.ShareQuest
      and C_QuestLog.GetLogIndexForQuestID and C_QuestLog.IsPushableQuest) then return false end
  local index=C_QuestLog.GetLogIndexForQuestID(id)
  if issecretvalue(index) or not index then return false end
  local allowed=C_QuestLog.IsPushableQuest(id)
  return not issecretvalue(allowed) and allowed
end

local function missingNotice(count)
  if count==1 then return L["Missing from one shared log. Eligibility unknown."] end
  return L["Missing from %d shared logs. Eligibility unknown."]:format(count)
end

local function action(rows,text,op,data,tip)
  rows[#rows+1]={style="party",text=text,kind="party",data={op=op,value=data},tip=tip}
end

-- Keep short-lived reminders in acceptance order, even if the log is
-- sorted differently. Remove expired entries while the panel is hidden too.
local function expirePickups()
  local now=GetTime()
  for id,offer in pairs(recentPickups) do
    if now>=offer.expires then recentPickups[id]=nil end
  end
end
function QT.NotePartyPickup(id)
  if issecretvalue(id) or not id then return end
  if giver then giver.offered[id]=nil end
  if not QT.HasPartyPeer() or QT.partyDemo or QT.PartyMode()=="independent" then return end
  expirePickups()
  pickupOrder=pickupOrder+1
  recentPickups[id]={order=pickupOrder,expires=GetTime()+45}
end

local function pickupReminder(quests,members)
  if not next(recentPickups) or QT.PartyMode()=="independent" or not members then return end
  expirePickups()
  local chosen,count,order
  for _,q in ipairs(quests or {}) do
    local id=q.questID
    local offer=recentPickups[id]
    if offer and (not order or offer.order<order) and not q.isComplete and not q.isFailed and not q.deferred and canShare(id) then
      local missing=0
      for _,m in ipairs(members) do
        if m.near and m.log and not m.log[id] and not peerNote(m,id,q.level) then missing=missing+1 end
      end
      if missing>0 then chosen,count,order=q,missing,offer.order end
    end
  end
  return chosen,count
end

local function offerShare(rows,q,count)
  action(rows,L["Share · %s"]:format(q.title),"share",q.questID,
    {q.title,missingNotice(count),L["Share with party"]})
  rows[#rows].data.offer=recentPickups[q.questID]
end

-- Reuse the status line and show at most three objectives at a time.
-- The preview owns its own open page and cannot change a real party view.
local function needsRow(rows,q,me,members,count,d)
  local lines=QT.PartyNeeds(q,me,members)
  if not lines then return false end
  local view=d or details
  local pages=math.ceil(#lines/3)
  local current=view.detailID==q.questID and math.min(view.detailPage,pages)
  local tip={L["Remaining by objective"]}
  for _,line in ipairs(lines) do tip[#tip+1]=line end
  action(rows,L["Still working · %d"]:format(count),"needs",q.questID,tip)
  rows[#rows].folded=not current
  rows[#rows].right=current and pages>1 and current.."/"..pages or L["Objectives"]
  if not current then rows[#rows].data.page=1; return true end
  for i=(current-1)*3+1,math.min(current*3,#lines) do
    rows[#rows+1]={style="note",text=lines[i]}
  end
  if pages>1 then
    action(rows,L["Next page"],"needs",q.questID)
    rows[#rows].data.page=current%pages+1
  end
  return true
end

-- Only the local character can authoritatively check its own quest history.
local function catchUp(rows,members,byID)
  if InCombatLockdown() or not C_QuestLog.IsQuestFlaggedCompleted then return end
  for _,m in ipairs(members) do
    local id=m.id
    local q=m.leader and id and not byID[id] and QT.RouteQuests[id]
    if q and not QuestTriageCharDB.hidden[id] and not C_QuestLog.GetLogIndexForQuestID(id) then
      local reason,completed=QT.PartyPickupBlocker(id,byID)
      if completed then return end
      local leader=L["Leader · %s"]:format(q.title)
      local hint=reason or leader
      local tip={leader}
      local route=QT.catchUp
      if route and route.target==id and QuestTriageDB.opts.style=="power" then
        if QT.catchTarget==id then
          action(rows,L["Stop catch-up"],"cancelCatch",nil,{hint,route.title})
        else
          action(rows,L["Catch up · %s"]:format(route.title),"catch",id,{hint,route.title})
        end
      else
        rows[#rows+1]={style="note",text=hint,tip=tip}
      end
      return
    end
  end
end

local function hearthRows(rows,members,inn,wait,name)
  if not inn then return end
  local details={}
  local longest=wait
  local confirmed=0
  local function add(player,home,seconds)
    local text
    if not home then text=L["Unknown"]
    elseif home~=inn then text=L["Different inn"]
    elseif seconds==0 then text=L["Ready"]
    else text=string.format("%d:%02d",math.floor(seconds/60),seconds%60) end
    if home==inn then
      longest=math.max(longest,seconds)
      confirmed=confirmed+1
    end
    details[#details+1]=player.." · "..text
  end
  add(L["You"],inn,wait)
  local count=1
  for _,m in ipairs(members) do
    if m.active then
      count=count+1
      add(m.name,m.inn,m.wait)
    end
  end
  if count==1 then return end
  local right
  if confirmed<count then right=confirmed.."/"..count
  elseif longest==0 then right=L["Ready"]
  else right=string.format("%d:%02d",math.floor(longest/60),longest%60) end
  rows[#rows+1]={style="crew",text=L["Hearth · %s"]:format(name),right=right,tip=details}
end

local function summary(members)
  -- Only an explicit withdrawal removes a player from the count. Keep
  -- unknown, stale and offline players in it until we hear otherwise.
  local active,names=0,{}
  for _,m in ipairs(members) do
    if not m.withdrawn then names[#names+1]=m.name end
    if m.active then active=active+1 end
  end
  table.sort(names)
  local total=#names+1
  return L["%d/%d synced"]:format(active+1,total),active,total,table.concat(names," ")
end

local function needsUpdate(members)
  for _,m in ipairs(members or {}) do
    if m.participating and m.online and not m.active and not m.syncing then return true end
  end
end

local function readyLabel(total,members)
  return total<#members+1 and L["Synced players ready"] or L["Everyone is ready."]
end

local function showIssue(header,member,status)
  local tip=header.tip
  tip[#tip+1]=header.text
  if member.log then tip[#tip+1]=L["Missing quest"] end
  local hint=connectionTip(status)
  if hint then tip[#tip+1]=hint end
  header.text=member.name:match("^[^-]+").." · "..status
  if status~=L["Syncing"] then header.tone="amber" end
end

-- A collapsed header shows readiness only if every participant has a current
-- report for this quest. Otherwise keep the sync count and explain the gaps.
local function readiness(header,quest,me,members,compact)
  local id,title,total=quest.questID,quest.title,header.partySize or #members+1
  local tip=header.tip
  local complete,ready=true,me.ready and 1 or 0
  local issue,issueStatus
  local function add(name,p,status)
    if p then
      if p.ready then status=L["Ready"]
      elseif p.need and p.need>0 then status=table.concat(p.counts,"  ·  ")
      elseif p.need==0 then status=L["Active"]
      else status=L["%d remaining"]:format(p.left) end
    end
    tip[#tip+1]=name.." · "..status
  end
  tip[#tip+1]=title
  add(L["You"],me)
  for _,m in ipairs(members) do
    local p=m.active and QT.PeerProgress(m,id)
    local status=unavailableStatus(m) or m.log and L["Not listed"] or L["Unknown"]
    if not p and not m.withdrawn then
      complete=false
      if not issue or (not issue.log and (m.log or (m.stale and not issue.stale))) then
        issue,issueStatus=m,status
      end
    elseif p and p.ready then ready=ready+1 end
    add(m.name,p,status)
    local note=peerNote(m,id,quest.level,p)
    if note then tip[#tip]=tip[#tip].." · "..note end
  end
  if complete then
    header.readyID,header.allReady=id,ready==total
    header.right=L["%d/%d ready"]:format(ready,total)
    if header.allReady and header.folded and not QT.partyDemo then
      local name=QT.PartyMode()~="independent" and quest.loc and quest.loc.name
      tip[#tip+1]=header.text
      header.text=name and L["Hand in together · %s"]:format(name) or readyLabel(total,members)
      header.tone="mint"
    end
  elseif compact and issue then
    showIssue(header,issue,issueStatus)
  end
  if ready<total then
    local lines=QT.PartyNeeds(quest,me,members)
    if lines then
      tip[#tip+1]=L["Remaining by objective"]
      for _,line in ipairs(lines) do tip[#tip+1]=line end
    end
  end
end

-- A live preview advances only on real quest changes or the local +1 button.
-- Track numeric counts, never retain mutable quest records or create real peers.
local function liveProgress(me,offset)
  local goals={}
  for i,pair in ipairs(me.counts) do
    local have,need=pair:match("^(%d+)/(%d+)$")
    goals[i]={have=tonumber(have),need=tonumber(need)}
  end
  for i=1,#goals do
    local o=goals[offset<0 and (#goals+1-i) or i]
    local change=math.max(-o.have,math.min(offset,o.need-o.have))
    o.have=o.have+change
    offset=offset-change
    if offset==0 then break end
  end
  local p=QT.PartyProgress({objectives=goals})
  p.ready=p.need>0 and p.have==p.need
  if p.ready then p.left=0 end
  return p
end

local function liveRows(d,quests,plan)
  local rows,list,now={},{},{}
  d.hint=nil
  local current,changed,first,planned
  local target=plan and plan.steps[1] and plan.steps[1].questID
  for _,q in ipairs(quests or {}) do
    if q.questID and q.title then
      local p=QT.PartyProgress(q)
      if q.isComplete and q.questID==d.id and d.prior and p.need==0 then
        p=liveProgress(d.prior,d.prior.need)
      end
      if p.need>0 then
        local id=q.questID
        local old=d.counts[id]
        local entry={id=id,title=q.title,me=p,quest=q}
        list[#list+1]=entry
        now[id]=p.have
        if id==d.id then current=entry; entry.index=#list end
        if old and old~=p.have then changed=entry end
        if not p.ready then
          first=first or entry
          if id==target then planned=entry end
        end
      end
    end
  end
  d.counts=now
  local q=changed or current or planned or first or list[1]
  if d.cycle and current then q=list[current.index%#list+1] end
  d.cycle=nil
  action(rows,L["Live preview"],"fold",nil,
    {L["Your real progress with simulated teammates."]})
  rows[1].style,rows[1].folded="header",previewFolded(d) or false
  if q then
    if d.id~=q.id then d.id,d.credit=q.id,0 end
    d.prior=q.me
    local peers,ready={},q.me.ready and 1 or 0
    for i=1,d.size-1 do
      local offset=i%2==0 and 1 or -math.ceil(i/2)
      local progress=liveProgress(q.me,offset+d.credit)
      if progress.ready then ready=ready+1 end
      peers[i]={active=true,online=true,name=names[i],near=true,log={[q.id]=progress}}
    end
    rows[1].readyID,rows[1].allReady=q.id,ready==d.size
    rows[1].right=L["%d/%d ready"]:format(ready,d.size)
    local hint,wait,lines,name=QT.PartyAdvice(q.id,q.me,peers,q.quest)
    if name then d.hint=L["Help %s · %s"]:format(name,hint)
    elseif hint then d.hint=wait and L["Help your party · %s"]:format(hint) or hint end
    if rows[1].folded then
      readiness(rows[1],q.quest,q.me,peers)
      return rows
    end
    if #list>1 then
      action(rows,"›  "..q.title,"cycle",nil,{L["Click to inspect another quest."]})
    else rows[#rows+1]={style="zone",text=q.title} end
    rows[#rows+1]=memberRow(L["You"],q.me)
    for _,m in ipairs(peers) do rows[#rows+1]=memberRow(m.name,m.log[q.id]) end
    if ready<d.size then needsRow(rows,q.quest,q.me,peers,d.size-ready,d) end
    -- The row above already says "Still working". Expanded details
    -- include the full breakdown, so keep the short hint only when folded.
    if hint and (not lines or d.detailID~=q.id) then
      local text=lines and not wait and lines[1] or d.hint
      rows[#rows+1]={style="note",text=text,tip={q.title,hint},previewHint=true}
    end
    if ready-(q.me.ready and 1 or 0)<#peers then
      action(rows,L["Teammates +1"],"credit",nil,{L["Advances simulated players only."]})
      rows[#rows].half=1
    end
  else
    d.id=nil
    if rows[1].folded then return rows end
    rows[#rows+1]={style="note",text=L["Accept a quest with a tracked objective."]}
  end
  local split=rows[#rows].half
  action(rows,L["Exit demo"],"stop")
  if split then rows[#rows].half=2 end
  return rows
end

local function questLabel(title,id,ambiguous)
  return ambiguous and ("#"..id.." · "..title) or title
end

-- This is a read-only hint. Accepting a quest still happens at the NPC.
function QT.NotePartyGiver(guid,event,offered)
  if not offered or not next(offered) then QT.ClosePartyGiver(); return end
  giver={guid=guid,event=event,offered=offered}
  -- Update the hint immediately, without waiting for the scheduled route search.
  QT.RefreshPartyRows()
end

function QT.ClosePartyGiver(event)
  if not giver then return end
  if event=="GOSSIP_CLOSED" and giver.event~="GOSSIP_SHOW" then return end
  if event=="QUEST_FINISHED" and giver.event~="QUEST_GREETING" then return end
  giver=nil
  QT.RefreshPartyRows()
end

local function offerNote(offered,list,heroID,blocked)
  local titles,tip={},{}
  for _,title in pairs(offered) do
    if title then titles[title]=(titles[title] or 0)+1 end
  end
  for _,item in ipairs(list) do
    item.label=questLabel(item.title,item.id,(titles[item.title] or 0)>1)
    tip[#tip+1]=item.label.." · "..table.concat(item.names,", ")
  end
  -- Use the spare line for another shared pickup if Next already names one.
  local first,more=list[1],#list-1
  local text
  if blocked then
    text=blocked.." "..first.label
  elseif heroID==first.id and not list[2] then
    text=L["Also on this quest · %s"]:format(first.names[1]:match("^[^-]+"))
  else
    if heroID==first.id then first=list[2] end
    for _,item in ipairs(list) do
      if heroID==item.id then more=more-1; break end
    end
    text=L["Pick up here · %s"]:format(first.label)
  end
  local right=more>0 and L["+%d more"]:format(more) or L["%d nearby"]:format(#first.names)
  return {style="note",text=text,right=right,tip=tip,tone=blocked and "amber" or "mint"}
end

local function giverRow(quests,members,heroID)
  if not giver then return end
  local guid=UnitGUID("npc")
  if issecretvalue(guid) or guid~=giver.guid then giver=nil; return end
  local list,blocked=QT.PartyGiverChoices(giver.offered,quests,members)
  if list then return offerNote(giver.offered,list,heroID,blocked) end
end

local function demoNavigation(rows)
  action(rows,L["Next scenario"].."  ›","next")
  rows[#rows].half=1
  action(rows,L["Exit demo"],"stop")
  rows[#rows].half=2
  return rows
end

-- Fictional pickups live entirely in the preview. Share only the renderer
-- with the live NPC hint, so practice never reads or selects a real offer.
local function giverPreview(rows,d)
  local picked=d.pickups or 0
  local titles={L["Training quest"],L["Scout the Trail"]}
  local offers={}
  rows[2]={style="zone",text=L["At the quest giver"],right=picked.."/2"}
  for i,title in ipairs(titles) do
    local players={}
    for j=1,(i==1 and d.size-1 or 1) do players[j]=names[j] end
    local accepted=i<=picked
    rows[#rows+1]={style="crew",text=title,right=accepted and L["Accepted"] or L["Not listed"],
      tip={table.concat(players,", ")},tone=accepted and "mint" or "amber"}
    if not accepted then offers[#offers+1]={id=i,title=title,names=players} end
  end
  rows[#rows+1]=offers[1] and offerNote(titles,offers) or {style="note",text=L["Back in sync"]}
  action(rows,picked<2 and L["Practice pickup"] or L["Reset preview"],"practicePickup",(picked+1)%3,
    {L["At the quest giver"],L["Practice only. Your real route stays unchanged."]})
  return demoNavigation(rows)
end

local function priorityTip(choice)
  local step=choice.step
  local same=step and step.title==choice.title
  local tip={questLabel(choice.title,choice.id,same)}
  if step then tip[2]=L["First finish %s"]:format(questLabel(step.title,step.id,same)) end
  return tip
end

local function priorityAction(rows,choice)
  local step=choice.step or choice
  local minutes=math.ceil(step.seconds/60)
  local label=choice.step and L["Start catch-up"] or choice.pickup and L["Route to pickup"] or L["Prioritize this quest"]
  local tip=priorityTip(choice)
  tip[#tip+1]=L["~%d min · %s quest XP"]:format(minutes,QT.Commas(step.xp))
  if choice.step then tip[#tip+1]=L["This estimate covers the next prerequisite only."] end
  tip[#tip+1]=L["Changes your route until hand-in or until nobody else reports this quest."]
  tip[#tip+1]=L["You still accept and turn in quests yourself."]
  action(rows,label,"priority",choice.id,tip)
  rows[#rows].data.step=step.id
  rows[#rows].right=L["~%d min"]:format(minutes)
end

-- A blocked final pickup can still have a reachable prerequisite.
local function pickupHint(id,choice)
  local step=choice and choice.step
  if step and (not step.pickup or not QT.PartyPickupBlocker(step.id)) then
    return choice,priorityTip(choice)[2]
  end
  local blocker=QT.PartyPickupBlocker(id)
  if blocker or step then return nil,blocker end
  return choice
end

-- Build this index only while the player is inspecting the overview.
-- A missing entry is not proof that a quest can be shared or accepted.
local function overview(rows,log,members)
  local index,entries,titles={},{},{}
  local function add(id,title)
    if index[id] then return index[id] end
    local catalog=QT.RouteQuests[id]
    local option=QT.partyChoices and QT.partyChoices[id]
    local entry={id=id,title=title or (option and option.title) or (catalog and catalog.title) or ("#"..id),players=0,ready=0,tip={}}
    titles[entry.title]=(titles[entry.title] or 0)+1
    index[id]=entry
    entries[#entries+1]=entry
    return entry
  end
  local function record(q,name,p)
    q.players=q.players+1
    if p.ready then q.ready=q.ready+1 end
    local status=p.ready and L["Ready"] or (p.need and p.need>0 and p.have.."/"..p.need) or L["Active"]
    q.tip[#q.tip+1]=name.." · "..status
  end
  for _,q in ipairs(log) do
    if q.questID then
      local entry=add(q.questID,q.title)
      entry.mine,entry.level=true,q.level
      record(entry,L["You"],QT.PartyProgress(q))
    end
  end
  for _,m in ipairs(members) do
    if m.log then
      for id,p in pairs(m.log) do record(add(id),m.name,p) end
    elseif m.id and m.id~=0 then
      local p=QT.PeerProgress(m,m.id)
      if p then record(add(m.id),m.name,p) end
    end
  end
  table.sort(entries,function(a,b)
    if a.players~=b.players then return a.players>b.players end
    if a.mine~=b.mine then return a.mine==true end
    if a.title~=b.title then return a.title<b.title end
    return a.id<b.id
  end)
  local pages=math.max(1,math.ceil(#entries/4))
  page=math.min(page,pages)
  rows[#rows+1]={style="zone",text=L["Party quests"],right=page.."/"..pages}
  local first,last=(page-1)*4+1,math.min(page*4,#entries)
  for i=first,last do
    local q=entries[i]
    if not q.mine and q.title=="#"..q.id then
      local title=QT.PartyQuestTitle(q.id)
      if title and title~=q.title then
        q.title=title
        titles[title]=(titles[title] or 0)+1
      end
    end
  end
  for i=first,last do
    local q=entries[i]
    local choice=QT.PartyChoice(q.id,members)
    local label=questLabel(q.title,q.id,titles[q.title]>1 or (choice and choice.step and choice.step.title==q.title))
    if not q.mine then
      local hint
      choice,hint=pickupHint(q.id,choice)
      q.tip[#q.tip+1]=hint or L["Not in your visible log"]
    end
    for _,m in ipairs(members) do
      local p=QT.PeerProgress(m,q.id)
      local note=peerNote(m,q.id,q.level or (choice and choice.level),p)
      if note or (q.mine and m.log and not p) then q.tip[#q.tip+1]=m.name.." · "..(note or L["Not listed"]) end
      if m.id==q.id then q.tip[#q.tip+1]=L["Current route · %s"]:format(m.name) end
    end
    if choice and not QT.partyPriority then q.tip[#q.tip+1]=L["Click to review this route."] end
    local point=q.mine and QT.MeetingPoint(log,members,q.id)
    if point then q.tip[#q.tip+1]=L["Meet at %s"]:format(point.spot[4]) end
    if q.mine or (choice and choice.pickup and not QT.partyPriority) then
      action(rows,label,"inspect",q.id,q.tip)
    else
      rows[#rows+1]={style="crew",text=label,tip=q.tip}
    end
    rows[#rows].right=L["%d/%d ready"]:format(q.ready,q.players)
  end
  if pages>1 then
    action(rows,L["Next page"],"overview",page%pages+1)
    rows[#rows].half=1
  end
  action(rows,L["Back"],"overview",nil)
  if pages>1 then rows[#rows].half=2 end
  return rows
end

local function meetingPin()
  local pin=QT.PinInfo and QT.PinInfo()
  return pin and pin.meeting
end

local function meetingRow(rows,point,members)
  local spot=point.spot
  local tip={point.title,point.ready and L["Shared hand-in"] or L["Shared objective"]}
  for _,m in ipairs(members) do
    if m.active and m.near==false then tip[#tip+1]=m.name.." · "..L["Far"] end
  end
  local pin=meetingPin()
  if pin and pin.id==point.id and pin.spot==spot then
    tip[#tip+1]=L["Meet at %s"]:format(spot[4])
    action(rows,L["Clear meeting pin"],"unmeet",pin,tip)
    return
  end
  if point.chosenID then tip[#tip+1]=L["Only you see this pin. Your route stays unchanged."] end
  tip[#tip+1]=L["Click to mark this location on your map and minimap."]
  action(rows,L["Meet at %s"]:format(spot[4]),"meet",point,tip)
end

local function pinMeeting(point)
  local now=QT.MeetingPoint(QT.lastQuests,QT.PartyMembers(),point.chosenID)
  if not now or now.id~=point.id or now.spot~=point.spot or (point.chosenID and selected~=point.chosenID) then
    QT.RefreshPartyRows()
    return
  end
  local spot=now.spot
  local loc=QT.MapLocation(spot[1],spot[2]/100,spot[3]/100,spot[4])
  if not loc or not QT.SetWaypoint(loc,{icon="group",meeting=now,
      title=L["Meet at %s"]:format(spot[4]),lines={now.title}}) then
    print("|cffffd100Quest Triage:|r "..L["Can't place a map pin there (dungeon or other continent)."])
  end
  QT.RefreshPartyRows()
end

-- Use the first quest after travel, including when a trip starts with
-- a different job from the first one in the planner's input.
local function partyFocus(plan,heroID)
  if plan then
    for _,step in ipairs(plan.steps) do
      if not step.travel and step.questID then return step.questID end
    end
  end
  return heroID or (plan and plan.jobs and plan.jobs[1] and plan.jobs[1].id)
end

-- When separated with no unambiguous landmark, let the player inspect a
-- different shared leader quest without changing either player's route.
local function leaderDetour(members)
  if QT.PartyMode()=="independent" then return end
  for _,m in ipairs(members or {}) do
    if m.leader and m.near==false and m.id and m.log and m.log[m.id] and not QuestTriageCharDB.hidden[m.id] then
      return m.id
    end
  end
end

local function compactStatus(rows,quests,members,focus,waiting,meeting,mode)
  local id=not waiting and meeting and meeting.id or focus
  local byID,detour
  if not waiting and not meeting and mode~="independent" then
    detour=leaderDetour(members)
    for _,m in ipairs(members) do
      if m.leader and m.active and m.id and m.id~=0 and (detour or QT.RouteQuests[m.id]) then byID={}; break end
    end
  end
  for _,q in ipairs(quests or {}) do
    if byID and q.questID then byID[q.questID]=q end
    if id and q.questID==id then
      readiness(rows[1],q,QT.PartyProgress(q),members,true)
      if not byID then break end
    end
  end
  if waiting or mode=="independent" then return end
  if meeting then
    meetingRow(rows,meeting,members)
  elseif detour and detour~=focus and byID and byID[detour] and not byID[detour].isFailed then
    local label=L["Leader · %s"]:format(byID[detour].title)
    action(rows,label,"detour",detour,{label,L["Out of range"],L["Click to review this quest without changing your route."]})
  elseif byID then
    catchUp(rows,members,byID)
  end
  if #rows==1 and QuestTriageCharDB.shareHearth then
    hearthRows(rows,members,QT.HearthState())
  end
end

local function pauseTime(left)
  return left>0 and QT.TimeLeft(left) or L["Pending"]
end

local function breakAction(rows,left,practice)
  local label=left and L["Rejoin party planning"] or L["Go solo · 5 min"]
  local tip={label,left and L["Rejoin now or wait for automatic sync."] or
    L["Pause sharing so teammates can move on. Clears party priorities, catch-up and meeting pins."]}
  if practice then tip[2]=L["Practice only. Your real route stays unchanged."] end
  action(rows,label,practice and "practicePause" or left and "rejoin" or "pause",nil,tip)
  if left then rows[#rows].right=pauseTime(left) end
end

local function breakPreview(rows,d)
  local paused=d.practicePause
  rows[2]={style="zone",text=paused and L["Sharing paused"] or d.resolved or L["Vendor stop"]}
  rows[3]={style="note",text=paused and L["Your party can move on while you sell."] or
    d.resolved and L["Your party can see your progress again."] or L["Take a break without leaving the group."]}
  breakAction(rows,paused and 300 or nil,true)

  -- Show the same break from the other side. Everyone except the player
  -- has finished a fictional quest. In a duo the party section disappears.
  local view={style="zone",text=L["%s's view"]:format(names[1]),tip={L["Simulated party"]}}
  rows[5]=view
  if paused and d.size==2 then
    rows[6]={style="note",text=L["No active sync"]}
  else
    local quest={questID=0,title=L["Training quest"],isComplete=true}
    local ready=QT.PartyProgress(quest)
    local player={name=L["Your character"],online=true,withdrawn=paused,active=not paused}
    local progress
    if not paused then
      progress=QT.PartyProgress({objectives={{have=4,need=6}}})
      player.log={[0]=progress}
    end
    local peers={player}
    for i=2,d.size-1 do peers[i]={name=names[i],online=true,active=true,log={[0]=ready}} end
    local _,_,total=summary(peers)
    view.partySize=total
    readiness(view,quest,ready,peers)
    rows[6]=memberRow(player.name,progress,nil,unavailableStatus(player),player,0)
  end
  return demoNavigation(rows)
end

-- Step through either outcome without waiting on real timers or messages.
local function connectionPreview(rows,d,member,label)
  local status=unavailableStatus(member)
  if status then rows[2].right=label end
  rows[#rows+1]={style="note",text=connectionTip(status) or L["Back in sync"]}
  local tip={L["Simulated party"],L["Practice only. Your real route stays unchanged."]}
  if member.syncing then
    action(rows,L["Receive progress"],"practiceConnection","ready",tip)
    rows[#rows].half=1
    action(rows,L["Simulate timeout"],"practiceConnection","stale",tip)
    rows[#rows].half=2
  elseif member.stale then
    action(rows,L["Request update"],"practiceConnection","ready",tip)
  elseif member.online then
    action(rows,L["Reset preview"],"practiceConnection",nil,tip)
  else
    action(rows,L["Practice reconnect"],"practiceConnection","syncing",tip)
  end
end

local function partyControls(rows,mode,waiting)
  if not waiting then
    action(rows,L["Party quests"],"overview",1)
    rows[#rows].half=1
  end
  breakAction(rows)
  if not waiting then rows[#rows].half=2 end
  action(rows,L["Switch to %s"]:format(modes[nextMode[mode]]),"mode",nextMode[mode])
end

function QT.PartyRows(quests,plan,heroID)
  local d=QT.partyDemo
  if d and d.live then
    if not InCombatLockdown() then d.rows=liveRows(d,quests or QT.lastQuests,plan) end
    return d.rows
  end
  if not d and not QuestTriageCharDB.sharePlan then return end
  local left=not d and QT.PartyPauseRemaining()
  if left then
    if InCombatLockdown() then return end
    local rows={}
    breakAction(rows,left)
    return rows
  end
  local rows={}
  if d then
    action(rows,L["Party preview"],"fold",nil,{L["Simulated party"],scenes[d.scene]})
    rows[1].style,rows[1].right,rows[1].folded="header",d.scene.."/"..#scenes,previewFolded(d) or false
    if rows[1].folded then return rows end
    if d.scene==14 then return giverPreview(rows,d) end
    if d.scene==15 then return breakPreview(rows,d) end
    local title=d.scene==12 and (L["Training quest"].." · "..L["Level %d"]:format(trainingLevel)) or d.title
    if d.scene==13 then title=L["Training quest"] end
    rows[2]={style="zone",text=title,tip={title,scenes[d.scene]}}
  end
  local members=d and demoGroup(d) or QT.PartyMembers(true)
  if not members or #members==0 then return end
  local label,active,total,group=summary(members)
  if not d and active==0 and not QT.HasPartyPeer() then return end
  local first=plan and plan.steps[1]
  local waiting=first and first.icon=="group" and first.key and first.key:match("^wait:")
  local focus=partyFocus(plan,heroID)
  local mode=QT.PartyMode()
  local pickupToShare,missingNearby
  if not d then
    -- Both layouts start with one status and at most one action. Only the
    -- player opens the roster, so progress updates cannot move the panel.
    local compact=QuestTriageDB.opts.compact
    local closed=(compact and compactFolded~=false) or (not compact and folded~=false)
    local pin=meetingPin()
    local inspecting=mode=="together" and not closed and selected
    local chosen=inspecting or (pin and pin.chosenID)
    local meeting=not waiting and (closed or not page) and QT.MeetingPoint(quests,members,chosen)
    local offer
    if not waiting and not meeting and not QT.partyPriority and (closed or not (page or selected)) then
      offer=giverRow(quests,members,heroID)
      if not offer then pickupToShare,missingNearby=pickupReminder(quests,members) end
    end
    action(rows,modes[mode],"fold",not closed,
      {L["Click to show or hide party details."],L["Hover a player for objective counts."]})
    rows[1].style,rows[1].right,rows[1].folded="header",label,closed
    rows[1].partySize,rows[1].readyGroup=total,group
    if waiting then
      action(rows,L["Continue anyway"],"skip",first.skipID or focus)
      rows[#rows].data.helpID=first.questID
      rows[#rows].data.departure=first.departure
    end
    if QT.partyPriority and not (waiting and closed) then
      action(rows,L["Resume automatic route"],"resume",nil,priorityTip(QT.partyPriority))
    end
    if offer then rows[#rows+1]=offer end
    if pickupToShare then
      focus=pickupToShare.questID
      if closed then offerShare(rows,pickupToShare,missingNearby) end
    end
    if closed then
      compactStatus(rows,quests,members,focus,waiting or QT.partyPriority or pickupToShare or offer,meeting,mode)
      if active==0 and rows[1].text==modes[mode] then
        for _,m in ipairs(members) do
          local status=unavailableStatus(m)
          if m.participating and status then showIssue(rows[1],m,status); break end
        end
      end
      return rows
    end
    if meeting and (chosen or not QT.partyPriority or meeting.id==QT.partyPriority.id) then
      meetingRow(rows,meeting,members)
      if not meeting.chosenID then focus=meeting.id end
    end
    if active==0 then
      if needsUpdate(members) then action(rows,L["Request update"],"sync",nil,{L["No active sync"]}) end
      for _,m in ipairs(members) do
        rows[#rows+1]=memberRow(m.name,nil,nil,unavailableStatus(m),m)
      end
      return rows
    end
  end
  if page and not d and not waiting then return overview(rows,quests or {},members) end
  local log,choices,byID=quests or {},{},{}
  if d then
    log={demoQuest(d,0,d.scene==2 or d.scene==3 or d.scene==6)}
  end
  local best
  for _,q in ipairs(log) do
    local id=q.questID
    if id then
      choices[#choices+1]=id
      byID[id]=q
      if not best then
        for _,m in ipairs(members) do if QT.PeerProgress(m,id) then best=id; break end end
      end
    end
  end
  local choice=not d and not waiting and not QT.partyPriority and selected and QT.PartyChoice(selected,members)
  local pickup=choice or (not d and not selected and not waiting and QT.partyPriority)
  if pickup and pickup.pickup and not byID[pickup.id] and pickupHint(pickup.id,pickup) then
    for _,line in ipairs(priorityTip(pickup)) do rows[#rows+1]={style="note",text=line} end
    rows[#rows+1]=memberRow(L["You"],nil,nil,L["Not listed"])
    for _,m in ipairs(members) do
      local p=m.log and m.log[pickup.id]
      if p then rows[#rows+1]=memberRow(m.name,p,nil,nil,m,pickup.id,pickup.level) end
    end
    if choice then
      priorityAction(rows,choice)
      action(rows,L["Back"],"overview",returnPage or 1)
    else
      partyControls(rows,mode)
    end
    return rows
  end
  if not d and not byID[selected] then selected=nil end
  if not d and not QT.partyPriority and mode~="independent" then catchUp(rows,members,byID) end
  local id=d and d.id or (waiting and focus) or (byID[selected] and selected) or (byID[focus] and focus) or best or choices[1]
  local q=byID[id]
  local me
  local missing,needed,ready=0,0,0
  if q then
    local nextID
    for i,v in ipairs(choices) do if v==id then nextID=choices[i%#choices+1] end end
    if not d and #choices>1 and not waiting then
      action(rows,"›  "..q.title,"cycle",nextID,{L["Click to inspect another quest."]})
    elseif not d then rows[#rows+1]={style="zone",text=q.title} end
    me=QT.PartyProgress(q)
    if waiting and not d then readiness(rows[1],q,me,members) end
    if d and d.scene==10 and not d.resolved then
      rows[#rows+1]=memberRow(L["You"],nil,nil,L["Not listed"])
    else
      rows[#rows+1]=memberRow(L["You"],me)
      if me.ready then ready=1 else needed=1 end
    end
  end
  for _,m in ipairs(members) do
    local p=q and m.online and m.active and not m.stale and QT.PeerProgress(m,id)
    local extra=m.leader and " · "..L["Leader"] or ""
    local status=unavailableStatus(m)
    if not status and m.active then
      if m.near==false then extra=extra.." · "..L["Far"] end
      if p then
        if p.ready then ready=ready+1 else needed=needed+1 end
      elseif m.log and q then status=L["Not listed"]; missing=missing+1
      else status=L["Synced"] end
    end
    rows[#rows+1]=memberRow(m.name,p,extra,status,m,id,q and q.level)
  end
  if q and ready+needed==total then
    rows[1].readyID,rows[1].allReady=id,ready==total
  end
  if d then
    rows[2].right=L["%d/%d ready"]:format(ready,#members+1)
    -- In the help and sharing scenarios, the action already names the
    -- task. Keep the scenario on hover and show its outcome after practice.
    if d.scene==6 then
      connectionPreview(rows,d,members[#members],label)
    elseif d.scene==13 then
      local hint,wait,_,name=QT.PartyAdvice(id,me,members,q)
      local trip=L["Take the boat"]
      local tip={L["Before leaving"],L["Practice only. Your real route stays unchanged."]}
      if wait and not d.leaving then
        rows[#rows+1]={style="note",text=L["Help %s · %s"]:format(name,hint)}
        rows[#rows+1]={style="note",text=L["Then · %s"]:format(trip)}
        action(rows,L["Help a teammate"],"practice",L["Everyone is ready."],tip)
        action(rows,L["Continue anyway"],"practiceLeave",true,tip)
      else
        rows[#rows+1]={style="note",text=d.leaving and trip or (hint.." "..trip)}
        action(rows,L["Reset preview"],"practiceLeave",false,tip)
      end
    elseif d.scene==12 then
      local fit=0
      for _,m in ipairs(members) do
        if not QT.PartyAboveRange(m.level,q.level,m.log[id]) then fit=fit+1 end
      end
      local bonus=math.floor(100*QT.PartyRankingBonus(fit,#members)+0.5)
      rows[#rows+1]={style="zone",text=L["Route priority · +%d%%"]:format(bonus),right=fit.."/"..#members,
        tip={L["%s · %d/%d nearby teammates count toward priority"]:format(L["Training quest"],fit,#members),
          L["This bonus changes trip ranking only. Your XP stays the same."]}}
    elseif d.resolved or (d.scene~=2 and d.scene~=4 and d.scene~=10) then
      rows[#rows+1]={style="zone",text=d.resolved or scenes[d.scene]}
    end
    if d.scene==2 and needed>0 then needsRow(rows,q,me,members,needed,d) end
  elseif ready==total then rows[#rows+1]={style="zone",text=readyLabel(total,members)}
  elseif needed>0 and not needsRow(rows,q,me,members,needed) then
    rows[#rows+1]={style="zone",text=L["Still working · %d"]:format(needed)}
  end
  if choice and not choice.pickup and id==choice.id then priorityAction(rows,choice) end
  if missing>0 and not d then
    if pickupToShare and id==pickupToShare.questID then
      offerShare(rows,pickupToShare,missingNearby)
    elseif canShare(id) then
      action(rows,L["Share with party"],"share",id,{missingNotice(missing)})
    else rows[#rows+1]={style="note",text=missingNotice(missing)} end
  end
  if d then
    if not d.resolved then
      if d.scene==2 then
        action(rows,L["Help a teammate"],"practice",L["Everyone is ready."])
      elseif d.scene==4 then
        action(rows,L["Practice sharing"],"practice",L["Quest accepted"],{missingNotice(missing)})
      elseif d.scene==5 then
        local quest=QT.RouteQuests[d.id]
        local camps=quest and quest.camps
        local place=camps and #camps==1 and camps[1][4] or L["Training camp"]
        local label=L["Meet at %s"]:format(place)
        local tip={label,L["Simulated regroup only. No map pin will be placed."]}
        if d.practicePin then
          action(rows,L["Clear meeting pin"],"practicePin",false,tip)
          action(rows,L["Practice regrouping"],"practice",L["Back in range"],tip)
        else
          action(rows,label,"practicePin",true,tip)
        end
      end
    end
    if d.scene==9 then
      for i,m in ipairs(members) do m.inn,m.wait=1,i==#members and 134 or 0 end
      hearthRows(rows,members,1,0,"Goldshire")
    elseif d.scene==10 and not d.resolved then
      local step=L["Scout the Trail"]
      local tip={d.title,L["Practice only. Your real route stays unchanged."]}
      local hint=d.practiceChain and L["Hand in %s"] or L["First finish %s"]
      rows[#rows+1]={style="note",text=hint:format(step)}
      if d.practiceChain then
        action(rows,L["Practice hand-in"],"practice",L["Back in sync"],tip)
        action(rows,L["Stop catch-up"],"practiceCancel",nil,tip)
      else
        action(rows,L["Start catch-up"],"practiceChain",nil,tip)
      end
    end
    if d.scene==12 then
      action(rows,d.practiceLevel and L["Reset preview"] or L["Practice level-up"],"practiceLevel",nil,
        {L["Mixed levels"],L["Practice only. Your real route stays unchanged."]})
    elseif d.scene==11 then
      action(rows,d.resolved and L["Resume automatic route"] or L["Prioritize this quest"],"practicePriority",nil,
        {d.title,L["Practice only. Your real route stays unchanged."]})
    end
    if d.scene==7 then rows[#rows+1]={style="note",text=L["Flight unconfirmed. Stay together on foot."]} end
    return demoNavigation(rows)
  else
    if mode~="independent" and QuestTriageCharDB.shareHearth then
      hearthRows(rows,members,QT.HearthState())
    end
    partyControls(rows,mode,waiting)
    if active+1<total and needsUpdate(members) then action(rows,L["Request update"],"sync") end
    if selected then action(rows,L["Back to current quest"],"reset") end
  end
  return rows
end

function QT.PartyClick(data)
  if InCombatLockdown() then return end
  local op,id=data.op,data.value
  if QT.PartyPauseRemaining() and op~="rejoin" then return end
  if op=="needs" then
    local view=QT.partyDemo or details
    view.detailID,view.detailPage=data.page and id or nil,data.page
    QT.RefreshPartyRows()
    return
  end
  if QT.partyDemo then
    if op=="stop" then QT.StopPartyDemo(); return end
    if op=="fold" then
      local key=QuestTriageDB.opts.compact and "compactFolded" or "folded"
      QT.partyDemo[key]=not QT.partyDemo[key]
    elseif op=="practiceConnection" and QT.partyDemo.scene==6 then
      QT.partyDemo.connection=id
    elseif op=="practicePin" and QT.partyDemo.scene==5 then
      QT.partyDemo.practicePin=id
    elseif (op=="practiceChain" or op=="practiceCancel") and QT.partyDemo.scene==10 then
      QT.partyDemo.practiceChain=op=="practiceChain"
    elseif op=="practicePause" and QT.partyDemo.scene==15 then
      QT.partyDemo.practicePause=not QT.partyDemo.practicePause
      QT.partyDemo.resolved=L["Back in sync"]
    elseif op=="practicePickup" and QT.partyDemo.scene==14 then
      QT.partyDemo.pickups=id
    elseif op=="practiceLeave" and QT.partyDemo.scene==13 then
      QT.partyDemo.leaving,QT.partyDemo.resolved=id,nil
    elseif op=="practiceLevel" and QT.partyDemo.scene==12 then
      QT.partyDemo.practiceLevel=not QT.partyDemo.practiceLevel
    elseif op=="practicePriority" and QT.partyDemo.scene==11 then
      if QT.partyDemo.resolved then QT.partyDemo.resolved=nil
      else QT.partyDemo.resolved=L["Priority active"] end
    elseif op=="practice" and not QT.partyDemo.live then
      QT.partyDemo.resolved=id
    elseif QT.partyDemo.live then
      if op=="credit" then QT.partyDemo.credit=QT.partyDemo.credit+1
      elseif op=="cycle" or op=="next" then QT.partyDemo.cycle=true end
    else
      QT.partyDemo[QuestTriageDB.opts.compact and "compactFolded" or "folded"]=false
      QT.partyDemo.resolved,QT.partyDemo.detailID,QT.partyDemo.leaving,QT.partyDemo.pickups=nil,nil,nil,nil
      QT.partyDemo.practiceChain,QT.partyDemo.practicePin,QT.partyDemo.practiceLevel=nil,nil,nil
      QT.partyDemo.practicePause,QT.partyDemo.connection=nil,nil
      QT.partyDemo.scene=QT.partyDemo.scene%#scenes+1
    end
    QT.RefreshPartyRows()
    return
  elseif op=="pause" then
    if not QT.PauseParty() then return end
  elseif op=="rejoin" then
    if not QT.RejoinParty() then return end
  elseif op=="priority" or op=="resume" then
    if op=="resume" then QT.SetPartyPriority(nil)
    elseif not QT.SetPartyPriority(id,data.step) then QT.RefreshPartyRows(); return end
    selected,page,returnPage=nil,nil,nil
  elseif op=="detour" then
    if id==leaderDetour(QT.PartyMembers()) then
      for _,q in ipairs(QT.lastQuests or {}) do
        if q.questID==id and not q.isFailed then
          if QuestTriageDB.opts.compact then compactFolded=false else folded=false end
          page,selected=nil,id
          break
        end
      end
    end
    QT.RefreshPartyRows()
    return
  elseif op=="meet" then return pinMeeting(id)
  elseif op=="unmeet" then
    if id and meetingPin()==id then QT.ClearWaypoint() end
    QT.RefreshPartyRows()
    return
  elseif op=="catch" and id==QT.PartyFocus() then QT.catchTarget=id
  elseif op=="cancelCatch" then QT.catchTarget=nil
  elseif op=="fold" then
    if QuestTriageDB.opts.compact then compactFolded=id else folded=id end
  elseif op=="skip" then
    if data.departure then id=nil end
    QT.SkipPartyWait(id,data.helpID)
  elseif op=="mode" then QuestTriageCharDB.partyMode=id; QT.catchTarget=nil
  elseif op=="sync" then
    local members=QT.PartyMembers()
    if needsUpdate(members) then QT.ResyncParty(members) end
  elseif op=="overview" then page,selected,returnPage=id,nil,nil
  elseif op=="inspect" then returnPage,page,selected=page,nil,id
  elseif op=="cycle" then selected=id
  elseif op=="reset" then selected=nil
  elseif op=="share" then
    -- The next action may reuse this button within a double click.
    if GetTime()<nextOfferAt then return end
    local allowed=false
    if data.offer then
      if data.offer==recentPickups[id] then
        local q=pickupReminder(QT.lastQuests,QT.PartyMembers())
        allowed=q and q.questID==id
      end
    elseif canShare(id) then
      for _,m in ipairs(QT.PartyMembers() or {}) do
        if m.log and not m.log[id] then allowed=true; break end
      end
    end
    if allowed then
      recentPickups[id]=nil
      nextOfferAt=GetTime()+1
      QuestUtil.ShareQuest(id)
    end
    QT.RefreshPartyRows()
    return
  end
  if not QT.partyDemo and (op=="fold" or op=="cycle" or op=="reset" or op=="sync" or op=="overview" or op=="inspect") then
    QT.RefreshPartyRows()
  else
    QT.Render()
  end
end

function QT.PartyCommand(msg)
  if msg=="party resume" and QT.RejoinParty() then
    print("Quest Triage · "..L["Party route sharing enabled."])
    return
  end
  if msg=="party pause" then QT.PauseParty() end
  local left=QT.PartyPauseRemaining()
  if left then
    print("Quest Triage · "..L["Sharing paused"].." · "..pauseTime(left).." · /questtriage party resume")
    return
  end
  if msg=="party pause" or msg=="party resume" then
    print("Quest Triage · "..L["No active pause. Check party sync outside combat."])
    return
  end
  if msg=="party quests" and not QT.partyDemo and QuestTriageCharDB.sharePlan and not InCombatLockdown() and IsInGroup() and not IsInRaid() then
    if QuestTriageDB.opts.compact then compactFolded=false else folded=false end
    page=1
    QT.SetShown(true)
    return
  end
  if msg=="party stop" then QT.StopPartyDemo(); return end
  if msg=="party status" then
    local recap=QT.PartyRecap()
    if recap then print(recap) end
    local members=QT.PartyMembers()
    print("Quest Triage · "..(members and QT.HasPartyPeer() and summary(members) or L["No active sync"]).." · "..modes[QT.PartyMode()])
    for _,m in ipairs(members or {}) do
      print(m.name.." · "..(unavailableStatus(m) or m.active and L["Synced"] or L["Unknown"]))
    end
    return
  end
  if msg=="party resync" then
    local members=QT.PartyMembers()
    if members then QT.ResyncParty(members); QT.RefreshPartyRows() end
    return
  end
  if msg=="party next" and QT.partyDemo then QT.PartyClick({op="next"}); return end
  local live=msg=="party live" and 2 or tonumber(msg:match("^party live ([2-5])$"))
  if live and not IsInGroup() and not InCombatLockdown() then
    QT.partyDemo={size=live,live=true,counts={},credit=0}
    QT.ShowPartyDemo()
    return
  end
  local n,scene=msg:match("^party demo ([2-5]) (%d+)$")
  local size=msg=="party demo" and 2 or tonumber(n or msg:match("^party demo ([2-5])$"))
  scene=tonumber(scene) or 1
  if scene<1 or scene>#scenes then size=nil end
  if size and not IsInGroup() and not InCombatLockdown() then
    local d={size=size,scene=scene,title=L["Training quest"],id=1,goals={6,4},focus=1,
      labels={L["Wolf pelts"],L["Boar tusks"]}}
    for _,q in ipairs(QT.lastQuests or {}) do
      if not q.isComplete and q.questID and q.title then
        local goals,labels,focus={},{},nil
        for i,o in ipairs(q.objectives or {}) do
          if i>8 then break end
          if not issecretvalue(o.need) and type(o.need)=="number" and o.need>0 then
            goals[#goals+1]=o.need
            if not issecretvalue(o.text) then labels[#goals]=o.text end
            if not focus or o.need>goals[focus] then focus=#goals end
          end
        end
        if focus and goals[focus]>1 then
          d.title,d.id,d.goals,d.focus,d.labels=q.title,q.questID,goals,focus,labels
          break
        end
      end
    end
    QT.partyDemo=d
    QT.ShowPartyDemo()
    return
  end
  print(L["While solo and out of combat, try /questtriage party demo 2–5."])
end
