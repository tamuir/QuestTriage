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
        UnitIsGroupLeader=function(token) return unit(token)==group.leader end,
        UnitInRange=function(token) return not unit(token).far,true end,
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
      for _,file in ipairs({"Core","Planner","Travel","Party","UI"}) do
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
    p:report(101,3)
  end
  g:flush()
  assert(not a.qt.PartyFocus() and b.qt.PartyFocus()==101)
  -- A follower actually selects the leader's more distant quest if available.
  local me={level=16}
  local log={{questID=101,title="Leader",xp=100,isComplete=true,loc=at(500)},
    {questID=102,title="Local",xp=500,isComplete=true,loc=at(10)}}
  local function pick()
    return b.qt.BuildPowerPlan(me,b.qt.Triage(log,me),{},at(0),{speed=7,edges={}}).jobs[1].id
  end
  assert(pick()==101)
  table.remove(log,1)
  assert(pick()==102,"missing leader quest must allow local progress")
  local wait=a:report(101,0)
  assert(wait.key=="wait:101" and wait.reason:find("3 credits"))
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
  g:roster()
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
  g.leader=c
  c:report(102,2); b:report(101,0)
  g:flush()
  assert(a.qt.PartyFocus()==102 and a.qt.PartyCanFly(25,77))
  table.remove(g.members)
  g:roster()
  table.insert(g.members,c)
  g:roster()
  assert(not a.qt.PartyFocus() and not a.qt.PartyCanFly(25,77),"reused stale peer")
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
print("Party simulation passed (2-5 players)")
