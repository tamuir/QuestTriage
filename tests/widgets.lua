-- Shared frame stand-ins for the UI and multiplayer tests.
local env = ...
local function noop() end
env._G=env
local function widget()
  return setmetatable({
    SetScript=function(self,event,fn) self[event]=fn end,
    Show=function(self) self.shown=true end, Hide=function(self) self.shown=false end,
    SetShown=function(self,v) self.shown=v end, IsShown=function(self) return self.shown==true end,
    GetFont=function() return "test",12 end, GetFrameLevel=function() return 1 end,
    GetHeight=function() return 800 end, GetStringHeight=function() return 12 end,
    CreateTexture=widget,CreateFontString=widget,CreateMaskTexture=widget,
  },{__index=function() return noop end})
end
env.UIParent=widget()
env.CreateFrame=function(_,name)
  local w=widget()
  w.ScrollBar=widget()
  if name then env[name]=w end
  return w
end
env.CreateFont=function(name) env[name]=widget(); return env[name] end
