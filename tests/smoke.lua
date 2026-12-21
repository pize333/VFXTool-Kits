-- Run from the repository root with Lua 5.3+. Small doubles, no engine required.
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
    local obj = {kind=kind,Activated=signal(),Focused=signal(),FocusLost=signal(),events={}}
    function obj:GetPropertyChangedSignal(prop)
        self.events[prop] = self.events[prop] or signal()
        return self.events[prop]
    end
    function obj:ClearAllChildren() self.children = {} end
    obj:ClearAllChildren()
    return setmetatable(obj,{__newindex=function(self,key,v)
        if key == "Parent" then table.insert(v.children,self) end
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
    GetSetting=function(self) return self.saved end, SetSetting=function(self,k,v) self.saved=v end}
local src = io.open("src/VFXToolKits.plugin.lua"):read("*a")
local api = assert(load(src.."\nreturn {parseValue, plan, commit, readPresets}"))()
local parse = api[1]
local function find(parent,key)
    if parent.Text==key or parent.PlaceholderText==key then return parent end
    for _,child in ipairs(parent.children) do
        local match=find(child,key)
        if match then return match end
    end
end
local function click(key)
    local b=assert(find(dock,key),key)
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
button.Click:fire()
assert(dock.Enabled)
click("Apply changes")
assert(history.starts==0)
assert(parse("boolean","false")==false and parse("boolean","yes")==nil)
assert(parse("Color3","255, 120, 40")=="#ff7828")
assert(parse("Color3","256,0,0")==nil and parse("Color3","#65E4BD")=="#65e4bd")
assert(parse("number","1e999")==nil and parse("Vector3","1,,3")==nil)
assert(parse("NumberRange","5,1")==nil and parse("NumberRange","1,5")[2]==5)
assert(parse("UDim2","1,2,3,4")[4]==4 and parse("Vector3","1,2,3")[3]==3)
assert(parse("NumberSequence","0.7")[1]==0.7 and parse("ColorSequence","#FF7800")[1]=="#ff7800")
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
    click(pair[1])
    find(dock,"Property name"):GetPropertyChangedSignal("Text"):fire()
    find(dock,"New value"):GetPropertyChangedSignal("Text"):fire()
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
NumberSequence.new=function(points) return {Keypoints=points} end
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
print("Smoke checks passed")
