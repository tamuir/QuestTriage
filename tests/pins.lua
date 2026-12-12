-- Exercise the actual Guide waypoint buttons without a live map canvas.
local core = ...
local ns = setmetatable({}, {__index=core})
local alt, hover, world, mini = false, "away", {}, {}
local function noop() end
local function widget()
  return setmetatable({
    CreateTexture=widget, CreateMaskTexture=widget, CreateAnimationGroup=widget, CreateAnimation=widget,
    SetSize=function(self,w) self.width=w end,
    SetScript=function(self,k,v) self[k]=v end,
    SetHitRectInsets=function(self,n) self.inset=n end,
    SetAlpha=function(self,a) self.alpha=a end,
    EnableMouse=function(self,v) self.enabled=v end,
    IsMouseOver=function(self,pad) return hover=="center" or (pad and hover=="near") end,
  },{__index=function() return noop end})
end
local pins={
  AddWorldMapIconMap=function(_,_,button) world[#world+1]=button end,
  AddMinimapIconMap=function(_,_,button) mini[#mini+1]=button end,
  RemoveAllWorldMapIcons=noop, RemoveAllMinimapIcons=noop,
}
local env=setmetatable({
  LibStub=function() return pins end, CreateFrame=widget, GameTooltip={IsOwned=noop},
  C_Map={CanSetUserWaypointOnMap=noop}, C_Timer={After=noop},
  IsAltKeyDown=function() return alt end,
},{__index=_G})
local loadGuide=assert(loadfile("Guide.lua"))
setfenv(loadGuide,env)
loadGuide("QuestTriage",ns)
local loc={uiMapId=1433,x=24,y=54}
assert(ns.SetWaypoint(loc,{icon="pickup",quiet=true,after={loc=loc}}))
local button=world[2]
assert(world[1].width==18 and button.width==26 and button.glow.width<36)
assert(button.width-2*button.inset==12 and mini[1].width==16 and mini[2].width==20)
hover="near"
button:OnUpdate(0.1)
assert(button.alpha<0.5)
hover="center"
button:OnUpdate(0.1)
assert(button.alpha==1)
alt=true
button:OnUpdate(0.1)
assert(button.enabled==false and button.alpha<0.2)
alt=false
button:OnUpdate(0.1)
assert(button.enabled and button.alpha==1)
button:OnClick("RightButton")
assert(not ns.PinInfo())

-- A manually requested meeting uses the existing addon pins only.
env.C_Map.CanSetUserWaypointOnMap=function() return true end
env.C_Map.SetUserWaypoint=function() error("overwrote the native waypoint") end
env.C_SuperTrack={SetSuperTrackedUserWaypoint=function() error("changed tracking") end}
local point={id=101}
assert(ns.SetWaypoint(loc,{icon="group",quiet=true,meeting=point}))
assert(ns.PinInfo().meeting==point and world[#world]==button and mini[#mini]==mini[2])
button:OnClick("RightButton")
assert(not ns.PinInfo())

-- The compass reads the distance from the same map vector as the angle.
function pins:GetPlayerWorldPosition() return 10,20,1 end
function pins:GetWorldVector(inst,x,y,tx,ty)
  assert(inst==1 and x==10 and y==20 and tx==30 and ty==40)
  return 1.5,28.28
end
local angle,yards=ns.AngleTo({inst=1,wx=30,wy=40})
assert(angle==1.5 and yards==28.28)
assert(not ns.AngleTo({inst=2,wx=30,wy=40}))
