local QT = ...
StaticPopupDialogs={}
for _, f in ipairs({"RouteCatalog","TravelCatalog","Planner","Travel","PartySync","Party","PartyPanel"}) do
  assert(loadfile(f..".lua"))("QuestTriage",QT)
end

-- A previous default moves forward once. Explicit choices made after the
-- update and unrelated settings survive a later login.
local defaults={style="power",compact=true}
local fresh,old,single={},{style="batch",compact=false},{style="single"}
for _,opts in ipairs({fresh,old,single}) do QT.InitializeOptions(opts,defaults) end
assert(fresh.style=="power" and fresh.compact and old.style=="power" and old.compact==false)
assert(single.style=="single")
old.style="batch"
QT.InitializeOptions(old,defaults)
assert(old.style=="batch")

local counts, sample = {}, nil
for id,q in pairs(QT.RouteQuests) do
  local lo = QT.LevelBand(q.level)
  counts[lo]=(counts[lo] or 0)+1
  for _, p in ipairs({q.giver,q.finish,unpack(q.camps)}) do
    assert(p[1]>0 and p[2]>=0 and p[2]<=100 and p[3]>=0 and p[3]<=100 and p[4],id)
  end
  assert(q.xp>0 and q.title and q.min<=60)
  if id==878 then sample=q end
end
for _,lo in ipairs({1,11,16,21,26,31,36,41,46,51,56}) do assert(counts[lo]>0) end
local function never() return false end
assert(QT.RouteEligible(sample,21,2,"H",never))
assert(not QT.RouteEligible(sample,21,1,"A",never))
local follow=QT.RouteQuests[7]
assert(not QT.RouteEligible(follow,1,1,"A",never))
assert(QT.RouteEligible(follow,1,1,"A",function(id) return id==783 end))

local function at(x,instance)
  return {wx=x,wy=0,inst=instance or 1,name=tostring(x),zone="The Barrens",uiMapId=1413,x=45,y=59}
end
local origin=at(0)
local target=at(2400)
local jobs={{id=878,xp=1600,steps={
  {loc=origin,text="Pick up",icon="pickup",questID=878,work=5,key="pickq:878"},
  {loc=target,text="Work",icon="objective",questID=878,work=60,key="do:878"},
  {loc=origin,text="Hand in",icon="turnin",questID=878,work=5,key="end:878"},
}}}
local travel={speed=7,edges={},stations={{id=25,loc=origin},{id=77,loc=target}},inns={}}
local plan=QT.PlanTrips(jobs,origin,travel)
assert(#plan.steps==3 and plan.steps[1].icon=="pickup")
QT.PlanTravelUnlock(plan,origin,travel)
assert(plan.steps[1].key=="learn:25" and #plan.steps==4,"learn now for a future return leg, even with both nodes unknown")
for _,s in ipairs(plan.steps) do assert(not s.text:match("^Fly")) end
travel.stations[1].known,travel.stations[2].known=true,true
travel.edges={{from=origin,to=target,seconds=45,text="Fly outbound"}}
local flown=QT.PlanTrips(jobs,origin,travel)
assert(flown.steps[2].text=="Fly outbound" and flown.seconds<plan.seconds)
assert(flown.steps[#flown.steps].text=="Hand in","outbound flight does not imply return service")

-- Elwynn to Redridge: approximate the observed times with a line of stops.
-- The card compares raw rates, even if sticking with a pickup boosts its rank.
do
  local function step(id,icon,x,work)
    local loc=at(x)
    loc.zone=x>0 and "Redridge Mountains" or "Elwynn Forest"
    return {icon=icon,loc=loc,work=work,key=icon..id,questID=id,text=icon..id}
  end
  local parker={id=244,title="Encroaching Gnolls",xp=290,steps={
    step(244,"pickup",567,5),step(244,"turnin",1008,6)}}
  local necklace={id=3741,title="Hilary's Necklace",xp=1350,steps={
    step(3741,"pickup",1050,5),step(3741,"objective",1260,75),step(3741,"turnin",1043,6)}}
  local bounty={id=46,title="Bounty on Murlocs",xp=675,steps={
    step(46,"objective",-400,160),step(46,"turnin",-680,6)}}
  local trip=assert(QT.PlanTrips({necklace,parker,bounty},origin,travel,"pickup244"))
  assert(trip.steps[1].questID==244 and trip.seconds==333 and trip.xp==1640)
  trip.more={seconds=3600,xp=11810,jobs={},steps={}}
  local me={level=16,zone="Elwynn Forest",xp=1821,xpMax=16000}
  for _,compact in ipairs({false,true}) do
    local row=QT.BuildRows(QT.Triage({},me),me,{}, {style="power",plan=trip,compact=compact})[1]
    assert(row.showRange and row.yards==567 and row.sub=="Redridge Mountains\n2 quests · 1,640 XP · ~6 min\n~2× XP/min vs Bounty on Murlocs",row.sub)
    local tip=table.concat(row.tip," ")
    assert(tip:find("Hilary's Necklace",1,true) and tip:find("295.5 XP/min",1,true))
  end
  local single=QT.PowerAction(QT.PlanTrips({parker},origin,travel),me)
  assert(single.tripSummary:find("1 quest · 290 XP",1,true) and not single.tripSummary:find("vs"))
end

-- Run through the production catalog reader and card with an empty log and no Questie.
QuestTriageCharDB={hidden={},deferred={},notOffered={},travel={known={},routes={},times={}}}
C_QuestLog={GetNumQuestLogEntries=function() return 0,0 end,GetMaxNumQuestsCanAccept=function() return 20 end,
  IsQuestFlaggedCompleted=never,GetLogIndexForQuestID=function() end,GetQuestTagInfo=function() end}
UnitRace=function() return "Orc","Orc",2 end
UnitFactionGroup=function() return "Horde" end
QT.GuideReady=never
QT.MapLocation=function(map,x,y,name)
  -- Only the Barrens is reachable in this fixture.
  local p=at(x*10000,map==1413 and 1 or map)
  p.wy,p.name,p.uiMapId,p.x,p.y=y*10000,name,map,x*100,y*100
  return p
end
local player={level=21,zone="The Barrens",greenRange=6}
local buckets=QT.Triage({},player)
local camp=QT.MapLocation(1413,0.4455,0.5926,"Camp Taurajo")
local p=assert(QT.BuildPowerPlan(player,buckets,nil,camp,{speed=7,edges={}}))
local row=QT.BuildRows(buckets,player,{}, {style="power",plan=p,compact=true})[1]
assert(row.key:match("^pickq:") and row.loc and #row.tip>=3)
local id=p.steps[1].questID
QuestTriageCharDB.notOffered[id]=true
local replaced=QT.BuildPowerPlan(player,buckets,nil,camp,{speed=7,edges={}})
assert(not replaced or replaced.steps[1].questID~=id)
QuestTriageCharDB.notOffered[id]=nil
local doneQuest={questID=id,title=QT.RouteQuests[id].title,isComplete=true,level=21,loc=camp,xp=4000,objectives={}}
local resumed=QT.BuildPowerPlan(player,QT.Triage({doneQuest},player),nil,camp,{speed=7,edges={}})
assert(resumed.steps[1].icon=="turnin" and resumed.steps[1].questID==id)
local timer={questID=998,title="Timer",level=21,timeLeft=15,loc=camp,objectives={}}
local timed=QT.BuildRows(QT.Triage({timer},player),player,{}, {style="power",plan=p})[1]
assert(timed.questID==998)

-- Shadowglen, level 1 at Tarindrella. Both quest areas overlap the giver.
do
  local me={level=1,xp=40,xpMax=400,greenRange=5,zone="Teldrassil"}
  local db={hidden={},deferred={},notOffered={},committed="do:459"}
  local slots=18
  local function point(x,name,dir)
    local p=at(x)
    p.uiMapId,p.zone,p.name,p.yards,p.dir=1438,me.zone,name,math.abs(x),dir
    if name=="Gnarlpine Totem" then p.wx,p.wy=-188,207 end
    p.x=57.8+p.wx/50
    return p
  end
  local start=point(0,"Shadowglen")
  local grell=point(-78,"Grell","SW")
  local log={
    {questID=459,title="The Woodland Protector",level=3,xp=250,inArea=true,loc=grell,objectives={{have=0,need=8}}},
    {questID=456,title="The Balance of Nature",level=2,xp=170,inArea=true,loc=point(15,"Young Nightsaber","N"),
      objectives={{have=0,need=7},{have=0,need=4}}}}
  local ns=setmetatable({GuideReady=function() return true end},{__index=QT})
  local positions={["Mangy Nightsaber"]=420,["Thistle Boar"]=470,Tarindrella=-4,["Conservator Ilthalaine"]=55,["Gnarlpine Totem"]=-310}
  ns.MapLocation=function(_,_,_,name) return point(assert(positions[name],name),name) end
  local api=setmetatable({IsQuestFlaggedCompleted=function(id) return id==458 end,
    GetNumQuestLogEntries=function() return 2,20-slots end},{__index=C_QuestLog})
  local loader=assert(loadfile("Planner.lua"))
  local function boundedPairs(t)
    assert(t~=ns.RouteQuests,"live planning scanned every catalog quest")
    return pairs(t)
  end
  setfenv(loader,setmetatable({pairs=boundedPairs,UnitRace=function() return "Night Elf","NightElf",4 end,
    UnitFactionGroup=function() return "Alliance" end,C_QuestLog=api,QuestTriageCharDB=db},{__index=_G}))
  loader("QuestTriage",ns)
  local function route(offers)
    return assert(ns.BuildPowerPlan(me,QT.Triage(log,me),offers,start,{speed=7,edges={}}))
  end
  local plan=route()
  assert(plan.steps[1].loc==grell and plan.seconds>195,"in-area travel must reach Grell and return")
  for _,compact in ipairs({true,false}) do
    local card=QT.BuildRows(QT.Triage(log,me),me,{}, {style="power",compact=compact,plan=plan})[1]
    assert(card.key=="do:459" and card.loc.name=="Grell" and card.yards==78)
    assert(card.text=="The Woodland Protector" and card.showRange and card.sub=="Grell · 0/8",card.sub)
  end
  local other={questID=999999,title="Local hunt",level=1,xp=250,inArea=true,loc=grell,objectives={{have=0,need=8}}}
  ns.QuestFinisher=function() return point(-4,"Tarindrella") end
  local live=ns.BuildPowerPlan(me,QT.Triage({other},me),nil,start,{speed=7,edges={}})
  assert(live.steps[1].loc==grell and ns.PowerAction(live,me).showRange and ns.PowerAction(live,me).loc.yards==78)
  local offers={{questID=97977,title="Nature's Call",level=3,giver=point(-4,"Tarindrella")}}
  -- Scoring and forecasting should index travel connections once per
  -- refresh, even when the goal search falls back to a partial trip.
  local depart,arrive=point(8000,"A"),point(9000,"B")
  local connections=0
  ns.LegDistance=function(a,b)
    if a==arrive and b==depart then connections=connections+1 end
    return QT.LegDistance(a,b)
  end
  local travelGraph={speed=7,edges={{from=depart,to=arrive,seconds=60,text="Ride"}}}
  for i=1,2 do
    ns.BuildPowerPlan(me,QT.Triage(log,me),offers,start,travelGraph)
    assert(connections==i,"rebuilt travel connections for the forecast")
  end
  me.xpMax=8000
  ns.BuildPowerPlan(me,QT.Triage(log,me),offers,start,travelGraph,true)
  assert(connections==3,"rebuilt travel connections on fallback")
  me.xpMax=400
  ns.LegDistance=nil
  local together=route(offers)
  assert(together.steps[1].key=="pickq:97977","pick up the offered quest before leaving Tarindrella")
  assert(together.steps[2].key=="do:459" and together.steps[3].key=="do:97977",#together.steps.." steps, "..together.steps[2].key)
  assert(#together.steps==5 and together.xp==500 and #together.jobs==2)
  local totem=together.steps[3].loc
  local separate=plan.seconds+101+2*QT.LegDistance(totem,together.steps[1].loc)/7
  assert(together.seconds<separate,"unnecessary return to the giver")
  local stops=ns.RouteRows(together,1)
  assert(#stops==4 and stops[4].xp==500 and #stops[4].checks==2)
  assert(ns.PowerAction(together,me).tripSummary:find("500 XP"))
  local otherSide=point(900,"Far away")
  otherSide.inst,otherSide.zone,otherSide.yards=2,"Elwynn Forest",nil
  local sidebar={offers[1],{questID=1,title="Applejack Still",level=1,giver=otherSide}}
  local groups=QT.PickupGroups(sidebar,me,db.hidden,start.inst)
  assert(#groups==1 and groups[1].quests[1]==offers[1])
  assert(#QT.PickupGroups(sidebar,me,db.hidden)==2,"other styles keep their pickup suggestions")
  local panel=QT.BuildRows(QT.Triage(log,me),me,{}, {style="power",plan=together},groups)
  assert(panel[1].questID==97977)
  for _,r in ipairs(panel) do assert(r.style~="item" or r.questID~=97977,"duplicate Next pickup") end
  offers[1].event="Festival"
  assert(not route(offers).singles[97977])
  offers[1].event,offers[1].isGroup=nil,true
  assert(not route(offers).singles[97977])
  offers[1].isGroup=nil
  slots=0
  assert(route(offers).steps[1].key=="do:459","no empty quest slot")
  slots=18
  db.hidden[97977]=true
  assert(route(offers).steps[1].key=="do:459","hidden pickup")
  db.hidden[97977]=nil
  db.notOffered[97977]=true
  assert(route(offers).steps[1].key=="do:459","NPC did not offer the pickup")
  db.notOffered[97977]=nil
  start=point(-65,"Shadowglen")
  assert(route(offers).steps[1].key=="do:459","do not double back to the giver")
  start=point(0,"Shadowglen")
  log[3]={questID=97977,title="Nature's Call",level=3,xp=250,loc=point(-310,"Gnarlpine Totem"),
    objectives={{have=0,need=1}}}
  local accepted=route()
  assert(accepted.steps[1].key=="do:459" and accepted.steps[2].key=="do:97977" and accepted.xp==500)
  me.xp=300
  local nearLevel=route()
  assert(nearLevel.gap==100 and #nearLevel.jobs==1,"do not delay an earlier level")
  me.xp=40
  local goal=ns.PlanToLevel(accepted.jobs,start,{speed=7,edges={}},360)
  assert(#goal.jobs==2 and goal.steps[2].icon=="objective" and goal.seconds==accepted.seconds)
  log[1].isComplete=true
  log[1].loc=point(-4,"Tarindrella")
  assert(route().steps[1].key=="end:459","a ready hand-in stays first")
end

-- Independent quests at the same giver, across factions and progression
-- bands. Real catalog eligibility and camp order, simulated local distances.
do
  local function checkHub(level,race,side,id1,id2,unlocked)
    local a,b=QT.RouteQuests[id1],QT.RouteQuests[id2]
    local me={level=level,xp=0,xpMax=a.xp+b.xp,greenRange=6}
    local slots=2
    local function done(id) return id==unlocked end
    local api=setmetatable({IsQuestFlaggedCompleted=done,GetNumQuestLogEntries=function() return 2,20-slots end},
      {__index=C_QuestLog})
    local ns=setmetatable({GuideReady=function() return true end},{__index=QT})
    local env=setmetatable({UnitRace=function() return nil,nil,race end, UnitFactionGroup=function() return side end,
      C_QuestLog=api,QuestTriageCharDB={hidden={},deferred={},notOffered={}}},{__index=_G})
    local loader=assert(loadfile("Planner.lua"))
    setfenv(loader,env)
    loader("QuestTriage",ns)
    local positions={[a.giver[4]]=0}
    for i,camp in ipairs(a.camps) do positions[camp[4]]=80+30*i end
    for i,camp in ipairs(b.camps) do positions[camp[4]]=480+30*i end
    ns.MapLocation=function(map,x,y,name)
      assert(positions[name],name)
      local p=at(positions[name])
      p.uiMapId,p.x,p.y,p.name=map,x*100,y*100,name
      return p
    end
    local offers={{questID=id1},{questID=id2}}
    local function plan(goal)
      return assert(ns.BuildPowerPlan(me,QT.Triage({},me),offers,origin,{speed=7,edges={}},goal),a.title)
    end
    for _,goal in ipairs({false,true}) do
      local p=plan(goal)
      assert(p.steps[1].icon=="pickup" and p.steps[2].icon=="pickup",a.title.." missed pickup")
      assert(p.xp==me.xpMax and #p.jobs==2 and #p.steps==#a.camps+#b.camps+4,a.title.." split return")
      local n={}
      for i=3,#p.steps-2 do
        local s=p.steps[i]
        assert(s.icon=="objective","returned before both quests finished")
        n[s.questID]=(n[s.questID] or 0)+1
        assert(s.loc.name==QT.RouteQuests[s.questID].camps[n[s.questID]][4],"reordered dependency")
      end
      assert(n[id1]==#a.camps and n[id2]==#b.camps)
      assert(p.steps[#p.steps-1].icon=="turnin" and p.steps[#p.steps].icon=="turnin")
    end
    slots=1
    for _,goal in ipairs({false,true}) do
      local p=plan(goal)
      local free=slots
      for _,s in ipairs(p.steps) do
        if s.icon=="pickup" then free=free-1 elseif s.icon=="turnin" then free=free+1 end
        assert(free>=0,"overfilled the quest log")
      end
    end
  end
  checkHub(15,2,"Horde",872,5041,871)       -- The Barrens
  checkHub(17,1,"Alliance",246,98407,244)   -- Redridge
  checkHub(40,8,"Horde",596,95748,629)      -- Stranglethorn
  checkHub(55,3,"Alliance",4301,87492,4289) -- Un'Goro
end

-- Questie-only contacts with generated IDs and map positions. Vary character
-- and map independently of quest data so a named-zone special case cannot pass.
do
  local race,side,hub,far
  local ns=setmetatable({RouteQuests={},GuideReady=function() return true end,
    QuestFinisher=function() return hub end,
    PickupItinerary=function(p) p.finish,p.camps=hub,{far} end},{__index=QT})
  local db={hidden={},deferred={},notOffered={}}
  local loader=assert(loadfile("Planner.lua"))
  setfenv(loader,setmetatable({UnitRace=function() return nil,nil,race end,
    UnitFactionGroup=function() return side end,QuestTriageCharDB=db},{__index=_G}))
  loader("QuestTriage",ns)
  local sides={[1]="Alliance",[2]="Horde",[3]="Alliance",[4]="Alliance",[5]="Horde",
    [6]="Horde",[7]="Alliance",[8]="Horde",[33]="Alliance",[34]="Horde"}
  local maps={}
  for level=1,59 do
    local band=level<=10 and 1 or math.floor((level-1)/5)
    local region=QT.RouteRegions[band]
    for r,faction in pairs(sides) do
      race,side=r,faction
      local map=region[1+(r+level)%#region]
      maps[map]=true
      local function point(x,name)
        local p=at(x,map)
        p.name,p.x,p.uiMapId,p.yards=name,32+x/50,map,math.abs(x)
        return p
      end
      local id,xp=800000+level*100+r,100*level
      local me={level=level,xp=0,xpMax=2*xp}
      local start,near=point(0,"Start"),point(80+level,"Target")
      hub,far=point(3,"Quest giver"),point(390+r,"Distant target")
      local held={questID=id,title="Hunt",level=level,loc=near,inArea=true,
        objectives={{have=1,need=4}},xp=xp}
      local offer={questID=id+50,title="Collect",level=level,giver=point(3,hub.name),xp=xp}
      -- Simulate stale offers alongside the live quests. Race, faction,
      -- and level restrictions must still apply before building a job.
      local factionCode=side:sub(1,1)
      local raceMask=2^(race-1)
      local restricted={min=level,level=level,races=raceMask,faction=factionCode}
      assert(ns.RouteEligible(restricted,level,race,factionCode,never))
      ns.RouteQuests={
        [1]={min=level,level=level,races=raceMask,faction=factionCode=="A" and "H" or "A"},
        [2]={min=level,level=level,races=raceMask*2,faction=factionCode},
        [3]={min=level+1,level=level+1,races=raceMask,faction=factionCode},
      }
      local offers={offer,{questID=1},{questID=2},{questID=3}}
      local buckets=QT.Triage({held},me)
      local function plan()
        return assert(ns.BuildPowerPlan(me,buckets,offers,start,{speed=7,edges={}}))
      end
      local p=plan()
      assert(p.steps[1].questID==offer.questID and p.steps[1].icon=="pickup")
      assert(p.steps[2].loc==near and p.steps[3].loc==far and #p.steps==5 and p.xp==2*xp)
      assert(#ns.RouteRows(p,level)==4)
      -- Only the giver changes. Two NPCs at the same coordinates are distinct.
      offer.giver=point(3,"Other giver")
      local separate=plan()
      assert(separate.steps[1].loc==near and separate.xp==xp)
    end
  end
  for _,region in ipairs(QT.RouteRegions) do
    for _,map in ipairs(region) do assert(maps[map],"untested map "..map) end
  end
end

-- After an Elwynn hand-in, two level 10 quests were grey but still paid
-- 675 XP each. Use the reported marker distances and simplified return legs.
do
  local me={level=16,xp=1821,xpMax=16000,greenRange=5,zone="Elwynn Forest"}
  local function held(id,yards,need)
    return {questID=id,title=QT.RouteQuests[id].title,level=10,xp=675,isTrivial=true,
      loc=at(-yards),objectives={{have=0,need=need}}}
  end
  local bounty,manhunt=held(46,419,8),held(147,451,1)
  local log={bounty,manhunt}
  local ns=setmetatable({GuideReady=function() return true end},{__index=QT})
  local positions={["Guard Thomas"]=-385,["Marshal Dughan"]=-1500,["Guard Parker"]=547,
    ["Deputy Feldon"]=1000,["Redridge Mongrel"]=1450,["Redridge Poacher"]=1440}
  ns.MapLocation=function(_,_,_,name) assert(positions[name],name); return at(positions[name]) end
  local loader=assert(loadfile("Planner.lua"))
  setfenv(loader,setmetatable({UnitRace=function() return "Human","Human",1 end,
    UnitFactionGroup=function() return "Alliance" end,
    QuestTriageCharDB={hidden={},deferred={},notOffered={},committed="pickq:244"}},{__index=_G}))
  loader("QuestTriage",ns)
  local function route()
    return assert(ns.BuildPowerPlan(me,QT.Triage(log,me),{{questID=244}},at(0),{speed=7,edges={}}))
  end
  assert(#QT.Triage(log,me).now==2,"a grey flag alone should not discard 675 XP")
  local fresh=route()
  assert(fresh.steps[1].key=="do:46","keeping the old pickup must not outweigh a faster local trip")
  assert(fresh.singles[46] and fresh.singles[147] and fresh.singles[244])
  assert(fresh.singles[46].xp==675 and fresh.singles[46].seconds>200)
  bounty.secondsLeft=300
  assert(route().steps[1].key=="pickq:244","a genuinely faster pickup chain can still win")
  bounty.secondsLeft=nil
  bounty.objectives[1].have=7
  local localPlan=route()
  assert(localPlan.steps[1].key=="do:46" and localPlan.jobs[1].xp==675,"score the live reward and remaining work")
  bounty.xp,manhunt.xp=70,nil
  assert(route().steps[1].key=="pickq:244","tiny or unknown rewards stay out of the route")
  bounty.xp=159
  assert(QT.Classify(bounty,me)=="drop")
  bounty.xp=160
  assert(QT.Classify(bounty,me)=="now")
  bounty.deferred={untilLevel=17}
  assert(QT.Classify(bounty,me)=="later")
  bounty.deferred,bounty.suggestedGroup=nil,3
  assert(QT.Classify(bounty,me)=="group")
  bounty.isFailed=true
  assert(QT.Classify(bounty,me)=="drop")
end

-- The Barrens screenshot. A banked 3,850 XP can require an intercontinental
-- delivery. The planner has to beat that complete trip, not its first stop.
local function ready(id,title,xp,loc)
  return {id=id,title=title,xp=xp,steps={{icon="turnin",questID=id,key="end:"..id,
    text="Hand in "..title,loc=loc,work=6}}}
end
-- Issue #2: a full log near a level tries many starting hand-ins. Count work
-- instead of wall time so this regression is reproducible on slower machines.
do
  local log, edges = {}, {}
  for i=1,40 do log[i]=ready(i,"Delivery",100,at(i*350)) end
  for i=1,24 do edges[i]={from=at(i*600),to=at(i*600+3000),seconds=90,text="Fly"} end
  local distance, calls = QT.LegDistance, 0
  QT.LegDistance=function(a,b) calls=calls+1; return distance(a,b) end
  local plan=QT.PlanToLevel(log,at(0),{speed=7,edges=edges},1200)
  QT.LegDistance=distance
  assert(plan.seconds==732 and #plan.jobs==12 and plan.xp==1200)
  for i,job in ipairs(plan.jobs) do assert(job.id==i) end
  assert(calls<10000,"repeated travel searches: "..calls.." distances")
end

-- Two trips share an outbound leg and return to the same starting location.
-- A cached trip from the initial ranking must not restore spent money or a cooldown.
do
  local start, away = at(0), at(0,2)
  local log = {}
  for i=1,2 do
    log[i]=ready(i,"Report",100,start)
    table.insert(log[i].steps,1,{icon="pickup",loc=away,work=10,text="Accept"})
  end
  local ride={from=start,to=away,seconds=30,text="Fly",fare=5}
  -- A single free slot prevents bundling both pickups on one trip.
  local travel={speed=7,freeSlots=1,money=5,edges={ride,{from=away,to=start,seconds=30,text="Return"}}}
  assert(not QT.PlanToLevel(log,start,travel,200),"cannot pay for two flights")
  travel.money=10
  assert(QT.PlanToLevel(log,start,travel,200),"new search sees the new balance")
  ride.from,ride.fare,ride.once=nil,nil,"hearth"
  assert(not QT.PlanToLevel(log,start,travel,200),"cannot hearth twice")
end

local campA,campB,remote=at(160),at(360),at(5000,2)
local banked={ready(878,"Tribes at War",1650,campA),ready(6629,"Kill Grundig Darkcloud",1350,campB),
  ready(3301,"Mura Runetotem",850,remote)}
local function nearby(xp,camp)
  local job=ready(400,"Local quest",xp,camp)
  table.insert(job.steps,1,{icon="objective",questID=400,key="do:400",text="Work nearby",loc=camp,work=60})
  return job
end
local transit={speed=7,edges={{from=at(5000),to=remote,seconds=120,text="Ride to Silverpine"}}}
local gap=3663
local selected=assert(QT.PlanToLevel(banked,origin,transit,gap))
assert(#selected.jobs==3 and selected.xp==3850 and selected.readySeconds==selected.seconds)
banked[4]=nearby(700,campB)
local localTrip=assert(QT.PlanToLevel(banked,origin,transit,gap))
assert(localTrip.xp==3700 and #localTrip.jobs==3 and localTrip.seconds<localTrip.readySeconds)
for _,s in ipairs(localTrip.steps) do assert(s.questID~=3301) end
local player21={level=21,xp=20337,xpMax=24000}
local log={}
for _,job in ipairs(banked) do
  log[#log+1]={questID=job.id,title=job.title,level=21,xp=job.xp,objectives={},
    loc=job.steps[1].loc,isComplete=job.steps[1].icon=="turnin"}
end
local actual=QT.Triage(log,player21)
local label,_,details=QT.QuestForecast(actual,player21,true,localTrip)
assert(label=="Level 22 · hand in 2 ready + finish 1" and details.turnin.xp==3000 and details.now.xp==700)
for _,style in ipairs({"power","batch","single"}) do
  local rows=QT.BuildRows(actual,player21,{bagQuest={name="Item",link="X"}},{style=style,plan=localTrip})
  assert(rows[1].text==localTrip.steps[1].text and rows[1].planned)
  local found=false
  for _,row in ipairs(rows) do if row.style=="forecast" then assert(row.text==label); found=true end end
  assert(found)
end
banked[4]=nearby(662,campB)
assert(QT.PlanToLevel(banked,origin,{speed=7,edges={}},gap)==nil,"one XP short cannot promise a level")
local short=QT.PlanToLevel({banked[1]},campA,transit,399)
assert(#short.steps==1 and short.steps[1].icon=="turnin")

-- Early in a level the next step is the best trip, but the expanded route still runs to the ding.
local spread={ready(1,"A",500,at(100)),ready(2,"B",500,at(200)),ready(3,"C",500,at(3000))}
local early=assert(QT.PlanTrips(spread,origin,{speed=7,edges={}}))
local firstStep=early.steps[1]
QT.ExtendRoute(early,spread,{speed=7,edges={}},1400)
assert(early.steps[1]==firstStep and early.more and early.xp+early.more.xp==1500,"extension keeps the next step")
local routeRows,routeTitle=QT.RouteRows(early,21)
assert(routeTitle:match("^Level 22 in") and #routeRows==3,"one stop per hand-in, all the way to level 22")
UnitLevel=function() return 21 end
assert(QT.RouteOverview(early):find("Hand in C",1,true),"/qt route shows the whole route too")

-- The real Taurajo follow-up becomes eligible after Tribes. A shard already in
-- the bags makes it a second hand-in with no hunting leg.
local originalGuide=QT.GuideReady
QT.GuideReady=function() return true end
local carryShard=true
C_Item={GetItemCount=function(id) return id==5075 and carryShard and 1 or 0 end}
local readyLog={}
for i=1,3 do
  local job=banked[i]
  local f=QT.RouteQuests[job.id].finish
  local loc=QT.MapLocation(f[1],f[2]/100,f[3]/100,f[4])
  readyLog[i]={questID=job.id,title=job.title,level=21,xp=job.xp,loc=loc,isComplete=true,objectives={}}
end
local function replay()
  return assert(QT.BuildPowerPlan(player21,QT.Triage(readyLog,player21),{},camp,{speed=7,edges={}},true))
end
local bagged=replay()
-- Force a frame break on each checkpoint. Compare with the synchronous route
-- and ensure a stale callback cannot replace a newer result.
do
  local queue, now, delivered = {}, 0, 0
  local runner = QT.NewPlannerRunner(function() return now end, function(fn) queue[#queue+1]=fn end, 4)
  local function work(checkpoint)
    local travel={speed=7,edges={},checkpoint=function(phase)
      now=now+4
      checkpoint(phase)
    end}
    return QT.BuildPowerPlan(player21,QT.Triage(readyLog,player21),{},camp,travel,true)
  end
  local function complete(plan, waited)
    delivered=delivered+1
    assert(plan.seconds==bagged.seconds and plan.xp==bagged.xp and #plan.steps==#bagged.steps)
    for i,s in ipairs(plan.steps) do assert(s.text==bagged.steps[i].text) end
    assert(waited==(runner.slices-1)*16 and runner.last==(runner.slices-1)*4)
  end
  runner.start(work, function() error("cancelled plan published") end)
  runner.start(work, complete)
  assert(#queue==2 and delivered==0)
  table.remove(queue,1)()
  while #queue>0 do
    now=now+16
    table.remove(queue,1)()
  end
  assert(delivered==1 and runner.cancelled==1 and runner.runs==1 and not runner.active)
  assert(runner.slices>1 and runner.goal>0 and runner.peakSlice==4)
end
assert(bagged.xp==4250 and bagged.steps[1].questID==878)
local accepted,handed=false,false
for _,s in ipairs(bagged.steps) do
  if s.questID==5052 then
    assert(s.icon~="objective")
    if s.icon=="pickup" then accepted=true elseif s.icon=="turnin" then assert(accepted); handed=true end
  end
end
assert(handed)

-- Replay the player's five actions. The hearth lands at the Crossroads and the
-- last walk ends at the NPC. The report groups the three Taurajo interactions.
local thungrim=QT.MapLocation(1413,.5723,.3034,"Thun'grim Firegaze")
local crossroads=QT.MapLocation(1413,.52,.30,"The Crossroads")
readyLog[4]={questID=1825,title="Speak with Thun'grim",level=20,xp=775,loc=thungrim,isComplete=true,objectives={}}
local hearth={from=nil,to=crossroads,seconds=12,once="hearth",text="Hearth to The Crossroads"}
local hearthTrip=assert(QT.BuildPowerPlan(player21,QT.Triage(readyLog,player21),{},camp,{speed=7,edges={hearth}},true))
assert(hearthTrip.xp==3675 and #hearthTrip.steps==5)
local report=QT.RouteOverview(hearthTrip)
assert(report:find("3,663 XP needed · 3,675 XP on this trip",1,true))
assert(report:find("1. Mangletooth · The Barrens · 44.5",1,true) or report:find("1. Mangletooth · The Barrens · 44.6",1,true))
assert(report:find("Hand in Tribes at War · +1,650 XP · 2,013 XP left",1,true))
assert(report:find("Pick up Blood Shards of Agamaggan · quest item in bags",1,true))
assert(report:find("Hand in Blood Shards of Agamaggan · +1,250 XP · 763 XP left",1,true))
assert(report:find("2. Hearth to The Crossroads\n",1,true))
assert(report:find("3. Thun'grim Firegaze · The Barrens · 57.2, 30.3",1,true))
assert(report:find("Hand in Speak with Thun'grim · +775 XP · Level 22",1,true))
assert(not report:find("1–10",1,true))
local visible=QT.BuildRows(QT.Triage(readyLog,player21),player21,{},{plan=hearthTrip,style="power",compact=true})
assert(#visible==1 and visible[1].sub=="+1,650 XP · 2,013 XP left" and visible[1].planned)
local expanded=QT.BuildRows(QT.Triage(readyLog,player21),player21,{},{plan=hearthTrip,style="power"})
assert(visible[1].caption=="HAND IN  ·  Mangletooth" and visible[1].headline=="Tribes at War")
assert(expanded[1].caption=="HAND IN" and expanded[1].headline=="Tribes at War")
assert(expanded[1].text=="Hand in Tribes at War","pin and menu keep the full verb")
local stops,actions={},0
for _,row in ipairs(expanded) do
  assert(row.style~="routeStep","one row per stop")
  assert(not (row.style=="header" and row.data=="route"),"the stepper hangs off the Next card, no header")
  if row.style=="routeMore" then assert(row.text:match("^Level 22 in ~%d+ min$") and not row.kind and not row.rail and row.tip[1]:find("XP needed",1,true)) end
  if row.style=="routeStop" then
    stops[#stops+1]=row
    for i=2,#row.tip do actions=actions+1; assert(report:find(row.tip[i],1,true)) end
  end
end
assert(#stops==3 and actions==4,"every stop, steps in the tooltip")
assert(stops[1].current and stops[1].num==1 and stops[1].text=="Mangletooth  ·  +2 more" and stops[1].right=="+2,900 XP")
assert(not stops[2].num and stops[2].text:find("Hearth to The Crossroads",1,true),"travel has no number")
assert(stops[3].num==2 and stops[3].last and stops[3].loc==thungrim and stops[3].kind=="goto" and stops[3].text=="Hand in Speak with Thun'grim")
-- Game data checks a stop off: Tribes and the shards handed in finish the Mangletooth stop, once.
local flagged=C_QuestLog.IsQuestFlaggedCompleted
C_QuestLog.IsQuestFlaggedCompleted=function(id) return id==878 or id==5052 end
local done={}
QT.RecordRouteDone(hearthTrip,readyLog,done)
QT.RecordRouteDone(hearthTrip,readyLog,done)
assert(#done==1 and done[1].text=="Hand in Tribes at War","only the stop game data shows done, once")
C_QuestLog.IsQuestFlaggedCompleted=function() return false end
local partial={}
QT.RecordRouteDone(hearthTrip,{},partial)
assert(#partial==0,"nothing done, nothing checked")
C_QuestLog.IsQuestFlaggedCompleted=flagged
-- Every stop is listed in order (done, current, the rest); the panel shows ten at a time from the last done.
local realRows=QT.RouteRows
QT.RouteRows=function() local s={} for i=1,30 do s[i]={style="routeStop",text="S"..i,tip={},checks={{}}} end return s,"Level 22 in ~9 min" end
local list,foot={}
for _,r in ipairs(QT.BuildRows(QT.Triage(readyLog,player21),player21,{},{plan=hearthTrip,style="power",routeDone={{text="A"},{text="B"}}})) do
  if r.style=="routeStop" then list[#list+1]=r elseif r.style=="routeMore" then foot=r end
end
assert(#list==32 and list[2].done and list[2].step==2 and list[3].current and list[3].num==3 and list[32].step==32)
assert(foot.total==32 and foot.doneCount==2 and not foot.done and foot.title=="Level 22 in ~9 min")
QT.RouteRows=realRows
local first,last,max=QT.RouteWindow(32,2,3)
assert(first==2 and last==4 and max==29,"folded: the last done, now, next")
assert(select(2,QT.RouteWindow(32,0,3))==3,"nothing done yet: now and the next two")
first,last,max=QT.RouteWindow(32,2,10)
assert(first==2 and last==11 and max==22,"open: ten from the last done")
assert(select(2,QT.RouteWindow(6,3,10))==6,"short routes show whole")
first,last=QT.RouteWindow(32,2,10,99)
assert(first==23 and last==32,"scrolling stops at the end")

-- Rebuild the normal panel from the next two snapshots of XP, log and offers.
-- Neither route advancement nor the inventory hint uses a slash command.
local afterTribes={level=21,xp=player21.xp+1650,xpMax=player21.xpMax}
local laterLog={readyLog[2],readyLog[3],readyLog[4]}
local laterBuckets=QT.Triage(laterLog,afterTribes)
local oldCompleted=C_QuestLog.IsQuestFlaggedCompleted
C_QuestLog.IsQuestFlaggedCompleted=function(id) return id==878 end
local nextPlan=assert(QT.BuildPowerPlan(afterTribes,laterBuckets,{{questID=5052}},camp,{speed=7,edges={hearth}}))
local nextCard=QT.BuildRows(laterBuckets,afterTribes,{},{plan=nextPlan,style="power",compact=true})[1]
assert(nextCard.questID==5052 and nextCard.icon=="pickup" and nextCard.sub=="quest item in bags")
local afterShards={level=21,xp=afterTribes.xp+1250,xpMax=afterTribes.xpMax}
C_QuestLog.IsQuestFlaggedCompleted=function(id) return id==878 or id==5052 end
local finalLeg=assert(QT.BuildPowerPlan(afterShards,laterBuckets,{},camp,{speed=7,edges={hearth}}))
assert(finalLeg.steps[1].text=="Hearth to The Crossroads" and finalLeg.gap==763)
local arrived=assert(QT.BuildPowerPlan(afterShards,laterBuckets,{},crossroads,{speed=7,edges={}}))
local lastCard=QT.BuildRows(laterBuckets,afterShards,{},{plan=arrived,style="power",compact=true})[1]
assert(lastCard.questID==1825 and lastCard.sub=="+775 XP · Level 22")
C_QuestLog.IsQuestFlaggedCompleted=oldCompleted

readyLog[4]=nil
carryShard=false
local hunt=false
for _,s in ipairs(replay().steps) do if s.questID==5052 and s.icon=="objective" then hunt=true end end
assert(hunt)
-- The Warsong Reports: three helpers across the zone, one marker. Never priced as a single stop.
local finisher=QT.QuestFinisher
QT.QuestFinisher=function() return campB end
local reports={questID=6543,title="The Warsong Reports",level=19,xp=1800,loc=camp,objectives={{text="x",have=0,need=3}}}
local function routed()
  return QT.BuildPowerPlan(player21,QT.Triage({reports},player21),{},camp,{speed=7,edges={}})
end
assert(routed().steps[1].questID==6543)
reports.helpers=true
assert(not routed())
QT.QuestFinisher=finisher
QT.GuideReady=originalGuide

C_Map={GetMapInfo=function(id) return {name="Map"..id} end}
local bands=QT.RouteBands()
local mid=bands:match("16–20  ([^\n]+)")
assert(mid and mid:find("Map1413",1,true) and not mid:find("Map1432",1,true))
assert(not QT.RouteOverview(nil):find("1–10",1,true))

-- Exercise the actual Forever taxi records through map discovery, fare changes, and peer confirmation.
local coins,t,grouped,locked=45,100,false,false
GetMoney=function() return coins end
GetTime=function() return t end
GetTaxiMapID=function() return 1413 end
Enum={FlightPathState={Current=0,Reachable=1,Unreachable=2}}
C_TaxiMap={GetTaxiNodesForMap=function() return {{nodeID=25,isUndiscovered=false},{nodeID=77,isUndiscovered=true}} end,
  GetAllTaxiNodes=function() return {{slotIndex=1,nodeID=25,state=0},{slotIndex=2,nodeID=77,state=1}} end}
TaxiNodeCost=function() return 50 end
QT.TransportLocation=function(point) return QT.MapLocation(point[1],point[2]/100,point[3]/100,point[4]) end
IsInGroup=function() return grouped end
InCombatLockdown=function() return locked end
IsMounted=never
issecretvalue=never
GetBindLocation=function() return "?" end
C_Item={GetItemCount=function() return 0 end}
C_Container={GetItemCooldown=function() return 0,0,1 end}
C_SpellBook={IsSpellKnown=never}
local function flight()
  for _,edge in ipairs(QT.ReadTravel(camp).edges) do if edge.fare then return edge end end
end
assert(not flight() and QuestTriageCharDB.travel.known[25] and not QuestTriageCharDB.travel.known[77])
QT.NoteTaxiMap()
assert(QuestTriageCharDB.travel.known[77] and not flight())
coins=50
QuestTriageCharDB.travel.times["25:77"]=65
assert(flight().fare==50 and flight().seconds==73)
grouped,QuestTriageCharDB.sharePlan=true,true
IsInRaid=never
C_ChatInfo={InChatMessagingLockdown=never}
UnitInRange=function() return true,true end
UnitIsGroupLeader=never
UnitFullName=function(unit) if unit=="party1" then return "Rider","Realm" end end
GetNumSubgroupMembers=function() return 1 end
assert(flight(),"no synchronized peers must leave solo travel available")
QT.ReceivePartyPlan("QTLevel1","Q:101:3","PARTY","Rider-Realm")
assert(not flight())
QT.ReceivePartyPlan("QTLevel1","R:25:77","PARTY","Rider-Realm")
assert(flight())
t=t+46
assert(flight() and not QT.PartyCanFly(25,77))
-- A hello from another Quest Triage user asks once and answers; after a "no" this character stays silent.
local asked,sent=0,{}
StaticPopup_Visible=never
StaticPopup_Show=function(which) if which=="QUESTTRIAGE_PARTY" then asked=asked+1 end end
C_ChatInfo.SendAddonMessage=function(_,msg) table.insert(sent,msg) end
GetNormalizedRealmName=function() return "Realm" end
QuestTriageCharDB.sharePlan=nil
QT.ReceivePartyPlan("QTLevel1","H","PARTY","Rider-Realm")
assert(asked==1 and sent[1]=="A")
QT.ReceivePartyPlan("QTLevel1","H","PARTY","Stranger")
assert(asked==1)
StaticPopupDialogs.QUESTTRIAGE_PARTY.OnCancel()
t=t+10
QT.ReceivePartyPlan("QTLevel1","H","PARTY","Rider-Realm")
assert(asked==1 and #sent==1 and QuestTriageCharDB.sharePlan==false)
QT.SetPartySharing(true)
locked=true
assert(not QT.PartyCanFly(25,77))

-- Lakeshire can appear as known on the zone map before the character
-- has spoken to the flight master. No onward flight or quest plan is required.
do
  local db={known={[5]=true},routes={}}
  local node={nodeID=5,isUndiscovered=false}
  local here=at(110)
  here.uiMapId=1433
  local faction="Alliance"
  local env=setmetatable({
    QuestTriageCharDB={travel=db}, UnitFactionGroup=function() return faction end,
    InCombatLockdown=never, UnitOnTaxi=never, GetTaxiMapID=function() return 1433 end,
    C_TaxiMap={GetTaxiNodesForMap=function() return {node} end,
      GetAllTaxiNodes=function() return {{nodeID=5,state=Enum.FlightPathState.Current}} end}
  },{__index=_G})
  local ns=setmetatable({TransportLocation=function(p)
    if p[1]==1433 then local loc=at(0); loc.name=p[4]; return loc end
  end},{__index=QT})
  local loadTravel=assert(loadfile("Travel.lua"))
  setfenv(loadTravel,env)
  loadTravel("QuestTriage",ns)
  local hint=assert(ns.NearbyFlight(here))
  assert(hint.text=="Check flights at Lakeshire" and hint.right=="110 yd" and hint.kind=="goto")
  for _,compact in ipairs({true,false}) do
    local rows=QT.BuildRows(QT.Triage({},player),player,{}, {compact=compact,flight=hint})
    assert(rows[1].style=="hero" and rows[2]==hint)
  end
  faction="Horde"
  assert(not ns.NearbyFlight(here))
  faction="Alliance"
  here.wx=251
  assert(not ns.NearbyFlight(here))
  here.wx=110
  node.isUndiscovered=true
  t=t+61
  assert(ns.NearbyFlight(here).text=="Learn the flight path at Lakeshire")
  db.routes[2]={[5]=30}
  assert(not ns.NearbyFlight(here))
  db.routes[2]=nil
  ns.NoteTaxiMap()
  assert(db.known[5] and not ns.NearbyFlight(here))
end

local island=at(0,3)
local connect={speed=7,money=50,edges={{from=origin,to=remote,seconds=60,text="Boat"},
  {from=remote,to=island,seconds=30,fare=50,text="Fly"}}}
local across=QT.PlanTrips({ready(1,"Arrival",100,island)},origin,connect)
assert(across.steps[1].text=="Boat" and across.steps[2].text=="Fly")
connect.edges[1].fare=1
assert(not QT.PlanTrips({ready(1,"Arrival",100,island)},origin,connect))
