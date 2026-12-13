-- Offline party simulation. Each player loads the real addon modules with
-- private globals. The only link is a queued, party-scoped addon channel.
local function noop() end
local function at(x) return {inst=1,wx=x,wy=0,name="Stop "..x} end
local function party(size)
  local group={now=100,queue={},members={},sent=0}
  function group:flush()
    local deliveries=0
    while #self.queue>0 do
      local m=table.remove(self.queue,1)
      deliveries=deliveries+1
      assert(deliveries<=100,"unbounded party replies")
      m.to:event("CHAT_MSG_ADDON",m.prefix,m.msg,m.channel,m.sender)
    end
  end
  function group:roster()
    for _,p in ipairs(self.members) do
      p.others={}
      for _,other in ipairs(self.members) do
        if other~=p then table.insert(p.others,other) end
      end
      p:event("GROUP_ROSTER_UPDATE")
    end
    self:flush()
  end
  function group:add(i)
    local p={name="Player"..i,realm=i%2==0 and "East" or "West",others={},money=50,
      prompts=0,db={travel={routes={[25]={[77]=50}},known={[25]=true,[77]=true},times={}}}}
    function p:event(e,...)
      local f=self.env.QuestTriageFrame
      f:OnEvent(e,...)
    end
    function p:answer(yes)
      assert(self.popup,"no pending invitation")
      local dialog=self.env.StaticPopupDialogs[self.popup]
      self.popup=nil
      if yes then dialog.OnAccept() else dialog.OnCancel() end
    end
    local function unit(token) return p.others[tonumber(token:match("^party(%d+)$"))] end
    function p:load()
      local env=setmetatable({
        QuestTriageDB={shown=false},QuestTriageCharDB=self.db,StaticPopupDialogs={},SlashCmdList={},
        C_Timer={After=noop},debugprofilestop=function() return 0 end,print=noop,
        GetTime=function() return group.now end, GetNormalizedRealmName=function() return p.realm end,
        IsInGroup=function() return #p.others>0 end, IsInRaid=function() return group.raid end,
        GetNumSubgroupMembers=function() return #p.others end,
        UnitFullName=function(token) local u=unit(token); if u then return u.name,u.realm end end,
        UnitIsGroupLeader=function(token) return (token=="player" and p or unit(token))==group.leader end,
        UnitInRange=function(token) return not unit(token).far,true end,
        UnitIsConnected=function(token) return not unit(token).offline end,
        UnitLevel=function(token) return (token=="player" and p or unit(token)).level end,
        InCombatLockdown=function() return p.combat end, issecretvalue=function(v) return v=="SECRET" end,
        StaticPopup_Show=function(id) p.prompts=p.prompts+1; p.popup=id end,
        StaticPopup_Visible=function(id) return p.popup==id end,
        StaticPopup_Hide=function(id) if p.popup==id then p.popup=nil end end,
        UnitFactionGroup=function() return "Horde" end, UnitRace=function() return "Orc","Orc",2 end,
        GetMoney=function() return p.money end, IsMounted=noop, GetBindLocation=noop,
        C_Container={GetItemCooldown=noop}, C_SpellBook={IsSpellKnown=noop},
        C_QuestLog={GetNumQuestLogEntries=function() return 2,2 end,GetMaxNumQuestsCanAccept=function() return 40 end},
        C_ChatInfo={
          RegisterAddonMessagePrefix=function(prefix) p.prefix=prefix end,
          InChatMessagingLockdown=function() return p.locked end,
          SendAddonMessage=function(prefix,msg,channel)
            assert(not p.combat and not p.locked and not group.raid and #p.others>0)
            assert(channel=="PARTY" and prefix==p.prefix and #msg<=250)
            if not p.db.sharePlan then assert(msg=="H" or msg=="A","shared before consent") end
            group.sent=group.sent+1
            for _,to in ipairs(p.others) do
              if to.prefix==prefix then
                local sender=p.realm==to.realm and p.name or p.name.."-"..p.realm
                table.insert(group.queue,{to=to,prefix=prefix,msg=msg,channel=channel,sender=sender})
              end
            end
          end,
        },
      },{__index=_G})
      assert(loadfile("tests/widgets.lua"))(env)
      local ns={ICONS={},RouteQuests={},FlightPoints={[25]={2,at(0)},[77]={2,at(3000)}},
        TransitLinks={},FlightDistances={},BindPlaces={},RouteTeleports={},TransportLocation=function(loc) return loc end,
        GuideReady=function() return true end}
      for _,file in ipairs({"Core","Planner","Travel","PartySync","Party","PartyPanel","UI"}) do
        local load=assert(loadfile(file..".lua"))
        setfenv(load,env)
        load("QuestTriage",ns)
      end
      self.env,self.qt,self.popup=env,ns,nil
      self:event("ADDON_LOADED","QuestTriage")
      assert(self.prefix=="QTLevel1")
    end
    function p:report(id,left)
      local plan={origin=at(0),jobs={{id=id}},steps={{questID=id,icon=left==0 and "turnin" or "objective",text="Quest"}}}
      local log={{questID=id,isComplete=left==0,objectives={{need=8,have=8-left}}}}
      self.qt.UpdatePartyPlan(plan,log,self.qt.ReadTravel(plan.origin))
      return plan.steps[1]
    end
    p:load()
    self.members[#self.members+1]=p
    return p
  end
  for i=1,size do group:add(i) end
  group.leader=group.members[1]
  return group
end

for size=2,5 do
  local g=party(size)
  local a,b,last=g.members[1],g.members[2],g.members[size]
  g:roster()
  for _,p in ipairs(g.members) do
    assert(p.prompts==1,"expected one prompt in group of "..size..", got "..p.prompts)
    p:answer(true)
  end
  g:flush()
  for _,p in ipairs(g.members) do p:report(101,3) end
  g:flush()
  assert(not a.qt.PartyFocus() and b.qt.PartyFocus()==101)
  -- A follower actually selects the leader's more distant quest if available.
  local me={level=16}
  local log={{questID=101,title="Leader",xp=100,isComplete=true,loc=at(500)},
    {questID=102,title="Local",xp=500,isComplete=true,loc=at(10)}}
  local function pick()
    return b.qt.BuildPowerPlan(me,b.qt.Triage(log,me),{},at(0),{speed=7,edges={}}).jobs[1].id
  end
  assert(pick()==102,"leader should not override valuable nearby work")
  b.db.partyMode="leader"
  assert(pick()==101)
  table.remove(log,1)
  assert(pick()==102,"missing leader quest must allow local progress")
  local wait=a:report(101,0)
  assert(wait.key=="wait:101" and wait.reason:find("(3)",1,true))
  for _,p in ipairs(a.others) do p.far=true end
  assert(a:report(101,0).icon=="turnin")
  for _,p in ipairs(a.others) do p.far=false end
  assert(#a.qt.ReadTravel(at(0)).edges==1)
  last.money=49
  g.now=g.now+11
  for _,p in ipairs(g.members) do p:report(101,0) end
  g:flush()
  assert(a:report(101,0).icon=="turnin" and #a.qt.ReadTravel(at(0)).edges==0)
  last.money=50
  last.db.travel.routes[25]={}
  g.now=g.now+11
  last:report(102,2)
  g:flush()
  assert(not a.qt.PartyCanFly(25,77))
  g.leader=last
  local before=g.sent
  g:roster()
  assert(g.sent==before,"leader changes must not restart discovery")
  assert(a.qt.PartyFocus()==102)
  last.db.travel.routes[25][77]=50
  g.now=g.now+11
  last:report(102,2)
  g:flush()
  assert(a.qt.PartyCanFly(25,77))
  g.now=g.now+31
  assert(not a.qt.PartyFocus())
  g.now=g.now+15
  assert(not a.qt.PartyCanFly(25,77))
  assert(a.prompts==1)
end

-- A vendor trip releases the leader's focus and any wait immediately.
-- The rest of the party can keep coordinating while the panel is closed.
for size=2,5 do
  local g=party(size)
  local a,b,c=unpack(g.members)
  g:roster()
  for _,p in ipairs(g.members) do p:answer(true) end
  g:flush()
  a.db.partyMode="leader"
  a:report(101,2)
  g:flush()
  assert(b.qt.PartyFocus()==101 and b:report(101,0).key=="wait:101")
  g:flush()
  a.qt.catchTarget,a.qt.partyPriority=101,{id=101}
  assert(a.qt.PauseParty() and not a.qt.PauseParty())
  assert(a.qt.PartyTimerNeeded() and a.qt.PartyPauseRemaining()==300)
  assert(a.db.sharePlan and a.db.partyConsent==2 and a.db.partyMode=="leader")
  assert(not a.qt.catchTarget and not a.qt.partyPriority and not a.qt.PartyMembers())
  assert(#g.queue==size-1 and g.queue[1].msg=="X")
  g:flush()
  assert(not b.qt.PartyFocus() and b:report(101,0).icon=="turnin")
  if c then
    c:report(101,1)
    g:flush()
    assert(b:report(101,0).key=="wait:101")
  end
  g.now=g.now+299
  local before=g.sent
  a.qt.lastQuests={{questID=103,objectives={{need=3,have=1}}}}
  for _,msg in ipairs({"H","?","Y","Q:101:2"}) do
    a:event("CHAT_MSG_ADDON","QTLevel1",msg,"PARTY","Player2-East")
  end
  a.qt.AnnounceParty()
  a.qt.ResyncParty()
  a.qt.PartyTick()
  a:report(103,2)
  assert(g.sent==before and not a.qt.HasPartyPeer() and a.qt.PartyPauseRemaining()==1)
  g.now=g.now+1
  a.combat=true
  a.qt.PartyTick()
  a.combat,a.locked=false,true
  a.qt.PartyTick()
  assert(g.sent==before and a.qt.PartyPauseRemaining()==0)
  a.locked=false
  a.qt.PartyTick()
  g:flush()
  assert(not a.qt.PartyPauseRemaining() and a.qt.HasPartyPeer())
  a.qt.PartyTick()
  a:report(103,2)
  g:flush()
  assert(b.qt.PartyFocus()==103 and b.qt.PartyMembers()[1].log[103].left==2)
  assert(a.prompts==1 and b.prompts==1 and a.db.partyMode=="leader")
end

do
  local g=party(2)
  local a,b=unpack(g.members)
  g:roster()
  a:answer(true); b:answer(true); g:flush()
  a.locked=true
  assert(not a.qt.PauseParty())
  a.locked=false
  assert(a.qt.PauseParty() and a.qt.RejoinParty() and not a.qt.RejoinParty())
  g:flush()
  assert(a.qt.HasPartyPeer() and b.qt.HasPartyPeer())
  assert(a.qt.PauseParty())
  g:flush()
  b.qt.SetPartySharing(false)
  g:flush()
  assert(a.qt.RejoinParty())
  g:flush()
  a:event("CHAT_MSG_ADDON","QTLevel1","Q:101:2","PARTY","Player2-East")
  assert(not a.qt.HasPartyPeer())
  b.qt.SetPartySharing(true)
  g:flush()
  assert(a.qt.PauseParty())
  g:flush()
  a.qt.SetPartySharing(false)
  local before=g.sent
  g.now=g.now+301
  a.qt.PartyTick()
  assert(not a.qt.PartyPauseRemaining() and not a.db.sharePlan and g.sent==before)
  a.qt.SetPartySharing(true)
  g:flush()
  assert(a.qt.PauseParty())
  g:flush()
  g.raid=true
  g:roster()
  assert(not a.qt.PartyPauseRemaining() and not a.qt.RejoinParty())
end

-- A third member keeps traffic flowing even if just one receiver misses
-- the returning player's request. That receiver must not stay withdrawn.
for size=3,5 do
  local g=party(size)
  local a,b=unpack(g.members)
  g:roster()
  for i,p in ipairs(g.members) do
    p:answer(true)
    p.qt.lastQuests={{questID=200+i,isComplete=true}}
  end
  g:flush()
  for _,p in ipairs(g.members) do p.qt.PartyTick() end
  g:flush()
  assert(a.qt.PauseParty())
  g:flush()
  g.now=g.now+300
  local sent=g.sent
  a.qt.PartyTick()
  assert(g.sent<=sent+3)
  local dropped=0
  for i=#g.queue,1,-1 do
    if g.queue[i].to==b and g.queue[i].msg=="?" then
      dropped=dropped+1
      table.remove(g.queue,i)
    end
  end
  assert(dropped==1)
  g:flush()
  for sec=1,12 do
    g.now=g.now+1
    for _,p in ipairs(g.members) do p.qt.PartyTick() end
    g:flush()
  end
  assert(a.qt.PartyMembers()[1].log[202].ready)
  local returning=b.qt.PartyMembers()[1]
  assert(returning.log and returning.log[201].ready,"one missed rejoin left a one-way sync")
  sent=g.sent
  g.now=g.now+1
  for _,p in ipairs(g.members) do p.qt.PartyTick() end
  assert(g.sent==sent)
end

-- Someone who explicitly stops sharing no longer belongs in the ready
-- count. A missing log or a stale connection must never get that treatment.
for size=3,5 do
  local g=party(size)
  local a,b,c=unpack(g.members)
  g:roster()
  for _,p in ipairs(g.members) do p:answer(true) end
  g:flush()
  local qt,env=a.qt,a.env
  env.QuestTriageFrame:Show()
  env.QuestTriageDB.opts.compact=size==3
  qt.lastSpecs={{style="hero",text="Hand in",planned=true,questID=101}}
  qt.lastQuests={{questID=101,title="Hunt",isComplete=true}}
  for _,p in ipairs(a.others) do
    p.qt.lastQuests={{questID=101,isComplete=p~=b}}
    p.qt.PartyTick()
  end
  g:flush()
  local function show()
    qt.activePlan={jobs={{id=101}},steps={{questID=101,icon="turnin",text="Hand in Hunt"}}}
    qt.UpdatePartyPlan(qt.activePlan,qt.lastQuests,qt.ReadTravel(at(0)))
    qt.RefreshPartyRows()
    return qt.lastSpecs[2]
  end
  assert(not show().allReady and qt.activePlan.steps[1].key=="wait:101")
  assert(b.qt.PauseParty()); g:flush()
  local before=g.sent
  local h=show()
  assert(h.allReady and h.right==(size-1).."/"..(size-1).." ready" and h.text=="Synced players ready")
  assert(qt.activePlan.steps[1].icon=="turnin" and not qt.PartyRecap())
  assert(table.concat(h.tip," "):find("Player2%-East · Not sharing"))
  qt.PartyClick(h.data)
  local found
  for _,row in ipairs(qt.lastSpecs) do
    assert(not row.data or row.data.op~="sync","asked a withdrawn member to resync")
    if row.text=="Player2" then
      found=true
      assert(row.unavailable and row.right=="Not sharing" and not row.progress and not row.tone)
    end
    assert(row.text~="Everyone is ready.")
  end
  assert(found and show().allReady and not qt.PartyRecap())
  local status={}
  env.print=function(s) status[#status+1]=s end
  env.SlashCmdList.QUESTTRIAGE("party status")
  assert(table.concat(status," "):find("Player2%-East · Not sharing") and g.sent==before)
  qt.PartyClick(qt.lastSpecs[2].data)
  assert(b.qt.RejoinParty()); g:flush()
  h=show()
  assert(not h.allReady and h.text=="Player2 · Unknown","counted a rejoin before fresh progress")
  b.qt.PartyTick(); g:flush()
  assert(not show().allReady and qt.activePlan.steps[1].key=="wait:101")
  b.qt.SetPartySharing(false); g:flush()
  assert(show().allReady and not qt.PartyRecap())
  g.now=g.now+51
  h=show()
  assert(not h.allReady and h.text=="Player3 · Stale" and h.tone=="amber")
  qt.PartyClick(h.data)
  assert(qt.lastSpecs[3].data.op=="sync","a stale participant should still be recoverable")
end

-- Exercise live controls through the same pooled buttons in both layouts.
for _,compact in ipairs({false,true}) do
  local g=party(2)
  local a,b=unpack(g.members)
  g:roster()
  a:answer(true); b:answer(true); g:flush()
  b:report(101,3); g:flush()
  local qt,env=a.qt,a.env
  env.QuestTriageDB.opts.compact=compact
  env.QuestTriageFrame:Show()
  local hero={style="hero",text="Next",planned=true,questID=101}
  qt.lastSpecs={hero}
  qt.lastQuests={{questID=101,title="Quest",objectives={{have=1,need=4}}}}
  qt.activePlan={steps={{questID=101}},partyHint="Group hint"}
  qt.Render=qt.RefreshPartyRows
  local function button(op)
    for _,w in ipairs(env.buttons) do
      if w:IsShown() and w.kind=="party" and w.data.op==op then return w end
    end
  end
  qt.RefreshPartyRows()
  assert(not button("pause"))
  button("fold"):OnClick("LeftButton")
  local overview,pause=button("overview"),button("pause")
  assert(overview.y==pause.y and overview.x+overview.width+4==pause.x)
  assert(hero.partyHint=="Group hint" and pause.text.label=="Go solo · 5 min")
  pause:OnClick("LeftButton")
  g:flush()
  assert(not hero.partyHint and qt.lastSpecs.partyCount==1 and not button("overview"))
  assert(button("rejoin").right.label=="5 min left")
  a.combat=true
  a:event("PLAYER_REGEN_DISABLED")
  assert(not button("rejoin") and qt.PartyPauseRemaining())
  a.combat=false
  a:event("PLAYER_REGEN_ENABLED")
  qt.PartyClick({op="mode",value="independent"})
  assert(qt.PartyMode()=="together")
  g.now=g.now+60
  qt.RefreshPartyRows()
  assert(button("rejoin").right.label=="4 min left")
  button("rejoin"):OnClick("LeftButton")
  g:flush()
  assert(qt.HasPartyPeer() and not qt.PartyPauseRemaining())
  local cmd,printed=env.SlashCmdList.QUESTTRIAGE
  env.print=function(s) printed=s end
  cmd("party pause"); g:flush()
  local before=g.sent
  cmd("party resync")
  cmd("party status")
  assert(printed:find("Sharing paused") and printed:find("party resume") and g.sent==before)
  cmd("party resume"); g:flush()
  assert(qt.HasPartyPeer() and not qt.PartyPauseRemaining())
end

-- Declining is per character, survives reload, and stops even greetings.
do
  local g=party(2)
  local a,b=unpack(g.members)
  g:roster()
  a:answer(false)
  b:answer(true)
  a:load()
  g.now=g.now+11
  local sent=g.sent
  a:event("PLAYER_ENTERING_WORLD")
  a:report(101,2)
  b:event("PLAYER_ENTERING_WORLD")
  g:flush()
  assert(g.sent==sent+1 and not a.popup and not a.db.sharePlan)
  a.env.SlashCmdList.QUESTTRIAGE("party on")
  g:flush()
  a:report(101,2)
  g:flush()
  assert(b.qt.PartyFocus()==101)
  a:load()
  a:event("PLAYER_ENTERING_WORLD")
  g:flush()
  assert(a.db.sharePlan and not a.popup and not b.popup)
  a.env.SlashCmdList.QUESTTRIAGE("party off")
  assert(not a.db.sharePlan and not a.qt.PartyFocus())
end

-- A member joins during the hello throttle. Leaving and rejoining must
-- invalidate old quest and flight information, even with the same name.
do
  local g=party(2)
  local a,b=unpack(g.members)
  g:roster()
  a:answer(true); b:answer(true)
  local c=g:add(3)
  g:roster()
  assert(c.prompts==1,"new member missed greeting")
  c:answer(true)
  g:flush()
  g.leader=c
  c:report(102,2); b:report(101,0)
  g:flush()
  assert(a.qt.PartyFocus()==102 and a.qt.PartyCanFly(25,77))
  table.remove(g.members)
  g:roster()
  table.insert(g.members,c)
  g:roster()
  assert(not a.qt.PartyFocus() and a.qt.PartyCanFly(25,77),"unconfirmed member blocked participating peers")
  g.now=g.now+11
  a:event("CHAT_MSG_ADDON","QTLevel1","Q:102:1","PARTY","Player3-West")
  assert(not a.qt.PartyCanFly(25,77),"reused stale route")
end

do
  local g=party(2)
  local a,b=unpack(g.members)
  a.combat,b.combat=true,true
  g:roster()
  assert(g.sent==0)
  a.combat,b.combat=false,false
  a:event("PLAYER_REGEN_ENABLED"); b:event("PLAYER_REGEN_ENABLED")
  g:flush()
  assert(a.popup and b.popup,"combat prevented discovery")
  a:answer(true); b:answer(true)
  local function inject(msg,sender,channel,prefix)
    b:event("CHAT_MSG_ADDON",prefix or "QTLevel1",msg,channel or "PARTY",sender or "Player1-West")
  end
  inject("Q:99:1","Stranger-West"); inject("Q:99:1",nil,"GUILD"); inject("Q:99:1",nil,nil,"wrong")
  inject("SECRET"); inject("Q:99:1","SECRET"); inject("Q:99:1"..string.rep("0",251))
  inject("R:25:77,,88"); inject("Q:"..string.rep("9",200)..":1")
  assert(not b.qt.PartyCanFly(25,77))
  inject("Q:99:-999"); inject("Q:99:3junk")
  assert(not b.qt.PartyFocus(),"invalid traffic changed the focus")
  for _,mode in ipairs({"combat","locked","raid"}) do
    local state=mode=="raid" and g or b
    state[mode]=true
    g.now=g.now+12
    local sent=g.sent
    b:report(101,3)
    inject("Q:101:3")
    assert(g.sent==sent and not b.qt.PartyFocus())
    state[mode]=false
    assert(not b.qt.PartyFocus())
  end
end
-- No addon on the other end, raid conversion, and a chat restriction
-- that ends independently of combat.
do
  local g=party(1)
  local a=g.members[1]
  g:roster()
  assert(g.sent==0 and not a.popup)
  local b=g:add(2)
  b.prefix=nil
  b.event=noop
  g:roster()
  assert(not a.popup and not a.qt.PartyCanFly(25,77))
  a.qt.SetPartySharing(true)
  a.qt.lastQuests={{questID=121}}
  local before=g.sent
  a.qt.PartyTick(); a:report(121,3)
  assert(g.sent==before,"sent private data without a participant")
end
do
  local g=party(2)
  local a,b=unpack(g.members)
  a.locked,b.locked=true,true
  g:roster()
  assert(g.sent==0)
  a.locked,b.locked=false,false
  a.qt.RetryPartyHello(); b.qt.RetryPartyHello()
  g:flush()
  assert(a.popup and b.popup)
  g.raid=true
  g:roster()
  assert(not a.popup and not b.popup and not a.db.partyAsked)
end
-- Exercise both layouts, using the actual row buttons and their click handlers.
local function checkLayout(size,compact)
  local g=party(1)
  local p=g.members[1]
  g:roster()
  p.qt.lastQuests={{questID=122,title="Done",isComplete=true},{questID=123,title="The Hunt",objectives={{have=1,need=2},{have=2,need=12}}}}
  p.env.QuestTriageDB.opts.compact=compact
  local original={style="hero",text="Real next step"}
  p.qt.lastSpecs={original,{style="routeStop",text="Real route"},{style="note",text="Real log"},fightIndex=3}
  local cmd=p.env.SlashCmdList.QUESTTRIAGE
  cmd("party demo "..size)
  for scene=1,15 do
    assert(p.qt.partyDemo.scene==scene)
    local rows=p.qt.PartyRows()
    if scene==15 then
      assert(rows[2].text=="Vendor stop" and #rows==8)
      assert(rows[5].text=="Arwyn's view" and rows[5].right==(size-1).."/"..size.." ready")
      assert(rows[6].text=="Your character" and rows[6].right=="4/6")
      local function practice(label)
        for _,w in ipairs(p.env.buttons) do
          if w:IsShown() and w.kind=="party" and w.data.op=="practicePause" then
            assert(w.text.label==label and w.tip[2]:find("Practice only"))
            w:OnClick("LeftButton")
            assert(not p.qt.PartyPauseRemaining() and not p.db.sharePlan and g.sent==0)
            return p.qt.PartyRows()
          end
        end
        error("missing vendor preview action")
      end
      local paused=practice("Go solo · 5 min")
      assert(paused[2].text=="Sharing paused" and paused[4].right=="5 min left")
      if size==2 then
        assert(not paused[5].right and paused[6].text=="No active sync")
      else
        assert(paused[5].right==(size-1).."/"..(size-1).." ready" and paused[5].allReady)
        assert(paused[6].right=="Not sharing" and not paused[6].progress)
      end
      local resumed=practice("Rejoin party planning")
      assert(resumed[2].text=="Back in sync" and resumed[5].right==rows[5].right)
      assert(resumed[6].right=="4/6" and not p.qt.PartyRecap())
      practice("Go solo · 5 min")
    elseif scene==14 then
      assert(rows[2].text=="At the quest giver" and #rows==8)
    else
      assert(rows[2].text==(scene==12 and "Training quest · Level 17" or scene==13 and "Training quest" or "The Hunt") and #rows>=size+4)
    end
    local specs=p.qt.lastSpecs
    assert(specs[1]==original and specs[2].text=="Real route" and specs[3].style=="header")
    assert(specs[specs.fightIndex].text=="Real log")
    if scene==1 then
      assert(rows[3].right=="12/14" and rows[2].right=="0/"..size.." ready")
    end
    assert(p.qt.lastQuests[2].objectives[2].have==2)
    if scene==2 then
      local labels=0
      for _,row in ipairs(rows) do
        if row.text=="Help a teammate" then
          assert(row.data and row.data.op=="practice")
          labels=labels+1
        end
      end
      assert(labels==1,"show the help action exactly once")
    end
    if scene==3 then assert(rows[2].right==size.."/"..size.." ready" and rows[size+2].tone=="mint") end
    if scene==4 then
      local member,practice=rows[size+2],rows[size+3]
      assert(member.right=="Not listed" and member.tone=="amber" and not member.progress)
      assert(practice.data.op=="practice" and practice.tip[1]:find("one shared log"))
      local found
      for _,b in ipairs(p.env.buttons) do
        if b:IsShown() and rawget(b,"right") and b.right:IsShown() and b.right.label==member.right then
          found=true
          assert(not b.bar:IsShown())
          for i,v in ipairs(p.qt.PANEL_INK.amber) do assert(b.right.ink[i]==v) end
        end
      end
      assert(found)
    end
    if scene==6 then
      local function practice(label)
        for _,w in ipairs(p.env.buttons) do
          if w:IsShown() and w.kind=="party" and w.data.op=="practiceConnection" and w.text.label==label then
            w:OnClick("LeftButton")
            assert(p.qt.lastSpecs[1]==original and not original.partyHint and g.sent==0)
            assert(not p.qt.PartyRecap() and not p.db.sharePlan and not p.qt.HasPartyPeer())
            return p.qt.PartyRows()
          end
        end
        error("missing reconnect practice button "..label)
      end
      assert(rows[size+2].right=="Offline" and rows[size+2].unavailable)
      assert(rows[2].right==(size-1).."/"..size.." synced")
      local pending=practice("Practice reconnect")
      assert(pending[size+2].right=="Syncing" and not pending[1].allReady)
      local stale=practice("Simulate timeout")
      assert(stale[size+2].right=="Stale" and stale[size+2].tone=="amber")
      local fresh=practice("Request update")
      assert(fresh[1].allReady and fresh[2].right==size.."/"..size.." ready")
      assert(practice("Reset preview")[size+2].right=="Offline")
      practice("Practice reconnect")
      assert(practice("Receive progress")[size+3].text=="Back in sync")
    elseif scene==7 then
      assert(not p.qt.partyDemo.connection)
    end
    if scene==10 then
      local function click(op)
        for _,button in ipairs(p.env.buttons) do
          if button:IsShown() and button.kind=="party" and button.data.op==op then
            button:OnClick("LeftButton")
            assert(p.qt.lastSpecs[1]==original and not p.qt.partyPriority and not p.qt.catchTarget)
            return p.qt.PartyRows()
          end
        end
        error("missing catch-up practice button "..op)
      end
      assert(rows[3].right=="Not listed" and rows[size+3].text=="First finish Scout the Trail")
      assert(rows[size+4].text=="Start catch-up")
      assert(click("practiceChain")[size+3].text=="Hand in Scout the Trail")
      assert(click("practiceCancel")[size+4].text=="Start catch-up")
      click("practiceChain")
      local result=click("practice")
      assert(result[size+3].text=="Back in sync" and result[3].right=="12/14")
      assert(not p.qt.lastQuests[2].isComplete and g.sent==0)
    end
    if scene==5 then
      local function toggle(label)
        for _,button in ipairs(p.env.buttons) do
          if button:IsShown() and button.kind=="party" and button.data.op=="practicePin" then
            assert(button.text.label==label and button.tip[2]:find("No map pin"))
            button:OnClick("LeftButton")
            return
          end
        end
        error("missing preview meeting control")
      end
      p.qt.SetWaypoint=function() error("demo placed a map pin") end
      p.qt.ClearWaypoint=function() error("demo cleared a map pin") end
      toggle("Meet at Training camp")
      toggle("Clear meeting pin")
      toggle("Meet at Training camp")
      rows=p.qt.PartyRows()
      assert(rows[#rows-2].text=="Practice regrouping" and rows[size+2].text:find("Far"))
    end
    if scene==2 or scene==4 or scene==5 then
      local practice=rows[#rows-2]
      assert(practice.data.op=="practice")
      p.qt.PartyClick(practice.data)
      local result=p.qt.PartyRows()
      assert(result[size+3].text==practice.data.value and p.qt.partyDemo.scene==scene)
      if scene==2 then assert(result[2].right==size.."/"..size.." ready") end
      if scene==4 then assert(result[size+2].right~="Not listed") end
      if scene==5 then assert(not result[size+2].text:find("Far")) end
    end
    if scene==14 then
      local function click(label)
        for _,w in ipairs(p.env.buttons) do
          if w:IsShown() and w.kind=="party" and w.data.op=="practicePickup" then
            assert(w.text.label==label)
            w:OnClick("LeftButton")
            assert(p.qt.lastSpecs[1]==original and not original.partyHint and not p.qt.partyPriority)
            assert(g.sent==0 and not p.db.sharePlan and #p.qt.lastQuests==2)
            return p.qt.PartyRows()
          end
        end
        error("missing pickup practice button")
      end
      assert(rows[5].text=="Pick up here · Training quest" and rows[5].right=="+1 more")
      assert(rows[5].tip[1]:find("Arwyn") and #rows[5].tip==2)
      local nextQuest=click("Practice pickup")
      assert(nextQuest[2].right=="1/2" and nextQuest[3].right=="Accepted")
      assert(nextQuest[5].text=="Pick up here · Scout the Trail" and nextQuest[5].right=="1 nearby")
      local done=click("Practice pickup")
      assert(done[2].right=="2/2" and done[4].tone=="mint" and done[5].text=="Back in sync")
      assert(click("Reset preview")[2].right=="0/2")
    end
    if scene==13 then
      local function choose(label)
        for _,w in ipairs(p.env.buttons) do
          if w:IsShown() and w.kind=="party" and w.text.label==label then
            w:OnClick("LeftButton")
            assert(p.qt.lastSpecs[1]==original and not original.partyHint and not p.qt.PartyRecap() and g.sent==0)
            return p.qt.PartyRows()
          end
        end
        error("missing departure button "..label)
      end
      assert(rows[size+3].text=="Help Arwyn · Wolf pelts · 2 left")
      assert(rows[size+4].text=="Then · Take the boat")
      local skip=choose("Continue anyway")
      assert(skip[size+3].text=="Take the boat" and not skip[1].allReady)
      choose("Reset preview")
      local done=choose("Help a teammate")
      assert(done[1].allReady and done[size+3].text=="Everyone is ready. Take the boat")
      assert(choose("Reset preview")[size+3].text==rows[size+3].text)
    end
    if scene==12 then
      local function toggle(label)
        for _,w in ipairs(p.env.buttons) do
          if w:IsShown() and w.kind=="party" and w.data.op=="practiceLevel" then
            assert(w.text.label==label)
            w:OnClick("LeftButton")
            assert(original==p.qt.lastSpecs[1] and not p.qt.partyPriority and g.sent==0)
            return p.qt.PartyRows()
          end
        end
        error("missing level practice")
      end
      local stale={steps={{questID=999,icon="group",key="wait:999"}}}
      assert(p.qt.PartyRows(nil,stale)[size+3].text==rows[size+3].text,"real wait changed the preview")
      local low=rows[size+2]
      assert(low.text:find("Level 14") and low.tone=="amber")
      assert(rows[size+3].right==(size-2).."/"..(size-1))
      local result=toggle("Practice level-up")
      assert(result[size+2].text:find("Level 15") and not result[size+2].tone)
      assert(result[size+3].text=="Route priority · +75%" and result[size+3].right==(size-1).."/"..(size-1))
      assert(toggle("Reset preview")[size+3].text==rows[size+3].text)
    end
    if scene==11 then
      local function practice(label)
        for _,button in ipairs(p.env.buttons) do
          if button:IsShown() and button.kind=="party" and button.data.op=="practicePriority" then
            assert(p.qt.PartyRows()[size+4].text==label)
            button:OnClick("LeftButton")
            assert(not p.qt.partyPriority and p.qt.lastSpecs[1]==original and not original.partyHint)
            return
          end
        end
        error("missing practice priority button")
      end
      practice("Prioritize this quest")
      assert(p.qt.PartyRows()[size+3].text=="Priority active")
      practice("Resume automatic route")
      assert(p.qt.PartyRows()[size+3].text=="Automatic route")
    end
    local left,right
    for _,button in ipairs(p.env.buttons) do
      if button:IsShown() and button.kind=="party" then
        if button.data.op=="next" then left=button elseif button.data.op=="stop" then right=button end
      end
    end
    assert(left and right and left.y==right.y and left.x+left.width+4==right.x)
    assert(right.x+right.width==p.env.QuestTriageFrame.width-20,"party buttons left an empty right gutter")
    left:OnClick("LeftButton")
  end
  assert(p.qt.partyDemo.scene==1 and not p.qt.partyDemo.practicePause and not p.qt.partyDemo.resolved)
  p.qt.PartyClick({op="fold"})
  assert(#p.qt.lastSpecs==4)
  cmd("party stop")
  assert(#p.qt.lastSpecs==3 and p.qt.lastSpecs[1]==original and p.qt.lastSpecs.fightIndex==3)
  cmd("party demo "..size.." 5")
  assert(p.qt.partyDemo.scene==5 and not p.qt.partyDemo.resolved)
  cmd("party demo "..size.." 11")
  assert(p.qt.partyDemo.scene==11 and p.qt.PartyRows()[size+4].text=="Prioritize this quest")
  cmd("party stop")
  assert(g.sent==0 and not p.db.sharePlan and not p.qt.partyDemo and not p.env.QuestTriageFrame:IsShown())
end

for size=2,5 do
  checkLayout(size,true)
  checkLayout(size,false)
end

-- A three-person missing-quest preview should use the full panel until
-- the measured rows exceed the height cap, including wrapped help text.
do
  local g=party(1)
  local p=g.members[1]
  g:roster()
  local qt,env=p.qt,p.env
  env.QuestTriageDB.opts.compact=false
  local frame,scroll=env.QuestTriageFrame,env.QuestTriageScroll
  qt.lastQuests={}
  qt.lastSpecs={{style="hero",text="Hand in",sub="Home",loc=at(0)},
    {style="routeStop",text="Return",right="+250 XP"},
    {style="forecast",text="Level",forecast={cap=400,earned=40,needed=360,turnin={xp=250}}},
    {style="item",text="Quest",right="Here",progress=0.6}}
  qt.Render=function() error("resizing the panel restarted the planner") end
  qt.PartyCommand("party demo 3 4")
  local hero
  for _,button in ipairs(env.buttons) do
    if button:IsShown() and rawget(button,"text") and button.text.label=="Hand in" then hero=button end
  end
  assert(hero)
  local function check(width,inset)
    assert(scroll.child.width==width and scroll.rightInset==inset)
    assert(frame.width==10+width+inset)
    for _,b in ipairs(env.buttons) do
      if b:IsShown() and rawget(b,"text") then
        if b.kind=="party" and (b.data.op=="next" or b.data.op=="stop") then
          assert(b.width*2+4==width)
        else
          assert(b.width==width,b.text.label)
        end
      end
    end
  end
  check(320,10)
  local fullText=hero.text.width
  hero.sub.GetStringHeight=function(self) return self.width<fullText and 36 or 24 end
  qt.RefreshPartyRows()
  local fullHeight=frame.height
  local screen=math.ceil(fullHeight/0.6)
  env.UIParent.GetHeight=function() return screen end
  qt.RefreshPartyRows()
  check(320,10)
  screen=screen-2
  qt.RefreshPartyRows()
  check(300,30)
  assert(frame.height==screen*0.6 and hero.text.width==fullText-20)
  assert(scroll.child.height==fullHeight-40+12,"scroll range ignored newly wrapped text")
  -- It fits at full width, but would still overflow at last frame's width.
  screen=screen+2
  qt.RefreshPartyRows()
  check(320,10)
  assert(frame.height==fullHeight)
  screen=screen-2
  qt.RefreshPartyRows()
  check(300,30)
  scroll:SetVerticalScroll(12)
  qt.PartyClick({op="fold"})
  check(320,10)
  assert(scroll:GetVerticalScroll()==0 and hero.sub.width==fullText)
  qt.PartyClick({op="fold"})
  check(300,30)
  env.QuestTriageDB.opts.compact=true
  qt.RefreshPartyRows()
  check(280,10)
  assert(g.sent==0)
end

-- Live preview follows real credits, keeps demo credits local and never enters transport.
for size=2,5 do
  local g=party(1)
  local p=g.members[1]
  g:roster()
  local qt=p.qt
  local hero={style="hero",text="Real recommendation",planned=true}
  qt.lastSpecs={hero}
  local cmd=p.env.SlashCmdList.QUESTTRIAGE
  qt.lastQuests={}
  cmd("party live "..size)
  assert(qt.lastSpecs[3].text=="Accept a quest with a tracked objective.")
  local q={title="Hunt",questID=111,objectives={{have=1,need=2,text="Pelts: 1/2"},{have=1,need=3,text="1/3 Tusks"}}}
  local other={title="Pelts",questID=112,objectives={{have=2,need=4}}}
  qt.lastQuests={q,other}
  qt.RefreshPartyRows()
  assert(qt.lastSpecs[4].right=="2/5" and qt.lastSpecs[5].right=="1/5")
  if size>=3 then assert(qt.lastSpecs[6].right=="3/5") end
  local details=qt.lastSpecs[4+size]
  local hint=qt.lastSpecs[5+size]
  assert(hint.previewHint and hint.text:find("Arwyn") and not hint.text:find("Remaining"))
  qt.PartyClick(details.data)
  for _,row in ipairs(qt.lastSpecs) do assert(not row.previewHint,"details already show the shared objective") end
  qt.PartyClick(qt.lastSpecs[4+size].data)
  qt.PartyClick(qt.lastSpecs[2].data)
  assert(qt.lastSpecs.partyCount==1)
  assert(qt.partyDemo.hint:find("Arwyn") and qt.partyDemo.hint:find(size==2 and "Pelts" or "Tusks"))
  local tip=table.concat(qt.lastSpecs[2].tip," ")
  assert(tip:find("Pelts") and tip:find("Tusks") and tip:find("Arwyn"))
  qt.PartyClick(qt.lastSpecs[2].data)
  p.combat=true
  p:event("PLAYER_REGEN_DISABLED")
  q.objectives[1].have=2
  qt.RefreshPartyRows()
  assert(qt.lastSpecs[5].right=="1/5")
  p.combat=false
  p:event("PLAYER_REGEN_ENABLED")
  qt.RefreshPartyRows()
  assert(qt.lastSpecs[5].right=="2/5" and hero==qt.lastSpecs[1] and not hero.partyHint)
  other.objectives[1].have=3
  qt.RefreshPartyRows()
  assert(qt.partyDemo.id==112,"track the quest that just advanced")
  cmd("party next")
  assert(qt.partyDemo.id==111)
  q.isComplete=true; q.objectives={}
  qt.RefreshPartyRows()
  assert(qt.lastSpecs[4].right=="Ready" and qt.lastSpecs[5].right=="4/5")
  hero.questID=111
  qt.RefreshPartyRows()
  assert(hero.partyHint:find("Preview") and hero.partyHint:find("Arwyn") and hero.text=="Real recommendation")
  local cue=p.env.animations[1]
  local before=cue.plays
  for i=1,2 do
    local button=qt.lastSpecs[#qt.lastSpecs-1]
    if button.kind=="party" and button.data.op=="credit" then qt.PartyClick(button.data) end
  end
  assert(qt.lastSpecs[2].right==size.."/"..size.." ready")
  qt.RefreshPartyRows()
  assert(cue.plays==before+1 and cue.texture.tint[1]==qt.PANEL_INK.mint[1],"one cue on full readiness")
  assert(not q.objectives[1] and other.objectives[1].have==3 and not p.db.sharePlan and g.sent==0)
  qt.lastQuests={other}
  qt.RefreshPartyRows()
  assert(qt.partyDemo.id==112 and qt.lastSpecs[5].right=="2/4")
  cmd("party stop")
  assert(not qt.partyDemo and qt.lastSpecs[1]==hero and not hero.partyHint and #qt.lastSpecs==1 and g.sent==0)
end

-- Share the filtered active log even with the panel hidden. Reordered pages commit atomically.
do
  local g=party(3)
  local a,b,c=unpack(g.members)
  g:roster()
  for _,p in ipairs(g.members) do p:answer(true) end
  g:flush()
  local log={}
  for i=1,40 do
    log[i]={questID=100+i,title="Hunt "..i,objectives={{need=8,have=6},{need=4,have=3}}}
  end
  b.qt.lastQuests=log
  local start=g.sent
  b.qt.PartyTick()
  assert(g.sent==start+1)
  local first=table.remove(g.queue,1)
  while b.qt.ProgressPending() do g.now=g.now+1; b.qt.PartyTick() end
  g:flush()
  assert(not a.qt.PartyMembers()[1].log)
  a:event("CHAT_MSG_ADDON",first.prefix,first.msg,first.channel,first.sender)
  local peer=a.qt.PartyMembers()[1]
  assert(peer.log[140].left==3 and peer.log[101].counts[2]=="3/4")
  assert(g.sent-start<=5,"excessive packet count")
  local stable=g.sent
  g.now=g.now+4; b.qt.PartyTick()
  assert(g.sent==stable,"unchanged snapshot repeated")
  local corrupt={"S:9:1:1:1=0oops;","S:10:1:18:","S:11:1:1:1=07/6;","S:12:1:1:1=0,;", "S:13:1:1:1=05/6;;"}
  for _,msg in ipairs(corrupt) do a:event("CHAT_MSG_ADDON","QTLevel1",msg,"PARTY","Player2-East") end
  assert(a.qt.PartyMembers()[1].log[140].left==3)
  c:report(101,6); g:flush()
  local step=a:report(101,0)
  assert(step.reason:find("Player2") and step.reason:find("Player3"))
  local rows=a.qt.PartyRows(log,{steps={step}})
  assert(rows[2].data.op=="skip")
  a.qt.SkipPartyWait(101)
  assert(a:report(101,0).icon=="turnin")
  b.qt.SetPartySharing(false); g:flush()
  assert(not a.qt.PartyMembers()[1].active)
  g.now=g.now+51
  assert(not a.qt.PartyMembers()[2].active)
end

-- Large counters and eight targets on every quest can exceed the page
-- budget. Preserve the entire roster of quest IDs and completion flags.
do
  local g=party(2)
  local a,b=unpack(g.members)
  g:roster(); a:answer(true); b:answer(true); g:flush()
  b.qt.lastQuests={}
  for i=1,40 do
    local q={questID=100000000+i,objectives={},isComplete=i==40}
    for j=1,8 do q.objectives[j]={have=4000,need=i==39 and 99999 or 5000} end
    b.qt.lastQuests[i]=q
  end
  local sent=g.sent
  repeat
    b.qt.PartyTick(); g:flush()
    assert(g.sent<=sent+16,"exceeded snapshot budget")
    if b.qt.ProgressPending() then assert(not a.qt.PartyMembers()[1].log) end
    g.now=g.now+1
  until not b.qt.ProgressPending()
  local log=a.qt.PartyMembers()[1].log
  assert(log and log[100000040].ready,"large log never arrived")
  for i=1,38 do assert(log[100000000+i].left==8000) end
  assert(not log[100000039].ready and log[100000039].need==0)
  local step=a:report(100000039,0)
  assert(step.key=="wait:100000039" and not step.reason:find("%(1%)"),"invented a remaining count")
end

-- A long combat pause outlives the receiver's page buffer. Restart from
-- the current log immediately, even if the game sent no more log events.
do
  local g=party(2)
  local a,b=unpack(g.members)
  g:roster(); a:answer(true); b:answer(true); g:flush()
  b.qt.lastQuests={}
  for i=1,35 do b.qt.lastQuests[i]={questID=100+i,objectives={{have=4,need=5}}} end
  b.qt.PartyTick(); g:flush()
  assert(b.qt.ProgressPending())
  a.qt.lastQuests={}; a.qt.PartyTick(); g:flush()
  b.combat=true
  b.qt.lastQuests[1].isComplete=true
  g.now=g.now+26
  b.qt.PartyTick()
  assert(#g.queue==0)
  b.combat=false
  b.qt.PartyTick()
  assert(g.queue[1].msg:match("^S:2:1:"),"resumed an expired batch")
  g:flush()
  while b.qt.ProgressPending() do g.now=g.now+1; b.qt.PartyTick(); g:flush() end
  assert(a.qt.PartyMembers()[1].log[101].ready)
end

-- Repeated resync clicks cannot keep a long log stuck on its first page.
do
  local g=party(2)
  local a,b=unpack(g.members)
  g:roster(); a:answer(true); b:answer(true); g:flush()
  b.qt.lastQuests={}
  for i=1,40 do
    local q={questID=100+i,objectives={}}
    for j=1,8 do q.objectives[j]={have=15,need=20} end
    b.qt.lastQuests[i]=q
  end
  for i=1,15 do
    g.now=g.now+1
    if i==5 or i==10 then a.qt.ResyncParty(); g:flush() end
    b.qt.PartyTick(); g:flush()
  end
  assert(a.qt.PartyMembers()[1].log[140].left==40,"resync interrupted the transfer")
  for i=1,15 do g.now=g.now+1; b.qt.PartyTick(); g:flush() end
  assert(not b.qt.ProgressPending() and b.db.partySequence==2,"resync requests failed to coalesce")
end

-- Hiding a quest while a multi-page update is in flight must also
-- withdraw its route and prevent the old queued page from being sent.
do
  local g=party(2)
  local a,b=unpack(g.members)
  g:roster(); a:answer(true); b:answer(true); g:flush()
  a.qt.lastQuests={}
  for i=1,40 do a.qt.lastQuests[i]={questID=100+i,objectives={{have=2,need=8}}} end
  a:report(140,6)
  a.qt.PartyTick(); g:flush()
  assert(a.qt.ProgressPending() and b.qt.PartyFocus()==140)
  a.db.hidden[140]=true
  table.remove(a.qt.lastQuests)
  a.qt.PartyLogChanged()
  repeat
    g.now=g.now+1
    a.qt.PartyTick()
    for _,packet in ipairs(g.queue) do assert(not packet.msg:find("140="),"sent a newly hidden quest") end
    g:flush()
  until not a.qt.ProgressPending()
  local log=b.qt.PartyMembers()[1].log
  assert(log[139] and not log[140] and not b.qt.PartyFocus(),"hidden quest still visible")
end

-- A local recap counts each hand-in once, even with multiple recipients.
do
  local g=party(3)
  local a,b,c=unpack(g.members)
  g:roster()
  for _,p in ipairs(g.members) do p:answer(true) end
  g:flush()
  a.env.time=function() return g.now end
  a:event("QUEST_TURNED_IN",103,900)
  assert(not a.qt.PartyRecap())
  b:report(101,0); c:report(101,1); g:flush()
  local sent=g.sent
  a:event("QUEST_TURNED_IN",101,650)
  a:event("QUEST_TURNED_IN",102,50)
  local recap=a.qt.PartyRecap()
  assert(recap:find("2 hand") and recap:find("700 quest XP") and recap:find("1 also"))
  g.now=g.now+35
  a:event("QUEST_TURNED_IN",104,200)
  assert(g.sent==sent and a.qt.PartyRecap()==recap)
  a:load()
  assert(not a.qt.PartyRecap())
end

-- Party quest overview sorts by participation, distinguishes unknown from
-- missing, and can only share after a separate click on a local quest.
do
  local g=party(3)
  local a,b,c=unpack(g.members)
  g:roster()
  for _,p in ipairs(g.members) do p:answer(true) end
  g:flush()
  local qt=a.qt
  local log={{questID=101,title="Shared",isComplete=true},{questID=102,title="Mine"}}
  b.qt.lastQuests={{questID=101},{questID=104},{questID=105},{questID=106}}
  c.qt.lastQuests={{questID=101,isComplete=true},{questID=103}}
  b.qt.PartyTick(); c.qt.PartyTick(); g:flush()
  local offered,offers=nil,0
  a.env.QuestUtil={ShareQuest=function(id) offered=id; offers=offers+1 end}
  a.env.C_QuestLog.IsPushableQuest=function(id) return id==102 end
  a.env.C_QuestLog.GetLogIndexForQuestID=function(id) return id==102 and 2 end
  -- Focus follows the first task after travel, not the first input job.
  local travel={jobs={{id=101}},steps={{travel=true},{questID=102,icon="turnin"}}}
  local sent=g.sent
  local summary=qt.PartyRows(log,travel)
  assert(#summary==1 and summary[1].folded and summary[1].tone=="amber")
  assert(summary[1].text=="Player2 · Not listed" and summary[1].right=="3/3 synced")
  assert(table.concat(summary[1].tip," "):find("Player3"))
  summary=qt.PartyRows(log,nil,101)
  assert(#summary==1 and not summary[1].tone and summary[1].right=="2/3 ready")
  assert(g.sent==sent and not offered)
  qt.PartyClick(summary[1].data)
  qt.PartyClick({op="overview",value=1})
  local rows=qt.PartyRows(log)
  assert(rows[3].text=="Shared" and rows[3].right=="2/3 ready")
  assert(rows[4].text=="Mine" and rows[4].data.op=="inspect")
  assert(not rows[5].kind and rows[5].tip[2]=="Not in your visible log")
  qt.PartyClick(rows[7].data)
  assert(qt.PartyRows(log)[2].right=="2/2")
  qt.PartyClick(rows[4].data)
  assert(not offered)
  for _,r in ipairs(qt.PartyRows(log)) do
    if r.data and r.data.op=="share" then
      a.combat=true; qt.PartyClick(r.data); assert(not offered)
      a.combat=false
      a.locked=true; qt.PartyClick(r.data); assert(not offered)
      a.locked=false
      a.db.hidden[102]=true; qt.PartyClick(r.data); assert(not offered)
      a.db.hidden[102]=nil
      qt.PartyClick(r.data)
      assert(offered==102)
      offered=nil
      g.now=g.now+4
      for _,p in ipairs({b,c}) do
        p.qt.lastQuests=log
        p.qt.PartyLogChanged()
        p.qt.PartyTick()
      end
      g:flush()
      qt.PartyClick(r.data)
      assert(not offered,"stale share button offered a quest everyone had")
      g.now=g.now+51
      qt.PartyClick(r.data)
      assert(not offered,"shared without any current report")
    end
  end
  assert(offers==1)
end

-- A real offer is stronger than a catalog guess. Count only nearby full
-- quest logs. A leader's active quest breaks ties, then the quest ID.
do
  local g=party(5)
  local leader,a,b,c,d=unpack(g.members)
  g:roster()
  for _,p in ipairs(g.members) do p:answer(true) end
  g:flush()
  local qt,env=a.qt,a.env
  local offered={[101]="Grove",[102]="Woods",[103]="Camp",[104]="Mine",[105]="Outpost",[106]="Inn"}
  leader.qt.lastQuests={{questID=102},{questID=103},{questID=104},{questID=105},{questID=106}}
  b.qt.lastQuests={{questID=101},{questID=102},{questID=103,isComplete=true}}
  c.qt.lastQuests={{questID=101},{questID=103}}
  for _,p in ipairs({leader,b,c}) do p.qt.PartyTick() end
  leader:report(102,1)
  d:report(101,2)
  g:flush()
  env.C_QuestLog.GetLogIndexForQuestID=function(id) if id==104 then return 1 end end
  a.db.hidden[105],a.db.deferred[106]=true,{}
  local sent=g.sent
  local function choices(log) return qt.PartyGiverChoices(offered,log or {},qt.PartyMembers()) end
  local list=choices()
  assert(#list==3 and list[1].id==103 and #list[1].names==3)
  assert(list[2].id==102 and list[3].id==101 and #list[3].names==2)
  assert(list[1].title=="Camp" and list[2].leader)
  g.now=g.now+31
  assert(choices()[2].id==101,"stale leader route broke a tie")
  b.far=true
  assert(#choices()[1].names==2)
  env.C_QuestLog.GetLogIndexForQuestID=function(id) if id==104 then return "SECRET" end end
  local mine=choices({{questID=103}})
  assert(#mine==2 and mine[1].id==101)
  a.db.partyMode="independent"
  assert(not choices())
  a.db.partyMode="together"
  b.far=false
  env.C_QuestLog.GetNumQuestLogEntries=function() return 40,40 end
  local full,blocked=choices()
  assert(full and blocked=="Your quest log is full.")
  g.now=g.now+20
  assert(not choices(),"expired reports still recommended a pickup")
  assert(g.sent==sent,"matching offers caused party traffic")
end

-- Both NPC list events feed the same single, non-clickable tracker row.
-- Closing or switching dialogs cannot leave the previous giver on screen.
for _,compact in ipairs({true,false}) do
  local g=party(3)
  local a,b,c=unpack(g.members)
  g:roster()
  for _,p in ipairs(g.members) do p:answer(true) end
  g:flush()
  local qt,env=a.qt,a.env
  local guid="Creature-0-1-2-3-456-789"
  local offers={{questID=401,title="Crossroads"},{questID=402,title="The Road"},{questID=403,title="The Road"}}
  local updates=0
  env.time=function() return g.now end
  env.UnitGUID=function(token) assert(token=="npc"); return guid end
  env.strsplit=function(_,s) return s:match("^(%a+)%-(%d+)%-(%d+)%-(%d+)%-(%d+)%-(%d+)%-(%d+)$") end
  env.C_GossipInfo={GetAvailableQuests=function() return offers end}
  env.GetNumAvailableQuests=function() return #offers end
  env.GetAvailableQuestInfo=function(i) return false,0,false,false,offers[i].questID end
  env.GetAvailableTitle=function(i) return offers[i].title end
  env.C_QuestLog.GetLogIndexForQuestID=noop
  env.C_QuestLog.GetTitleForQuestID=function(id) if id==401 then return "Known" end end
  qt.NoteOffered=function(npc,ids)
    updates=updates+1
    assert(npc==456 and ids[401]==true and ids[402]==true and ids[403]==true)
  end
  b.qt.lastQuests={{questID=401},{questID=402}}
  c.qt.lastQuests={{questID=402}}
  b.qt.PartyTick(); c.qt.PartyTick(); g:flush()
  env.QuestTriageDB.opts.compact=compact
  env.QuestTriageFrame:Show()
  qt.lastQuests={}
  local hero={style="hero",text="Travel",questID=999,planned=true}
  qt.lastSpecs={hero}
  qt.Render=function() error("party-only redraw started a search") end
  local sent=g.sent
  local function draw()
    qt.RefreshPartyRows()
    assert(qt.lastSpecs[1]==hero and qt.lastSpecs.partyCount<=2)
    return qt.lastSpecs[3]
  end
  a:event("GOSSIP_SHOW")
  local row=qt.lastSpecs[3]
  assert(row and row.text=="Pick up here · #402 · The Road" and row.right=="+1 more")
  assert(not row.kind and not row.data and row.tip[1]:find("Player2") and row.tip[1]:find("Player3"))
  assert(row.tip[2]:find("Crossroads") and #row.tip==2)
  hero.questID=402
  assert(draw().text=="Pick up here · Crossroads" and draw().right=="1 nearby")
  a.db.hidden[401]=true
  assert(draw().text=="Also on this quest · Player2")
  a.db.hidden[401]=nil
  hero.questID=999
  env.C_QuestLog.GetNumQuestLogEntries=function() return 40,40 end
  assert(draw().tone=="amber" and draw().text:find("quest log is full"))
  env.C_QuestLog.GetNumQuestLogEntries=function() return 3,3 end
  a:event("GOSSIP_CLOSED")
  assert(not qt.lastSpecs[3])
  a:event("QUEST_GREETING")
  a:event("GOSSIP_CLOSED")
  assert(draw().text==row.text,"late gossip close hid the greeting")
  a:event("QUEST_DETAIL")
  assert(not qt.lastSpecs[3])
  a:event("QUEST_GREETING")
  a:event("QUEST_FINISHED")
  assert(not draw())
  a:event("GOSSIP_SHOW")
  a:event("QUEST_FINISHED")
  assert(draw().text==row.text)
  a:event("QUEST_ACCEPTED",402)
  assert(draw().text=="Pick up here · Crossroads")
  offers[1].title="SECRET"
  a:event("QUEST_GREETING")
  a.db.hidden[402]=true
  assert(draw().text=="Pick up here · Known")
  guid="SECRET"
  a:event("GOSSIP_SHOW")
  assert(not draw() and updates==5)
  guid="Creature-0-1-2-3-456-789"
  offers[3].questID="SECRET"
  a:event("QUEST_GREETING")
  assert(not draw() and updates==5,"incomplete menu poisoned the catalog")
  offers[3].questID=403
  a:event("GOSSIP_SHOW")
  assert(draw())
  guid="Creature-0-1-2-3-999-789"
  assert(not draw() and g.sent==sent)
end

-- The acceptance event can offer one local, short-lived share while at
-- a giver. Recheck everything on the actual click in both panel sizes.
for _,compact in ipairs({true,false}) do
  local g=party(2)
  local a,b=unpack(g.members)
  g:roster(); a:answer(true); b:answer(true); g:flush()
  local qt,env=a.qt,a.env
  local q={questID=412,title="Trail"}
  local offers=0
  env.time=function() return g.now end
  env.QuestTriageDB.opts.compact=compact
  env.QuestUtil={ShareQuest=function(id) assert(id==412); offers=offers+1 end}
  env.C_QuestLog.GetLogIndexForQuestID=function(id) return id==412 and 1 end
  env.C_QuestLog.IsPushableQuest=function() return true end
  qt.RouteQuests[412]={min=10,all={410}}
  qt.lastQuests={q}
  qt.lastSpecs={{style="hero",text="Original",questID=333}}
  local function send(log)
    b.qt.lastQuests=log
    b.qt.PartyLogChanged(); b.qt.PartyTick(); g:flush()
  end
  local function reminder()
    local rows=qt.PartyRows(qt.lastQuests)
    for _,r in ipairs(rows or {}) do
      if r.data and r.data.offer then return r,rows end
    end
  end
  b.level=9
  send({})
  a:event("QUEST_ACCEPTED",412)
  assert(not reminder())
  b.level=10
  local row,rows=reminder()
  assert(row and row.text=="Share · Trail" and #rows==2 and rows[1].folded)
  assert(offers==0)
  b.far=true; qt.PartyClick(row.data); assert(not reminder())
  b.far=false
  a.locked=true; qt.PartyClick(row.data); a.locked=false
  a.combat=true; qt.PartyClick(row.data); a.combat=false
  env.C_QuestLog.IsPushableQuest=function() return "SECRET" end
  qt.PartyClick(row.data)
  env.C_QuestLog.IsPushableQuest=function() return true end
  g.now=g.now+4; send({{questID=410}})
  assert(not reminder(),"prerequisite still in progress")
  qt.PartyClick(row.data)
  g.now=g.now+4; send({q})
  qt.PartyClick(row.data)
  assert(offers==0 and not reminder())
  g.now=g.now+4; send({})
  a:event("QUEST_ACCEPTED",412)
  qt.PartyClick(row.data)
  assert(offers==0,"old offer survived a new pickup")
  local sent=g.sent
  local current=reminder().data
  env.QuestTriageFrame:Show()
  qt.Render=function() error("share restarted planning") end
  qt.RefreshPartyRows()
  for _,w in ipairs(env.buttons) do
    if w:IsShown() and w.kind=="party" and w.data.offer then w:OnClick("LeftButton"); break end
  end
  assert(offers==1 and not reminder() and g.sent==sent)
  qt.PartyClick(current)
  assert(offers==1,"double click repeated a share")
  qt.NotePartyPickup(412)
  local expiring=reminder().data
  g.now=g.now+45
  qt.PartyClick(expiring)
  assert(offers==1 and not reminder())
end

-- Accepting several quests in one dialog should preserve earlier share
-- opportunities. Offer each once and never redirect an old click.
do
  local g=party(2)
  local a,b=unpack(g.members)
  g:roster(); a:answer(true); b:answer(true); g:flush()
  local qt,env=a.qt,a.env
  local shares={}
  env.QuestUtil={ShareQuest=function(id) shares[#shares+1]=id end}
  env.C_QuestLog.GetLogIndexForQuestID=function() return 1 end
  env.C_QuestLog.IsPushableQuest=function(id) return id~=502 end
  local function send(log)
    b.qt.lastQuests=log
    b.qt.PartyLogChanged(); b.qt.PartyTick(); g:flush()
  end
  send({})
  qt.lastQuests={{questID=503,title="Three"},{questID=502,title="Two"},{questID=501,title="One"}}
  local function prompt()
    local rows=qt.PartyRows(qt.lastQuests)
    assert(#rows<=2)
    return rows[2] and rows[2].data
  end
  qt.NotePartyPickup(501)
  qt.NotePartyPickup(502)
  qt.NotePartyPickup(503)
  local first=prompt()
  assert(first.value==501,"another pickup displaced an earlier share")
  qt.PartyClick(first)
  local second=prompt()
  assert(second.value==503 and #shares==1 and shares[1]==501)
  qt.PartyClick(first)
  qt.PartyClick(second)
  qt.PartyClick({op="share",value=503})
  assert(#shares==1,"double click shared the next quest")
  g.now=g.now+2
  qt.PartyClick(second)
  assert(#shares==2 and shares[2]==503 and not prompt())
  qt.NotePartyPickup(501)
  local old=prompt()
  g.now=g.now+4; qt.NotePartyPickup(503)
  send({{questID=501}})
  assert(prompt().value==503)
  qt.PartyClick(old)
  assert(#shares==2,"stale button shared a different quest")
  g.now=g.now+41
  assert(prompt().value==503,"newer pickup expired early")
  g.now=g.now+4
  assert(not prompt())
end

-- Explain local pickup blockers without asking a teammate for quest text
-- or treating a missing log entry as proof of eligibility.
do
  local g=party(2)
  local a,b=unpack(g.members)
  g:roster(); a:answer(true); b:answer(true); g:flush()
  local qt=a.qt
  local api=a.env.C_QuestLog
  local done={[201]=true}
  local titles={[202]="Grove", [204]="Cache", [205]="SECRET"}
  local lookups=0
  api.GetTitleForQuestID=function(id) lookups=lookups+1; return titles[id] end
  api.IsQuestFlaggedCompleted=function(id) return done[id] end
  a.env.UnitLevel=function() return 12 end
  qt.RouteQuests[203]={title="Gates",min=14,all={202}}
  b.qt.lastQuests={{questID=201},{questID=203},{questID=204},{questID=205}}
  b.qt.PartyTick(); g:flush()
  local sent=g.sent
  qt.PartyRows({})
  assert(lookups==0)
  qt.PartyClick({op="fold",value=false})
  qt.PartyClick({op="overview",value=1})
  local function details()
    local result={}
    for _,r in ipairs(qt.PartyRows({})) do
      if r.style=="crew" then result[r.text]=table.concat(r.tip," ") end
    end
    return result
  end
  local first=details()
  assert(first["#201"]:find("Already completed") and first.Gates:find("Requires level 14"))
  assert(first.Cache and first["#205"] and not first.SECRET)
  a.env.UnitLevel=function() return 14 end
  assert(details().Gates:find("First finish Grove"))
  done[202]=true
  qt.RouteQuests[203].any={210,211}
  assert(details().Gates:find("one of the prerequisite quests"))
  done[211]=true
  api.GetNumQuestLogEntries=function() return 40,40 end
  assert(details().Gates:find("Your quest log is full"))
  a.db.hidden[204]=true
  assert(details().Cache:find("Hidden on this character"))
  assert(g.sent==sent)
end

-- A small shared-work preference should resolve a close call without changing XP or time.
do
  local g=party(2)
  local a,b=unpack(g.members)
  g:roster(); a:answer(true); b:answer(true); g:flush()
  a:report(101,0); g:flush()
  local me={level=16}
  local log={{questID=101,title="Shared",xp=100,isComplete=true,loc=at(110)},
    {questID=102,title="Solo",xp=100,isComplete=true,loc=at(-100)}}
  local function pick()
    return b.qt.BuildPowerPlan(me,b.qt.Triage(log,me),{},at(0),{speed=7,edges={}})
  end
  local plan=pick()
  assert(plan.jobs[1].id==101 and plan.xp==100)
  b.db.partyMode="independent"
  assert(pick().jobs[1].id==102)
  b.db.partyMode="leader"
  assert(pick().seconds==plan.seconds)
end
-- Separated participants derive the same landmark without exchanging any
-- positions. An unconfirmed range, an ambiguous camp or expired focus is unsafe.
for size=2,5 do
  local g=party(size)
  local leader=g.members[1]
  local camp={1429,57,48,"Camp"}
  local npc={1429,44,36,"Deputy"}
  local log={{questID=101,title="Hunt",isComplete=true}}
  g:roster()
  for _,p in ipairs(g.members) do
    p:answer(true)
    p.qt.RouteQuests[101]={camps={camp},finish=npc,title="Hunt"}
    p.far=true
  end
  g:flush()
  for _,p in ipairs(g.members) do p:report(101,p==leader and 1 or 0) end
  g:flush()
  local sent=g.sent
  for _,p in ipairs(g.members) do
    local members=p.qt.PartyMembers()
    local mine=p==leader and {{questID=101,title="Hunt"}} or log
    assert(p.qt.MeetingPoint(mine,members).spot==camp)
    p.qt.RouteQuests[101].camps[2]=npc
    assert(not p.qt.MeetingPoint(mine,members))
    p.qt.RouteQuests[101].camps[2]=nil
    assert(not p.qt.MeetingPoint({},members))
    p.db.partyMode="independent"
    assert(not p.qt.MeetingPoint(mine,members))
    p.db.partyMode="together"
    for _,m in ipairs(members) do m.near=nil end
    assert(not p.qt.MeetingPoint(mine,members))
  end
  assert(g.sent==sent)
  g.now=g.now+11
  leader:report(101,0); g:flush()
  for _,p in ipairs(g.members) do assert(p.qt.MeetingPoint(log,p.qt.PartyMembers()).spot==npc) end
  g.now=g.now+31
  assert(not leader.qt.MeetingPoint(log,leader.qt.PartyMembers()))
end

-- Everyone can choose the same quest even without any route broadcasts.
-- Each participant needs a current log. A route alone cannot stand in for it.
for size=2,5 do
  local g=party(size)
  local camp,npc={1429,41,42,"Camp"},{1429,45,46,"Town"}
  g:roster()
  for _,p in ipairs(g.members) do
    p:answer(true)
    p.far=true
    p.qt.RouteQuests[104]={title="Hunt",camps={camp},finish=npc}
    p.qt.lastQuests={{questID=104,title="Hunt",isComplete=p~=g.leader}}
  end
  g:flush()
  for _,p in ipairs(g.members) do p.qt.PartyTick() end
  g:flush()
  local before=g.sent
  for _,p in ipairs(g.members) do
    local qt=p.qt
    local members=qt.PartyMembers()
    local function point() return qt.MeetingPoint(qt.lastQuests,members,104) end
    assert(not qt.MeetingPoint(qt.lastQuests,members),"silently switched meeting quests")
    assert(point() and point().spot==camp and point().chosenID==104)
    qt.RouteQuests[104].camps[2]=npc
    assert(not point(),"ambiguous camp")
    qt.RouteQuests[104].camps[2]=nil
    p.db.hidden[104]=true
    assert(not point())
    p.db.hidden[104]=nil
    qt.lastQuests[1].isFailed=true
    assert(not point())
    qt.lastQuests[1].isFailed=nil
    p.db.partyMode="leader"
    assert(not point())
    p.db.partyMode="together"
    local first=members[1]
    first.log={}
    assert(not point(),"missing quest in a shared log")
    first.log,first.id,first.left=nil,104,1
    assert(not point(),"route report used in place of quest log")
    first.id,first.active=nil,nil
    assert(not point(),"expired participant ignored")
  end
  assert(g.sent==before)
  g.now=g.now+4
  g.leader.qt.lastQuests[1].isComplete=true
  g.leader.qt.PartyLogChanged()
  g.leader.qt.PartyTick(); g:flush()
  for _,p in ipairs(g.members) do
    local qt=p.qt
    assert(qt.MeetingPoint(qt.lastQuests,qt.PartyMembers(),104).spot==npc)
  end
  g.now=g.now+51
  assert(not g.leader.qt.MeetingPoint(g.leader.qt.lastQuests,g.leader.qt.PartyMembers(),104))
end

-- The suggestion never places a marker until the player asks. Check live
-- state again on click and remove only this temporary marker when regrouped.
do
  local g=party(2)
  local a,b=unpack(g.members)
  g:roster(); a:answer(true); b:answer(true); g:flush()
  local qt=b.qt
  local camp={1429,48,36,"Orchard"}
  qt.RouteQuests[101]={title="Pests",camps={camp},finish={1429,40,30,"Town"}}
  qt.lastQuests={{questID=101,title="Pests",objectives={{have=1,need=5}}}}
  local pin,cleared=nil,0
  qt.PinInfo=function() return pin end
  qt.ClearWaypoint=function() pin=nil; cleared=cleared+1 end
  qt.MapLocation=function(map,x,y,name)
    assert(map==1429 and x==0.48 and y==0.36 and name=="Orchard")
    return {uiMapId=map,x=x*100,y=y*100}
  end
  qt.SetWaypoint=function(loc,info) pin=info; return true end
  a:report(101,3); g:flush()
  a.far=true
  local sent=g.sent
  local rows=qt.PartyRows(qt.lastQuests)
  local meet=rows[2].data
  assert(meet.op=="meet" and not pin and #rows==2 and rows[1].folded)
  assert(table.concat(rows[2].tip," "):find("Player1%-West · Far"))
  qt.PartyLayoutChanged(true)
  assert(qt.PartyRows(qt.lastQuests)[2].data.op=="meet")
  b.db.partyMode="independent"
  assert(#qt.PartyRows(qt.lastQuests)==1)
  b.db.partyMode="together"
  b.combat=true; qt.PartyClick(meet); b.combat=false
  assert(not pin)
  a.far=false; qt.PartyClick(meet)
  assert(not pin and #qt.PartyRows(qt.lastQuests)==1,"stale meeting still visible or pinned")
  a.far=true; qt.PartyClick(meet)
  assert(pin and pin.meeting and pin.title:find("Orchard") and g.sent==sent)
  a.far=false; qt.RetryPartyHello()
  assert(not pin and cleared==1)
  pin={icon="objective"}
  g.now=g.now+4; qt.RetryPartyHello()
  assert(pin and cleared==1,"cleared an unrelated quest pin")
end

-- Pin an inspected quest instead of the leader's unrelated route. The real
-- compact and expanded row buttons must not change the plan or broadcast.
for _,compact in ipairs({false,true}) do
  local g=party(3)
  local a,b,c=unpack(g.members)
  g:roster()
  for _,p in ipairs(g.members) do p:answer(true) end
  g:flush()
  local qt,env=b.qt,b.env
  local camp,npc={1429,41,42,"Camp"},{1429,45,46,"Town"}
  qt.RouteQuests[101]={title="Leader",camps={npc}}
  qt.RouteQuests[104]={title="Hunt",camps={camp},finish=npc}
  for _,p in ipairs(g.members) do
    p.qt.lastQuests={{questID=101,title="Leader"},{questID=104,title="Hunt",isComplete=p~=c}}
    p.qt.PartyTick()
  end
  a:report(101,2); g:flush()
  c.far=true
  env.QuestTriageFrame:Show()
  env.QuestTriageDB.opts.compact=compact
  local hero={style="hero",text="Original",questID=101}
  qt.lastSpecs={hero}
  qt.Render=function() error("meeting pin replanned") end
  local sent,pin=g.sent,nil
  qt.PinInfo=function() return pin end
  qt.SetWaypoint=function(loc,info) pin=info; return true end
  qt.ClearWaypoint=function() pin=nil end
  qt.MapLocation=function(map,x,y,name) return {uiMapId=map,x=x*100,y=y*100,name=name} end
  local function button(op,id)
    for _,w in ipairs(env.buttons) do
      if w:IsShown() and w.kind=="party" and w.data.op==op and (not id or w.data.value==id) then return w end
    end
    error("missing meeting control "..op)
  end
  local function click(op,id) button(op,id):OnClick("LeftButton") end
  qt.PartyClick({op="fold",value=false})
  assert(button("meet").data.value.id==101)
  click("overview",1)
  assert(table.concat(button("inspect",104).tip," "):find("Meet at Camp"))
  click("inspect",104)
  local meet=button("meet").data
  assert(meet.value.chosenID==104 and not pin)
  c.far=false
  qt.PartyClick(meet)
  assert(not pin,"regrouped before click")
  c.far=true
  qt.RefreshPartyRows()
  click("meet")
  assert(pin.meeting.spot==camp and pin.meeting.chosenID==104)
  if compact then
    click("fold")
    assert(#qt.lastSpecs==3 and button("unmeet"))
    click("fold")
  end
  local clear=button("unmeet").data
  pin={icon="objective"}
  qt.PartyClick(clear)
  assert(pin and pin.icon=="objective","cleared a newer destination")
  click("meet")
  click("unmeet")
  assert(not pin)
  click("meet")
  g.now=g.now+4
  c.qt.lastQuests[2].isComplete=true
  c.qt.PartyLogChanged(); c.qt.PartyTick(); g:flush()
  qt.RetryPartyHello()
  assert(not pin,"kept obsolete objective pin")
  qt.PartyClick(meet)
  assert(not pin,"stale click silently moved to the hand-in")
  assert(button("meet").data.value.spot==npc)
  click("meet")
  assert(pin.meeting.ready)
  assert(qt.lastSpecs[1]==hero and not qt.partyPriority and g.sent==sent+1,"unexpected party traffic or route change")
  g.now=g.now+51
  qt.RetryPartyHello()
  assert(not pin,"expired logs kept a manual pin alive")
end

-- The Next card must intercept travel before a shared hand-in. Solo,
-- independent and out-of-range players must not be held.
do
  local g=party(2)
  local a,b=unpack(g.members)
  g:roster(); a:answer(true); b:answer(true); g:flush()
  local function plan(ready)
    local log={{questID=101,title="Wolves",isComplete=ready,objectives={{have=ready and 5 or 4,need=5}}}}
    local p={jobs={{id=101}},steps={{text="Fly to town",travel=true},
      {questID=101,icon=ready and "turnin" or "objective",text="Wolves"}}}
    a.qt.UpdatePartyPlan(p,log,a.qt.ReadTravel(at(0)))
    return p,a.qt.PartyRows(log,p)
  end
  b:report(101,2); g:flush()
  local p,rows=plan(true)
  assert(p.steps[1].key=="wait:101" and p.partyHint=="Then · Fly to town")
  assert(rows[1].folded and #rows==2 and rows[2].data.op=="skip")
  a.qt.PartyClick(rows[1].data)
  local _,expanded=plan(true)
  assert(not expanded[1].folded and #expanded>2 and expanded[2].data.op=="skip")
  a.qt.PartyClick(expanded[1].data)
  local _,compact=plan(true)
  assert(compact[1].right=="1/2 ready" and compact[2].data.op=="skip")
  assert(table.concat(compact[1].tip," "):find("2 remaining"))
  assert(rows[2].data.op=="skip")
  a.db.partyMode="independent"
  assert(not plan(true).partyHint and plan(true).steps[1].travel)
  a.db.partyMode="together"
  b.far=true
  assert(not plan(true).partyHint)
  b.far=false
  g.now=g.now+11
  b:report(101,0); g:flush()
  p,rows=plan(true)
  assert(p.steps[1].travel and p.partyHint=="Everyone is ready." and #rows==1)
  assert(rows[1].right=="2/2 ready")
  assert(plan(false).partyHint:find("1 left"))
  g.now=g.now+31
  assert(not plan(false).partyHint)
end

-- Entering combat removes the party controls even with fading disabled.
-- Repaint after combat restores the expanded view, without a planner call.
do
  local g=party(2)
  local a,b=unpack(g.members)
  g:roster(); a:answer(true); b:answer(true); g:flush()
  local qt,env=a.qt,a.env
  qt.lastQuests={{questID=101,title="Camp"}}
  b.qt.lastQuests=qt.lastQuests
  b.qt.PartyTick(); g:flush()
  env.QuestTriageFrame:Show()
  env.QuestTriageDB.opts.fadeInCombat=false
  qt.lastSpecs={{style="hero",text="Camp",questID=101}}
  qt.Render=function() error("combat forced fresh planning") end
  qt.PartyClick({op="fold",value=false})
  local count=qt.lastSpecs.partyCount
  assert(count>2)
  local sent=g.sent
  a.combat=true; a:event("PLAYER_REGEN_DISABLED")
  assert(#qt.lastSpecs==1 and not qt.lastSpecs.partyStart)
  a.combat=false; a:event("PLAYER_REGEN_ENABLED")
  qt.RefreshPartyRows()
  assert(qt.lastSpecs.partyCount==count and not qt.lastSpecs[2].folded and g.sent==sent)
end

-- The roster stays folded across detours. An ambiguous camp should lead
-- to a review, never an invented pin or an automatic priority change.
for _,compact in ipairs({false,true}) do
  local g=party(2)
  local a,b=unpack(g.members)
  g:roster(); a:answer(true); b:answer(true); g:flush()
  local qt,env=b.qt,b.env
  env.QuestTriageDB.opts.compact=compact
  local log={{questID=101,title="Here"},{questID=102,title="Grove"}}
  qt.lastQuests=log
  qt.RouteQuests[102]={title="Grove",camps={{1429,50,55,"North"},{1429,40,40,"South"}}}
  a.qt.lastQuests=log
  a.qt.PartyTick(); a:report(102,2); g:flush()
  a.far=true
  local sent=g.sent
  local function draw() return qt.PartyRows(log,nil,101) end
  local rows=draw()
  assert(#rows==2 and rows[1].folded and rows[2].text=="Leader · Grove")
  local review=rows[2].data
  qt.Render=function() error("review restarted planning") end
  qt.SetWaypoint=function() error("review created a pin") end
  a.far=false
  qt.PartyClick(review)
  assert(#draw()==1 and draw()[1].folded)
  a.far=true
  qt.PartyClick(draw()[2].data)
  rows=draw()
  assert(not rows[1].folded and rows[2].text:find("Grove") and not qt.partyPriority)
  qt.PartyClick(rows[1].data)
  b.db.partyMode="independent"
  assert(#draw()==1)
  b.db.partyMode="together"
  g.now=g.now+31
  assert(#draw()==1 and g.sent==sent,"expired detour or unexpected traffic")
end

-- Only a transition observed from incomplete to ready earns a recap entry.
-- The same display may be refreshed or disappear and return many times.
do
  local g=party(2)
  local a,b=unpack(g.members)
  g:roster(); a:answer(true); b:answer(true); g:flush()
  local qt=a.qt
  a.env.QuestTriageFrame:Show()
  qt.lastSpecs={{style="hero",text="Hand in",planned=true,questID=101}}
  qt.lastQuests={{questID=101,title="Hunt",isComplete=true,loc={name="Deputy"}}}
  local function show(ready)
    g.now=g.now+4
    b.qt.lastQuests={{questID=101,isComplete=ready}}
    b.qt.PartyLogChanged(); b.qt.PartyTick(); g:flush()
    qt.activePlan={jobs={{id=101}},steps={{questID=101,icon="turnin",text="Hand in Hunt"}}}
    qt.UpdatePartyPlan(qt.activePlan,qt.lastQuests,qt.ReadTravel(at(0)))
    qt.RefreshPartyRows()
  end
  show(true)
  assert(not qt.PartyRecap(),"counted initial state")
  show(false); show(true)
  assert(qt.lastSpecs[2].text=="Hand in together · Deputy" and not qt.lastSpecs[1].partyHint)
  assert(qt.PartyRecap()=="Quests ready together · 1")
  qt.RefreshPartyRows()
  g:roster(); show(false); show(true)
  qt.NotePartyHandIn(101,120)
  assert(qt.PartyRecap():find("120 quest XP") and qt.PartyRecap():find("Quests ready together · 1"))
end

-- The visible panel must respond to range, connectivity and expiry even
-- when no quest, roster or chat event arrives between panel ticks.
do
  local g=party(2)
  local a,b=unpack(g.members)
  g:roster(); a:answer(true); b:answer(true); g:flush()
  local qt=a.qt
  local log={{questID=101,title="Wolves",isComplete=true}}
  local function draw()
    local plan={jobs={{id=101}},steps={{icon="turnin",questID=101,text="Wolves"}}}
    qt.UpdatePartyPlan(plan,log,qt.ReadTravel(at(0)))
    local rows=qt.PartyRows(log,plan)
    local waiting=plan.steps[1].icon=="group"
    assert(waiting==(rows[2]~=nil and rows[2].data.op=="skip"),"card and panel disagree")
    return waiting
  end
  local online=true
  a.env.UnitIsConnected=function() return online end
  b.qt.lastQuests={{questID=101,objectives={{have=1,need=5}}}}
  b.qt.PartyTick(); g:flush()
  assert(draw())
  local sent=g.sent
  local function changed(waiting)
    assert(qt.PartyStateChanged(),"missed an unannounced party change")
    assert(draw()==waiting)
    assert(not qt.PartyStateChanged(),"unchanged status retriggered planning")
  end
  assert(not qt.PartyStateChanged())
  b.level=12; changed(true)
  assert(qt.PartyMembers()[1].level==12)
  b.level=13; changed(true)
  b.level="SECRET"; changed(true)
  for _,unknown in ipairs({0,-1,"?",false}) do
    b.level=unknown
    assert(not qt.PartyMembers()[1].level and not qt.PartyStateChanged(),"invalid level triggered planning")
  end
  b.level=14; changed(true)
  b.far=true; changed(false)
  b.far=false; changed(true)
  online=false; changed(false)
  online=true; changed(false)
  assert(g.sent==sent,"merely checking a connection should not send messages")
  b.qt.RequestPartySnapshot()
  b.qt.PartyTick(); g:flush()
  changed(true)
  sent=g.sent
  local range=a.env.UnitInRange
  a.env.UnitInRange=function() return true,false end
  changed(false)
  a.env.UnitInRange=function() return "SECRET",true end
  assert(not qt.PartyStateChanged(),"unknown range must stay unknown")
  a.env.UnitInRange=range
  changed(true)
  assert(g.sent==sent,"range checks sent party messages")
  g.now=g.now+49
  assert(not qt.PartyStateChanged())
  g.now=g.now+1
  changed(false)
  assert(a.qt.PartyMembers()[1].stale)
end

-- A quick disconnect invalidates guidance even within every cache lifetime.
-- This also works with the tracker closed and without a roster event.
do
  local g=party(2)
  local a,b=unpack(g.members)
  g:roster(); a:answer(true); b:answer(true); g:flush()
  g.leader=b
  local qt=a.qt
  a.db.shareHearth=true
  local online=true
  a.env.UnitIsConnected=function() return online end
  b.qt.lastQuests={{questID=101,objectives={{need=4,have=1}}}}
  b.qt.PartyTick(); b:report(101,3); g:flush()
  local function receive(msg) a:event("CHAT_MSG_ADDON","QTLevel1",msg,"PARTY","Player2-East") end
  receive("B:11:0")
  assert(qt.PartyCanHearth(11) and qt.PartyCanFly(25,77) and qt.PartyFocus()==101)
  receive("S:2:1:2:101=01/4;")
  online=false
  local sent=g.sent
  qt.lastQuests={{questID=101,isComplete=true}}
  qt.PartyTick()
  receive("S:2:2:2:102=1;")
  receive("Q:101:3")
  receive("B:11:0")
  assert(not qt.PartyMembers()[1].online and g.sent==sent)
  online=true
  qt.PartyTick()
  assert(not qt.PartyFocus() and not qt.PartyCanFly(25,77) and not qt.PartyCanHearth(11))
  receive("S:2:2:2:102=1;")
  receive("S:2:1:2:101=01/4;")
  assert(not qt.PartyMembers()[1].active and a:report(101,0).icon=="turnin")
  g:flush()
  sent=g.sent
  g.now=g.now+7
  a.locked=true; qt.PartyTick()
  assert(g.sent==sent)
  a.locked=false; qt.PartyTick()
  assert(g.queue[1] and g.queue[1].msg=="?","no recovery after connection returned")
  g.queue={}
  sent=g.sent
  for i=1,20 do g.now=g.now+1; qt.PartyTick() end
  assert(g.sent==sent,"a silent client started a request loop")
  receive("S:3:1:1:101=1;")
  assert(qt.PartyMembers()[1].log[101].ready and not qt.PartyFocus())
end

-- Reconnecting clients commonly ask for a resync on login. That request
-- must not let an older delayed page pass the sequence check early.
do
  local g=party(2)
  local a,b=unpack(g.members)
  g:roster(); a:answer(true); b:answer(true); g:flush()
  local function receive(msg)
    a:event("CHAT_MSG_ADDON","QTLevel1",msg,"PARTY","Player2-East")
  end
  receive("S:99999:1:1:101=15/5;")
  receive("S:0:1:2:101=04/5;")
  a.env.UnitIsConnected=function() return false end
  a.qt.PartyTick()
  a.env.UnitIsConnected=function() return true end
  receive("?")
  receive("S:99999:1:1:101=15/5;")
  receive("S:0:2:2:102=1;")
  assert(not a.qt.PartyMembers()[1].active,"reconnect revived old quest progress")
  receive("S:1:1:1:101=03/5;")
  assert(a.qt.PartyMembers()[1].log[101].left==2)
end

-- The first party request also covers receivers that noticed the same
-- reconnect a tick later. Neither a roster shuffle nor a secret flag is a logout.
do
  local g=party(4)
  local a,b,c,d=unpack(g.members)
  g:roster()
  for _,p in ipairs(g.members) do
    p:answer(true)
    p.qt.lastQuests={{questID=101,isComplete=true}}
  end
  g:flush()
  for _,p in ipairs(g.members) do p.qt.PartyTick() end
  g:flush()
  local online=true
  for _,p in ipairs({a,b,c}) do
    p.env.UnitIsConnected=function(unit)
      if unit=="party3" then return online end
      return true
    end
  end
  online="SECRET"
  assert(not a.qt.PartyMembers()[3].active)
  online=true
  assert(a.qt.PartyMembers()[3].log[101].ready)
  g.now=g.now+6
  online=false; g:roster()
  online=true
  a.qt.PartyTick()
  g.now=g.now+1
  b.qt.PartyTick(); c.qt.PartyTick()
  local requests=0
  for i=1,12 do
    g.now=g.now+1
    for _,p in ipairs({a,b,c}) do
      p.qt.PartyTick()
      for _,packet in ipairs(g.queue) do
        if packet.msg=="?" and packet.to==d then requests=requests+1 end
      end
      g:flush()
    end
  end
  assert(requests==1,"multiple requests for a single reconnect")
  d.qt.PartyTick(); g:flush()
  for _,p in ipairs({a,b,c}) do assert(p.qt.PartyMembers()[3].log[101].ready) end
end

-- Show who's offline even with no current quest. An online but silent peer
-- eventually offers a manual retry. Never send through a stale button.
for size=2,5 do
  local g=party(size)
  local a,b=unpack(g.members)
  local qt,env=a.qt,a.env
  g:roster()
  for _,p in ipairs(g.members) do p:answer(true) end
  g:flush()
  for _,p in ipairs(a.others) do
    p.qt.lastQuests={{questID=101,isComplete=true}}
    p.qt.PartyTick()
  end
  g:flush()
  local online=false
  env.UnitIsConnected=function(unit) return unit~="party1" or online end
  env.QuestTriageDB.opts.compact=size%2==0
  qt.lastQuests={{questID=101,title="Hunt",isComplete=true}}
  qt.lastSpecs={{style="hero",text="Hand in",questID=101}}
  env.QuestTriageFrame:Show()
  qt.Render=qt.RefreshPartyRows
  qt.RefreshPartyRows()
  local function scan()
    local member,request
    for _,row in ipairs(qt.lastSpecs) do
      if row.text=="Player2" then member=row end
      if row.data and row.data.op=="sync" then request=row.data end
    end
    return member,request
  end
  local h=qt.lastSpecs[2]
  assert(h.text=="Player2 · Offline" and h.tip[#h.tip]:find("Keep going"))
  if size==2 then assert(qt.PartyRows({})[1].text==h.text) end
  qt.PartyClick(h.data)
  local row,request=scan()
  assert(row.right=="Offline" and row.unavailable and not request)
  online=true
  assert(qt.PartyStateChanged())
  qt.RefreshPartyRows()
  row,request=scan()
  assert(row.right=="Syncing" and not request and not qt.PartyStateChanged())
  qt.PartyClick(qt.lastSpecs[2].data)
  h=qt.lastSpecs[2]
  assert(h.text=="Player2 · Syncing" and not h.tone and not h.allReady)
  g.now=g.now+10
  assert(qt.PartyStateChanged())
  qt.RefreshPartyRows()
  assert(qt.lastSpecs[2].text=="Player2 · Stale")
  qt.PartyClick(qt.lastSpecs[2].data)
  row,request=scan()
  assert(row.right=="Stale" and request)
  local sent=g.sent
  qt.PartyClick(request)
  qt.PartyClick(request)
  assert(g.sent==sent+1 and g.queue[1].msg=="?")
  assert(scan().right=="Syncing" and not select(2,scan()))
  g.queue={}
  g.now=g.now+10
  qt.RefreshPartyRows()
  assert(select(2,scan()),"silent retry never became available again")
  sent=g.sent
  online=false
  qt.PartyClick(request)
  assert(g.sent==sent and not select(2,scan()))
  online=true
  b.qt.RequestPartySnapshot(); b.qt.PartyTick(); g:flush()
  qt.RefreshPartyRows()
  row,request=scan()
  assert(row.right=="Ready" and not request and qt.lastSpecs[2].allReady)
  assert(not qt.PartyRecap(),"reconnection counted as quest progress")
end

-- Repeated focus can carry a changed list of affordable flights. Replan
-- only when the confirmation changes or expires, never for a heartbeat.
do
  local g=party(2)
  local a,b=unpack(g.members)
  g:roster(); a:answer(true); b:answer(true); g:flush()
  local qt=a.qt
  b.qt.lastQuests={{questID=101,isComplete=true}}
  b.qt.PartyTick()
  local function report(money,changed)
    b.money=money
    b:report(101,0); g:flush()
    if changed~=nil then assert(qt.PartyStateChanged()==changed,"flight change missed or repeated") end
    qt.PartyRows(b.qt.lastQuests)
    assert(qt.PartyCanFly(25,77)==(money>=50))
    assert(not qt.PartyStateChanged())
  end
  report(50)
  g.now=g.now+10; report(50,false)
  g.now=g.now+10; report(49,true)
  g.now=g.now+10; report(50,true)
  g.now=g.now+10
  b.qt.PartyTick(); g:flush()
  assert(not qt.PartyStateChanged(),"fresh copy of identical log changed the plan")
  g.now=g.now+20
  assert(qt.PartyStateChanged(),"focus expired while the full log was still fresh")
  qt.PartyRows(b.qt.lastQuests)
  assert(qt.PartyCanFly(25,77) and not qt.PartyStateChanged())
  g.now=g.now+16
  assert(qt.PartyStateChanged() and not qt.PartyCanFly(25,77),"expired confirmation still allowed a flight")
end

-- Equal rewards can imply very different completion times for the group.
do
  local g=party(3)
  local a,b,c=unpack(g.members)
  g:roster()
  for _,p in ipairs(g.members) do p:answer(true) end
  g:flush()
  local me={level=16}
  local log={{questID=101,title="North",xp=100,isComplete=true,loc=at(110)},
    {questID=102,title="South",xp=100,isComplete=true,loc=at(-100)}}
  local function pick()
    return a.qt.BuildPowerPlan(me,a.qt.Triage(log,me),{},at(0),{speed=7,edges={}})
  end
  local function send(p,left)
    p.qt.lastQuests={{questID=101,isComplete=left==0,objectives={{have=10-left,need=10}}}}
    p.qt.PartyLogChanged()
    p.qt.PartyTick()
    g:flush()
  end
  send(b,1); send(c,10)
  assert(pick().jobs[1].id==102,"include the slowest teammate")
  c.far=true
  local route=pick()
  assert(route.jobs[1].id==101 and route.groupXP==200 and route.xp==100)
  assert(math.abs(route.groupSeconds-route.seconds-7.5)<0.01)
  c.far=false
  g.now=g.now+4
  send(c,1)
  route=pick()
  assert(route.groupXP==300 and math.abs(route.groupSeconds-route.seconds-7.5)<0.01)
  a.db.partyMode="independent"
  assert(not pick().groupXP)
  a.qt.SetPartySharing(false)
  assert(pick().jobs[1].id==102 and not pick().groupXP)
end

-- One shared quest used to receive the entire party bonus, even with
-- several other nearby players still on different steps of the chain.
for size=2,5 do
  local g=party(size)
  local a,b=unpack(g.members)
  g:roster()
  for _,p in ipairs(g.members) do p:answer(true); p.level=16 end
  g:flush()
  local qt,me=a.qt,{level=16}
  local north={questID=101,title="Ridge",level=17,xp=100,loc=at(80),secondsLeft=40,objectives={{have=2,need=5}}}
  local south={questID=102,title="Grove",level=16,xp=100,loc=at(-90),secondsLeft=40,objectives={{have=2,need=5}}}
  qt.QuestFinisher=function(id) return at(id==101 and 100 or -110) end
  local function plan(log)
    return qt.BuildPowerPlan(me,qt.Triage(log,me),{},at(0),{speed=7,edges={}})
  end
  local function report(p,log)
    p.qt.lastQuests=log
    p.qt.PartyLogChanged(); p.qt.PartyTick(); g:flush()
  end
  local both={north,south}
  for _,p in ipairs(a.others) do report(p,both) end
  assert(plan(both).jobs[1].id==101)
  b.level=14
  local sent=g.sent
  local best=plan(both)
  assert(best.jobs[1].id==102,"prefer work inside the whole group's level range")
  local ridge=plan({north})
  local function bonus(trip) return trip.score*trip.groupSeconds/trip.xp-1 end
  assert(math.abs(bonus(ridge)-0.75*(size-2)/(size-1))<0.00001)
  assert(ridge.xp==100 and ridge.groupXP==size*100 and ridge.groupSeconds==ridge.seconds)
  local tip=table.concat(qt.PowerAction(ridge,me).tip," ")
  assert(tip:find("Mixed levels") and tip:find("100 XP for you") and not tip:find("Group XP assumes"))
  assert(tip:find((size-2).."/"..(size-1).." nearby teammates",1,true))
  local collapsed=qt.PartyRows(both,ridge)
  assert(table.concat(collapsed[1].tip," "):find("above the usual range for level 14"))
  qt.PartyClick({op="fold",value=false})
  local row=qt.PartyRows(both,ridge)[4]
  assert(row.tone=="amber" and row.text:find("Level 14") and row.right=="2/5")
  assert(table.concat(row.tip," "):find("Quest level 17"))
  qt.PartyClick({op="overview",value=1})
  local overview=qt.PartyRows(both,ridge)
  assert(table.concat(overview[4].tip," "):find("above the usual range"))
  qt.PartyClick({op="overview"})
  b.level="SECRET"
  assert(plan(both).jobs[1].id==101,"unavailable level treated as a blocker")
  b.level=15
  assert(plan(both).jobs[1].id==101,"level +2 should count")
  assert(g.sent==sent)
  b.level=14
  g.now=g.now+4
  report(b,{{questID=101,isComplete=true},south})
  assert(plan(both).jobs[1].id==101,"ready teammate was penalized for level")
  assert(qt.PartyRows(both,ridge)[4].tone=="mint")
  g.now=g.now+4
  report(b,{{questID=100},south})
  assert(plan(both).jobs[1].id==102,"prioritize work shared by more teammates")
  qt.RouteQuests[101]={title="Ridge",level=17,min=15,all={100}}
  qt.RouteQuests[100]={title="Trail"}
  local function detail() return table.concat(qt.PartyRows(both,ridge)[4].tip," ") end
  assert(detail():find("Requires level 15"))
  b.level=15
  assert(detail():find("Still on Trail"))
  qt.RouteQuests[100].title="Ridge"
  assert(detail():find("Still on #100"))
  qt.RouteQuests[101].all=nil
  qt.RouteQuests[101].any={100,103}
  assert(not detail():find("Still on"),"guessed the branch of a prerequisite")
  qt.RouteQuests[101],qt.RouteQuests[100],b.level=nil,nil,14
  b.far=true
  assert(plan(both).jobs[1].id==101,"distant player's missing quest reduced the bonus")
  b.far=false
  g.now=g.now+4
  report(b,{{questID=101,objectives={{have=0,need=5}}},south})
  local slow=plan({north})
  assert(slow.groupSeconds>slow.seconds and slow.seconds==ridge.seconds,"lost slower player's outstanding work")
  a.db.partyMode="independent"
  assert(plan(both).jobs[1].id==101 and not plan(both).groupXP)
  a.db.partyMode="together"
  g.now=g.now+51
  assert(not plan(both).groupXP,"expired logs affected the score")
end

-- A projected chain must only get the bonus on its shared part. Another
-- player's unrelated route is not evidence that they lack the parent.
do
  local g=party(3)
  local a,b,c=unpack(g.members)
  g:roster()
  for _,p in ipairs(g.members) do p:answer(true) end
  g:flush()
  local qt=a.qt
  qt.MapLocation=function(_,x) return at(x*1000) end
  a.env.C_QuestLog.IsQuestFlaggedCompleted=noop
  a.env.C_QuestLog.GetLogIndexForQuestID=noop
  a.env.C_QuestLog.GetQuestTagInfo=noop
  qt.RouteQuests[310]={title="Road",min=12,level=17,races=0,faction="H",xp=100,closedBy=311,
    giver={1,5,1,"Guide"},camps={},finish={1,7,1,"Scout"}}
  qt.RouteQuests[311]={title="Pass",min=12,level=17,races=0,faction="H",xp=300,all={310},
    giver={1,7,1,"Scout"},camps={},finish={1,8,1,"Guard"}}
  local me={level=16}
  local function score()
    local plan=qt.BuildPowerPlan(me,qt.Triage({},me),{{questID=310}},at(0),{speed=7,edges={}})
    assert(#plan.jobs==2 and plan.xp==400 and plan.groupXP==500)
    return plan.score*plan.seconds/plan.xp
  end
  b.level=14
  b.qt.lastQuests={{questID=310}}
  b.qt.PartyTick(); c:report(999,5); g:flush()
  assert(math.abs(score()-1)<0.00001)
  b.level=15
  assert(math.abs(score()-1.1875)<0.00001)
  c.qt.lastQuests={{questID=999}}
  c.qt.PartyTick(); g:flush()
  assert(math.abs(score()-1.09375)<0.00001)
end

-- Both quests are halfway done. North needs different targets per player,
-- while South lets everyone finish on the same targets in one pass.
for size=2,5 do
  local g=party(size)
  local a,b=unpack(g.members)
  g:roster()
  for _,p in ipairs(g.members) do p:answer(true) end
  g:flush()
  local me={level=16}
  local function hunt(id,wolves,boars,need)
    return {questID=id,title=id==101 and "North" or "South",level=16,xp=100,
      loc=at(id==101 and 100 or -110),secondsLeft=40,
      objectives={{text="Wolves",have=wolves,need=5},{text="Boars",have=boars,need=need or 5}}}
  end
  a.qt.QuestFinisher=function(id) return at(id==101 and 130 or -140) end
  local north,south=hunt(101,5,0),hunt(102,5,0)
  local function plan(log)
    return a.qt.BuildPowerPlan(me,a.qt.Triage(log,me),{},at(0),{speed=7,edges={}})
  end
  local solo=plan({north})
  local function send(p,q)
    p.qt.lastQuests={q,hunt(102,5,0)}
    p.qt.PartyLogChanged()
    p.qt.PartyTick()
    g:flush()
  end
  for _,p in ipairs(a.others) do send(p,hunt(101,0,5)) end
  local sent=g.sent
  local trip=plan({north})
  assert(trip.groupSeconds==solo.seconds+40,"count the two different targets once each")
  assert(trip.seconds==solo.seconds and trip.groupXP==100*size and trip.xp==100)
  assert(table.concat(a.qt.PowerAction(trip,me).tip," "):find("~40 sec",1,true))
  local best=plan({north,south})
  assert(not table.concat(a.qt.PowerAction(best,me).tip," "):find("remaining work",1,true))
  assert(best.jobs[1].id==102 and best.groupSeconds==best.seconds,"prefer overlapping work even in full parties")
  assert(g.sent==sent,"scoring sent a packet")
  for _,p in ipairs(a.others) do p.far=true end
  assert(not plan({north}).groupXP)
  b.far=false
  g.now=g.now+4
  send(b,hunt(101,3,2))
  trip=plan({north})
  assert(math.abs(trip.groupSeconds-trip.seconds-16)<0.01,"only two extra wolves")
  g.now=g.now+4
  send(b,hunt(101,0,6,6))
  trip=plan({north})
  assert(trip.groupSeconds==trip.seconds,"a mismatched final target invalidates the whole breakdown")
  g.now=g.now+51
  assert(not plan({north}).groupXP)
end

-- Existing users must consent to the larger payload. Check restricted delivery and retry.
do
  local g=party(2)
  local a,b=unpack(g.members)
  a.db.sharePlan,a.db.partyAsked=true,true
  a:load()
  assert(not a.db.sharePlan and not a.db.partyAsked)
  g:roster()
  a:answer(true); b:answer(true); g:flush()
  b.qt.lastQuests={{questID=101,title="Wolves",objectives={{need=5,have=2}}}}
  b.qt.PartyTick(); g:flush()
  assert(a.qt.PartyMembers()[1].log[101].left==3)
  local sent=g.sent
  b.env.C_ChatInfo.AreOutgoingAddonChatMessagesRestricted=function() return true end
  g.now=g.now+4
  b.qt.lastQuests[1].objectives[1].have=4
  b.qt.PartyLogChanged(); b.qt.PartyTick()
  assert(g.sent==sent)
  b.env.C_ChatInfo.AreOutgoingAddonChatMessagesRestricted=nil
  b.qt.PartyTick(); g:flush()
  assert(a.qt.PartyMembers()[1].log[101].left==1)
  a.qt.RouteQuests[102]={title="Gnolls",min=8,all={101}}
  a.env.UnitLevel=function() return 16 end
  a.env.C_QuestLog.GetLogIndexForQuestID=noop
  a.env.C_QuestLog.IsQuestFlaggedCompleted=noop
  a.qt.RouteQuests[101]={title="Wolves"}
  g.leader=b
  b:report(102,2); g:flush()
  local rows=a.qt.PartyRows({},nil)
  assert(rows[2].text=="First finish Wolves")
  b.qt.SetPartySharing(false); g:flush()
  assert(not a.qt.PartyRows({},nil))
end
-- A withdrawal can overtake a snapshot and the associated route. Neither
-- should recreate a participant or restart broadcasts to an empty party.
do
  local g=party(2)
  local a,b=unpack(g.members)
  g:roster()
  a:answer(true); b:answer(true); g:flush()
  a.qt.lastQuests={{questID=202}}
  b.qt.lastQuests={{questID=101,objectives={{need=8,have=5}}}}
  b.qt.PartyTick()
  b:report(101,3)
  b.qt.SetPartySharing(false)
  local exit=table.remove(g.queue)
  assert(exit.msg=="X" and #g.queue>=2)
  table.insert(g.queue,1,exit)
  g:flush()
  local member=a.qt.PartyMembers()[1]
  assert(not member.active and not a.qt.HasPartyPeer(),"late reports revived a withdrawn player")
  local sent=g.sent
  a.qt.PartyTick()
  assert(g.sent==sent and a:report(101,0).icon=="turnin" and g.sent==sent)

  -- Opting back in during chat lockdown waits for the channel to reopen.
  b.locked=true
  b.qt.SetPartySharing(true)
  b.qt.PartyTick()
  assert(g.sent==sent)
  b.locked=false
  b.qt.PartyTick(); g:flush()
  b.qt.PartyTick(); g:flush()
  assert(a.qt.HasPartyPeer() and a.qt.PartyMembers()[1].log[101].left==3)
  assert(a:report(101,0).key=="wait:101")

  -- The receiver may instead be in combat when the partner rejoins.
  a.combat=true
  b.qt.SetPartySharing(false); g:flush()
  b.qt.SetPartySharing(true); g:flush()
  assert(not a.qt.HasPartyPeer())
  a.combat=false
  g.now=g.now+6
  a.qt.PartyTick(); g:flush()
  b.qt.PartyTick(); g:flush()
  assert(a.qt.PartyMembers()[1].log[101].left==3)
end
-- Coordinated hearthstones require explicit opt-in and recent positive confirmations.
do
  local g=party(3)
  local a,b,c=unpack(g.members)
  g.now=0
  g:roster()
  for _,p in ipairs(g.members) do
    p:answer(true)
    p.home="Lake"
    p.cooldown=0
    p.env.GetBindLocation=function() return p.home end
    p.env.C_Container.GetItemCooldown=function() return 0,p.cooldown,1 end
    p.env.C_Item={GetItemCount=function() return 1 end}
    p.qt.BindPlaces={{{"Lake"},1,10,10,12,123},{{"Hill"},1,20,20,13,456}}
    p.qt.RouteInns={}
    p.qt.MapLocation=function(_,x) return at(x) end
    p.qt.lastQuests={{questID=100,title="Wolves"}}
  end
  g:flush()
  local function tick()
    for _,p in ipairs(g.members) do p.qt.PartyTick() end
    g:flush()
  end
  local function route()
    for _,edge in ipairs(a.qt.ReadTravel(at(0)).edges) do
      if edge.once=="hearth" then return true end
    end
  end
  tick()
  assert(not route() and not a.qt.PartyMembers()[1].inn)
  a.db.shareHearth,b.db.shareHearth=true,true
  tick()
  assert(not route(),"an unknown member cannot confirm a shared hearth")
  c.db.shareHearth=true
  c.cooldown=8
  tick()
  assert(not route())
  local rows=a.qt.PartyRows(a.qt.lastQuests)
  local countdown=false
  for _,r in ipairs(rows) do if r.right=="0:08" then countdown=true end end
  assert(countdown and #rows==2 and rows[1].folded)
  g.now=9
  assert(not route(),"must not guess readiness when a countdown expires")
  tick()
  assert(route())
  c.home="Hill"; g.now=13; tick()
  assert(not route(),"different binds")
  c.home="Lake"; g.now=17; tick()
  assert(route())
  c.db.shareHearth=false; g.now=21; tick()
  assert(not route())
  c.db.shareHearth=true; g.now=25; tick()
  assert(route())
  g.now=46
  b:report(100,1); c:report(100,1); g:flush()
  g.now=51
  assert(not route(),"confirmation expired")
  a.db.partyMode="independent"
  assert(route(),"independent mode retains solo travel")
end

-- Work back through both mandatory and alternative chains, without forcing a detour.
do
  local g=party(2)
  local a,b=unpack(g.members)
  g:roster(); a:answer(true); b:answer(true); g:flush()
  local qt=b.qt
  local function quest(id,all,any)
    qt.RouteQuests[id]={title="Q"..id,all=all,any=any,level=16,min=12,faction="H",races=0}
  end
  quest(201,{202}); quest(202,nil,{101,102})
  local jobs={{id=101,steps={{loc=at(200)}}},{id=102,steps={{loc=at(500)}}}}
  local completed={}
  local function done(id) return completed[id] end
  local function choose() return qt.CatchUpJob(201,jobs,at(0),16,2,"H",done) end
  assert(choose()==jobs[1])
  completed[102]=true
  assert(not choose(),"alternative already satisfied")
  completed[102]=nil
  qt.RouteQuests[202].all={201}
  assert(choose()==jobs[1])
  qt.RouteQuests[202].all=nil
  b.db.hidden[202]=true
  assert(not choose())
  b.db.hidden[202]=nil
  qt.RouteQuests[201].faction="A"
  assert(not choose())
  qt.RouteQuests[201].faction="H"
  b.env.C_QuestLog.IsQuestFlaggedCompleted=done
  b.env.C_QuestLog.GetLogIndexForQuestID=noop
  b.env.UnitLevel=function() return 16 end
  a:report(201,3); g:flush()
  local me={level=16}
  local log={{questID=101,title="Catch up",xp=100,isComplete=true,loc=at(200)},
    {questID=103,title="Local",xp=500,isComplete=true,loc=at(10)}}
  local function plan()
    local travel=qt.ReadTravel(at(0))
    local route=qt.BuildPowerPlan(me,qt.Triage(log,me),{},at(0),travel)
    qt.UpdatePartyPlan(route,log,travel)
    return route
  end
  assert(plan().jobs[1].id==103)
  local rows=qt.PartyRows(log)
  assert(rows[2].data.op=="catch")
  qt.Render=noop
  qt.PartyClick(rows[2].data)
  assert(plan().jobs[1].id==101)
  qt.PartyClick(qt.PartyRows(log)[2].data)
  assert(plan().jobs[1].id==103)
  g.now=g.now+31
  assert(plan().jobs[1].id==103 and not qt.catchUp)
end
-- Delayed messages must not revive old progress, even across sequence wrap.
do
  local g=party(2)
  local a,b=unpack(g.members)
  g:roster()
  a:answer(true); b:answer(true); g:flush()
  local function receive(s)
    a:event("CHAT_MSG_ADDON","QTLevel1","S:"..s,"PARTY","Player2-East")
  end
  local function log() return a.qt.PartyMembers()[1].log end
  receive("99999:1:1:101=01/5;")
  receive("0:2:2:102=02/5;")
  receive("99999:1:1:101=01/5;")
  receive("0:1:2:101=15/5;")
  assert(log()[101].ready and log()[102],"older progress displaced a newer batch")
  receive("99999:1:1:101=01/5;")
  assert(log()[101].ready,"delayed progress replaced a completed update")
  receive("3:1:1:101=06/5;")
  receive("1:1:1:101=03/5;")
  assert(log()[101].left==2,"invalid data advanced the sequence")
  g.now=g.now+40
  receive("1:1:1:101=03/5;")
  g.now=g.now+11
  assert(not log(),"replay kept an expired snapshot alive")
  receive("2:1:1:101=03/5;")
  assert(log()[101].left==2)
end

-- Expiry removes influence, never the ordering guard. A late snapshot
-- must not hold the player at a hand-in again. An older build can still
-- restart its sequence after expiry by explicitly asking to resync.
do
  local g=party(2)
  local a,b=unpack(g.members)
  g:roster(); a:answer(true); b:answer(true); g:flush()
  local function deliver(msg)
    a:event("CHAT_MSG_ADDON","QTLevel1",msg,"PARTY","Player2-East")
  end
  deliver("S:20:1:1:101=15/5;")
  g.now=g.now+51
  deliver("S:19:1:1:101=02/5;")
  assert(not a.qt.PartyMembers()[1].log,"expired quest data revived from an older report")
  assert(a:report(101,0).icon=="turnin")
  deliver("?")
  deliver("S:1:1:1:101=03/5;")
  assert(a.qt.PartyMembers()[1].log[101].left==2)
  assert(a:report(101,0).key=="wait:101")
end

-- An invalid first page cannot displace the valid batch being assembled.
do
  local g=party(2)
  local a,b=unpack(g.members)
  g:roster(); a:answer(true); b:answer(true); g:flush()
  local function deliver(page)
    a:event("CHAT_MSG_ADDON","QTLevel1","S:"..page,"PARTY","Player2-East")
  end
  deliver("4:1:1:101=02/5;")
  deliver("5:2:2:102=12/2;")
  deliver("99:1:2:101=09/5;")
  deliver("5:1:2:101=15/5;")
  local log=a.qt.PartyMembers()[1].log
  assert(log[101].ready and log[102].ready,"bad page stalled a valid update")
  deliver("6:1:2:101=01/5;")
  deliver("6:2:2:101=02/5;")
  assert(a.qt.PartyMembers()[1].log==log,"duplicate quest IDs replaced a valid report")
end

-- Explicit party priority uses the same eligible trips as the normal
-- search. A member other than the leader can supply the shared quest.
do
  local g=party(3)
  local a,b,c=unpack(g.members)
  g:roster()
  for _,p in ipairs(g.members) do p:answer(true) end
  g:flush()
  local qt=b.qt
  local me={level=16,xp=980,xpMax=1000}
  local log={{questID=101,title="Shared",xp=100,isComplete=true,loc=at(500)},
             {questID=102,title="Local",xp=500,isComplete=true,loc=at(10)},
             {questID=103,title="Across the sea",xp=500,isComplete=true,loc={inst=2,wx=1,wy=1}}}
  local function choose()
    local travel=qt.ReadTravel(at(0))
    local route=qt.BuildPowerPlan(me,qt.Triage(log,me),{},at(0),travel)
    qt.UpdatePartyPlan(route,log,travel)
    return route
  end
  local function send()
    c.qt.lastQuests={{questID=101,isComplete=true},{questID=103,isComplete=true}}
    c.qt.PartyLogChanged(); c.qt.PartyTick(); g:flush()
  end
  send()
  assert(choose().jobs[1].id==102)
  local sent=g.sent
  assert(qt.partyChoices[101] and not qt.partyChoices[102] and not qt.partyChoices[103])
  assert(not qt.SetPartyPriority(102) and not qt.SetPartyPriority(103))
  assert(qt.SetPartyPriority(101))
  local picked=choose()
  assert(picked.jobs[1].id==101 and picked.xp==100 and picked.partyPriority==101)
  assert(g.sent==sent,"local priority bypassed the normal report throttle")
  qt.SetPartyPriority(nil)
  assert(choose().jobs[1].id==102)
  assert(qt.SetPartyPriority(101))
  b.db.partyMode="independent"
  assert(choose().jobs[1].id==102 and not qt.partyPriority and not qt.partyChoices)
  b.db.partyMode="together"
  choose()
  assert(qt.SetPartyPriority(101))
  g.now=g.now+51
  assert(choose().jobs[1].id==102 and not qt.partyPriority,"expired party priority held the route")
  send(); choose()
  assert(qt.SetPartyPriority(101))
  qt.NotePartyHandIn(101,100)
  assert(not qt.partyPriority)
  choose()
  c.qt.SetPartySharing(false); g:flush()
  assert(not qt.SetPartyPriority(101),"used a withdrawn teammate's old menu")
end

-- Inspect another player's live offer, choose the pickup and follow it
-- through acceptance. Use the panel's real buttons and the regular planner.
for size=2,5 do
  local g=party(size)
  local a,b=unpack(g.members)
  g:roster()
  for _,p in ipairs(g.members) do p:answer(true) end
  g:flush()
  local qt=a.qt
  local me={level=16}
  local log={{questID=101,title="Local",xp=500,isComplete=true,loc=at(10)}}
  local offer={questID=110,title="Old Mine",level=16,xp=150,giver=at(600),camps={at(650)},finish=at(700)}
  offer.giver.yards=600
  local offers={offer}
  qt.PickupItinerary=noop
  qt.QuestFinisher=function() return offer.finish end
  b.level=13
  b.qt.lastQuests={{questID=110,objectives={{have=4,need=8}}},{questID=120}}
  b.qt.PartyTick(); b:report(110,4); g:flush()
  a.env.QuestTriageFrame:Show()
  a.env.QuestTriageDB.opts.compact=false
  qt.lastQuests=log
  qt.lastSpecs={{style="hero",text="Next",planned=true}}
  local plans=0
  qt.Render=function()
    plans=plans+1
    local travel=qt.ReadTravel(at(0))
    local route=qt.BuildPowerPlan(me,qt.Triage(log,me),offers,at(0),travel)
    qt.UpdatePartyPlan(route,log,travel)
    qt.activePlan=route
    qt.RefreshPartyRows()
  end
  local function row(op,id)
    for _,r in ipairs(qt.lastSpecs) do
      if r.data and r.data.op==op and (not id or r.data.value==id) then return r end
    end
  end
  local function click(op,id)
    for _,button in ipairs(a.env.buttons) do
      if button:IsShown() and button.kind=="party" and button.data.op==op
          and (not id or button.data.value==id) then
        button:OnClick("LeftButton")
        return
      end
    end
    error("missing party action "..op)
  end
  qt.Render()
  assert(qt.activePlan.jobs[1].id==101)
  local sent=g.sent
  if not row("overview") then click("fold") end
  click("overview",1)
  local other=row("inspect",110)
  assert(other and other.text=="Old Mine" and table.concat(other.tip," "):find("Current route"))
  assert(table.concat(other.tip," "):find("above the usual range for level 13"))
  assert(not row("inspect",120),"offered a route without a local trip")
  click("inspect",110)
  assert(row("priority").text=="Route to pickup" and row("priority").right:find("min"))
  click("overview",1)
  click("inspect",110)
  assert(plans==1 and not qt.partyPriority,"inspecting changed the plan")
  click("priority")
  assert(qt.activePlan.steps[1].key=="pickq:110" and row("resume"))
  assert(qt.activePlan.jobs[1].partyFit==0,"manual choice bypassed the difficulty check")
  if qt.lastSpecs[2].folded then click("fold") end
  assert(qt.lastSpecs[4].text=="Old Mine" and qt.lastSpecs[6].right=="4/8","displayed an unrelated quest during pickup")
  assert(qt.lastSpecs[6].tone=="amber")
  b.level=14
  assert(#log==1 and g.sent==sent)
  a.env.QuestTriageDB.opts.compact=true
  qt.PartyLayoutChanged(true)
  qt.RefreshPartyRows()
  assert(qt.lastSpecs.partyCount==2 and row("resume"))
  offers={}
  log[2]={questID=110,title=offer.title,level=16,loc=at(650),xp=150,objectives={{have=2,need=8}}}
  qt.Render()
  assert(qt.activePlan.steps[1].key=="do:110" and not qt.partyPriority.pickup)
  assert(qt.activePlan.jobs[1].partyFit==1)
  click("resume")
  assert(qt.activePlan.jobs[1].id==101 and not qt.partyPriority)
  click("fold")
  click("overview",1); click("inspect",110)
  assert(row("priority").text=="Prioritize this quest")
  click("priority")
  log[2].isComplete=true
  qt.Render()
  assert(qt.activePlan.steps[1].key=="wait:110" and row("skip"),"priority skipped party help")
  table.remove(log)
  offers={offer}
  qt.Render()
  assert(not qt.partyPriority and qt.activePlan.jobs[1].id==101,"retook an abandoned priority")
  assert(qt.SetPartyPriority(110))
  a.env.C_QuestLog.IsQuestFlaggedCompleted=function(id) return id==110 end
  qt.Render()
  assert(not qt.partyPriority and not qt.SetPartyPriority(110),"stale offer survived hand-in")
  a.env.C_QuestLog.IsQuestFlaggedCompleted=noop
  a.env.C_QuestLog.GetNumQuestLogEntries=function() return 40,40 end
  assert(not qt.SetPartyPriority(110),"stale button ignored a full quest log")
  qt.Render()
  assert(not qt.SetPartyPriority(110),"full log offered a pickup")
end

-- A non-leader is two quests ahead. Reuse priced singles for inspection,
-- then follow the chosen prerequisite through to the shared quest.
do
  local g=party(3)
  local leader,a,b=unpack(g.members)
  g:roster()
  for _,p in ipairs(g.members) do p:answer(true) end
  g:flush()
  local qt,api=a.qt,a.env.C_QuestLog
  local me={level=16,xp=980,xpMax=1000}
  local finished={}
  api.IsQuestFlaggedCompleted=function(id) return finished[id] or false end
  api.GetLogIndexForQuestID=noop
  api.GetQuestTagInfo=noop
  a.env.UnitLevel=function() return me.level end
  qt.RouteQuests[210]={title="The Pass",level=16,min=12,races=0,faction="H",all={209},
    giver={1,1,1,"Guide"},finish={1,3,1,"Guard"},camps={},xp=150}
  qt.RouteQuests[209]={title="The Key",level=16,min=12,races=0,faction="H",any={201,202,203},
    giver={1,1,1,"Smith"},finish={1,2,1,"Guide"},camps={},xp=120}
  qt.MapLocation=function(_,x) return at(10000*x) end
  qt.QuestFinisher=function() return at(1600) end
  local log={
    {questID=200,title="Local",xp=500,isComplete=true,loc=at(5)},
    {questID=201,title="Slow",level=16,xp=90,loc=at(8),secondsLeft=250},
    {questID=202,title="Fast",xp=80,isComplete=true,loc=at(175)},
    {questID=203,title="Unreachable",xp=200,isComplete=true,loc={inst=2,wx=1,wy=0}},
  }
  local offers={}
  local function plan()
    local travel=qt.ReadTravel(at(0))
    local route=qt.BuildPowerPlan(me,qt.Triage(log,me),offers,at(0),travel)
    qt.UpdatePartyPlan(route,log,travel)
    return route
  end
  local function review() return qt.PartyChoice(210,qt.PartyMembers()) end
  b.qt.lastQuests={{questID=210,isComplete=true}}
  b.qt.PartyTick(); g:flush()
  assert(plan().jobs[1].id==200)
  local sent=g.sent
  local choice=review()
  assert(choice and choice.step and choice.step.id==202,"choose the fastest reachable prerequisite")
  assert(choice.step.xp==80 and choice.step.seconds<60 and not qt.partyPriority)
  local function button(rows,op,id)
    for _,r in ipairs(rows) do
      if r.data and r.data.op==op and (not id or r.data.value==id) then return r end
    end
  end
  qt.PartyClick({op="fold",value=false})
  qt.PartyClick({op="overview",value=1})
  local target
  for i=1,2 do
    local rows=qt.PartyRows(log)
    target=button(rows,"inspect",210)
    if target then break end
    qt.PartyClick(button(rows,"overview",2).data)
  end
  assert(target and table.concat(target.tip," "):find("First finish Fast"),"no review for a teammate's chain")
  qt.PartyClick(target.data)
  local rows=qt.PartyRows(log)
  local start=button(rows,"priority",210)
  assert(start and start.text=="Start catch-up" and start.right=="~1 min")
  assert(table.concat(start.tip," "):find("80 quest XP") and rows[3].text=="First finish Fast")
  assert(not qt.partyPriority and g.sent==sent)
  a.db.hidden[202]=true
  qt.PartyClick(start.data)
  assert(not qt.partyPriority,"a stale click silently chose another prerequisite")
  assert(review().step.id==201)
  a.db.deferred[201]=true
  assert(not review(),"do not route to an unreachable, hidden or deferred step")
  a.db.hidden[202],a.db.deferred[201]=nil,nil
  local route
  qt.Render=function() route=plan() end
  qt.PartyClick(start.data)
  assert(route.partyPriority==210 and route.jobs[1].id==202 and route.xp==80)
  assert(qt.partyPriority.step.id==202 and g.sent==sent)
  qt.PartyClick({op="fold",value=true})
  rows=qt.PartyRows(log,route)
  assert(#rows==2 and button(rows,"resume").tip[2]=="First finish Fast")
  qt.PartyClick(button(rows,"resume").data)
  assert(not qt.partyPriority and route.jobs[1].id==200)
  assert(qt.SetPartyPriority(210))
  local removed=table.remove(log,3)
  assert(plan().jobs[1].id==200 and not qt.partyPriority,"abandoning a step started a different branch")
  table.insert(log,3,removed)
  plan()
  assert(qt.SetPartyPriority(210))
  g.now=g.now+51
  assert(plan().jobs[1].id==200 and not qt.partyPriority,"stale teammate kept a chain active")
  b.qt.PartyTick(); g:flush()
  plan()
  assert(qt.SetPartyPriority(210))
  plan()
  finished[202]=true
  table.remove(log,3)
  qt.NotePartyHandIn(202,80)
  offers={{questID=209}}
  route=plan()
  assert(route.steps[1].key=="pickq:209" and qt.partyPriority.step.id==209)
  finished[209]=true
  offers={{questID=210}}
  route=plan()
  assert(route.steps[1].key=="pickq:210" and not qt.partyPriority.step)
  finished[210]=true
  offers={}
  assert(plan().jobs[1].id==200 and not qt.partyPriority)
end

-- Real chains can reuse the same title at every stage. The overview and
-- the preview must distinguish the player's step from the teammate's.
do
  local catalog={}
  assert(loadfile("RouteCatalog.lua"))("QuestTriage",catalog)
  for _,case in ipairs({
    {456,457,2,4,"Alliance"}, {458,459,2,4,"Alliance"},
    {12,14,15,1,"Alliance"}, {790,804,5,2,"Horde"}, {788,789,2,2,"Horde"},
  }) do
    local from,target,level,race,faction=unpack(case)
    local g=party(2)
    local a,b=unpack(g.members)
    g:roster(); a:answer(true); b:answer(true); g:flush()
    local qt=a.qt
    qt.RouteQuests=catalog.RouteQuests
    qt.MapLocation=function(_,x) return at(x*1000) end
    a.env.UnitLevel=function() return level end
    a.env.UnitFactionGroup=function() return faction end
    a.env.UnitRace=function() return "Player","Player",race end
    a.env.C_QuestLog.GetLogIndexForQuestID=function(id) if id==from then return 1 end end
    a.env.C_QuestLog.IsQuestFlaggedCompleted=function() return false end
    local current=qt.RouteQuests[from]
    local log={{questID=from,title=current.title,level=current.level,xp=current.xp,isComplete=true,loc=at(200)}}
    b.qt.lastQuests={{questID=target}}
    b.qt.PartyTick(); g:flush()
    local me={level=level}
    local travel=qt.ReadTravel(at(0))
    local plan=qt.BuildPowerPlan(me,qt.Triage(log,me),{},at(0),travel)
    qt.UpdatePartyPlan(plan,log,travel)
    local choice=qt.PartyChoice(target,qt.PartyMembers())
    assert(choice and choice.step.id==from,"missing catalog prerequisite for "..target)
    qt.PartyClick({op="fold",value=false})
    qt.PartyClick({op="overview",value=1})
    local rows=qt.PartyRows(log,plan)
    assert(rows[3].text~=rows[4].text,"ambiguous party quest names")
    qt.PartyClick(rows[4].data)
    rows=qt.PartyRows(log,plan)
    if current.title==qt.RouteQuests[target].title then
      assert(rows[2].text:find("#"..target) and rows[3].text:find("#"..from))
    else
      assert(rows[2].text==qt.RouteQuests[target].title and not rows[3].text:find("#"))
    end
  end
end

-- The sender continues its sequence across /reload, including rollover.
do
  local g=party(2)
  local a,b=unpack(g.members)
  g:roster()
  a:answer(true); b:answer(true); g:flush()
  b.db.partySequence=99998
  for i=1,3 do
    if i>1 then b:load(); b.qt.ResyncParty(); g:flush() end
    b.qt.lastQuests={{questID=101,objectives={{have=i,need=5}}}}
    b.qt.PartyTick()
    assert(g.queue[1].msg:match("^S:"..((99998+i)%100000)..":"))
    g:flush()
    assert(a.qt.PartyMembers()[1].log[101].have==i)
    g.now=g.now+6
  end
end
-- Reload while the panel is hidden. The old peers already know the sender,
-- so discovery alone used to leave the reloaded client waiting for a heartbeat.
do
  local g=party(2)
  local a,b=unpack(g.members)
  g:roster()
  a:answer(true); b:answer(true); g:flush()
  local function tick()
    for _,p in ipairs(g.members) do
      p.qt.lastQuests={{questID=101,isComplete=true}}
      p.qt.PartyTick()
    end
    g:flush()
  end
  tick()
  for _,p in ipairs(g.members) do
    g.now=g.now+7
    p:load()
    p.locked=true
    local sent=g.sent
    p:event("PLAYER_ENTERING_WORLD",false,true)
    tick()
    assert(g.sent==sent)
    p.locked=false
    p.qt.PartyTick(); g:flush()
    tick()
    for _,other in ipairs(g.members) do
      assert(other.qt.HasPartyPeer() and other.qt.PartyMembers()[1].log[101].ready,"reload stalled sync")
      assert(other.prompts==1,"reload repeated consent")
    end
  end
end

-- Discovery succeeded, but both opt-in requests were lost. Retry once,
-- never send a log until another player has actually confirmed sharing.
for _,accept in ipairs({true,false}) do
  local g=party(2)
  local a,b=unpack(g.members)
  g:roster(); a:answer(true); b:answer(accept)
  g.queue={}
  a.qt.lastQuests={{questID=101,isComplete=true}}
  b.qt.lastQuests={{questID=102,isComplete=true}}
  local sent=g.sent
  g.now=g.now+6
  a.qt.PartyTick()
  assert(g.sent==sent+1 and g.queue[1].msg=="?","lost opt-in handshake stalled the party")
  g:flush()
  b.qt.PartyTick(); g:flush()
  sent=g.sent
  g.now=g.now+11
  a.qt.PartyTick(); g:flush()
  if accept then
    assert(a.qt.PartyMembers()[1].log[102].ready and b.qt.PartyMembers()[1].log[101].ready)
  else
    assert(g.sent==sent and not a.qt.HasPartyPeer() and not b.db.sharePlan and b.prompts==1)
  end
end

-- Losing the entire initial log leaves no partial batch. After the
-- handshake allow one request per silent peer, with no retry loop.
for size=2,5 do
  local g=party(size)
  local a,b=unpack(g.members)
  g:roster()
  for i,p in ipairs(g.members) do
    p:answer(true)
    p.qt.lastQuests={{questID=100+i,isComplete=true}}
  end
  g:flush()
  for _,p in ipairs(g.members) do p.qt.PartyTick() end
  for i=#g.queue,1,-1 do
    if g.queue[i].to==a and g.queue[i].sender=="Player2-East" then table.remove(g.queue,i) end
  end
  g:flush()
  assert(not a.qt.PartyMembers()[1].active)
  local sent=g.sent
  g.now=g.now+4
  a.qt.PartyTick()
  assert(g.sent==sent)
  g.now=g.now+5
  a.locked=true
  a.qt.PartyTick()
  assert(g.sent==sent)
  a.locked=false
  a.qt.PartyTick()
  assert(g.sent==sent+2 and g.queue[1].msg=="?" and g.queue[size].msg:match("^S:"),"missing first report did not recover")
  if size==2 then
    g.queue={}
    g.now=g.now+1; a.qt.PartyTick()
    sent=g.sent
    g.now=g.now+20; a.qt.PartyTick()
    assert(g.sent==sent,"silent peer caused repeated requests")
  else
    g:flush()
    for _,p in ipairs(g.members) do p.qt.PartyTick(); g:flush() end
    assert(a.qt.PartyMembers()[1].log[102].ready)
    sent=g.sent
    g.now=g.now+20
    for _,p in ipairs(g.members) do p.qt.PartyTick(); g:flush() end
    assert(g.sent==sent,"one lost report started a resync loop")
  end
end

-- All four receivers lose the last page. Keep the prior log until the
-- replacement completes. A request from one member covers the whole party.
do
  local g=party(5)
  local a,b=unpack(g.members)
  g:roster()
  for _,p in ipairs(g.members) do p:answer(true) end
  g:flush()
  a.qt.lastQuests={{questID=101}}
  a.qt.PartyTick(); g:flush()
  for i=1,25 do a.qt.lastQuests[i]={questID=i+100,objectives={{have=4,need=4}},isComplete=true} end
  g.now=g.now+4
  a.qt.PartyLogChanged()
  a.qt.PartyTick(); g:flush()
  assert(a.qt.ProgressPending())
  g.now=g.now+1
  a.qt.PartyTick()
  assert(not a.qt.ProgressPending())
  g.queue={}
  local sent=g.sent
  for _,p in ipairs(a.others) do
    p.qt.PartyTick()
    assert(not p.qt.PartyMembers()[1].log[101].ready)
  end
  assert(g.sent==sent,"requested a retry while pages were in flight")
  g.now=g.now+7
  b.combat=true
  b.qt.PartyTick()
  assert(g.sent==sent)
  b.combat=false
  for _,p in ipairs(a.others) do
    p.qt.PartyTick()
    if p==b then assert(g.queue[1] and g.queue[1].msg=="?","no recovery request") end
    g:flush()
  end
  assert(g.sent==sent+5,"duplicate requests for one lost page")
  for i=1,2 do g.now=g.now+1; a.qt.PartyTick(); g:flush() end
  for _,p in ipairs(a.others) do assert(p.qt.PartyMembers()[1].log[125].ready) end
  sent=g.sent
  g.now=g.now+18
  for _,p in ipairs(g.members) do p.qt.PartyTick(); g:flush() end
  assert(g.sent==sent,"repeated a completed repair")
end
-- A maximum-sized slow batch gets its full send window. If a request goes
-- unanswered there is no loop, and opting out cancels outstanding recovery.
do
  local g=party(2)
  local a,b=unpack(g.members)
  g:roster()
  a:answer(true); b:answer(true); g:flush()
  local function page(gen,i)
    a:event("CHAT_MSG_ADDON","QTLevel1","S:"..gen..":"..i..":16:"..i.."=1;","PARTY","Player2-East")
  end
  local sent=g.sent
  for i=1,16 do
    page(1,i)
    g.now=g.now+1
    if i==8 then g.now=g.now+2 end
    a.qt.PartyTick()
  end
  assert(g.sent==sent and a.qt.PartyMembers()[1].log[16].ready)
  page(2,1)
  g.now=g.now+21
  a.qt.PartyTick()
  assert(g.sent==sent+1)
  g.now=g.now+22
  a.qt.PartyTick()
  assert(g.sent==sent+1,"unanswered request repeated")
  page(3,1)
  a.qt.SetPartySharing(false)
  sent=g.sent
  g.now=g.now+22
  a.qt.PartyTick()
  assert(g.sent==sent)
end
-- Closing a leader's panel withdraws only its route. Objective reports keep
-- flowing, and the next real plan can be sent without waiting ten seconds.
do
  local g=party(2)
  local a,b=unpack(g.members)
  g:roster()
  a:answer(true); b:answer(true); g:flush()
  a.qt.lastQuests={{questID=101,objectives={{need=8,have=6}}}}
  a.qt.PartyTick()
  a:report(101,2); g:flush()
  assert(b.qt.PartyFocus()==101 and b.qt.PartyCanFly(25,77))
  b.qt.catchTarget,b.qt.catchUp=101,{target=101}
  local sent=g.sent
  a.combat=true
  a.qt.SetShown(false)
  a.qt.PartyTick()
  assert(g.sent==sent)
  a.combat=false
  a.qt.PartyTick(); g:flush()
  assert(not b.qt.PartyFocus() and not b.qt.PartyCanFly(25,77),"closed panel left stale directions")
  assert(not b.qt.catchTarget and not b.qt.catchUp)
  assert(b.qt.PartyMembers()[1].log[101].left==2)
  a.qt.SetShown(false)
  a.qt.PartyTick(); g:flush()
  assert(g.sent==sent+1,"repeated a withdrawn plan")
  g.now=g.now+4
  a.qt.lastQuests[1].objectives[1].have=7
  a.qt.PartyLogChanged(); a.qt.PartyTick(); g:flush()
  assert(b.qt.PartyMembers()[1].log[101].left==1)
  a:report(101,1); g:flush()
  assert(b.qt.PartyFocus()==101 and b.qt.PartyCanFly(25,77))
  sent=g.sent
  for i=1,4 do
    a.qt.SetShown(false)
    a:report(101,1)
  end
  a.qt.PartyTick(); g:flush()
  assert(g.sent==sent and b.qt.PartyFocus()==101,"rapid toggles bypassed the throttle")
  a.qt.UpdatePartyPlan(nil,{},a.qt.ReadTravel(at(0)))
  a.qt.PartyTick(); g:flush()
  assert(not b.qt.PartyFocus() and not b.qt.PartyCanFly(25,77))
end
-- A follower in combat can discard withdrawn directions without replying.
-- Old flight data must not become usable again on leaving combat.
do
  local g=party(2)
  local a,b=unpack(g.members)
  g:roster()
  a:answer(true); b:answer(true); g:flush()
  a:report(101,2); g:flush()
  assert(b.qt.PartyFocus()==101 and b.qt.PartyCanFly(25,77))
  b.combat=true
  local sent=g.sent
  a.qt.SetShown(false)
  a.qt.PartyTick(); g:flush()
  assert(g.sent==sent+1)
  b.combat=false
  b:event("CHAT_MSG_ADDON","QTLevel1","R:25:77","PARTY","Player1-West")
  assert(not b.qt.PartyFocus() and not b.qt.PartyCanFly(25,77),"old plan returned after combat")
  a:report(101,2); g:flush()
  assert(b.qt.PartyCanFly(25,77))
  a.db.travel.routes={}
  g.now=g.now+11
  a:report(102,2); g:flush()
  assert(b.qt.PartyFocus()==102 and not b.qt.PartyCanFly(25,77),"retained a previous departure")
end
-- Hand-in advice names a shared objective from the local log. No titles,
-- player names or objective text are needed from the sender.
do
  local g=party(4)
  local a,b,c,d=unpack(g.members)
  g:roster()
  for _,p in ipairs(g.members) do p:answer(true) end
  g:flush()
  local function hunt(x,y)
    return {questID=456,title="Hunt",isComplete=x==7 and y==4,objectives={
      {have=x,need=7,text="Young Nightsaber slain: "..x.."/7"},
      {have=y,need=4,text=y.." / 4 Young Thistle Boar"}}}
  end
  local mine=hunt(7,4)
  local function report(player,x,y)
    player.qt.lastQuests={hunt(x,y)}
    player.qt.PartyLogChanged(); player.qt.PartyTick()
    for _,msg in ipairs(g.queue) do
      assert(not msg.msg:find("Young") and not msg.msg:find("Hunt") and not msg.msg:find("Player"))
    end
    g:flush()
  end
  local function plan()
    local p={seconds=120,jobs={{id=456}},steps={{travel=true,text="Fly"},{icon="turnin",questID=456,text="Hand in Hunt"}}}
    a.qt.UpdatePartyPlan(p,{mine},a.qt.ReadTravel(at(0)))
    return p
  end
  d.far=true
  report(b,6,2); report(c,7,3); report(d,2,1)
  -- Before the turn-in, recommend only an objective the player still
  -- needs. The hint must not insert a wait or change the planned stop.
  local function work(x,y)
    local step={icon="objective",text="Hunt",questID=456}
    local trip={jobs={{id=456}},steps={step}}
    a.qt.UpdatePartyPlan(trip,{hunt(x,y)},a.qt.ReadTravel(at(0)))
    assert(#trip.steps==1 and trip.steps[1]==step)
    return trip.partyHint
  end
  local shared=work(3,3)
  assert(shared=="Remaining · Young Thistle Boar · You (1), Player2 (2) · +1 more",shared)
  local sent=g.sent
  assert(work(3,4)=="Remaining · Young Nightsaber slain · You (4), Player2 (1)")
  b.far=true
  assert(not work(3,4):find("Young"),"no nearby shared target")
  b.far=false
  a.db.partyMode="independent"
  assert(not work(3,3))
  a.db.partyMode="together"
  assert(g.sent==sent)
  local p=plan()
  local first=p.steps[1]
  assert(first.key=="wait:456" and first.reason:find("Young Thistle Boar"),first.reason)
  assert(first.reason:find("Player2 %(2%)") and first.reason:find("Player3 %(1%)") and first.reason:find("+1 more",1,true))
  local tip=table.concat(a.qt.PowerAction(p,{level=1}).tip," ")
  assert(tip:find("Young Nightsaber slain · Player2 %(1%)") and not tip:find("Player4"))
  assert(not tip:find("7/7") and not tip:find("4 / 4"))
  a.qt.PartyClick({op="fold",value=true})
  local folded=a.qt.PartyRows({mine},p)
  assert(#folded==2 and folded[2].data.op=="skip")
  local info=table.concat(folded[1].tip," ")
  assert(info:find("Young Thistle Boar") and info:find("Young Nightsaber") and info:find("Player4 %(5%)"))
  g.now=g.now+4
  report(b,7,4)
  first=plan().steps[1]
  assert(first.text=="Help Player3 · Hunt" and first.reason=="Young Thistle Boar · 1 left")
  assert(first.reason:find("Young Thistle Boar") and not first.reason:find("Player2") and not first.reason:find("more"))
  mine.objectives[1].need=8
  assert(not plan().steps[1].reason:find("Young"),"incompatible requirements inherited a local name")
  mine.objectives={}
  assert(plan().steps[1].reason:find("Player3 %(1%)"),"missing labels lost the help reminder")
  g.now=g.now+51
  assert(plan().steps[1].travel,"stale objective data held the route")
end
-- Objective details stay local to the panel. Paging eight objectives must
-- not rerun the planner, alter skip behavior or send another message.
do
  local g=party(3)
  local a,b,c=unpack(g.members)
  g:roster()
  for _,p in ipairs(g.members) do p:answer(true) end
  g:flush()
  local qt=a.qt
  local function job(have)
    local q={title="Supplies",questID=777,objectives={}}
    for i=1,8 do q.objectives[i]={have=have,need=5,text="Supply "..i..": "..have.."/5"} end
    return q
  end
  b.qt.lastQuests={job(2)}
  c.qt.lastQuests={job(3)}
  b.qt.PartyTick(); c.qt.PartyTick(); g:flush()
  qt.lastQuests={job(4)}
  local sent=g.sent
  qt.Render=function() error("details should not replan") end
  local function button(rows,op)
    for i,r in ipairs(rows) do if r.data and r.data.op==op then return r,i end end
  end
  qt.PartyClick({op="fold",value=false})
  local rows=qt.PartyRows(qt.lastQuests)
  local details,i=button(rows,"needs")
  assert(details.right=="Objectives" and #details.tip==9 and rows[i+1].style~="note")
  qt.PartyClick(details.data)
  rows=qt.PartyRows(qt.lastQuests)
  assert(rows[i].right=="1/3" and rows[i+1].text=="Supply 1 · You (1), Player2 (3), Player3 (2)")
  for n=2,3 do
    qt.PartyClick(rows[i+4].data)
    rows=qt.PartyRows(qt.lastQuests)
    assert(rows[i].right==n.."/3" and rows[i+1].text:find("Supply "..(3*n-2)))
  end
  a.combat=true
  qt.PartyClick(rows[i].data)
  a.combat=false
  assert(qt.PartyRows(qt.lastQuests)[i].right=="3/3")
  qt.PartyClick(rows[i].data)
  assert(qt.PartyRows(qt.lastQuests)[i+1].style~="note")
  qt.lastQuests[1].objectives[1].text="SECRET"
  assert(not button(qt.PartyRows(qt.lastQuests),"needs"),"unavailable label was displayed")
  assert(g.sent==sent)
end

-- Practice the same control solo using the real buttons and both layouts.
for _,compact in ipairs({false,true}) do
  local g=party(1)
  local p=g.members[1]
  g:roster()
  p.env.QuestTriageDB.opts.compact=compact
  local qt=p.qt
  qt.lastSpecs={{style="hero",text="Next"}}
  qt.lastQuests={}
  p.env.SlashCmdList.QUESTTRIAGE("party demo 3 2")
  local function click()
    for _,b in ipairs(p.env.buttons) do
      if b:IsShown() and b.kind=="party" and b.data.op=="needs" then b:OnClick("LeftButton"); return end
    end
    error("no objective button")
  end
  local before=#qt.lastSpecs
  click()
  assert(#qt.lastSpecs==before+2)
  local rows=qt.PartyRows()
  assert(rows[6].data.op=="needs" and rows[7].text:find("Wolf pelts · Arwyn") and rows[8].text:find("Boar tusks · Thoran"))
  assert(rows[9].data.op=="practice" and rows[9].text=="Help a teammate")
  click()
  assert(#qt.lastSpecs==before)
  qt.StopPartyDemo()
  assert(g.sent==0 and not p.db.sharePlan)
end
-- Finishing the last local credit can switch the route to a completely
-- unrelated pickup. Help nearby teammates before a long departure only.
for size=2,5 do
  local g=party(size)
  local a,b=unpack(g.members)
  g:roster()
  for _,p in ipairs(g.members) do p:answer(true) end
  g:flush()
  local qt=a.qt
  local function hunt(n)
    return {questID=301,title="Pests",isComplete=n==6,objectives={{text="Grell: "..n.."/6",have=n,need=6}}}
  end
  local function send(n)
    b.qt.lastQuests={hunt(n)}
    b.qt.PartyLogChanged(); b.qt.PartyTick(); g:flush()
  end
  local done={{questID=301,title="Pests",isComplete=true,objectives={},loc=at(600)}}
  local function plan(distance,ride,here)
    here=here or at(0)
    qt.ObservePartyLog(done,here)
    local nextStep={icon="pickup",questID=302,loc=distance and at(distance),text="Pick up Trail"}
    local steps={nextStep}
    if ride then table.insert(steps,1,{travel=true,icon="goto",text="Take the boat",loc=at(8)}) end
    local p={jobs={{id=302}},steps=steps,seconds=140,xp=100}
    qt.UpdatePartyPlan(p,done,qt.ReadTravel(here))
    assert(p.steps[#steps]==nextStep and p.xp==100 and p.seconds==140)
    return p
  end
  local function reset()
    qt.ObservePartyLog({hunt(5)},at(0))
    qt.ObservePartyLog(done,at(0))
  end
  send(4)
  assert(#plan(400).steps==1,"old hand-in held a new trip on login")
  reset()
  assert(#plan(40).steps==1 and #plan(nil).steps==1)
  local p=plan(400)
  assert(p.steps[1].key=="wait:301" and p.steps[1].text=="Help Player2 · Pests")
  assert(p.steps[1].reason=="Grell · 2 left" and p.partyHint=="Then · Pick up Trail")
  local player={level=16}
  for _,compact in ipairs({true,false}) do
    local specs=qt.BuildRows(qt.Triage(done,player),player,{},{style="power",plan=p,compact=compact})
    assert(specs[1].text=="Help Player2 · Pests" and specs[1].sub=="Grell · 2 left")
  end
  assert(plan(10,true).partyHint=="Then · Take the boat")
  b.far=true; assert(#plan(400).steps==1); b.far=false
  a.db.hidden[301]=true; assert(#plan(400).steps==1); a.db.hidden[301]=nil
  reset()
  assert(#plan(400,false,at(110)).steps==1 and #plan(400).steps==1,"returned to an old alert")
  reset()
  local rows=qt.PartyRows(done,plan(400))
  assert(#rows==2 and rows[2].data.op=="skip" and rows[2].data.value==302)
  qt.Render=noop
  qt.PartyClick(rows[2].data)
  assert(#plan(400).steps==1)
  b:report(303,2); g:flush()
  qt.UpdatePartyPlan({steps={{icon="pickup",questID=303}},jobs={{id=303}}},done,qt.ReadTravel(at(0)))
  assert(#plan(400).steps==1,"ignored skip after a different detour")
  reset()
  g.now=g.now+4; send(6)
  assert(#plan(400).steps==1,"teammate complete")
  g.now=g.now+4; send(4)
  reset()
  assert(#plan(400).steps==2)
  g.now=g.now+51
  assert(#plan(400).steps==1,"stale report held the route")
  g.now=g.now+40; send(4)
  assert(#plan(400).steps==1,"old completion reminder returned")
  reset()
  a.db.partyMode="independent"
  assert(#plan(400).steps==1)
  a.db.partyMode="together"
  assert(#plan(400).steps==1)
end

-- A trip can finish several quests at one NPC. Do not fly away while
-- someone nearby still needs help on a later hand-in at that same stop.
do
  local g=party(2)
  local a,b=unpack(g.members)
  g:roster(); a:answer(true); b:answer(true); g:flush()
  local qt=a.qt
  local function loc(name)
    return {uiMapId=100,x=40,y=50,name=name}
  end
  local function quest(id,amount)
    return {questID=id,title="Quest "..id,isComplete=amount==6,
      objectives={{have=amount,need=6,text="Supplies: "..amount.."/6"}}}
  end
  local log={quest(110,6),quest(220,6)}
  b.qt.lastQuests={quest(110,6),quest(220,4)}
  b.qt.PartyTick(); g:flush()
  local function plan(other)
    local p={jobs={{id=110},{id=220}},steps={
      {travel=true,text="Fly to camp"},
      {icon="turnin",questID=110,text="Return first",loc=loc("Guide")},
      {icon="turnin",questID=220,text="Return second",loc=loc(other or "Guide")}}}
    qt.UpdatePartyPlan(p,log,qt.ReadTravel(at(0)))
    return p
  end
  local p=plan()
  assert(p.steps[1].key=="wait:220","second shared hand-in did not hold travel")
  assert(p.steps[1].reason:find("Supplies") and p.partyHint=="Then · Fly to camp")
  assert(p.steps[2].travel and p.steps[3].questID==110 and p.steps[4].questID==220)
  g:flush()
  assert(b.qt.PartyFocus()==220)
  assert(plan("Other").steps[1].travel,"held an unrelated later stop")
  b.far=true
  local distant=plan()
  assert(distant.steps[1].travel and not distant.partyHint,"claimed everyone was ready")
  b.far=false
  a.db.partyMode="independent"
  assert(plan().steps[1].travel)
  a.db.partyMode="together"
  local rows=qt.PartyRows(log,plan())
  assert(rows[2].data.op=="skip")
  qt.Render=noop
  qt.PartyClick(rows[2].data)
  assert(plan().steps[1].travel,"continue anyway did not skip the shared stop")
end
-- Exercise the whole channel under deterministic loss, duplication and
-- reordering. Each simulated second runs the real sender and receiver.
-- After the channel recovers every client must converge without a click.
local function exerciseChannel(size,offset,loss,lag,outage)
  local g=party(size)
  g:roster()
  for _,p in ipairs(g.members) do p:answer(true) end
  g:flush()
  local sent,delayed,serial=g.sent,{},offset
  local function transfer(t)
    local packets=g.queue
    g.queue={}
    for _,m in ipairs(packets) do
      serial=serial+1
      if t>35 or serial%loss~=0 then
        local due=t+(t<=35 and serial%lag or 0)
        delayed[due]=delayed[due] or {}
        table.insert(delayed[due],m)
        if t<=35 and serial%5==0 then table.insert(delayed[due],m) end
      end
    end
    local due=delayed[t] or {}
    for i=#due,1,-1 do
      local m=due[i]
      if not m.to.offline then m.to:event("CHAT_MSG_ADDON",m.prefix,m.msg,m.channel,m.sender) end
    end
    delayed[t]=nil
    assert(#g.queue<100,"response storm")
  end
  for t=1,85 do
    g.now=g.now+1
    if outage then
      -- One disconnect overlaps combat and chat restrictions. A later
      -- one spans the final progress change and recovery of the channel.
      g.members[1].offline=t>=8 and t<=18
      g.members[size].offline=t>=30 and t<=39
    end
    for i,p in ipairs(g.members) do
      p.combat=i==size and t>=6 and t<=19
      p.locked=i==1 and t>=12 and t<=16
      if t==22 and i==2 then
        p:load()
        p:event("PLAYER_ENTERING_WORLD",false,true)
      end
      if t==1 or t==22 or (t<=36 and t%4==0) then
        local amount=t==36 and 10 or (i+t)%10
        p.qt.lastQuests={}
        for j=1,40 do
          p.qt.lastQuests[j]={questID=100+j,title="Hunt",isComplete=amount==10,
            objectives={{have=amount,need=10}}}
        end
        p.qt.PartyLogChanged()
      end
      if not p.offline then p.qt.PartyTick() end
    end
    transfer(t)
    for _,p in ipairs(g.members) do
      for i,m in ipairs(not p.offline and p.qt.PartyMembers() or {}) do
        if p.others[i].offline then
          assert(not m.online and not m.log and not m.id and not m.active,"offline member kept guidance")
        end
        if m.log then
          local progress=m.log[101].have
          for j=1,40 do assert(m.log[100+j].have==progress,"mixed generations") end
        end
      end
    end
  end
  assert(g.sent-sent<55*size,"excessive traffic after recovery")
  for _,p in ipairs(g.members) do
    local qt=p.qt
    for _,m in ipairs(qt.PartyMembers()) do
      assert(m.log and m.log[140].ready,"client failed to recover")
    end
    local plan={jobs={{id=101}},steps={{questID=101,icon="turnin",text="Hunt"}}}
    qt.UpdatePartyPlan(plan,qt.lastQuests,qt.ReadTravel(at(0)))
    local rows=qt.PartyRows(qt.lastQuests,plan)
    assert(rows[1].allReady and plan.steps[1].icon=="turnin" and plan.partyHint=="Everyone is ready.")
  end
  g:flush()
  g.raid=true; g:roster()
  sent=g.sent
  for _,p in ipairs(g.members) do
    p.qt.PartyTick()
    assert(not p.qt.HasPartyPeer() and not p.qt.PartyRows(p.qt.lastQuests))
  end
  assert(g.sent==sent,"party channel remained active in a raid")
end

for size=2,5 do
  exerciseChannel(size,0,7,4)
  exerciseChannel(size,0,7,4,true)
end
if ...=="--stress" then
  local runs=0
  for size=2,5 do
    for offset=1,4 do
      for loss=3,9,2 do
        for lag=2,6,2 do
          for _,outage in ipairs({false,true}) do
            local ok,err=pcall(exerciseChannel,size,offset,loss,lag,outage)
            if not ok then
              error(string.format("size=%d offset=%d loss=%d lag=%d outage=%s: %s",size,offset,loss,lag,tostring(outage),err))
            end
            runs=runs+1
          end
        end
      end
    end
  end
  print(runs.." party channel stress cases passed")
end
print("Party simulation passed (2-5 players)")
