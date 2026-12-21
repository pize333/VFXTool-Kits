-- Run from the repository root with Lua 5.3+. Small doubles, no engine required.
math.atan2=math.atan2 or math.atan
local function signal()
    local t = {}
    function t:Connect(fn)
        table.insert(self,fn)
        return {Disconnect=function() end}
    end
    function t:fire()
        for _,fn in ipairs(self) do fn() end
    end
    return t
end
local function object(kind)
    local obj = {AbsoluteSize={X=358},kind=kind,Activated=signal(),Focused=signal(),FocusLost=signal(),events={}}
    function obj:GetPropertyChangedSignal(prop)
        self.events[prop] = self.events[prop] or signal()
        return self.events[prop]
    end
    function obj:ClearAllChildren() self.children = {} end
    obj:ClearAllChildren()
    return setmetatable(obj,{__newindex=function(self,key,v)
        if key == "Parent" then table.insert(v.children,self) if kind=="UIStroke" or kind=="UIPadding" then v[kind]=self end end
        rawset(self,key,v)
    end})
end
Instance = {new=object}
Enum = setmetatable({},{__index=function()
    return setmetatable({},{__index=function(_,key) return key end})
end})
local function tuple(...) return {...} end
UDim2 = {new=tuple,fromOffset=function(x,y) return tuple(0,x,0,y) end,
    fromScale=function(x,y) return tuple(x,0,y,0) end}
UDim, DockWidgetPluginGuiInfo = {new=tuple}, {new=tuple}
Color3 = {fromRGB=function(r,g,b) return string.format("#%02x%02x%02x",r,g,b) end}
NumberRange,Vector2,Vector3,ColorSequence,NumberSequence = UDim,UDim,UDim,UDim,UDim
local hex = Color3.fromRGB
local colorMeta = {__tostring=function(c) return hex(c.r,c.g,c.b) end}
function Color3.fromRGB(r,g,b)
    local c = {r=r,g=g,b=b,type="Color3"}
    function c:Lerp(other,t)
        local function blend(k) return math.floor(self[k]*(1-t)+other[k]*t+0.5) end
        return Color3.fromRGB(blend("r"),blend("g"),blend("b"))
    end
    return setmetatable(c,colorMeta)
end
NumberSequenceKeypoint={new=function(t,v,e) return {Time=t,Value=v,Envelope=e} end}
NumberSequence={new=function(points)
    if type(points)=="number" then points={{Time=0,Value=points},{Time=1,Value=points}} end
    return {type="NumberSequence",Keypoints=points}
end}
ColorSequenceKeypoint=NumberSequenceKeypoint
ColorSequence={new=function(points) return {type="ColorSequence",Keypoints=points} end}
typeof = function(v) return type(v)=="table" and v.type or type(v) end
local selected = {}
local selection = {SelectionChanged=signal(),Get=function() return selected end}
local history = {OnUndo=signal(),OnRedo=signal(),starts=0,ends=0}
function history:TryBeginRecording()
    if self.busy then return nil end
    self.starts = self.starts+1
    return "token"
end
function history:FinishRecording(id,op)
    assert(id=="token")
    self.ends = self.ends+1
    self.last=op
    if self.fail then error("history failed") end
end
local identity = function(_,v) return v end
game = {Selection=selection,ChangeHistoryService=history,HttpService={JSONEncode=identity,JSONDecode=identity}}
function game:GetService(k) return assert(self[k]) end
local dock = object("Dock")
local button = {Click=signal(),SetActive=function() end}
plugin = {Unloading=signal(),CreateToolbar=function() return {CreateButton=function() return button end} end,
    CreateDockWidgetPluginGuiAsync=function() return dock end,
    GetSetting=function(self,k) if k=="VFXToolKits.Accent" then return self.accent end return self.saved end, SetSetting=function(self,k,v) if k=="VFXToolKits.Accent" then self.accent=v else self.saved=v end end}
local slots={}
local oldGet,oldSet=plugin.GetSetting,plugin.SetSetting
function plugin:GetSetting(k)
    if k:match("^VFXToolKits%.Recipe") then return slots[k] end
    return oldGet(self,k)
end
function plugin:SetSetting(k,v)
    if k:match("^VFXToolKits%.Recipe") then slots[k]=v return end
    oldSet(self,k,v)
end
local src = io.open("src/VFXToolKits.plugin.lua"):read("*a")
local api = assert(load(src.."\nreturn {parseValue, plan, commit, readPresets}"))()
local parse = api[1]
local function find(parent,key,kind)
    if kind=="TextButton" and parent.Visible==false then return nil end
    if (not kind or parent.kind==kind) and (parent.Text==key or parent.PlaceholderText==key) then return parent end
    for _,child in ipairs(parent.children) do
        local match=find(child,key,kind)
        if match then return match end
    end
end
local function click(key)
    local b=assert(find(dock,key,"TextButton"),key)
    assert(#b.Activated==1,key)
    b.Activated:fire()
end
local function set(key,v)
    local box=assert(find(dock,key))
    box.Text=v
    box:GetPropertyChangedSignal("Text"):fire()
end
local function selectObjects(list)
    selected=list
    selection.SelectionChanged:fire()
end
local function snapshot(name)
    if type(onSnapshot) == "function" then onSnapshot(dock,name) end
end
local function obj(kind)
    return {ClassName=kind,IsA=function(_,test) return test==kind end}
end
local root=dock.children[1]
for _,width in ipairs({320,520,700,390}) do
    root.AbsoluteSize.X=width
    root:GetPropertyChangedSignal("AbsoluteSize"):fire()
    local tab=find(dock,"Lab")
    assert(tab.Size[2]==(width>=520 and 88 or -7))
end
button.Click:fire()
assert(dock.Enabled)
click("Apply changes")
assert(history.starts==0)
assert(parse("boolean","false")==false and parse("boolean","yes")==nil)
assert(tostring(parse("Color3","255, 120, 40"))=="#ff7828")
assert(parse("Color3","256,0,0")==nil and tostring(parse("Color3","#65E4BD"))=="#65e4bd")
assert(parse("number","1e999")==nil and parse("Vector3","1,,3")==nil)
assert(parse("NumberRange","5,1")==nil and parse("NumberRange","1,5")[2]==5)
assert(parse("UDim2","1,2,3,4")[4]==4 and parse("Vector3","1,2,3")[3]==3)
assert(parse("NumberSequence","0.7").Keypoints[1].Value==0.7 and tostring(parse("ColorSequence","#FF7800").Keypoints)=="#ff7800")
local parts={}
for i=1,6 do parts[i]=obj("Part") parts[i].Transparency=0 end
selectObjects(parts)
set("New value","0.35")
snapshot("edit")
click("Apply changes")
assert(history.starts==1 and history.ends==1 and history.last=="Commit" and parts[6].Transparency==0.35)
click("Apply changes")
assert(history.starts==1)
selectObjects({parts[1],obj("Folder")})
set("New value","0.5")
history.busy=true
click("Apply changes")
assert(parts[1].Transparency==0.35)
history.busy=false
click("Apply changes")
assert(parts[1].Transparency==0.5 and parts[2].Transparency==0.35)
local locked=setmetatable({ClassName="Part"},{__index={Transparency=0},__newindex=function() error("locked") end})
selectObjects({locked})
click("Apply changes")
assert(history.last=="Cancel")
history.fail=true
click("Apply changes")
assert(find(dock,"Check the selection. Undo recording failed."))
history.fail=false
local a,b=obj("ParticleEmitter"),obj("ParticleEmitter")
a.Rate,b.Rate=3,4
a.Color="original"
selectObjects({a,b})
click("VFX")
click("Particle Aura")
assert(a.Rate==18 and b.Rate==18 and a.Color=="original")
snapshot("vfx")
click("Particle Burst")
assert(a.Rate==0)
for _,case in ipairs({{"Trail","Trail Polish","FaceCamera",true},{"Beam","Beam Polish","Segments",12},{"Light","Light Setup","Range",16}}) do
    local target=obj(case[1])
    selectObjects({target,a})
    click(case[2])
    assert(target[case[3]]==case[4] and a[case[3]]==nil)
end
selectObjects({a,b})
click("Presets")
for _,pair in ipairs({{"Rate","Ambient mist"},{"Lifetime","Short sparks"},{"LightEmission","Soft glow"}}) do
    click("Edit")
    click(pair[1])
    find(dock,"Property name"):GetPropertyChangedSignal("Text"):fire()
    find(dock,"New value"):GetPropertyChangedSignal("Text"):fire()
    click("Presets")
    set("Preset name",pair[2])
    click("Save preset")
end
assert(#api[4]()==3)
snapshot("presets")
click("Delete")
assert(#plugin.saved==3)
click("Confirm")
assert(#plugin.saved==2)
click("Ambient mist   /   Rate")
assert(find(dock,"Property name").Text=="Rate" and a.Rate==0)
assert(history.starts==history.ends)
assert(#api[2]({{Source="x"}},"Source","y")==0)
NumberSequenceKeypoint={new=function(t,v,e) return {Time=t,Value=v,Envelope=e} end}

a.Size={Keypoints={NumberSequenceKeypoint.new(0,2,1),NumberSequenceKeypoint.new(1,0,0)}}
function a:Emit(n) self.emitted=(self.emitted or 0)+n end
function a:GetDescendants() return {} end
local folder=obj("Folder")
function folder:GetDescendants() return {a} end
selectObjects({folder,a})
click("Tune")
click("Scope: selected emitters")
click("× 1.25")
assert(a.Size.Keypoints[1].Value==2.5 and a.Size.Keypoints[1].Envelope==1.25 and a.Size.Keypoints[2].Time==1)
click("Emit once")
assert(a.emitted==12)
snapshot("tune")
click("Style")
selectObjects({a,b})
snapshot("style")
click("Tide")
click("Review gradient")
assert(find(dock,"New value").Text=="0:#DCFFFE 0.5:#42C8E8 1:#3246CC")
assert(parse("ColorSequence",find(dock,"New value").Text).Keypoints[3].Time==1)
assert(parse("NumberSequence","0:1 0.3:4 0.2:2 1:0")==nil)
assert(parse("NumberSequence","0:0 0.5:2")==nil)
assert(parse("NumberSequence","0:0 1:0").Keypoints[2].Value==0)
selectObjects({a})
click("VFX")
a.Texture="texture1"
b.Texture="texture2"
click("Copy selected emitter")
selectObjects({b})
click("Paste look")
assert(b.Size==a.Size and b.Texture=="texture2")
a.Speed="changed"
selectObjects({a})
click("Copy selected emitter")
selectObjects({b})
click("Paste motion")
assert(b.Speed==a.Speed)
click("Mint")
assert(find(dock,"Sky") and plugin.accent==2 and #plugin.saved==2)
click("Tune")
selectObjects({a})
set("Burst count","101")
click("Emit once")
assert(a.emitted==12)
set("Burst count","42")
click("Emit once")
assert(a.emitted==54)
set("Custom multiplier","2")
click("Size")
assert(a.Size.Keypoints[1].Value==5)
assert(history.starts==history.ends)
click("Style")
set("Time:value pairs","0:0 0.4:3 1:0")
click("Size")
local previous = a.Size
assert(a.Size==previous and find(dock,"Property name").Text=="Size")
click("Apply changes")
assert(a.Size~=previous and a.Size.Keypoints[2].Value==3)
assert(parse("ColorSequence","0:#FF0022 1:#BAD")==nil)
assert(parse("NumberSequence","0:1 1:1 1:1")==nil)
assert(parse("NumberSequence","0:0 1:1e999")==nil)
assert(parse("NumberSequence","0:0 1:-1")==nil)
local many={}
for i=1,11 do
    many[i]=obj("ParticleEmitter")
    many[i].GetDescendants=a.GetDescendants
    many[i].Emit=a.Emit
end
selectObjects(many)
click("Tune")
set("Burst count","100")
click("Emit once")
assert(many[1].emitted==nil and find(dock,"Lower the burst to 1,000 particles total."))
set("Custom multiplier","0")
local previousStarts=history.starts
click("Size")
assert(history.starts==previousStarts and history.starts==history.ends)


for _,theme in ipairs({"Sky","Lilac","Copper","Rose"}) do click(theme) end
-- 0.4: recipes, scope, review invalidation, local storage and emission budget.
NumberRange={new=function(lo,hi) return {Min=lo,Max=hi or lo,type="NumberRange"} end}
local function effect(class,name)
    local o=obj(class)
    function o:GetFullName() return "FX."..name end
    function o:GetDescendants() return {} end
    o.Rate,o.Enabled,o.Lifetime=60,true,NumberRange.new(1,3)
    o.LightEmission,o.Color,o.Size,o.Speed,o.Transparency=0,false,false,false,false
    return o
end
local fire,smoke,off=effect("ParticleEmitter","Core"),effect("ParticleEmitter","Dust"),effect("ParticleEmitter","Off")
smoke.Rate,off.Enabled=30,false
function folder:GetDescendants() return {fire,smoke,off} end
selectObjects({folder,fire})
click("Tune")
set("Custom multiplier","1.5")
set("Burst count","12")
set("Total particles per second","45")
click("Scan rates")
assert(find(dock,"2 active   ·   90.0 / s   ·   ~180 live"))
snapshot("budget")
click("Limit rates")
assert(fire.Rate==30 and smoke.Rate==15 and off.Rate==60)
local start=history.starts
click("Limit rates")
set("Total particles per second","0")
click("Limit rates")
assert(history.starts==start)
click("Lab")
click("Sparks")
click("Review recipe")
assert(find(dock,"1 matched  ·  6 changes  ·  0 same"))
click("Scope: selection only")
click("Apply recipe")
assert(history.starts==start)
click("Review recipe")
assert(find(dock,"3 matched  ·  18 changes  ·  0 same"))
snapshot("lab")
click("Next change")
click("Previous change")
fire.Rate=33
click("Apply recipe")
assert(history.starts==start and fire.Rate==33)
click("Save slot")
click("Fog")
click("Load slot")
click("Review recipe")
click("Apply recipe")
assert(fire.Rate==32 and off.Rate==32 and off.Enabled==false and history.starts==start+1)
assert(fire.Size.Keypoints[1].Envelope==0.1 and #plugin.saved==2)
click("Slot 1 / 8")
click("Load slot")
assert(find(dock,"Empty or invalid slot."))
start=history.starts
for _,bad in ipairs({"Rate=-1","Rate=2\nRate=4","Source=hi","Lifetime=1,21","Transparency=0:0 1:1~0.2","bad"}) do
    set("Property=value per line",bad)
    click("Review recipe")
    click("Apply recipe")
    assert(history.starts==start)
end
for _,case in ipairs({{"Arc","Beam","Width0",0.5},{"Ribbon","Trail","Lifetime",0.45},
    {"Lantern","Light","Range",14},{"Ice","Light","Brightness",3},{"Fog","ParticleEmitter","Rate",8}}) do
    local o=effect(case[2],case[1])
    o.Width0,o.Width1,o.CurveSize0,o.CurveSize1,o.FaceCamera=1,1,0,0,false
    o.WidthScale,o.Brightness,o.Range,o.Shadows=false,0,0,false
    selectObjects({o,folder})
    click(case[1])
    click("Review recipe")
    click("Apply recipe")
    assert(o[case[3]]==case[4],case[1])
end
selectObjects({fire})
click("Style")
click("Flicker")
find(dock,"Time:value pairs"):GetPropertyChangedSignal("Text"):fire()
snapshot("variation")
click("Reverse")
local reversed=parse("NumberSequence",find(dock,"Time:value pairs").Text)
assert(reversed.Keypoints[2].Time==0.3 and reversed.Keypoints[2].Envelope==0.6)
assert(not parse("NumberSequence","0:1~-1 1:0"))
assert(not parse("NumberSequence","0:1~inf 1:0"))
assert(history.starts==history.ends)
print("Smoke checks passed, including 0.4 recipes, envelopes and budget")
