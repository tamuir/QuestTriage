-- Run the real panel event handler and layout against a minimal WoW client.
local core = ...
local ns = setmetatable({ICONS={}}, {__index=core})
local function noop() end
local queue, now, runs, target, combat = {}, 0, 0
local env = setmetatable({
  StaticPopupDialogs={}, SlashCmdList={}, QuestTriageDB={opts={style="power"}}, QuestTriageCharDB={history={},hidden={}},
  C_Timer={After=function(_,fn) queue[#queue+1]=fn end,NewTicker=function() end},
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
