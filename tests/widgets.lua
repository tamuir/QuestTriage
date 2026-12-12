-- Shared frame stand-ins for the UI and multiplayer tests.
local env = ...
local function noop() end
env._G=env
local function widget()
  return setmetatable({
    SetScript=function(self,event,fn) self[event]=fn end,
    Show=function(self) self.shown=true end, Hide=function(self) self.shown=false end,
    SetShown=function(self,v) self.shown=v end, IsShown=function(self) return self.shown==true end,
    SetScrollChild=function(self,child) self.child=child end,
    SetVerticalScroll=function(self,y) self.offset=y end,
    GetVerticalScroll=function(self) return rawget(self,"offset") or 0 end,
    SetText=function(self,text) self.label=text end,
    SetTextColor=function(self,r,g,b) self.ink={r,g,b} end,
    SetColorTexture=function(self,r,g,b,a) self.tint={r,g,b,a} end,
    SetStatusBarColor=function(self,r,g,b) self.fill={r,g,b} end,
    SetSize=function(self,w,h) self.width,self.height=w,h end,
    SetPoint=function(self,anchor,x,y)
      if anchor=="TOPLEFT" and type(x)=="number" then self.x,self.y=x,y end
      if anchor=="BOTTOMRIGHT" and type(x)=="number" then self.rightInset=-x end
    end,
    SetWidth=function(self,w) self.width=w end,
    SetHeight=function(self,h) self.height=h end,
    GetFont=function() return "test",12 end, GetFrameLevel=function() return 1 end,
    GetHeight=function() return 800 end, GetStringHeight=function() return 12 end,
    GetUnboundedStringWidth=function(self) return #self.label*6 end,
    CreateAnimationGroup=function(self)
      local group={plays=0,texture=self,Stop=noop,CreateAnimation=widget}
      function group:Play() self.plays=self.plays+1 end
      table.insert(env.animations,group)
      return group
    end,
    CreateTexture=widget,CreateMaskTexture=widget,
    CreateFontString=function()
      local font=widget()
      table.insert(env.labels,font)
      return font
    end,
  },{__index=function() return noop end})
end
env.UIParent=widget()
env.animations={}
env.labels={}
env.buttons={}
env.frames={}
env.CreateFrame=function(kind,name)
  local w=widget()
  if kind=="Button" then table.insert(env.buttons,w) end
  if kind=="Frame" then table.insert(env.frames,w) end
  w.ScrollBar=widget()
  if name then env[name]=w end
  return w
end
env.CreateFont=function(name) env[name]=widget(); return env[name] end
