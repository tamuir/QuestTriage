-- Run the real panel event handler and layout against a minimal WoW client.
local core = ...
local ns = setmetatable({ICONS={}}, {__index=core})
local function noop() end
local queue, now, runs, target, combat = {}, 0, 0
local panelTick
local env = setmetatable({
  StaticPopupDialogs={}, SlashCmdList={}, QuestTriageDB={opts={style="power"}}, QuestTriageCharDB={history={},hidden={}},
  C_Timer={After=function(_,fn) queue[#queue+1]=fn end,NewTicker=function(seconds,fn) if seconds==2 then panelTick=fn end end},
  debugprofilestop=function() return now end, GetTime=function() return now/1000 end,
  time=os.time, InCombatLockdown=function() return combat end, UnitOnTaxi=noop,
  UnitLevel=function() return 12 end, UnitIsDeadOrGhost=noop, GetBindLocation=noop,
  GameRulesUtil={IsPlayerAtEffectiveMaxLevel=noop}, IsXPUserDisabled=noop,
  C_Map={GetBestMapForUnit=noop}, date=os.date, GetAddOnMetadata=noop,
}, {__index=_G})
assert(loadfile("tests/widgets.lua"))(env)
local ui=assert(loadfile("UI.lua"))
setfenv(ui,env)
ui("QuestTriage",ns)
ns.ReadPlayer=function() return {level=12,xp=4500,xpMax=5000,greenRange=6} end
ns.ReadQuestLog=function() return {} end
ns.PlayerLocation=function() return {wx=0,wy=0,inst=1} end
ns.ReadPower=function() return {} end
ns.NearbyFlight=noop
ns.ReadTravel=function() return {edges={},speed=7} end
ns.ReadPickups,ns.CheckArrival,ns.PinInfo,ns.ReadManaPct=noop,noop,noop,noop
ns.ReadTarget=function() return target end
ns.GuideState=function() return "ready" end
ns.UpdatePartyPlan,ns.ShowCopyWindow=noop,noop
ns.BuildPowerPlan=function(_,_,_,_,travel)
  runs=runs+1
  now=now+5
  travel.checkpoint()
end
local function event(e) env.QuestTriageFrame:OnEvent(e) end
local function drain() while #queue>0 do table.remove(queue,1)() end end
ns.SetShown(true)
assert(#queue==1)
target={canAttack=true,level=20,name="Wolf"}
event("PLAYER_TARGET_CHANGED")
drain()
local rows=ns.lastSpecs
assert(runs==1 and rows[rows.fightIndex].fight)
local first=rows[1]
target=nil
event("PLAYER_TARGET_CHANGED")
assert(rows[rows.fightIndex].fight==nil and rows[1]==first and runs==1 and #queue==0)
event("BAG_UPDATE_DELAYED")
event("PLAYER_TARGET_CHANGED")
drain()
assert(runs==2)
local previous=ns.lastSpecs
ns.Render()
combat=true
event("PLAYER_REGEN_DISABLED")
drain()
assert(ns.lastSpecs==previous,"combat cancelled the stale refresh")
combat=false
event("PLAYER_REGEN_ENABLED")
drain()
ns.Debug()
assert(env.QuestTriageCharDB.debug[5]:find("1 cancelled"))
assert(runs==4)
env.QuestTriageDB.opts.compact=true
ns.Render()
drain()
event("PLAYER_TARGET_CHANGED")
assert(runs==5 and #queue==0 and #ns.lastSpecs==1)
previous=ns.lastSpecs
ns.Render()
event("BAG_UPDATE_DELAYED")
table.remove(queue,1)()
assert(ns.lastSpecs==previous,"a new bag event invalidates the old search")
drain()
assert(runs==7 and ns.lastSpecs~=previous)
previous=ns.lastSpecs
ns.Render()
ns.SetShown(false)
drain()
assert(runs==8 and ns.lastSpecs==previous)

-- The live party section coexists with the fast target warning and the compact panel.
ns.PartyRows=function()
  return {{style="party",kind="party",text="Group"},{style="crew",text="Friend",right="1/2",progress=0.5}}
end
env.QuestTriageDB.opts.compact=false
ns.SetShown(true)
drain()
local live=ns.lastSpecs
assert(live[2].text=="Group" and live[3].text=="Friend")
local count, index=runs,live.fightIndex
for i=1,10 do ns.RefreshPartyRows() end
assert(count==runs and index==live.fightIndex and live[3].text=="Friend")
target={canAttack=true,level=20,name="Wolf"}
event("PLAYER_TARGET_CHANGED")
assert(live[live.fightIndex].fight and live[3].text=="Friend")
env.QuestTriageDB.opts.compact=true
ns.Render()
drain()
assert(ns.lastSpecs[2].text=="Group" and ns.lastSpecs[3].text=="Friend")

-- A visible tracker rechecks range on its existing two-second tick.
-- No repeated full refresh while standing still with unchanged teammates.
do
  local changed,checks=false,0
  env.IsInGroup=function() return true end
  env.IsInRaid=noop
  ns.RetryPartyHello,ns.PartyLogChanged=noop,noop
  ns.PartyStateChanged=function() checks=checks+1; return changed end
  env.QuestTriageCharDB.sharePlan=true
  ns.Render(); drain()
  local before=runs
  now=now+2000
  panelTick(); drain()
  assert(checks==1 and runs==before)
  changed=true
  now=now+2000
  panelTick(); drain()
  assert(checks==2 and runs==before+1)
  changed=false
  now=now+2000
  panelTick(); drain()
  assert(checks==3 and runs==before+1)
  env.QuestTriageCharDB.sharePlan=false
  now=now+2000
  panelTick(); drain()
  assert(checks==3 and runs==before+1)
end

-- A burst of peer reports can race a yielding search. Keep one pending
-- refresh until the search finishes. A normal intervening render covers it.
do
  local before=runs
  ns.PartyTimerNeeded=noop
  ns.Render()
  assert(#queue==1)
  for i=1,8 do ns.RequestPartyRefresh() end
  assert(#queue==2,"one party burst scheduled several renders")
  table.remove(queue,2)() -- party callback while the planner is suspended
  drain()
  now=now+2000
  panelTick(); drain()
  assert(runs==before+2,"party update lost while planner was busy")
  ns.RequestPartyRefresh()
  ns.Render()
  drain()
  now=now+2000
  panelTick(); drain()
  assert(runs==before+3,"replanned twice for the same update")
end

-- Exercise the actual +/- button, including a change during a yielded plan.
local toggle
for _,button in ipairs(env.buttons) do if button.label=="+" then toggle=button end end
assert(toggle,"no compact button")
local panel,scroll=env.QuestTriageFrame,env.QuestTriageScroll
local start=runs
for i=1,6 do
  local compact=i%2==0
  scroll:SetVerticalScroll(130)
  toggle:OnClick()
  assert(scroll:GetVerticalScroll()==0,"toggle retained scroll offset")
  assert(panel.width==(compact and 300 or 340),"header and panel switched separately")
  assert(toggle.label==(compact and "+" or "-"))
  assert((not ns.lastSpecs.fightIndex)==compact)
  assert(ns.lastSpecs[2].text=="Group")
  assert(runs==start and #queue==0,"layout change launched another route search")
end
ns.Render()
assert(#queue==1)
toggle:OnClick()
assert(panel.width==340 and ns.lastSpecs.fightIndex)
drain()
assert(runs==start+1 and panel.width==340 and ns.lastSpecs.fightIndex)

-- The Settings path also runs in WoW. Toggle a five-player demo in the
-- existing panel, then use the compact party heading to open just that group.
local setting
local pages,entries,opened={},{},nil
local function page(title,parent)
  local page={parent=parent,headers={},buttons={},keys={}}
  pages[title]=page
  function page:GetID() return title end
  function page:AddInitializer(item)
    if item.click then self.buttons[item.name]=item.click
    else self.headers[#self.headers+1]=item.name end
  end
  return page,page
end
local function control(owner,entry)
  assert(owner==entry.page)
  owner.keys[#owner.keys+1]=entry.key
  function entry:SetParentInitializer(parent) self.parent=parent end
  return entry
end
env.CreateSettingsListSectionHeaderInitializer=function(name) return {name=name} end
env.CreateSettingsButtonInitializer=function(name,label,click,tooltip,searchable)
  assert(label and tooltip and searchable~=nil)
  return {name=name,click=click}
end
env.MinimalSliderWithSteppersMixin={Label={}}
env.Settings={
  VarType={},RegisterVerticalLayoutCategory=page,
  RegisterVerticalLayoutSubcategory=function(parent,title) return page(title,parent) end,
  RegisterAddOnSetting=function(owner,name,key,db,_,label,default)
    assert(not entries[key] and label and default~=nil)
    if db[key]==nil then db[key]=default end
    local entry={page=owner,db=db,key=key}
    entries[key]=entry
    function entry:SetValueChangedCallback(fn) self.callback=fn end
    function entry:SetValue(v) db[key]=v; if self.callback then self.callback(self,v) end end
    if name=="QUESTTRIAGE_COMPACT" then setting=entry end
    return entry
  end,
  CreateCheckbox=control,CreateDropdown=control,CreateSlider=control,
  RegisterAddOnCategory=function(root) assert(root==pages["Quest Triage"]) end,
  OpenToCategory=function(id) opened=id end,
  CreateSliderOptions=function() return {SetLabelFormatter=noop} end,
}
env.C_ChatInfo={RegisterAddonMessagePrefix=noop}
env.IsInGroup=function() return false end
ns.TrackTaxi=noop
local partyPanel=assert(loadfile("PartyPanel.lua"))
setfenv(partyPanel,env)
partyPanel("QuestTriage",ns)
env.QuestTriageCharDB.partyMode="leader"
env.QuestTriageDB.opts.stat="speed"
env.QuestTriageFrame:OnEvent("ADDON_LOADED","QuestTriage")
do
  local root=pages["Quest Triage"]
  assert(pages.Panel.parent==root and pages.Party.parent==root)
  assert(table.concat(root.keys,",")=="style,timedFirst,openMap,hearthTips,gearTips,autoSellJunk")
  assert(table.concat(pages.Panel.keys,",")=="compact,stat,locked,fadeInCombat,scale,bgAlpha")
  assert(table.concat(pages.Party.keys,",")=="sharePlan,partyMode,shareHearth")
  assert(#root.headers==3 and #pages.Panel.headers==2 and #pages.Party.headers==2)
  for _,entry in pairs(entries) do
    assert(entry.db==(entry.page==pages.Party and env.QuestTriageCharDB or env.QuestTriageDB.opts))
  end
  assert(entries.stat.parent==setting and entries.partyMode.parent==entries.sharePlan and entries.shareHearth.parent==entries.sharePlan)
  ns.OpenOptions()
  assert(opened=="Quest Triage")
  root.buttons.Panel()
  assert(opened=="Panel")
  root.buttons.Party()
  assert(opened=="Party")
  pages.Party.buttons["Party preview"]()
  assert(ns.partyDemo and ns.partyDemo.size==3 and not env.QuestTriageCharDB.sharePlan)
  assert(env.QuestTriageCharDB.partyMode=="leader" and env.QuestTriageDB.opts.stat=="speed")
  ns.StopPartyDemo()
end
setting:SetValue(false)
local function checkPreview(command)
  ns.PartyCommand(command)
  local demo=ns.partyDemo
  local count=ns.lastSpecs.partyCount
  assert(count>1)
  for i=1,4 do
    toggle:OnClick()
    local specs=ns.lastSpecs
    assert(panel.width==300 and specs.partyCount==1 and not specs.fightIndex)
    local head=specs[specs.partyStart]
    assert(head.data.op=="fold" and head.folded==true)
    ns.PartyClick(head.data)
    assert(specs.partyCount==count and specs[specs.partyStart].folded==false)
    setting:SetValue(false)
    assert(panel.width==340 and ns.lastSpecs.partyCount==count and ns.partyDemo==demo)
  end
  ns.StopPartyDemo()
  assert(not ns.lastSpecs.partyStart and ns.lastSpecs.fightIndex)
end
env.QuestTriageDB.shown=true
checkPreview("party demo 5")
checkPreview("party live 5")
assert(runs==start+1 and #queue==0)

-- The Next card has one compass. A turn or a change in distance must
-- never launch a new route search or leave an old reading on a new task.
do
  local before=runs
  local hero={style="hero",planned=true,text="Hunt",loc={wx=0,wy=0,inst=1},showRange=true,yards=78}
  ns.lastSpecs={hero}
  local distance,angle=78.2,1.5
  ns.AngleTo=function(loc) assert(loc==hero.loc); return angle,distance end
  env.GetPlayerFacing=function() return 0.5 end
  ns.RefreshPartyRows()
  local nav
  for _,w in ipairs(env.frames) do if rawget(w,"distance") then assert(not nav); nav=w end end
  assert(nav,"missing compass")
  local rotation,writes=nil,0
  nav.pointer.SetRotation=function(_,value) rotation=value; writes=writes+1 end
  panel:OnUpdate(0.25)
  assert(nav:IsShown() and rotation==1 and nav.distance.label=="78 yd" and nav.distance:IsShown())
  ns.RefreshPartyRows()
  assert(nav:IsShown() and nav.distance:IsShown(),"party refresh blinked the compass")
  for i=1,40 do panel:OnUpdate(0.05) end
  assert(writes==1,"stationary compass kept writing rotations")
  angle,distance=2,36.8
  panel:OnUpdate(0.05)
  assert(rotation==1.5 and nav.distance.label=="78 yd","distance text should update slower than the pointer")
  panel:OnUpdate(0.25)
  assert(nav.distance.label=="37 yd")
  angle,distance=nil,nil
  panel:OnUpdate(0.1)
  assert(not nav:IsShown(),"lost map position kept a stale compass")
  hero.showRange=false
  ns.RefreshPartyRows()
  angle,distance=1,0
  panel:OnUpdate(0.25)
  assert(nav:IsShown() and not nav.distance:IsShown(),"hearthstone acquired a walking distance")
  hero.loc=nil
  ns.RefreshPartyRows()
  panel:OnUpdate(0.25)
  assert(not nav:IsShown() and runs==before and #queue==0)
end

-- The same widgets can go from a planned trip to an ordinary action.
-- The caption, node styling, party colors and progress must all reset.
do
  local function button(text)
    for _,b in ipairs(env.buttons) do
      if b:IsShown() and rawget(b,"text") and b.text.label==text then return b end
    end
    error("missing "..text)
  end
  local function same(a,b)
    for i,v in ipairs(b) do assert(a[i]==v,"color mismatch") end
  end
  ns.lastSpecs={
    {style="hero",text="Hand in Forest",caption="HAND IN",headline="Forest",sub="+250 XP"},
    {style="routeStop",text="Druid",current=true,num=1},
    {style="routeStop",text="Next village",num=2,last=true},
    {style="header",kind="party",text="Party",folded=true},
    {style="crew",text="Scout",progress=0.4,right="2/5"},
  }
  ns.RefreshPartyRows()
  local hero,stop,nextStop,header,member=button("Forest"),button("Druid"),button("Next village"),button("Party"),button("Scout")
  assert(hero.caption:IsShown() and hero.caption.label=="HAND IN" and hero.fullText=="Hand in Forest")
  same(hero.caption.ink,ns.PANEL_INK.gold)
  same(stop.bg.tint,ns.PANEL_SURFACE.current)
  same(nextStop.bg.tint,ns.PANEL_SURFACE.route)
  same(header.text.ink,ns.PANEL_INK.mint)
  same(member.bar.fill,ns.PANEL_INK.mint)
  assert(header.mark:IsShown() and header.plus:IsShown())
  ns.lastSpecs[4].folded=false
  ns.RefreshPartyRows()
  assert(header.mark:IsShown() and not header.plus:IsShown())
  local cue=env.animations[1]
  assert(#env.animations==1)
  local before=cue.plays
  local task=ns.lastSpecs[1]
  task.questID,task.objectiveProgress=101,0.5
  ns.RefreshPartyRows()
  assert(cue.plays==before)
  task.objectiveProgress=0.6
  ns.RefreshPartyRows()
  ns.RefreshPartyRows()
  assert(cue.plays==before+1 and cue.texture.tint[1]==ns.PANEL_INK.gold[1])
  combat=true
  task.objectiveProgress=0.7
  ns.RefreshPartyRows()
  combat=false
  ns.RefreshPartyRows()
  assert(cue.plays==before+1,"combat replayed a cue")
  assert(hero.bar:IsShown() and hero.bar.width==hero.width-2 and hero.bar.height==3)
  local height=hero.height
  ns.lastSpecs={{style="hero",text="Travel",sub="Follow the road"}}
  for i=2,5 do ns.lastSpecs[i]={style="item",text="Other"} end
  ns.RefreshPartyRows()
  assert(not header.mark:IsShown() and not header.plus:IsShown())
  assert(hero==button("Travel") and not hero.bar:IsShown() and not hero.caption:IsShown() and hero.height<height)
  for _,r in ipairs({stop,nextStop,header,member}) do
    assert(not r.bg:IsShown() and not r.accent:IsShown() and not r.bar:IsShown())
    same(r.text.ink,ns.PANEL_INK.main)
  end
end

-- Use font measurements rather than character counts. In this fixture
-- the second tag fits until the scrollbar takes its gutter.
do
  local height=env.UIParent.GetHeight
  local quest={style="item",questName="[2] The Balance of Nature",tags="slow gear",right="here",progress=0.4}
  quest.text=quest.questName.."  "..quest.tags
  local other={style="item",text="Short",right="<1 min W",progress=0.5}
  ns.lastSpecs={{style="hero",text="Quest"},quest,other}
  ns.RefreshPartyRows()
  local row,second
  for _,b in ipairs(env.buttons) do
    if b:IsShown() and b.fullText==quest.text then row=b end
    if b:IsShown() and b.fullText==other.text then second=b end
  end
  assert(row.right.width==second.right.width and row.right.width==50)
  local measure,lines=row.text.GetUnboundedStringWidth,row.text.GetStringHeight
  row.text.GetUnboundedStringWidth=function() return 182 end
  row.text.GetStringHeight=function(self) return self.label:find("\n") and 24 or 12 end
  ns.RefreshPartyRows()
  assert(row.text.label==quest.text and row.height==16)
  env.UIParent.GetHeight=function() return 160 end
  ns.RefreshPartyRows()
  assert(row.text.label==quest.questName.."\nslow gear" and row.height==28 and row.bar:IsShown())
  assert(row.fullText==quest.text and row.right.label=="here")
  env.UIParent.GetHeight=height
  ns.RefreshPartyRows()
  assert(row.text.label==quest.text and row.height==16)
  other.right="A very long zone name"
  local rightHeight=second.right.GetStringHeight
  second.right.GetStringHeight=function() return 24 end
  ns.RefreshPartyRows()
  assert(row.right.width==74 and row.height==28 and second.height==28)
  second.right.GetStringHeight=rightHeight
  row.text.GetUnboundedStringWidth,row.text.GetStringHeight=measure,lines
  ns.lastSpecs[2]={style="item",text="New task"}
  ns.RefreshPartyRows()
  assert(row.text.label=="New task" and not row.right:IsShown() and not row.bar:IsShown())
end

-- Opening either the route or a quest section updates the existing panel
-- immediately, without scheduling a planner pass.
do
  local before,build=runs,ns.BuildRows
  env.IsShiftKeyDown=function() return false end
  ns.BuildRows=function(_,_,_,opts)
    local specs={{style="hero",text="Travel"}}
    for i=1,5 do
      specs[#specs+1]={style="routeStop",num=i,text="Stop "..i,step=i,current=i==1}
    end
    specs[#specs+1]={style="routeMore",title="Journey",total=5,doneCount=0}
    specs[#specs+1]={style="header",text="Quests",kind="toggle",data="now",folded=not opts.expanded.now}
    return specs
  end
  local function click(kind,folded)
    for _,b in ipairs(env.buttons) do
      if b:IsShown() and b.kind==kind then
        assert(b.mark:IsShown() and b.plus:IsShown()==folded)
        b:OnClick("LeftButton")
        assert(runs==before and #queue==0)
        return
      end
    end
    error("missing "..kind)
  end
  ns.lastSpecs=ns.BuildRows(nil,nil,nil,{expanded={}})
  ns.RefreshPartyRows()
  click("routeToggle",true)
  click("toggle",true)
  click("routeToggle",false)
  click("toggle",false)
  ns.BuildRows=build
end

-- Older Settings clients keep all preferences on one page.
do
  pages,entries={},{}
  env.Settings.RegisterVerticalLayoutSubcategory=nil
  env.CreateSettingsButtonInitializer=nil
  env.QuestTriageFrame:OnEvent("ADDON_LOADED","QuestTriage")
  local root=pages["Quest Triage"]
  assert(#root.keys==15 and not pages.Panel and not pages.Party)
  assert(root.headers[#root.headers]=="Party planning for this character")
  assert(entries.partyMode.db==env.QuestTriageCharDB and entries.stat.db==env.QuestTriageDB.opts)
end

-- The trip ETA is a fallback when another compact stat is selected.
do
  env.QuestTriageDB.opts.hearthTips=false
  ns.BuildPowerPlan=function() return {gap=500,targetLevel=13,seconds=240,xp=500,jobs={},steps={}} end
  ns.BuildRows=function() return {{style="hero",text="Walk",planned=true}} end
  ns.LevelPace=function() return 1700,nil,12 end
  ns.QuestForecast=function() return "Two quests",true end
  env.QuestTriageDB.opts.compact=true
  for _,case in ipairs({{"speed","1,700 XP/hr"},{"quests","Two quests"},{"eta","Level 13 in ~4 min"}}) do
    env.QuestTriageDB.opts.stat=case[1]
    ns.Render(); drain()
    local found
    for _,font in ipairs(env.labels) do if font.label==case[2] then found=true end end
    assert(found,"lost selected stat "..case[1])
  end
end

-- Completing an objective is distinct from the game confirming the hand-in.
do
  local cue=env.animations[1]
  local before=cue.plays
  ns.NotePartyHandIn=noop
  panel:OnEvent("QUEST_TURNED_IN",123,250)
  assert(cue.plays==before+1 and cue.texture.tint[1]==ns.PANEL_INK.gold[1])
  drain()
  assert(cue.plays==before+1 and #queue==0)
end
