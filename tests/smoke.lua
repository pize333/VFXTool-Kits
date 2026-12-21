task={delay=function() end}
warn=function(err) error(err) end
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
    local obj = {AbsoluteSize={X=358},kind=kind,MouseButton1Down=signal(),MouseButton1Up=signal(),MouseMoved=signal(),MouseLeave=signal(),Activated=signal(),Focused=signal(),FocusLost=signal(),InputBegan=signal(),InputChanged=signal(),InputEnded=signal(),events={}}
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
    local c = {R=r/255,G=g/255,B=b/255,r=r,g=g,b=b,type="Color3"}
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
-- The tools draw in the viewport: one ScreenGui per window under CoreGui (Edit only).
local coreGui = object("CoreGui")
function coreGui:FindFirstChild(name) for _,c in ipairs(self.children) do if c.Name==name then return c end end end
game.CoreGui = coreGui
game.RunService = {IsEdit=function() return true end}
local panels={}
local dock = object("Dock")
local button = {Click=signal(),SetActive=function() end}
local toolButtons = {}
local actions = {}
plugin = {Unloading=signal(),CreateToolbar=function() return {CreateButton=function(_,id)
        if id=="VFXToolKits" then return button end
        toolButtons[id]={Click=signal(),SetActive=function() end}
        return toolButtons[id]
    end} end,
    CreatePluginAction=function(_,id) actions[id]={Triggered=signal()} return actions[id] end,
    CreateDockWidgetPluginGuiAsync=function(self,id)
        if id=="VFXToolKits.Main" then return dock end
        local obj=object("Dock")
        panels[id:match("Panel%.(.+)")]=obj
        return obj
    end,
    GetSetting=function(self,k) if k=="VFXToolKits.Accent" then return self.accent end return self.saved end, SetSetting=function(self,k,v) if k=="VFXToolKits.Accent" then self.accent=v else self.saved=v end end}
local slots={}
local oldGet,oldSet=plugin.GetSetting,plugin.SetSetting
local function slotted(k)
    return k=="VFXToolKits.HelpLanguage" or k=="VFXToolKits.Appearance5" or k=="VFXToolKits.LastTab" or k=="VFXToolKits.SeenGuide" or k=="VFXToolKits.PanelOpen" or k:match("^VFXToolKits%.Recipe") or k:match("^VFXToolKits%.Win%.")
end
function plugin:GetSetting(k)
    if slotted(k) then return slots[k] end
    return oldGet(self,k)
end
function plugin:SetSetting(k,v)
    if slotted(k) then slots[k]=v return end
    oldSet(self,k,v)
end
local modules={}
game.ReplicatedStorage={FindFirstChild=function(self,n) for _,o in ipairs(modules) do if o.Name==n then return o end end end,GetChildren=function() return modules end,WaitForChild=function() return modules[1] end}
script={FindFirstChild=function() return {IsA=function() return true end,Clone=function()
    local m={Name="VFXRuntime",SetAttribute=function(self,k,v) self[k]=v end,
        GetAttribute=function(self,k) return self[k] end,IsA=function(_,k) return k=="ModuleScript" end}
    return setmetatable(m,{__newindex=function(self,k,v)
        if k=="Parent" then table.insert(modules,self) end
        rawset(self,k,v)
    end})
end} end}
local src = io.open("src/VFXToolKits.plugin.lua"):read("*a")
local api = assert(load(src.."\nreturn {parseValue, plan, commit, readPresets, formatValue}"))()
-- No dock widgets in Edit: the main panel and every tool window are ScreenGuis in CoreGui.
for _,gui in ipairs(coreGui.children) do
    assert(gui.kind=="ScreenGui" and gui.Archivable==false and gui.IgnoreGuiInset==true)
    if gui.Name=="VFXToolKits.Main" then dock=gui
    else panels[assert(gui.Name:match("^VFXToolKits%.Panel%.(.+)$"))]=gui end
end
assert(dock.kind=="ScreenGui" and panels.Windows and panels.Guide==nil and panels.Emit==nil)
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
    local group=({Edit="Create",Style="Create",Lab="Create",VFX="Playback",Tune="Playback",["Emit Code"]="Playback",Presets="Tools",Optimize="Tools",Theme="Tools"})[key]
    if group and not find(dock,key,"TextButton") then click(group) end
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
local function rootOf(o)
    if o.events.AbsoluteSize then return o end
    for _,c in ipairs(o.children) do local r=rootOf(c) if r then return r end end
end
local root=rootOf(dock)
for _,width in ipairs({320,520,700,390}) do
    root.AbsoluteSize.X=width
    root:GetPropertyChangedSignal("AbsoluteSize"):fire()
    local tab=find(dock,"Lab")
    assert(tab.Size[2]==(width>=520 and 92 or -12))
end
button.Click:fire()
-- The toolbar button shows or hides the panel and the quick bar together.
assert(dock.Enabled and panels.Windows.Enabled)
button.Click:fire()
assert(not dock.Enabled and not panels.Windows.Enabled)
button.Click:fire()
assert(dock.Enabled and panels.Windows.Enabled)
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
click("Theme")
click("Ice")
assert(slots["VFXToolKits.Appearance5"] and #plugin.saved==2)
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


click("Theme") click("Orbit")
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
-- 0.5: settings, contextual help, code generation and conservative optimization.
click("Theme")
for _,n in ipairs({"Plum","Ice","Sage","Ember","Paper","Orbit"}) do click(n) end
set("Accent hex","#010101")
click("Save appearance")
assert(find(dock,"Increase text and accent contrast against both surfaces."))
set("Accent hex","#83EACE")
click("Corners   ·   12")
click("Save appearance")
assert(slots["VFXToolKits.Appearance5"]:find("#83EACE") and #plugin.saved==2)
click("Restore defaults")
snapshot("theme5")
click("Plum")
click("Emit Code")
click("? Help")
click("Português")
assert(find(dock,"Disparar um efeito no jogo") and slots["VFXToolKits.HelpLanguage"]=="PT")
click("Voltar para Emit Code")
local world=obj("Workspace")
game.Workspace=world
local group=obj("Folder")
group.Name="Impact"
group.Parent=world
function world:GetChildren() return {group} end
function world:WaitForChild(name) if name==group.Name then return group end end
function group:IsDescendantOf(w) return w==world end
local function fx(kind,name)
    local o=effect(kind,name)
    o.Name=name o.Parent=group o.Lifetime=2
    function o:GetAttributes() return self.attributes or {} end
    function o:GetAttribute(key) return self:GetAttributes()[key] end
    function o:SetAttribute(key,v) self.attributes=self.attributes or {} self.attributes[key]=v end
    function o:IsDescendantOf(other) return other==group or other==world end
    function o:GetTags() return self.tags or {} end
    function o:GetChildren() return {} end
    function o:Emit(n) self.emitted=(self.emitted or 0)+n end
    return o
end
local one,two,guard=fx("ParticleEmitter","Dust"),fx("ParticleEmitter","Dust"),fx("ParticleEmitter","Aura")
local beam=fx("Beam","Arc")
local flash=fx("Light","Flash")
flash.Enabled=false
beam.Segments,beam.CurveSize0,beam.CurveSize1=44,0,0
beam.Color,beam.Transparency=NumberSequence.new(1),NumberSequence.new(1)
one.Rate,two.Rate,guard.Rate=90,90,10
guard.attributes={EmitCount=2}
function group:GetDescendants() return {one,two,guard,beam,flash} end
selectObjects({group})
click("Install module")
assert(#modules==1 and modules[1].Parent==game.ReplicatedStorage)
click("Install module")
assert(#modules==1)
click("Generate Luau")
local code=find(dock,"Generated Luau")
assert(code.Text:find('VFX.emit({"Impact"})',1,true))
snapshot("code5")
local called=false
assert(load(code.Text,"module call","t",{game=game,require=function()
    return {emit=function(path) called=path[1]=="Impact" end}
end}))()
assert(called)
click("Mode: Module")
click("Generate Luau")
assert(code.Text:find("play%(root%)"))
function code:CaptureFocus() self.focused=true end
click("Select code")
assert(code.focused and code.SelectionStart==1 and code.CursorPosition==#code.Text+1)
local generated=code.Text
set("Generated Luau","modified")
assert(code.Text==generated)
local pendingCalls={}
local env=setmetatable({workspace=world,task={delay=function(seconds,fn)
    table.insert(pendingCalls,{seconds,fn})
end}},{__index=_G})
local function runSnippet()
    local start=assert(load(code.Text,"generated","t",env))
    start()
    assert(#pendingCalls==1)
    table.remove(pendingCalls,1)[2]()
    assert(flash.Enabled and beam.Enabled)
    table.remove(pendingCalls,1)[2]()
    assert(not flash.Enabled and beam.Enabled)
end
runSnippet()
assert(one.emitted==12)
group.Name='FX"\\\n); error("unexpected input") --'
click("Generate Luau")
runSnippet()
assert(one.emitted==24)
group.Name="Impact"
click("Preview particles")
assert(one.emitted==36)
set("Burst value","0")
click("Generate Luau")
assert(code.Text=="")
local function hasToast()
    for _,v in ipairs(root.children) do
        if v.ZIndex==50 and v.Visible==true then return true end
    end
end
assert(hasToast())
function world:GetChildren() return {group,group} end
set("Burst value","12")
click("Generate Luau")
assert(code.Text=="" and hasToast())
click("Theme") click("Sage")
selectObjects({group,one})
click("Optimize")
click("Mobile")
click("Analyze")
assert(find(dock,"Active 4   /   Possible copies 1"))
assert(one.Rate==90 and two.Enabled and beam.Segments==44)
click("Duplicates   /   Keep all")
click("Analyze")
snapshot("opt5")
two.Texture="different"
click("Optimize now")
assert(two.Enabled and hasToast())
two.Texture=nil
click("Analyze")
local recordings=history.starts
click("Optimize now")
assert(not two.Enabled and one.Rate==50 and guard.Rate==10 and beam.Segments==10)
assert(history.starts==recordings+1 and history.starts==history.ends)
one.tags={"protect"}
one.Rate=400
click("Analyze")
click("Optimize now")
assert(one.Rate==400)
env.typeof=function(v) if v==group then return "Instance" end return type(v) end
local VFX=assert(load(io.open("runtime/VFXRuntime.lua"):read("*a"),"VFXRuntime","t",env))()
function world:GetChildren() return {group} end
assert(VFX.emit({"Impact"},{count=4}))
table.remove(pendingCalls,1)[2]()
assert(flash.Enabled)
VFX.emit(group)
table.remove(pendingCalls,2)[2]()
table.remove(pendingCalls,1)[2]()
assert(flash.Enabled)
table.remove(pendingCalls,1)[2]()
assert(not flash.Enabled)
click("Playback")
click("Emit Code")
local original=modules[1]
modules[1]=obj("Folder")
modules[1].Name="VFXRuntime"
local beforeConflict=history.starts
click("Install module")
assert(history.starts==beforeConflict and #modules==1 and modules[1]~=original and hasToast())
print("0.5 checks passed including generated code and runtime execution")
-- Rock integration with an isolated storage mock.
local oldFind=script.FindFirstChild
function script:FindFirstChild(k)
    local t=oldFind()
    if k=="Rock" then
        t.FindFirstChild=function() return true end
        local clone=t.Clone
        t.Clone=function()
            local c=clone()
            c.Name="Rock"
            c.FindFirstChild=function() return nil end
            return c
        end
    end
    return t
end
click("Playback")
click("Rocks")
click("Install Rock")
assert(#modules==2 and modules[2].Name=="Rock")
click("Install Rock")
assert(#modules==2)
local snippet=find(dock,"Rock LocalScript")
function snippet:CaptureFocus() self.focused=true end
for _,preset in ipairs({"Impact","Slam","Meteor","Stomp","Quake","Dash","Charge","Fissure","Cone","Spikes","Eruption","Blast","Detonation","LavaBurst","FrostShatter","Rubble","Smash"}) do
    click(preset)
    local played
    assert(load(snippet.Text,"rock snippet","t",{game=game,require=function()
        return {AtPlayer=function(name) played=name end}
    end}))()
    assert(played==preset)
end
click("Meteor")
click("Select Rock code")
assert(snippet.focused and snippet.SelectionStart==1)
snapshot("rock6")
click("Use imported stones")
assert(hasToast())
click("? Help")
assert(find(dock,"Usar pedras no jogo"))
click("Voltar para Rocks")
assert(history.starts==history.ends)
print("Rock install, duplicate prevention and all 17 snippets passed")

-- Float panels have distinct roots and stay usable when the main dock is closed.
function group:GetChildren() return self:GetDescendants() end
local function press(id,key)
    local b=assert(find(panels[id],key,"TextButton"),id.." "..key)
    b.Activated:fire()
end
local function enter(id,key,value)
    local field=find(panels[id],key)
    local function named(o)
        if o.Name==key then field=o end
        for _,c in ipairs(o.children) do named(c) end
    end
    named(panels[id])
    assert(field,key)
    field.Text=value
    field:GetPropertyChangedSignal("Text"):fire()
end
if not panels.Windows.Enabled then click("Quick bar") end
assert(panels.Windows.Enabled)
-- The launcher is now one compact bar; Emit and Stop live on it directly.
assert(panels.Emit==nil)
-- Undragged windows are re-anchored to their corner each time they open (bar: bottom right).
do
    local bar=panels.Windows.children[1]
    bar.Position=UDim2.fromOffset(9999,9999)
    panels.Windows.Enabled=false
    panels.Windows.Enabled=true
    panels.Windows:GetPropertyChangedSignal("Enabled"):fire()
    assert(bar.Position[2]<1280 and bar.Position[4]==720-46-12)
end
-- Dragging a title bar moves the window, keeps it on screen and remembers where it was left.
do
    local frame=panels.Resize.children[1]
    local handle
    for _,c in ipairs(frame.children) do if c.kind=="TextButton" and not handle then handle=c end end
    local x0,y0=frame.Position[2],frame.Position[4]
    local function at(kind,x,y) return {UserInputType=kind,Position={X=x,Y=y}} end
    for _,fn in ipairs(handle.InputBegan) do fn(at("MouseButton1",10,10)) end
    for _,fn in ipairs(handle.InputChanged) do fn(at("MouseMovement",60,40)) end
    for _,fn in ipairs(handle.InputEnded) do fn(at("MouseButton1",60,40)) end
    assert(frame.Position[2]==x0+50 and frame.Position[4]==y0+30)
    assert(slots["VFXToolKits.Win.Resize"][1]==x0+50)
    for _,fn in ipairs(handle.InputBegan) do fn(at("MouseButton1",0,0)) end
    for _,fn in ipairs(handle.InputChanged) do fn(at("MouseMovement",-5000,-5000)) end
    for _,fn in ipairs(handle.InputEnded) do fn(at("MouseButton1",0,0)) end
    assert(frame.Position[2]==0 and frame.Position[4]==0)
end
for id,key in pairs({Properties="Timing",["Emit Code"]="Code",Resize="Resize",Retime="Retime",Color="Color"}) do
    press("Windows",key)
    assert(panels[id].Enabled)
end
selectObjects({group})
assert(find(panels["Emit Code"],"Select an effect").Text:find('VFX.emit({"Impact"})',1,true))
-- Tool windows carry no explanatory text: only field labels and buttons.
for _,id in ipairs({"Properties","Resize","Retime","Color","Emit Code","Windows"}) do
    local function words(o)
        if o.kind=="TextLabel" and o.Text and #o.Text>12 then error(id..": "..o.Text) end
        for _,c in ipairs(o.children) do words(c) end
    end
    words(panels[id].children[1])
end
enter("Properties","EmitCount","15")
enter("Properties","EmitDelay","0.3")
enter("Properties","EmitDuration","0.6")
press("Properties","Apply")
assert(one:GetAttribute("EmitCount")==15 and beam:GetAttribute("EmitDuration")==0.6)
assert(beam:GetAttribute("EmitCount")==nil)
enter("Properties","EmitDuration","31")
press("Properties","Apply")
assert(hasToast() and one:GetAttribute("EmitDuration")==0.6)
selectObjects({one})
one.Size=NumberSequence.new({NumberSequenceKeypoint.new(0,2,0.5),NumberSequenceKeypoint.new(1,3,0)})
one.Lifetime=NumberRange.new(1,2)
press("Resize","2")
press("Resize","Apply")
assert(one.Size.Keypoints[1].Value==4 and one.Size.Keypoints[1].Envelope==1)
press("Retime","0.5")
press("Retime","Apply")
assert(one.Lifetime.Max==1 and one:GetAttribute("EmitDelay")==0.15 and one:GetAttribute("EmitDuration")==0.3)
enter("Color","#RRGGBB","#FFAA77")
press("Color","Apply")
assert(tostring(one.Color.Keypoints)=="#ffaa77")
-- Enter in a floating field applies, the same as its button.
enter("Color","#RRGGBB","#112233")
for _,fn in ipairs(find(panels.Color,"#RRGGBB").FocusLost) do fn(true) end
assert(tostring(one.Color.Keypoints)=="#112233")
enter("Resize","Factor","2")
for _,fn in ipairs(find(panels.Resize,"Factor").FocusLost) do fn(true) end
assert(one.Size.Keypoints[1].Value==8)
for _,fn in ipairs(find(panels.Resize,"Factor").FocusLost) do fn(false) end
assert(one.Size.Keypoints[1].Value==8)
local delayed={}
task.delay=function(t,f) table.insert(delayed,{t,f}) end
local copy
function one:Clone()
    copy=fx("ParticleEmitter","Preview")
    copy.Lifetime=self.Lifetime
    function copy:ClearAllChildren() end
    function copy:Destroy() self.dead=true end
    function copy:RemoveTag() end
    return copy
end
press("Windows","Emit")
assert(delayed[1][1]==0.15)
table.remove(delayed,1)[2]()
assert(copy.Enabled and not copy.emitted and not copy.Archivable)
table.remove(delayed,1)[2]()
assert(not copy.Enabled)
press("Windows","Stop")
assert(copy.dead)
one:SetAttribute("EmitDuration",0)
one:SetAttribute("EmitDelay",0)
delayed={}
press("Windows","Emit")
table.remove(delayed,1)[2]()
assert(copy.emitted==15 and not copy.Enabled)
press("Windows","Stop")
assert(copy.dead)
one.Enabled=false
one:SetAttribute("EmitDuration",0.4)
one:SetAttribute("EmitDelay",0.3)
function one:IsDescendantOf(o) return o==world or o==group end
env.typeof=function(v) if v==one then return "Instance" end return type(v) end
local pendingBefore=#pendingCalls
assert(pendingBefore==0)
VFX.emit(one)
table.remove(pendingCalls,1)[2]()
assert(not one.Enabled and pendingCalls[1][1]==0.3)
table.remove(pendingCalls,1)[2]()
assert(one.Enabled and pendingCalls[1][1]==0.4)
table.remove(pendingCalls,1)[2]()
assert(not one.Enabled)
one:SetAttribute("EmitDuration",0)
one:SetAttribute("EmitDelay",0)
local initial=one.emitted
VFX.emit(one)
table.remove(pendingCalls,1)[2]()
assert(one.emitted==initial+15)
press("Properties","Clear")
assert(one:GetAttribute("EmitCount")==nil and one:GetAttribute("EmitDelay")==nil)
selectObjects({group})
enter("Retime","Factor","0.5")
enter("Resize","Factor","2")
if type(onPanels)=="function" then onPanels(panels) end
press("Windows","Close")
assert(not panels.Properties.Enabled and panels.Windows.Enabled)
assert(history.starts==history.ends)
print("Window, attribute, preview and timed runtime checks passed")

-- 0.8: value round trips, reading live values, upgrades, shortcuts and runtime helpers.
local fmt=api[5]
assert(fmt(0.35)=="0.35" and fmt(true)=="true" and fmt(Color3.fromRGB(255,120,40))=="#FF7828")
local curveSeq=NumberSequence.new({NumberSequenceKeypoint.new(0,1,0.5),NumberSequenceKeypoint.new(1,0,0)})
assert(fmt(curveSeq)=="0:1~0.5 1:0" and parse("NumberSequence",fmt(curveSeq)).Keypoints[1].Envelope==0.5)
assert(fmt(NumberRange.new(1,3))=="1, 3" and fmt(NumberRange.new(2,2))=="2")
local gradientSeq=ColorSequence.new({ColorSequenceKeypoint.new(0,Color3.fromRGB(255,0,0)),ColorSequenceKeypoint.new(1,Color3.fromRGB(0,0,255))})
assert(fmt(gradientSeq)=="0:#FF0000 1:#0000FF" and parse("ColorSequence",fmt(gradientSeq)).Keypoints[2].Time==1)

local part=obj("Part")
part.Transparency=0.25
selectObjects({part})
click("Edit")
set("Property name","Transparency")
set("New value","")
assert(find(dock,"Current   ·   0.25"))
click("Use current")
assert(find(dock,"New value").Text=="0.25")
set("New value","0.6")
local starts=history.starts
for _,fn in ipairs(find(dock,"New value").FocusLost) do fn(true) end
assert(part.Transparency==0.6 and history.starts==starts+1)

local live=obj("ParticleEmitter")
live.Color=gradientSeq
live.Size=NumberSequence.new({NumberSequenceKeypoint.new(0,2,0),NumberSequenceKeypoint.new(0.5,4,1),NumberSequenceKeypoint.new(1,0,0)})
selectObjects({live})
click("Style")
click("From selection")
assert(find(dock,"#FF0000") and find(dock,"#800080") and find(dock,"#0000FF"))
click("Load curve")
assert(find(dock,"Time:value pairs").Text=="0:2 0.5:4~1 1:0")
selectObjects({part})
click("Load curve")
assert(hasToast())

local old={Name="VFXRuntime",VFXToolKitsVersion="0.7.0",GetAttribute=function(self,k) return self[k] end,IsA=function(_,k) return k=="ModuleScript" end}
modules[1]=old
click("Playback")
click("Emit Code")
assert(slots["VFXToolKits.LastTab"]==7)
assert(find(dock,"Upgrade module") and find(dock,"VFXRuntime 0.7.0   /   Update available"))
starts=history.starts
click("Upgrade module")
assert(old.Name=="VFXRuntime_0.7.0_backup" and #modules==3 and modules[3].VFXToolKitsVersion=="0.8.0")
assert(history.starts==starts+1 and find(dock,"Install module"))
click("Install module")
assert(#modules==3 and history.starts==starts+1)
-- A module without a VFXToolKits version is someone else's: never renamed.
local current=modules[3]
current.Name="VFXRuntime_moved"
local foreign={Name="VFXRuntime",GetAttribute=function() return nil end,IsA=function(_,k) return k=="ModuleScript" end}
table.insert(modules,foreign)
click("Install module")
assert(foreign.Name=="VFXRuntime" and #modules==4 and history.starts==starts+1 and hasToast())
table.remove(modules,4)
current.Name="VFXRuntime"

selectObjects({})
toolButtons["Emit FX"].Click:fire()
assert(hasToast())
assert(actions["VFXToolKits.EmitSelected"] and actions["VFXToolKits.StopPreview"])
local wasOpen=dock.Enabled
actions["VFXToolKits.TogglePanel"].Triggered:fire()
assert(dock.Enabled==not wasOpen)
actions["VFXToolKits.TogglePanel"].Triggered:fire()
assert(dock.Enabled==wasOpen)

-- Runtime: "Folder/Effect" paths, stop before timing fires, and spawn with cleanup.
env.typeof=function(v) return type(v)=="table" and (v.type or (v.IsA and "Instance")) or type(v) end
while #pendingCalls>0 do table.remove(pendingCalls,1)[2]() end
local emittedBefore=one.emitted
assert(VFX.emit("Impact"))
assert(VFX.stop("Impact"))
while #pendingCalls>0 do table.remove(pendingCalls,1)[2]() end
assert(one.emitted==emittedBefore)
assert(VFX.emit("Impact",{count=3}))
while #pendingCalls>0 do table.remove(pendingCalls,1)[2]() end
assert(one.emitted==emittedBefore+3)
env.CFrame={new=function(p) return {type="CFrame",p=p} end}
local spawned,spark
local template=obj("Model")
template.Name="Hit"
function template:Clone()
    local m=obj("Model")
    m.Name="Hit"
    spark=fx("ParticleEmitter","Spark")
    spark.Lifetime=NumberRange.new(0.5,1)
    function spark:IsDescendantOf(o) return o==m or o==world end
    function m:GetDescendants() return {spark} end
    function m:PivotTo(cf) self.pivot=cf end
    function m:IsDescendantOf(w) return w==world end
    function m:Destroy() self.dead=true end
    spawned=m
    return m
end
local host=VFX.spawn(template,env.CFrame.new(7),{count=5})
assert(host==spawned and spawned.pivot.p==7 and spawned.Parent==world)
local cleanup=pendingCalls[#pendingCalls][1]
assert(cleanup>1.4 and cleanup<1.6)
while #pendingCalls>0 do table.remove(pendingCalls,1)[2]() end
assert(spark.emitted==5 and spawned.dead)
assert(not pcall(VFX.spawn,template,nil)) -- warn() raises in this harness
-- A Folder template gets an invisible anchored host; loose effects move onto it to render.
local hostPart,loose
env.Vector3={new=function(...) return {...} end}
env.Instance={new=function(kind)
    local p=obj(kind)
    function p:IsA(t) return t==kind or (kind=="Part" and t=="BasePart") end
    function p:GetDescendants() return {loose.Parent==self and loose or nil} end
    function p:IsDescendantOf(w) return w==world end
    function p:Destroy() self.dead=true end
    hostPart=p
    return p
end}
local folderTemplate=obj("Folder")
folderTemplate.Name="Burst"
function folderTemplate:Clone()
    local f=obj("Folder")
    f.Name="Burst"
    loose=fx("ParticleEmitter","Loose")
    loose.Lifetime=NumberRange.new(0.2,0.4)
    loose.Parent=f
    function loose:IsDescendantOf(o) return o==hostPart or o==world end
    function f:GetDescendants() return {loose.Parent==self and loose or nil} end
    return f
end
local spot=env.CFrame.new(3)
local burstHost=VFX.spawn(folderTemplate,spot,{count=4})
assert(burstHost==hostPart and loose.Parent==hostPart and hostPart.CFrame==spot)
assert(hostPart.Anchored and not hostPart.CanCollide and hostPart.Transparency==1 and hostPart.Parent==world)
while #pendingCalls>0 do table.remove(pendingCalls,1)[2]() end
assert(loose.emitted==4 and hostPart.dead)
assert(history.starts==history.ends)
print("0.8 checks passed: current values, live curves, upgrade, shortcuts, stop and spawn")
