-- VFXToolKits 0.8.0 | PizeVFX | MIT
assert(plugin, "VFXToolKits must run as a Roblox Studio plugin")

local Selection = game:GetService("Selection")
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local HttpService = game:GetService("HttpService")
-- Bundled module versions. Older copies are renamed and kept on upgrade.
local versions = {VFXRuntime="0.8.0", Rock="0.6.0"}
local versionAttr = {VFXRuntime="VFXToolKitsVersion", Rock="VFXToolKitsRock"}
-- Coalesce bursts of Studio events into one update per frame. Tests run it inline.
local defer = (task and task.defer) or function(fn) fn() end

local toolbar = plugin:CreateToolbar("VFXToolKits")
local toolbarButton = toolbar:CreateButton(
    "VFXToolKits",
    "Open VFXToolKits",
    "",
    "VFXToolKits"
)
toolbarButton.ClickableWhenViewportHidden = true
local emitButton = toolbar:CreateButton(
    "Emit FX",
    "Preview the selected effects with their timing (copies are cleaned up)",
    "",
    "Emit FX"
)
local stopButton = toolbar:CreateButton(
    "Stop FX",
    "Stop and clear every VFXToolKits preview",
    "",
    "Stop FX"
)

-- The tools live inside the 3D viewport (a ScreenGui per window in CoreGui), so they sit
-- over the scene like a HUD. Each window is its own ScreenGui, so .Enabled opens or hides it.
-- Outside Edit (for example a Play client) the old dock widgets are used instead.
local overlay = {}
pcall(function()
    if game:GetService("RunService"):IsEdit() then overlay.core = game:GetService("CoreGui") end
end)
function overlay.gui(id)
    local name = "VFXToolKits." .. id
    local old = overlay.core:FindFirstChild(name)
    if old then old:Destroy() end
    local gui = Instance.new("ScreenGui")
    gui.Name = name
    gui.Archivable = false
    gui.IgnoreGuiInset = true
    gui.ResetOnSpawn = false
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    gui.DisplayOrder = 20
    gui.Enabled = false
    gui.Parent = overlay.core
    table.insert(overlay, gui)
    return gui
end

local widget
if overlay.core then
    widget = overlay.gui("Main")
else
    widget = plugin:CreateDockWidgetPluginGuiAsync(
        "VFXToolKits.Main",
        DockWidgetPluginGuiInfo.new(Enum.InitialDockState.Right, false, false, 390, 620, 320, 420)
    )
    widget.Title = "VFXToolKits"
end

local function finite(n)
    return n and math.abs(n) < math.huge
end

local function splitNumbers(input)
    local values = {}

    for token in string.gmatch(input .. ",", "(.-),") do
        local number = tonumber(string.match(token, "^%s*(.-)%s*$"))
        if not finite(number) then
            return nil
        end
        table.insert(values, number)
    end

    return values
end

local function parseValue(valueType, input, currentValue)
    local trimmed = string.match(input, "^%s*(.-)%s*$")

    if (valueType=="ColorSequence" or valueType=="NumberSequence") and trimmed:find(":",1,true) then
        local keys, last = {}, -1
        for token in trimmed:gmatch("%S+") do
            local rawTime,rawValue = token:match("^([^:]+):([^:]+)$")
            local t = tonumber(rawTime)
            if not finite(t) or t<0 or t>1 or t<=last or #keys>=20 or (#keys==0 and t~=0) then
                return nil,"Use 2–20 ordered keys from 0 to 1."
            end
            if valueType=="ColorSequence" then
                local color = parseValue("Color3",rawValue)
                if not color then return nil,"Invalid gradient color." end
                keys[#keys+1] = ColorSequenceKeypoint.new(t,color)
            else
                local base, spread = rawValue:match("^([^~]+)~([^~]+)$")
                local n = tonumber(base or rawValue)
                local envelope = tonumber(spread or "0")
                if not finite(envelope) or envelope<0 or envelope>10000 then
                    return nil,"Use value~variation, e.g. 2~0.5."
                end
                if not finite(n) or n<0 or n>10000 then return nil,"Curve values must be 0–10000." end
                keys[#keys+1] = NumberSequenceKeypoint.new(t,n,envelope)
            end
            last=t
        end
        if #keys<2 or last~=1 then return nil,"Finish with a key at 1." end
        if valueType=="ColorSequence" then return ColorSequence.new(keys) end
        return NumberSequence.new(keys)
    end

    if valueType == "string" then
        return input
    end

    if valueType == "boolean" then
        local lowered = string.lower(trimmed)
        if lowered == "true" then
            return true
        elseif lowered == "false" then
            return false
        end
        return nil, "Boolean values must be true or false."
    end

    if valueType == "number" then
        local number = tonumber(trimmed)
        if not finite(number) then
            return nil, "Enter a valid number."
        end
        return number
    end

    if valueType == "ColorSequence" then
        local color, err = parseValue("Color3", trimmed)
        if color then return ColorSequence.new(color) end
        return nil, err
    end

    if valueType == "NumberSequence" then
        local n = tonumber(trimmed)
        if finite(n) then return NumberSequence.new(n) end
        return nil, "Enter one number for a flat sequence."
    end

    if valueType == "Color3" then
        if string.match(trimmed, "^#%x%x%x%x%x%x$") then
            local red = tonumber(string.sub(trimmed, 2, 3), 16)
            local green = tonumber(string.sub(trimmed, 4, 5), 16)
            local blue = tonumber(string.sub(trimmed, 6, 7), 16)
            return Color3.fromRGB(red, green, blue)
        end

        local values = splitNumbers(trimmed)
        if not values or #values ~= 3 then
            return nil, "Color3 format: red, green, blue (0-255) or #RRGGBB."
        end

        for _, n in ipairs(values) do
            if n < 0 or n > 255 or n % 1 ~= 0 then return nil, "Use RGB integers from 0 to 255." end
        end
        return Color3.fromRGB(
            values[1],
            values[2],
            values[3]
        )
    end

    if valueType == "Vector2" or valueType == "Vector3" then
        local values = splitNumbers(trimmed)
        local required = valueType == "Vector2" and 2 or 3

        if not values or #values ~= required then
            return nil, valueType .. " requires " .. tostring(required) .. " comma-separated numbers."
        end

        if valueType == "Vector2" then
            return Vector2.new(values[1], values[2])
        end

        return Vector3.new(values[1], values[2], values[3])
    end

    if valueType == "UDim" then
        local values = splitNumbers(trimmed)
        if not values or #values ~= 2 then
            return nil, "UDim format: scale, offset."
        end
        return UDim.new(values[1], values[2])
    end

    if valueType == "UDim2" then
        local values = splitNumbers(trimmed)
        if not values or #values ~= 4 then
            return nil, "UDim2 format: xScale, xOffset, yScale, yOffset."
        end
        return UDim2.new(values[1], values[2], values[3], values[4])
    end

    if valueType == "EnumItem" then
        local enumName = string.match(trimmed, "^([%w_]+)$")
        if not enumName or not currentValue then
            return nil, "Enter an enum item name, such as Neon."
        end

        local success, enumValue = pcall(function()
            return currentValue.EnumType[enumName]
        end)

        if success and typeof(enumValue) == "EnumItem" then
            return enumValue
        end

        return nil, "That item does not exist in " .. tostring(currentValue.EnumType) .. "."
    end

    if valueType == "BrickColor" then
        local success, brickColor = pcall(function()
            return BrickColor.new(trimmed)
        end)

        if success and brickColor.Name:lower() == trimmed:lower() then
            return brickColor
        end

        return nil, "Enter a valid BrickColor name."
    end

    if valueType == "NumberRange" then
        local values = splitNumbers(trimmed)
        if not values or (#values ~= 1 and #values ~= 2) then
            return nil, "NumberRange format: value or minimum, maximum."
        end

        if #values == 1 then
            return NumberRange.new(values[1])
        end

        if values[1] > values[2] then
            return nil, "NumberRange minimum cannot be greater than its maximum."
        end

        return NumberRange.new(values[1], values[2])
    end

    return nil, "This property type is not supported by the text editor: " .. valueType .. "."
end

-- Inverse of parseValue: turns a live value into text the editors accept.
local function formatValue(v)
    local kind = typeof(v)
    local function num(n) return ("%.6g"):format(n) end
    local function hex(c)
        local function byte(x) return math.max(0,math.min(255,math.floor(x*255+0.5))) end
        return ("#%02X%02X%02X"):format(byte(c.R),byte(c.G),byte(c.B))
    end
    if kind == "number" then return num(v) end
    if kind == "boolean" or kind == "string" then return tostring(v) end
    if kind == "Color3" then return hex(v) end
    if kind == "EnumItem" then return v.Name end
    if kind == "BrickColor" then return v.Name end
    if kind == "NumberRange" then
        return v.Min == v.Max and num(v.Min) or num(v.Min)..", "..num(v.Max)
    end
    if kind == "Vector2" then return num(v.X)..", "..num(v.Y) end
    if kind == "Vector3" then return num(v.X)..", "..num(v.Y)..", "..num(v.Z) end
    if kind == "UDim" then return num(v.Scale)..", "..num(v.Offset) end
    if kind == "UDim2" then
        return num(v.X.Scale)..", "..num(v.X.Offset)..", "..num(v.Y.Scale)..", "..num(v.Y.Offset)
    end
    if kind == "NumberSequence" or kind == "ColorSequence" then
        local parts = {}
        for _, k in ipairs(v.Keypoints) do
            local body
            if kind == "ColorSequence" then body = hex(k.Value)
            else
                body = num(k.Value)
                if (k.Envelope or 0) > 0 then body = body.."~"..num(k.Envelope) end
            end
            table.insert(parts, num(k.Time)..":"..body)
        end
        return table.concat(parts, " ")
    end
    return nil
end

local recipes = {
    {"Particle Burst", "ParticleEmitter", {
        Rate = 0,
        Lifetime = NumberRange.new(0.35, 0.7),
        Speed = NumberRange.new(10, 18),
        SpreadAngle = Vector2.new(180, 180),
        LightEmission = 0.6,
        Drag = 2
    }},
    {"Particle Aura", "ParticleEmitter", {
        Rate = 18,
        Lifetime = NumberRange.new(0.7, 1.2),
        Speed = NumberRange.new(0.2, 1.2),
        SpreadAngle = Vector2.new(180, 180),
        LightEmission = 0.5,
        Rotation = NumberRange.new(0, 360),
        RotSpeed = NumberRange.new(-30, 30),
        LockedToPart = true
    }},
    {"Trail Polish", "Trail", {
        Lifetime = 0.25,
        MinLength = 0.05,
        LightEmission = 0.5,
        FaceCamera = true
    }},
    {"Beam Polish", "Beam", {
        LightEmission = 0.65,
        LightInfluence = 0,
        Segments = 12,
        TextureSpeed = 1.5,
        TextureLength = 1
    }},
    {"Light Setup", "Light", {
        Brightness = 2,
        Range = 16,
        Shadows = true
    }},
}

local function trim(s)
    return s:match("^%s*(.-)%s*$")
end

-- Build a write plan without touching the place. Recompute on every click.
local function plan(objects, key, input)
    local edits, reason, unchanged = {}, nil, 0
    if not key:match("^[%a_][%w_]*$") or key:lower() == "source" then
        return edits, "Enter a property name. Script source is excluded.", 0
    end
    if trim(input) == "" then return edits, "Enter a value first.", 0 end
    for _, obj in ipairs(objects) do
        local ok, old = pcall(function() return obj[key] end)
        if ok and old ~= nil then
            local parsed, value, err = pcall(parseValue, typeof(old), input, old)
            if parsed and value and key=="Transparency" and typeof(value)=="NumberSequence" then
                for _, k in ipairs(value.Keypoints) do
                    if k.Value-(k.Envelope or 0) < 0 or k.Value+(k.Envelope or 0) > 1 then value,err=nil,"Transparency must be 0–1." break end
                end
            end
            if not parsed or value == nil then
                reason = reason or err or "Invalid input."
            elseif old == value then
                unchanged = unchanged + 1
            else
                table.insert(edits, {obj, key, value})
            end
        else
            reason = reason or "Property unavailable."
        end
    end
    return edits, reason, unchanged
end

local clearScan
local function commit(edits, title)
    if #edits == 0 then return "No changes needed.", false end
    local ok, token = pcall(function()
        return ChangeHistoryService:TryBeginRecording("VFXToolKits.Edit", title)
    end)
    if not ok or not token then return "Undo history busy. Nothing changed.", true end
    local count = 0
    for _, item in ipairs(edits) do
        local wrote = pcall(function()
            if item.attribute then item[1]:SetAttribute(item[2],item[3])
            else item[1][item[2]]=item[3] end
        end)
        if wrote then count = count + 1 end
    end
    if count>0 and clearScan then clearScan() end
    local operation = Enum.FinishRecordingOperation
    local finished = pcall(function()
        ChangeHistoryService:FinishRecording(token, count > 0 and operation.Commit or operation.Cancel)
    end)
    if not finished then return "Check the selection. Undo recording failed.", true end
    return ("%d writes completed   /   %d failed"):format(count, #edits-count), count < #edits
end

local setting = "StudioPropertyToolkit.Presets"
local function readPresets()
    local ok, list = pcall(function()
        local data = plugin:GetSetting(setting)
        if data == nil then return {} end
        return HttpService:JSONDecode(data)
    end)
    if not ok or type(list) ~= "table" then return nil end
    for i, entry in pairs(list) do
        if type(i) ~= "number" or i > #list or type(entry) ~= "table"
            or type(entry.name) ~= "string" or type(entry.property) ~= "string"
            or type(entry.value) ~= "string" then return nil end
    end
    return list
end

local presets = readPresets()
local function store(list)
    local ok = pcall(function()
        local data = HttpService:JSONEncode(list)
        plugin:SetSetting(setting, data)
        assert(plugin:GetSetting(setting) == data)
    end)
    if ok then presets = list end
    return ok
end

-- All coordinates are relative to a row. Fractional columns resize with the dock.
-- Appearance roles are independent from the colors authored in Style.
local rgb=Color3.fromRGB
local skins={
    {"Orbit","#101421","#20283D","#8BEAD5","#F3F6FF","#485671"},
    {"Plum","#1A1222","#342540","#EDADF9","#FFF3FF","#705485"},
    {"Ember","#1C1616","#362624","#FFBA83","#FFF6ED","#775143"},
    {"Sage","#16231F","#284239","#BAF6CD","#F1FFF7","#527965"},
    {"Ice","#0D1926","#152F47","#8ACBFF","#ECFAFF","#416985"},
    {"Paper","#E9EBF1","#FFFFFF","#2145AD","#172039","#A9B3C8"},
}
local themeKey="VFXToolKits.Appearance5"
local function decodeSkin(raw)
    if type(raw)~="string" then return end
    local colors={}
    for c in raw:gmatch("[^,]+") do table.insert(colors,c) end
    if #colors~=7 then return end
    for i=1,5 do if not colors[i]:match("^#%x%x%x%x%x%x$") then return end end
    if not ({["0"]=true,["6"]=true,["12"]=true})[colors[6]] then return end
    if colors[7]~="Auto" and colors[7]~="Top" then return end
    return colors
end
local function presetColors(i)
    local a=skins[i]
    return {a[2],a[3],a[4],a[5],a[6],"12","Auto"}
end
local loaded,rawTheme=pcall(function() return plugin:GetSetting(themeKey) end)
local config=loaded and decodeSkin(rawTheme) or nil
if not config then
    config=presetColors(1)
    local ok,prior=pcall(function() return plugin:GetSetting("VFXToolKits.Accent") end)
    local legacy={"#B6F7D2","#8DC4FF","#CEB2FF","#FFB07B","#FF9EC2"}
    if ok and legacy[prior] then config[3]=legacy[prior] end
end
local function brightness(hex)
    return (tonumber(hex:sub(2,3),16)*299+tonumber(hex:sub(4,5),16)*587+tonumber(hex:sub(6,7),16)*114)/1000
end
local bg,surface,mint,ink,line,muted,amber,contrast,buttonFill
local function palette()
    local colors={}
    for i=1,5 do colors[i]=parseValue("Color3",config[i]) end
    bg,surface,mint,ink,line=table.unpack(colors)
    muted=ink:Lerp(surface,0.25)
    amber=brightness(config[2])>145 and rgb(160,54,32) or rgb(255,174,137)
    contrast=brightness(config[3])>145 and rgb(13,20,32) or rgb(255,255,255)
    buttonFill=surface:Lerp(ink,0.085)
end
palette()
local bindings=setmetatable({},{__mode="k"})
local function bind(obj,prop,role)
    bindings[obj]=bindings[obj] or {}
    bindings[obj][prop]=role
    obj[prop]=role()
end
local function node(parent,kind,x,y,w,h,color,scale,fraction)
    local obj=Instance.new(kind)
    obj.BorderSizePixel=0
    obj.Position=UDim2.new(scale or 0,x,0,y)
    obj.Size=UDim2.new(fraction or 0,w,0,h)
    obj.BackgroundColor3=color or bg
    if color==mint then bind(obj,"BackgroundColor3",function() return mint end) end
    if color==bg then bind(obj,"BackgroundColor3",function() return bg end) end
    obj.BackgroundTransparency=color and 0 or 1
    obj.Parent=parent
    return obj
end
local white=rgb(255,255,255)
local function shade(parent,colors,angle)
    local gradient=Instance.new("UIGradient")
    local keys={}
    for i,c in ipairs(colors) do keys[i]=ColorSequenceKeypoint.new((i-1)/(#colors-1),c) end
    gradient.Color=ColorSequence.new(keys)
    gradient.Rotation=angle
    gradient.Parent=parent
end
local function round(obj,radius,custom)
    local corner=Instance.new("UICorner")
    if custom then
        bind(corner,"CornerRadius",function() return UDim.new(0,math.min(radius,tonumber(config[6]))) end)
    else corner.CornerRadius=UDim.new(0,radius) end
    corner.Parent=obj
end
local function frameStyle(obj,radius)
    round(obj,radius,true)
    local rim=Instance.new("UIStroke")
    rim.ApplyStrokeMode=Enum.ApplyStrokeMode.Border
    rim.Thickness=1
    bind(rim,"Color",function() return line end)
    rim.Transparency=0.36
    rim.Parent=obj
end
local function panel(parent,x,y,w,h)
    local card=node(parent,"Frame",x,y,w,h,surface,0,1)
    bind(card,"BackgroundColor3",function() return surface end)
    frameStyle(card,12)
    return card
end
-- Builder Sans is Studio's current UI face. Older builds fall back to Source Sans.
local face
do
    local uiFont,uiBold
    pcall(function()
        uiFont=Font.new("rbxasset://fonts/families/BuilderSans.json")
        uiBold=Font.new("rbxasset://fonts/families/BuilderSans.json",Enum.FontWeight.Bold)
    end)
    face=function(obj,bold)
        if uiFont then obj.FontFace=bold and uiBold or uiFont
        else obj.Font=bold and Enum.Font.SourceSansBold or Enum.Font.SourceSans end
    end
end
local function text(obj,str,size,color,bold,align)
    obj.Text=str
    local role=function() return ink end
    if color==mint then role=function() return mint end
    elseif color==muted then role=function() return muted end
    elseif color==amber then role=function() return amber end end
    bind(obj,"TextColor3",role)
    obj.TextSize=size or 14
    face(obj,bold)
    obj.TextXAlignment=align or Enum.TextXAlignment.Left
    obj.TextTruncate=Enum.TextTruncate.AtEnd
    return obj
end
local function label(parent,str,y,color,bold,size)
    return text(node(parent,"TextLabel",16,y,-32,22,nil,0,1),str,size,color,bold)
end
local function control(parent,kind,str,x,y,w,scale,fraction,fill,color)
    local obj=node(parent,kind,x,y,w,32,fill or surface,scale,fraction)
    frameStyle(obj,8)
    text(obj,str,15,color,true,Enum.TextXAlignment.Center)
    if fill==mint then
        bind(obj,"TextColor3",function() return contrast end)
    elseif kind=="TextBox" then
        bind(obj,"BackgroundColor3",function() return bg end)
    else
        bind(obj,"BackgroundColor3",function() return buttonFill end)
    end
    return obj
end
local notifyWindows,activeCopies
activeCopies={}
local report
local function button(parent,str,y,fn,x,w,scale,fraction,fill,color)
    local b=control(parent,"TextButton",str,x or 16,y,w or -32,scale or 0,fraction or 1,fill,color)
    b.Activated:Connect(function()
        local ok,err=pcall(fn)
        if not ok then
            report("Action failed. Check Output for details.",true)
            warn("VFXToolKits: "..tostring(err))
        end
    end)
    -- Hover brightens the outline so every control reads as clickable.
    if b.MouseEnter then
        b.MouseEnter:Connect(function() b.UIStroke.Transparency=0 end)
        b.MouseLeave:Connect(function() b.UIStroke.Transparency=0.36 end)
    end
    return b
end
local function field(parent,hint,y)
    local box=control(parent,"TextBox","",16,y,-32,0,1,bg,ink)
    box.TextXAlignment=Enum.TextXAlignment.Left
    face(box,false)
    box.ClearTextOnFocus=false
    box.PlaceholderText=hint
    bind(box,"PlaceholderColor3",function() return muted end)
    local padding=Instance.new("UIPadding")
    padding.PaddingLeft=UDim.new(0,10)
    padding.PaddingRight=UDim.new(0,10)
    padding.Parent=box
    box.Focused:Connect(function() box.UIStroke.Color=mint end)
    box.FocusLost:Connect(function() box.UIStroke.Color=line end)
    return box
end
-- Window frame for the viewport overlay: drag by the title bar (or anywhere on a bare bar),
-- × hides it, and the position is clamped to the viewport and remembered per window.
do
    local UIS
    pcall(function() UIS=game:GetService("UserInputService") end)
    local stack=20
    local function viewport()
        local ok,v=pcall(function() return workspace.CurrentCamera.ViewportSize end)
        if ok and v and v.X>0 then return v end
        return {X=1280,Y=720}
    end
    overlay.viewport=viewport
    local spots={
        Main=function(vp,w) return vp.X-w-12,12 end,
        Windows=function(vp,w,h) return math.floor((vp.X-w)/2),vp.Y-h-12 end,
        Properties=function() return 12,12 end,
        Resize=function() return 344,12 end,
        Retime=function() return 604,12 end,
        Color=function(_,_,h) return 12,math.max(12,viewport().Y-h-12) end,
        ["Emit Code"]=function(vp,_,h) return 276,vp.Y-h-12 end,
        Guide=function(vp,w,h) return math.floor((vp.X-w)/2),math.floor((vp.Y-h)/2) end,
    }
    local placers={}
    function overlay.window(gui,id,title,width,height,bare)
        local top=bare and 0 or 28
        -- A function height follows the viewport (the main panel fills it top to bottom).
        local fit=type(height)=="function" and height
        if fit then height=fit(viewport()) end
        local frame=node(gui,"Frame",0,0,width,height+top,bg)
        frame.Name="Window"
        frame.Active=true
        frameStyle(frame,10)
        local px,py=0,0
        local key="VFXToolKits.Win."..id
        local function place(x,y)
            local vp=viewport()
            px=math.floor(math.max(0,math.min(x,vp.X-width)))
            py=math.floor(math.max(0,math.min(y,vp.Y-height-top)))
            frame.Position=UDim2.fromOffset(px,py)
        end
        local saved
        pcall(function() saved=plugin:GetSetting(key) end)
        local custom=type(saved)=="table" and tonumber(saved[1]) and tonumber(saved[2])
        -- Until the user drags a window it follows its default corner, recomputed on open,
        -- because Studio's viewport is still settling while plugins load.
        local function settle()
            if fit then
                height=fit(viewport())
                frame.Size=UDim2.fromOffset(width,height+top)
            end
            if custom then place(px,py)
            else place((spots[id] or spots.Guide)(viewport(),width,height+top)) end
        end
        if custom then place(saved[1],saved[2]) else settle() end
        placers[id]=settle
        gui:GetPropertyChangedSignal("Enabled"):Connect(function() if gui.Enabled then settle() end end)
        local function front()
            stack=stack+1
            gui.DisplayOrder=stack
        end
        local handle=frame
        if not bare then
            handle=node(frame,"TextButton",0,0,0,top,nil,0,1)
            handle.Text=""
            handle.AutoButtonColor=false
            local caption=text(node(handle,"TextLabel",12,0,-48,top,nil,0,1),title,14,muted,true)
            caption.Active=false
            local close=node(frame,"TextButton",-30,2,26,24,nil,1,0)
            text(close,"×",20,muted,true,Enum.TextXAlignment.Center)
            close.Activated:Connect(function() gui.Enabled=false end)
            local rule=node(frame,"Frame",0,top-1,0,1,surface,0,1)
            bind(rule,"BackgroundColor3",function() return line end)
        end
        local dragging,sx,sy,ox,oy=false,0,0,0,0
        local function begin(input)
            front()
            if input.UserInputType==Enum.UserInputType.MouseButton1 then
                dragging=true
                sx,sy,ox,oy=input.Position.X,input.Position.Y,px,py
            end
        end
        local function moved(input)
            if dragging and input.UserInputType==Enum.UserInputType.MouseMovement then
                place(ox+input.Position.X-sx,oy+input.Position.Y-sy)
            end
        end
        local function ended(input)
            if dragging and input.UserInputType==Enum.UserInputType.MouseButton1 then
                dragging=false
                custom=true
                pcall(function() plugin:SetSetting(key,{px,py}) end)
            end
        end
        handle.InputBegan:Connect(begin)
        handle.InputChanged:Connect(moved)
        handle.InputEnded:Connect(ended)
        if UIS then
            UIS.InputChanged:Connect(moved)
            UIS.InputEnded:Connect(ended)
        end
        local body=node(frame,"Frame",0,top,0,0,nil,0,1)
        body.Size=UDim2.new(1,0,1,-top)
        body.ClipsDescendants=true
        return body
    end
    -- Keep every window on screen when the viewport is resized.
    pcall(function()
        local link
        local function follow()
            if link then link:Disconnect() end
            link=workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
                for _,fn in pairs(placers) do fn() end
            end)
            for _,fn in pairs(placers) do fn() end
        end
        follow()
        workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(follow)
    end)
end
local root
if overlay.core then
    -- The panel header already shows the name, so its title bar is a plain drag strip.
    -- Its height fills the viewport above the quick bar, recomputed whenever it opens.
    local function fit(vp) return math.max(380,math.min(720,vp.Y-52)) end
    root=node(overlay.window(widget,"Main","",372,fit),"Frame",0,0,0,0,bg,0,1)
else
    root=node(widget,"Frame",0,0,0,0,bg,0,1)
end
root.Size=UDim2.fromScale(1,1)
for i,h in ipairs({12,24,18,9}) do
    round(node(root,"Frame",16+(i-1)*6,24-h/2,4,h,mint),2)
end
text(node(root,"TextLabel",44,8,-202,30,nil,0,1),"VFXToolKits",19,ink,true)
local summary=label(root,"",37,muted,false,14)
local footer=panel(root,7,0,-14,36)
footer.Position=UDim2.new(0,7,1,-40)
local status=label(root,"",0,muted,false,14)
status.Position=UDim2.new(0,16,1,-42)
status.Size=UDim2.new(1,-32,0,40)
status.TextWrapped=true
status.TextTruncate=Enum.TextTruncate.None
local toast=node(root,"TextButton",7,5,-14,54,rgb(123,42,49),0,1)
round(toast,10,true)
toast.ZIndex=50
toast.Visible=false
toast.TextSize=15
face(toast,true)
toast.TextColor3=white
toast.TextWrapped=true
toast.Activated:Connect(function() toast.Visible=false end)
local serial=0
report=function(message,warning)
    if notifyWindows then notifyWindows(message,warning) end
    status.Text=message
    status.TextColor3=warning and amber or muted
    serial=serial+1
    local id=serial
    toast.Visible=warning==true
    if warning then
        toast.Text="!   "..message:gsub("[\r\n]"," "):sub(1,98).."    ×"
        task.delay(6,function()
            if serial==id and toast.Parent then toast.Visible=false end
        end)
    end
end
local pages,tabs,indicators={},{},{}
local sections={
    {{4,241},{250,157}},{{4,399},{409,143}},{{4,147}},
    {{4,286},{303,120},{430,122},{565,204}},
    {{4,224},{239,281},{526,101}},{{4,337},{345,193},{553,103}},
    {{4,221},{233,373}},{{4,230},{242,303}},{{4,144},{156,385},{549,105}},
    {{4,109},{121,332},{460,197},{665,140}},
}
local refreshRock,updateRockColors,autoCode
local groups={{"Create",1,5,6},{"Playback",2,4,7,10},{"Tools",3,8,9}}
local nav,belongs,position,last={},{},{},{}
for g,group in ipairs(groups) do
    last[g]=group[2]
    for i=2,#group do belongs[group[i]]=g position[group[i]]=i-2 end
end
local function layout()
    local wide=root.AbsoluteSize.X>=520 and config[7]=="Auto"
    for i,page in ipairs(pages) do
        local tab=tabs[i]
        local col=position[i]
        local count=#groups[belongs[i]]-1
        tab.Position=wide and UDim2.fromOffset(8,107+col*38) or UDim2.new(col/count,8-col*(12/count),0,98)
        tab.Size=wide and UDim2.fromOffset(92,33) or UDim2.new(1/count,-4-24/count,0,31)
        -- Accent bar: left edge in the side rail, underline in the top row.
        indicators[i].Position=wide and UDim2.new(0,0,0.2,0) or UDim2.new(0.2,0,1,-3)
        indicators[i].Size=wide and UDim2.new(0,3,0.6,0) or UDim2.new(0.6,0,0,3)
        page.Position=wide and UDim2.fromOffset(104,98) or UDim2.fromOffset(0,134)
        page.Size=wide and UDim2.new(1,-104,1,-142) or UDim2.new(1,0,1,-178)
    end
end
local active=1
local tabKey="VFXToolKits.LastTab"
local function show(index)
    if active~=index then pcall(function() plugin:SetSetting(tabKey,index) end) end
    active=index
    if index==10 and refreshRock then refreshRock() end
    local group=belongs[index]
    if index==7 and autoCode then defer(autoCode) end
    last[group]=index
    for i,b in ipairs(nav) do
        b.BackgroundColor3=i==group and mint or surface
        b.BackgroundTransparency=i==group and 0 or 1
        b.TextColor3=i==group and contrast or muted
        b.UIStroke.Enabled=false
    end
    for i,page in ipairs(pages) do
        local on=i==index
        tabs[i].Visible=belongs[i]==group
        page.Visible=on
        tabs[i].TextColor3=on and ink or muted
        tabs[i].BackgroundColor3=buttonFill
        tabs[i].BackgroundTransparency=on and 0.45 or 1
        tabs[i].UIStroke.Enabled=false
        indicators[i].Visible=on
    end
end
-- Groups sit in one segmented track; the active segment is filled with the accent.
do
    local track=node(root,"Frame",8,58,-16,38,surface,0,1)
    bind(track,"BackgroundColor3",function() return surface end)
    frameStyle(track,10)
end
for i,group in ipairs(groups) do
    nav[i]=button(root,group[1],61,function() show(last[i]) end,13-(i-1)*22/3,-22/3-4,(i-1)/3,1/3)
end
for i,name in ipairs({"Edit","VFX","Presets","Tune","Style","Lab","Emit Code","Optimize","Theme","Rocks"}) do
    tabs[i]=button(root,name,77,function() show(i) end)
    tabs[i].TextSize=14
    indicators[i]=node(tabs[i],"Frame",0,0,0,0,mint,0,0)
    round(indicators[i],2)
    local page=node(root,"ScrollingFrame",0,117,0,0,bg,0,1)
    page.BackgroundTransparency=1
    for _,bounds in ipairs(sections[i]) do panel(page,7,bounds[1],-14,bounds[2]) end
    page.ScrollBarThickness=4
    bind(page,"ScrollBarImageColor3",function() return muted end)
    page.CanvasSize=UDim2.fromOffset(0,412)
    pages[i]=page
end
root:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
layout()
local edit, vfx, library = pages[1], pages[2], pages[3]
local property = field(edit,"Property name",38)
local value = field(edit,"New value",106)
property.Text = "Transparency"
label(edit,"Property",13,muted,true)
label(edit,"Value",81,muted,true)
local preview = label(edit,"",146,mint,true)
local hint = label(edit,"",168,muted)
local function refresh()
    local objects = Selection:Get()
    local class = objects[1] and objects[1].ClassName
    for _, obj in ipairs(objects) do
        if class ~= obj.ClassName then class = "Mixed classes" break end
    end
    summary.Text = class and (#objects.." selected   /   "..class) or "Select objects in Explorer"
    local changes, err, same = plan(objects,trim(property.Text),value.Text)
    for _, change in ipairs(changes) do
        local kind = typeof(change[3])
        if kind == "ColorSequence" or kind == "NumberSequence" then
            err = value.Text:find(":",1,true) and "Replaces existing keys with this curve." or "Replaces all sequence keys with a flat value."
            break
        end
    end
    preview.Text = ("%d pending   ·   %d unchanged   ·   %d skipped"):format(#changes,same,#objects-same-#changes)
    if trim(value.Text) == "" then
        local current, mixed = nil, false
        local key = trim(property.Text)
        for i, obj in ipairs(objects) do
            if i > 200 then break end
            local ok, v = pcall(function() return obj[key] end)
            if ok and v ~= nil then
                if current == nil then current = v elseif current ~= v then mixed = true break end
            end
        end
        local shown = current ~= nil and formatValue(current)
        if shown then
            hint.Text = (mixed and "Mixed   ·   first: " or "Current   ·   ")..shown
            hint.TextColor3 = muted
            return
        end
    end
    hint.Text = err or "Press Enter in Value to apply.   Undo reverts."
    hint.TextColor3 = err and amber or muted
end

local function readCurrent()
    local key = trim(property.Text)
    for _, obj in ipairs(Selection:Get()) do
        local ok, v = pcall(function() return obj[key] end)
        local shown = ok and v ~= nil and formatValue(v)
        if shown then return shown end
    end
end
local useCurrent = button(edit,"Use current",81,function()
    local shown = readCurrent()
    if not shown then return report("Select an object that has this property.",true) end
    value.Text = shown
    report("Current value loaded. Edit it, then apply.")
end,-120,104,1,0)
useCurrent.Size = UDim2.new(0,104,0,22)
useCurrent.TextSize = 13

local function applyEdit()
    local objects = Selection:Get()
    local key = trim(property.Text)
    local edits, err = plan(objects,key,value.Text)
    if #objects == 0 then return report("Select objects first.",true) end
    if #edits == 0 and err then return report(err,true) end
    report(commit(edits,"Edit "..key))
    refresh()
end
button(edit,"Apply changes",204,applyEdit,16,-32,0,1,mint,bg)
value.FocusLost:Connect(function(enterPressed)
    if enterPressed then
        local ok, err = pcall(applyEdit)
        if not ok then report("Action failed. Check Output for details.",true) warn("VFXToolKits: "..tostring(err)) end
    end
end)
label(edit,"Quick picks",254,ink,true,17)
for i, pick in ipairs({{"Transparency","0.35"},{"Material","Neon"},{"Color","#65E4BD"},{"LightEmission","0.7"},{"Lifetime","0.3, 0.6"},{"Rate","24"}}) do
    local col = (i-1)%2
    button(edit,pick[1],284+math.floor((i-1)/2)*39,function()
        property.Text, value.Text = pick[1], pick[2]
        report("Example loaded. Review before applying.")
    end,16-12*col,-20,col/2,0.5)
end
property:GetPropertyChangedSignal("Text"):Connect(refresh)
value:GetPropertyChangedSignal("Text"):Connect(refresh)

label(vfx,"Quick setup",13,ink,true,18)
label(vfx,"Applies immediately. Keeps textures and colors.",37,muted)
local notes = {
    "Rate 0   /   Speed 10–18   /   Lifetime 0.35–0.7 s",
    "Rate 18   /   Speed 0.2–1.2   /   Locked to part",
    "Lifetime 0.25 s   /   Face camera",
    "12 segments   /   Texture speed 1.5",
    "Brightness 2   /   Range 16   /   Shadows on",
}
for i, recipe in ipairs(recipes) do
    local y = 74 + (i-1)*67
    button(vfx,recipe[1],y,function()
        local changes, matches = {}, 0
        for _, obj in ipairs(Selection:Get()) do
            if obj:IsA(recipe[2]) then
                matches = matches+1
                for key, newValue in pairs(recipe[3]) do
                    local ok, old = pcall(function() return obj[key] end)
                    if ok and old ~= newValue then
                        table.insert(changes,{obj,key,newValue})
                    end
                end
            end
        end
        if matches == 0 then return report("Select a "..recipe[2].." first.",true) end
        report(commit(changes,recipe[1]))
        refresh()
    end,16,134,0,0)
    text(node(vfx,"TextLabel",164,y,-180,32,nil,0,1),recipe[2],14,mint,true)
    label(vfx,notes[i],y+33,muted)
end
label(library,"Save editor values",13,ink,true,18)
local pair = label(library,"",38,mint)
local function showPair()
    pair.Text = property.Text.."   /   "..value.Text
end
showPair()
property:GetPropertyChangedSignal("Text"):Connect(showPair)
value:GetPropertyChangedSignal("Text"):Connect(showPair)
local nameBox = field(library,"Preset name",70)
local rows = node(library,"Frame",0,192,0,0,nil,0,1)
local count = label(library,"",156,muted,true)
local pending
local function draw()
    rows:ClearAllChildren()
    if not presets then
        count.Text = "Settings unavailable. Reload the plugin."
        return
    end
    count.Text = ("Local presets   /   %d of 20"):format(#presets)
    rows.Size = UDim2.new(1,0,0,40*#presets)
    library.CanvasSize = UDim2.fromOffset(0,202+40*#presets)
    for i, entry in ipairs(presets) do
        local y = (i-1)*40
        button(rows,entry.name.."   /   "..entry.property,y,function()
            property.Text, value.Text = entry.property, entry.value
            nameBox.Text = entry.name
            show(1)
            report("Preset loaded. Review before applying.")
        end,16,-112)
        button(rows,pending == i and "Confirm" or "Delete",y,function()
            if pending ~= i then
                pending = i
                draw()
                return
            end
            local nextList = {table.unpack(presets)}
            table.remove(nextList,i)
            if store(nextList) then report("Preset removed.") else report("Could not verify deletion.",true) end
            pending = nil
            draw()
        end,-88,72,1,0,surface,amber)
    end
end
button(library,"Save preset",111,function()
    if not presets then return report("Reload settings before saving.",true) end
    local name, key, input = trim(nameBox.Text),trim(property.Text),value.Text
    if name == "" or trim(input) == "" or not key:match("^[%a_][%w_]*$") or key:lower()=="source" then
        return report("Enter a name, property and value.",true)
    end
    local list = {table.unpack(presets)}
    for _, entry in ipairs(list) do
        if entry.name:lower() == name:lower() then return report("Name taken. Choose another.",true) end
    end
    if #list >= 20 then return report("Delete a preset to make room.",true) end
    table.insert(list,1,{name=name,property=key,value=input})
    if not store(list) then return report("Could not verify save.",true) end
    pending = nil
    nameBox.Text = ""
    draw()
    report("Preset saved locally.")
end,16,-32,0,1,mint,bg)

-- Relative tuning preserves the time and envelope of each authored key.
local tune = pages[4]
local nested = false
local function emitters()
    local found, seen = {}, {}
    local function add(obj)
        if obj:IsA("ParticleEmitter") and not seen[obj] and not activeCopies[obj] then
            seen[obj] = true
            table.insert(found,obj)
        end
    end
    for _, obj in ipairs(Selection:Get()) do
        add(obj)
        if nested then
            for _, child in ipairs(obj:GetDescendants()) do add(child) end
        end
    end
    return found
end
label(tune,"Particle tuning",13,ink,true,18)
local scope
scope = button(tune,"Scope: selected emitters",44,function()
    clearScan()
    nested = not nested
    scope.Text = nested and "Scope: selection + descendants" or "Scope: selected emitters"
    report(#emitters().." emitters in scope.")
end)
local function rescale(old,key,factor)
    if key == "Size" then
        local points = {}
        for i, k in ipairs(old.Keypoints) do
            points[i] = NumberSequenceKeypoint.new(k.Time,k.Value*factor,k.Envelope*factor)
        end
        return NumberSequence.new(points)
    end
    if key == "Lifetime" and old.Max*factor > 20 then error("Lifetime exceeds 20 seconds") end
    return NumberRange.new(old.Min*factor,old.Max*factor)
end
local function scale(key,factor)
    local targets = emitters()
    if #targets == 0 then return report("Select a ParticleEmitter or change scope.",true) end
    local edits = {}
    for _, obj in ipairs(targets) do
        local ok, nextValue = pcall(rescale,obj[key],key,factor)
        if not ok then return report("Check "..key.." limits. Nothing changed.",true) end
        if nextValue ~= obj[key] then table.insert(edits,{obj,key,nextValue}) end
    end
    report(commit(edits,"Scale "..key))
    refresh()
end
label(tune,"Scale current values",94,muted,true)
for i, key in ipairs({"Size","Speed","Lifetime"}) do
    local y = 124+(i-1)*46
    text(node(tune,"TextLabel",16,y,-182,32,nil,0,1),key,16,ink,true)
    button(tune,"× 0.8",y,function() scale(key,0.8) end,-164,70,1,0)
    button(tune,"× 1.25",y,function() scale(key,1.25) end,-86,70,1,0)
end
label(tune,"Keeps size curves and range variation.",260,muted)

label(tune,"Burst preview",312,ink,true,18)
local amount = field(tune,"Burst count",339)
amount.Size = UDim2.new(0,70,0,32)
amount.Text="12"
text(node(tune,"TextLabel",96,339,-112,32,nil,0,1),"per emitter   /   1–100",14,muted)
local multiplier = field(tune,"Custom multiplier",465)
multiplier.Text = "1.5"
label(tune,"Custom multiplier   /   0.01–10",434,ink,true,16)
for i,key in ipairs({"Size","Speed","Lifetime"}) do
    button(tune,key,507,function()
        local factor=tonumber(multiplier.Text)
        if not finite(factor) or factor<0.01 or factor>10 then return report("Use a factor from 0.01 to 10.",true) end
        scale(key,factor)
    end,16-8*(i-1),-16,(i-1)/3,1/3)
end

label(tune,"Particle budget",575,ink,true,18)
label(tune,"Enabled emitters only · excludes bursts",600,muted)
local budget=field(tune,"Total particles per second",630)
budget.Text="120"
local flow=label(tune,"Scan to estimate steady emission.",714,mint,true)
local live=label(tune,"",737,muted)
clearScan=function()
    flow.Text="Scan to estimate steady emission."
    live.Text=""
end
budget:GetPropertyChangedSignal("Text"):Connect(clearScan)
local function scan(limit)
    local active,total,estimate={},0,0
    for _,emitter in ipairs(emitters()) do
        if emitter.Enabled and emitter.Rate>0 then
            table.insert(active,emitter)
            total=total+emitter.Rate
            estimate=estimate+emitter.Rate*(emitter.Lifetime.Min+emitter.Lifetime.Max)/2
        end
    end
    flow.Text=("%d active   ·   %.1f / s   ·   ~%.0f live"):format(#active,total,estimate)
    local cap=tonumber(budget.Text)
    if not finite(cap) or cap<1 or cap>100000 then
        live.Text="Enter a total rate from 1 to 100000."
        return report(live.Text,true)
    end
    local ratio=total>cap and cap/total or 1
    live.Text=ratio<1 and ("Limit reduces rates by %.1f%%"):format(100*(1-ratio)) or "Within budget."
    if not limit then return report("Estimate uses mean lifetime and rate.") end
    if ratio==1 then return report("Within budget. Nothing changed.") end
    local edits={}
    for _,emitter in ipairs(active) do
        table.insert(edits,{emitter,"Rate",emitter.Rate*ratio})
    end
    local message,warn=commit(edits,"Limit particle rates")
    scan(false)
    refresh()
    report(message,warn)
end
button(tune,"Scan rates",671,function() scan(false) end,16,-20,0,0.5)
button(tune,"Limit rates",671,function() scan(true) end,4,-20,0.5,0.5)
tune.CanvasSize = UDim2.fromOffset(0,778)
button(tune,"Emit once",380,function()
    local n = tonumber(amount.Text)
    if not finite(n) or n%1~=0 or n<1 or n>100 then return report("Enter 1–100 whole particles.",true) end
    local targets = emitters()
    if #targets*n>1000 then return report("Lower the burst to 1,000 particles total.",true) end
    if #targets == 0 or #targets > 50 then return report("Preview requires 1–50 emitters.",true) end
    local count = 0
    for _, obj in ipairs(targets) do
        if pcall(function() obj:Emit(n) end) then count = count+1 end
    end
    report(("Emit requested on %d of %d emitters."):format(count,#targets),count<#targets)
end,16,-32,0,1,mint,bg)

-- A Style draft only becomes a write after review in Edit.
local style = pages[5]
local palettes = {
    {"Ember", "#FFF2B3", "#FF8138", "#D12D55"},
    {"Tide", "#DCFFFE", "#42C8E8", "#3246CC"},
    {"Iris", "#FFE4FC", "#C286FF", "#5931CC"},
    {"Acid", "#F6FFBA", "#9DEE53", "#098775"},
    {"Frost", "#FFFFFF", "#C1D1E6", "#697E9C"},
    {"Rose", "#FFF0EC", "#FF9FA9", "#B0366C"},
}
local function columns(parent, items, y, cols, action)
    for i, item in ipairs(items) do
        local c = (i-1)%cols
        local offset = 16-(24/cols)*c
        button(parent,item[1],y+38*math.floor((i-1)/cols),function()
            action(item)
        end,offset,-8-24/cols,c/cols,1/cols)
    end
end
label(style,"Color over lifetime",10,ink,true,18)
local strip = node(style,"Frame",16,39,-32,20,white,0,1)
local stops = {}
for i=1,3 do
    local box = field(style,"#RRGGBB",67)
    box.Position = UDim2.new((i-1)/3,16-8*(i-1),0,67)
    box.Size = UDim2.new(1/3,-16,0,32)
    box.TextSize = 14
    stops[i] = box
end
local function gradient()
    local colors = {}
    for i, box in ipairs(stops) do
        local raw = trim(box.Text)
        if not raw:match("^#%x%x%x%x%x%x$") then return nil end
        colors[i] = parseValue("Color3",raw)
    end
    return colors
end
local function paint()
    strip:ClearAllChildren()
    local colors = gradient()
    if not colors then return end
    round(strip,10)
    shade(strip,colors,0)
end
local function loadColors(p)
    for i, box in ipairs(stops) do box.Text = p[i+1] end
    paint()
end
for _, box in ipairs(stops) do box:GetPropertyChangedSignal("Text"):Connect(paint) end
loadColors(palettes[1])
columns(style,palettes,108,3,loadColors)
-- Read the live sequence back so existing effects can be tweaked, not retyped.
local function selectionValue(keys)
    local function read(obj)
        for _, key in ipairs(keys) do
            local ok, v = pcall(function() return obj[key] end)
            if ok and v ~= nil and (typeof(v) == "NumberSequence" or typeof(v) == "ColorSequence") then
                return v, key
            end
        end
    end
    local selected = Selection:Get()
    for _, obj in ipairs(selected) do
        local v, key = read(obj)
        if v then return v, key end
    end
    -- A selected part or model: use the first effect inside it.
    for _, obj in ipairs(selected) do
        local ok, list = pcall(function() return obj:GetDescendants() end)
        if ok then
            for i, child in ipairs(list) do
                if i > 300 then break end
                local v, key = read(child)
                if v then return v, key end
            end
        end
    end
end
local function sampleColor(seq, t)
    local points = seq.Keypoints
    for i = 1, #points - 1 do
        local a, b = points[i], points[i+1]
        if t <= b.Time then
            local f = (b.Time > a.Time) and (t - a.Time)/(b.Time - a.Time) or 0
            return a.Value:Lerp(b.Value, f)
        end
    end
    return points[#points].Value
end
local fromColor = button(style,"From selection",10,function()
    local seq = selectionValue({"Color"})
    if not seq then return report("Select an emitter, beam or trail with a Color gradient.",true) end
    loadColors({"", formatValue(sampleColor(seq,0)), formatValue(sampleColor(seq,0.5)), formatValue(sampleColor(seq,1))})
    report("Loaded start, middle and end colors from the selection.")
end,-132,116,1,0)
fromColor.Size = UDim2.new(0,116,0,22)
fromColor.TextSize = 13
local function review(key, draft)
    property.Text, value.Text = key,draft
    show(1)
    refresh()
    report("Draft loaded. Apply in Edit or save in Presets.")
end
button(style,"Review gradient",188,function()
    if not gradient() then return report("Use three #RRGGBB colors.",true) end
    review("Color","0:"..trim(stops[1].Text).." 0.5:"..trim(stops[2].Text).." 1:"..trim(stops[3].Text))
end,16,-32,0,1,mint,bg)

label(style,"Shape over lifetime",246,ink,true,18)
local plot = node(style,"Frame",16,276,-32,54,bg,0,1)
plot.BackgroundTransparency=0.72
local curve = field(style,"Time:value pairs",338)
local function graph()
    plot:ClearAllChildren()
    local ok, seq = pcall(parseValue,"NumberSequence",curve.Text)
    if not ok or not seq then return end
    round(plot,10)
    local points=seq.Keypoints
    local peak=0.001
    for _,p in ipairs(points) do peak=math.max(peak,p.Value+(p.Envelope or 0)) end
    local w=math.max(1,plot.AbsoluteSize.X-18)
    local function segment(x,y,x2,y2)
        local dx,dy=x2-x,y2-y
        local len=math.sqrt(dx*dx+dy*dy)
        local bar=node(plot,"Frame",(x+x2-len)/2,(y+y2)/2-1,len,2,mint)
        bar.Rotation=math.deg(math.atan2(dy,dx))
    end
    local j=1
    for i=0,71 do
        local t=(i+0.5)/72
        while j<#points-1 and t>points[j+1].Time do j=j+1 end
        local a,b=points[j],points[j+1]
        local f=(t-a.Time)/(b.Time-a.Time)
        local v=a.Value+(b.Value-a.Value)*f
        local e=(a.Envelope or 0)*(1-f)+(b.Envelope or 0)*f
        local top=46-38*(v+e)/peak
        local bottom=46-38*math.max(0,v-e)/peak
        local x=9+i*w/72
        node(plot,"Frame",x,bottom,w/72,math.max(1,47-bottom),mint).BackgroundTransparency=0.85
        if e>0 then
            node(plot,"Frame",x,top,w/72,bottom-top,muted).BackgroundTransparency=0.62
        end
    end
    local px,py
    for _,k in ipairs(points) do
        local x,y=9+k.Time*w,46-38*k.Value/peak
        if px then segment(px,py,x,y) end
        local glow=node(plot,"Frame",x-6,y-6,12,12,mint)
        glow.BackgroundTransparency=0.72
        round(glow,6)
        round(node(plot,"Frame",x-3,y-3,6,6,white),3)
        px,py=x,y
    end
end
-- Typing and dock resizing fire many events per frame; draw the plot once.
local graphQueued = false
local function queueGraph()
    if graphQueued then return end
    graphQueued = true
    defer(function() graphQueued = false graph() end)
end
plot:GetPropertyChangedSignal("AbsoluteSize"):Connect(queueGraph)
curve:GetPropertyChangedSignal("Text"):Connect(queueGraph)
local fromCurve = button(style,"Load curve",246,function()
    local seq, key = selectionValue({"Size","WidthScale","Transparency"})
    if not seq or typeof(seq) ~= "NumberSequence" then
        return report("Select an emitter or trail to read its curve.",true)
    end
    curve.Text = formatValue(seq)
    report("Loaded "..key.." from the selection. Pick a property to review.")
end,-132,116,1,0)
fromCurve.Size = UDim2.new(0,116,0,22)
fromCurve.TextSize = 13
local shapes = {
    {"Impact","0:0 0.12:1 0.45:0.4 1:0"},
    {"Pulse","0:0 0.5:1 1:0"},
    {"Fade","0:0 0.35:0 1:1"},
    {"Grow","0:0.1 0.8:1 1:1"},
    {"Shrink","0:1 1:0"},
    {"Blink","0:1 0.08:0 0.7:0 1:1"},
}
curve.Text = shapes[1][2]
graph()
columns(style,shapes,378,3,function(shape) curve.Text = shape[2] end)
columns(style,{{"Size"},{"Transparency"},{"WidthScale"}},460,3,function(item)
    local ok, seq = pcall(parseValue,"NumberSequence",curve.Text)
    if not ok or not seq then return report("Use increasing time:value pairs from 0 to 1.",true) end
    if item[1]=="Transparency" then
        for _, p in ipairs(seq.Keypoints) do
            if p.Value+(p.Envelope or 0)>1 or p.Value<(p.Envelope or 0) then return report("Transparency must be 0–1.",true) end
        end
    end
    review(item[1],curve.Text)
end)
label(style,"Choose a property to review the curve in Edit.",498,muted)
label(style,"Variation   ·   time:value~spread",530,ink,true,16)
label(style,"Gray band shows the range around each value.",554,muted)
columns(style,{{"Flicker","0:0 0.2:2~0.8 0.7:1~0.6 1:0"},
    {"Mist","0:0.2 0.6:2~0.6 1:4~1"},{"Reverse"}},584,3,function(item)
    if item[2] then curve.Text=item[2] return end
    local ok,seq=pcall(parseValue,"NumberSequence",curve.Text)
    if not ok or not seq then return report("Check the curve first.",true) end
    local parts={}
    local points=seq.Keypoints
    for i=#points,1,-1 do
        local k=points[i]
        local suffix=(k.Envelope or 0)>0 and ("~%.9g"):format(k.Envelope) or ""
        table.insert(parts,("%.9g:%.9g"):format(1-k.Time,k.Value)..suffix)
    end
    curve.Text=table.concat(parts," ")
end)
style.CanvasSize = UDim2.fromOffset(0,634)

-- A session-only clipboard deliberately excludes attachments and textures.
local clip = nil
local function capture()
    local selected = Selection:Get()
    if #selected~=1 or not selected[1]:IsA("ParticleEmitter") then
        return report("Select one emitter to copy.",true)
    end
    local data = {}
    for _, key in ipairs({"Color","Size","Transparency","Squash","LightEmission","LightInfluence",
        "Speed","Lifetime","Drag","Acceleration","SpreadAngle","Rotation","RotSpeed"}) do
        local ok, v = pcall(function() return selected[1][key] end)
        if ok and v~=nil then data[key]=v end
    end
    clip=data
    report("Copied appearance and motion for this session.")
end
local function paste(keys)
    if not clip then return report("Copy one emitter first.",true) end
    local edits = {}
    for _, obj in ipairs(Selection:Get()) do
        if obj:IsA("ParticleEmitter") then
            for _, key in ipairs(keys) do
                if clip[key]~=nil and obj[key]~=clip[key] then
                    table.insert(edits,{obj,key,clip[key]})
                end
            end
        end
    end
    report(commit(edits,"Paste emitter settings"))
    refresh()
end
label(vfx,"Emitter clipboard",416,ink,true,18)
button(vfx,"Copy selected emitter",446,capture)
button(vfx,"Paste look",486,function()
    paste({"Color","Size","Transparency","Squash","LightEmission","LightInfluence"})
end,16,-20,0,0.5)
button(vfx,"Paste motion",486,function()
    paste({"Speed","Lifetime","Drag","Acceleration","SpreadAngle","Rotation","RotSpeed"})
end,4,-20,0.5,0.5)
label(vfx,"Keeps textures, rate and enabled state.",524,muted)
vfx.CanvasSize = UDim2.fromOffset(0,560)

-- Lab only accepts typed effect properties. Never evaluate draft text as code.
local resetLab
do
    local page=pages[6]
    local types={
        ParticleEmitter={Rate="number",Lifetime="NumberRange",Speed="NumberRange",
            Size="NumberSequence",Drag="number",SpreadAngle="Vector2",Acceleration="Vector3"},
        Beam={Width0="number",Width1="number",CurveSize0="number",CurveSize1="number"},
        Trail={Lifetime="number",WidthScale="NumberSequence",MinLength="number"},
        Light={Brightness="number",Range="number",Color="Color3",Shadows="boolean"},
    }
    for kind,map in pairs(types) do
        map.Enabled="boolean"
        if kind~="Light" then
            map.Color="ColorSequence"
            map.Transparency="NumberSequence"
            map.LightEmission="number"
            map.LightInfluence="number"
        end
        if kind=="Beam" or kind=="Trail" then
            map.FaceCamera="boolean"
            map.TextureSpeed="number"
        end
    end
    local samples={
        {"Sparks","ParticleEmitter","Rate=32\nLifetime=0.2, 0.6\nSpeed=8, 15\nSize=0:0.4~0.1 1:0\nColor=0:#FFF4B0 1:#FF6030\nLightEmission=0.9"},
        {"Fog","ParticleEmitter","Rate=8\nLifetime=2, 4\nSpeed=0.3, 1\nSize=0:1 1:5~1\nTransparency=0:1 0.4:0.7 1:1\nColor=#AFCCEB"},
        {"Arc","Beam","Width0=0.5\nWidth1=0.08\nCurveSize0=3\nCurveSize1=-3\nColor=0:#FAFFFF 1:#36B6FF\nFaceCamera=true"},
        {"Ribbon","Trail","Lifetime=0.45\nWidthScale=0:1 1:0\nTransparency=0:0 1:1\nColor=0:#F8C1FF 1:#784BFF\nLightEmission=0.8"},
        {"Lantern","Light","Brightness=2\nRange=14\nColor=#FFB067\nShadows=true"},
        {"Ice","Light","Brightness=3\nRange=10\nColor=#88DCFF\nShadows=false"},
    }
    label(page,"Effect recipes",10,ink,true,18)
    label(page,"Choose a starting point or load a local slot.",34,muted)
    local target=label(page,"",141,mint,true,16)
    local draft=field(page,"Property=value per line",170)
    draft.UIPadding.PaddingTop=UDim.new(0,5)
    draft.MultiLine=true
    draft.TextYAlignment=Enum.TextYAlignment.Top
    draft.TextXAlignment=Enum.TextXAlignment.Left
    draft.TextTruncate=Enum.TextTruncate.None
    draft.TextSize=14
    draft.Size=UDim2.new(1,-32,0,124)
    draft.ClipsDescendants=true
    local kind,deep,reviewed,cursor="ParticleEmitter",false,nil,1
    local counts=label(page,"",388,mint,true)
    local detail=label(page,"",414,ink,true)
    local before=label(page,"",438,muted)
    local after=label(page,"",462,ink)
    resetLab=function()
        reviewed=nil
        target.Text=kind.."   /   up to 6 properties"
        counts.Text="Review to compare with the selection."
        detail.Text,before.Text,after.Text="","",""
    end
    local function loadRecipe(class,body)
        kind=class
        draft.Text=body
        resetLab()
    end
    columns(page,samples,62,3,function(item) loadRecipe(item[2],item[3]) end)
    draft:GetPropertyChangedSignal("Text"):Connect(resetLab)
    loadRecipe(samples[1][2],samples[1][3])
    local scopeButton
    scopeButton=button(page,"Scope: selection only",304,function()
        deep=not deep
        scopeButton.Text=deep and "Scope: selection + descendants" or "Scope: selection only"
        resetLab()
    end)
    local function compile()
        local entries,seen={},{}
        if draft.Text:find("|",1,true) then return nil,"Remove pipe characters." end
        if #draft.Text>2048 then return nil,"Recipe exceeds 2048 bytes." end
        for row in draft.Text:gmatch("[^\r\n]+") do
            if trim(row)~="" then
                local key,input=row:match("^%s*(%w+)%s*=%s*(.-)%s*$")
                local t=types[kind][key]
                if not t then return nil,"Check property for "..kind..": "..(key or row) end
                if seen[key] then return nil,"Duplicate property: "..key end
                local ok,v,err=pcall(parseValue,t,input)
                if not ok or v==nil then return nil,key..": "..(err or "Invalid value.") end
                if t=="number" then
                    if (key=="LightEmission" or key=="LightInfluence") and (v<0 or v>1) then
                        return nil,key.." must be 0–1."
                    end
                    if v<0 and not key:match("^CurveSize") and key~="TextureSpeed" then
                        return nil,key.." cannot be negative."
                    end
                elseif t=="NumberRange" and key=="Lifetime" and (v.Min<0 or v.Max>20) then
                    return nil,"Lifetime must be within 0–20 s."
                elseif t=="NumberSequence" then
                    for _,k in ipairs(v.Keypoints) do
                        local e=k.Envelope or 0
                        if k.Value<e or (key=="Transparency" and k.Value+e>1) then
                            return nil,"Check "..key.." and its variation."
                        end
                    end
                end
                seen[key]=true
                table.insert(entries,{key,v,input})
            end
        end
        if #entries<1 or #entries>6 then return nil,"Use 1–6 property lines." end
        return entries
    end
    local function build()
        local entries,err=compile()
        if not entries then return nil,err end
        local result={edits={},matched=0,same=0,body=draft.Text}
        local seen={}
        local function add(obj)
            if seen[obj] or activeCopies[obj] or not obj:IsA(kind) then return end
            seen[obj]=true
            result.matched=result.matched+1
            for _,entry in ipairs(entries) do
                local key=entry[1]
                local ok,old=pcall(function() return obj[key] end)
                if not ok or old==nil then return false end
                if old==entry[2] then result.same=result.same+1
                else table.insert(result.edits,{obj,key,entry[2],old,entry[3]}) end
            end
            return true
        end
        for _,obj in ipairs(Selection:Get()) do
            if add(obj)==false then return nil,"Property unavailable. Check the recipe." end
            if deep then
                for _,child in ipairs(obj:GetDescendants()) do
                    if add(child)==false then return nil,"Property unavailable. Check the recipe." end
                end
            end
        end
        if result.matched==0 then return nil,"No matching "..kind.." in scope." end
        return result
    end
    local function display(step)
        if not reviewed or #reviewed.edits==0 then return end
        local n=#reviewed.edits
        cursor=(cursor-1+step)%n+1
        local row=reviewed.edits[cursor]
        detail.Text=("%d/%d   ·   %s   ·   %s"):format(cursor,n,row[2],row[1]:GetFullName())
        before.Text="Before    "..tostring(row[4])
        after.Text="After       "..row[5]
    end
    button(page,"Review recipe",353,function()
        resetLab()
        local result,err=build()
        if not result then return report(err,true) end
        reviewed=result
        cursor=1
        counts.Text=("%d matched  ·  %d changes  ·  %d same"):format(result.matched,#result.edits,result.same)
        display(0)
        report("Only matching effects are included.")
    end,16,-20,0,0.5)
    button(page,"Apply recipe",353,function()
        if not reviewed then return report("Review the recipe first.",true) end
        local nextPlan,err=build()
        local valid=nextPlan and nextPlan.body==reviewed.body and nextPlan.matched==reviewed.matched
            and #nextPlan.edits==#reviewed.edits
        if valid then
            for i,row in ipairs(nextPlan.edits) do
                local old=reviewed.edits[i]
                if old[1]~=row[1] or old[2]~=row[2] or old[4]~=row[4] then valid=false break end
            end
        end
        resetLab()
        if not valid then return report(err or "Values changed. Review again.",true) end
        report(commit(nextPlan.edits,"Apply "..kind.." recipe"))
        refresh()
    end,4,-20,0.5,0.5,mint,bg)
    button(page,"Previous change",493,function() display(-1) end,16,-20,0,0.5)
    button(page,"Next change",493,function() display(1) end,4,-20,0.5,0.5)

    label(page,"Local recipes",558,ink,true,17)
    label(page,"Save replaces the chosen slot.",583,muted)
    local slot=1
    local function slotKey() return "VFXToolKits.Recipe"..slot end
    local slotButton
    slotButton=button(page,"Slot 1 / 8",611,function()
        slot=slot%8+1
        slotButton.Text="Slot "..slot.." / 8"
    end,16,-16,0,1/3)
    button(page,"Save slot",611,function()
        local entries,err=compile()
        if not entries then return report(err,true) end
        local key=slotKey()
        local ok=pcall(function()
            local data=kind.."|"..draft.Text:gsub("\r",""):gsub("\n","|")
            plugin:SetSetting(key,data)
            assert(plugin:GetSetting(key)==data)
        end)
        report(ok and "Saved to slot "..slot or "Could not save this slot.",not ok)
    end,8,-16,1/3,1/3)
    button(page,"Load slot",611,function()
        local ok,data=pcall(function() return plugin:GetSetting(slotKey()) end)
        local class,body
        if ok and type(data)=="string" then class,body=data:match("^(%w+)|(.+)$") end
        if not types[class] or #body>2048 then
            return report("Empty or invalid slot.",true)
        end
        loadRecipe(class,(body:gsub("|","\n")))
        report("Loaded slot "..slot..". Review before applying.")
    end,0,-16,2/3,1/3)
    page.CanvasSize=UDim2.fromOffset(0,666)
end

do
    local page=pages[9]
    local boxes,swatches={},{}
    local radius,mode
    local function fill(values)
        for i,box in ipairs(boxes) do
            box.Text=values[i]
            swatches[i].BackgroundColor3=parseValue("Color3",values[i])
        end
        radius.Text="Corners   ·   "..values[6]
        mode.Text="Navigation   ·   "..values[7]
    end
    local function apply(values)
        if math.abs(brightness(values[2])-brightness(values[4]))<75 or
           math.abs(brightness(values[1])-brightness(values[4]))<75 or
           math.abs(brightness(values[2])-brightness(values[3]))<42 then
            return report("Increase text and accent contrast against both surfaces.",true)
        end
        config=values
        palette()
        for obj,props in pairs(bindings) do
            if obj.Parent then
                for prop,role in pairs(props) do obj[prop]=role() end
            end
        end
        fill(config)
        if updateRockColors then updateRockColors() end
        show(active)
        layout()
        refresh()
        local ok=pcall(function()
            local raw=table.concat(values,",")
            plugin:SetSetting(themeKey,raw)
            assert(plugin:GetSetting(themeKey)==raw)
        end)
        report(ok and "Appearance saved on this device." or "Theme applied for this session only.",not ok)
    end
    label(page,"Workspace themes",13,ink,true,19)
    label(page,"Choose a palette to apply it immediately.",38,muted)
    columns(page,skins,67,3,function(skin)
        for i,v in ipairs(skins) do
            if v==skin then
                local nextColors=presetColors(i)
                nextColors[6],nextColors[7]=config[6],config[7]
                apply(nextColors)
            end
        end
    end)
    label(page,"Custom palette",165,ink,true,18)
    for i,title in ipairs({"Canvas","Panels","Accent","Text","Borders"}) do
        local y=195+(i-1)*52
        text(node(page,"TextLabel",16,y,75,32),title,15,muted,true)
        local box=field(page,title.." hex",y)
        box.Position=UDim2.fromOffset(94,y)
        box.Size=UDim2.new(1,-152,0,32)
        boxes[i]=box
        local chip=node(page,"Frame",-48,y,32,32,white,1,0)
        frameStyle(chip,8)
        swatches[i]=chip
        box:GetPropertyChangedSignal("Text"):Connect(function()
            local hex=trim(box.Text)
            if hex:match("^#%x%x%x%x%x%x$") then chip.BackgroundColor3=parseValue("Color3",hex) end
        end)
    end
    radius=button(page,"",454,function()
        local nextRadius={["0"]="6",["6"]="12",["12"]="0"}
        radius.Text="Corners   ·   "..nextRadius[radius.Text:match("%d+$")]
    end)
    mode=button(page,"",496,function()
        mode.Text=mode.Text:find("Auto") and "Navigation   ·   Top" or "Navigation   ·   Auto"
    end)
    fill(config)
    button(page,"Save appearance",562,function()
        local v={}
        for i,b in ipairs(boxes) do
            v[i]=trim(b.Text):upper()
            if not v[i]:match("^#%x%x%x%x%x%x$") then return report("Use #RRGGBB in each color field.",true) end
        end
        v[6]=radius.Text:match("%d+$")
        v[7]=mode.Text:match("(%a+)$")
        apply(v)
    end,16,-32,0,1,mint,bg)
    button(page,"Restore defaults",605,function() apply(presetColors(1)) end)
    page.CanvasSize=UDim2.fromOffset(0,665)

end

-- Resolve a single selected Workspace root without interpolating untrusted names as Luau.
local function pathTo(obj)
    local parts={}
    local world=game:GetService("Workspace")
    while obj and obj~=world do
        local parent=obj.Parent
        if not parent then return nil end
        local matches=0
        for _,v in ipairs(parent:GetChildren()) do
            if v.Name==obj.Name then matches=matches+1 end
        end
        if matches~=1 then return nil end
        local quoted=obj.Name:gsub('[%c"\\]',function(c) return ("\\%03d"):format(string.byte(c)) end)
        table.insert(parts,1,'"'..quoted..'"')
        obj=parent
    end
    if obj==world and #parts>0 then return parts end
end
-- Every caller rejects more than 500 effects, so stop scanning once that is certain.
local targetMemo
local function targets()
    if targetMemo then return targetMemo end
    local list,seen={},{}
    local function collect(obj)
        if seen[obj] or activeCopies[obj] then return end
        seen[obj]=true
        if obj:IsA("ParticleEmitter") or obj:IsA("Beam") or obj:IsA("Trail") or obj:IsA("Light") then
            table.insert(list,obj)
        end
    end
    for _,rootObj in ipairs(Selection:Get()) do
        collect(rootObj)
        for _,child in ipairs(rootObj:GetDescendants()) do
            collect(child)
            if #list>500 then return list end
        end
    end
    return list
end
local function withTargets(fn)
    targetMemo=nil
    targetMemo=targets()
    local ok,err=pcall(fn)
    targetMemo=nil
    if not ok then warn("VFXToolKits: "..tostring(err)) end
end

-- Modules live in ReplicatedStorage. An older copy is renamed (never deleted) on upgrade.
local storageService=game:GetService("ReplicatedStorage")
local function moduleState(name)
    local found
    for _,child in ipairs(storageService:GetChildren()) do
        if child.Name==name then
            if found or not child:IsA("ModuleScript") then return "conflict" end
            found=child
        end
    end
    if not found then return "missing" end
    local tag=found:GetAttribute(versionAttr[name])
    if tag==versions[name] then return "ready",found end
    -- Only copies this plugin installed carry a version. Anything else is left alone.
    if type(tag)=="string" then return "outdated",found end
    return "conflict",found
end
local function installModule(name,check)
    local state,old=moduleState(name)
    if state=="ready" then return report(name.." "..versions[name].." is already installed.") end
    if state=="conflict" then
        return report("ReplicatedStorage."..name.." exists without a VFXToolKits version. Rename it, then install.",true)
    end
    local template=script:FindFirstChild(name)
    if not template or not template:IsA("ModuleScript") or (check and not check(template)) then
        return report("Use the packaged plugin with its "..name.." child.",true)
    end
    local copy=template:Clone()
    copy:SetAttribute(versionAttr[name],versions[name])
    -- Parent the new copy first: if only one write succeeds, the old module keeps working.
    local edits={{copy,"Parent",storageService}}
    if old then
        table.insert(edits,{old,"Name",name.."_"..tostring(old:GetAttribute(versionAttr[name])).."_backup"})
    end
    local msg,warning=commit(edits,(old and "Upgrade " or "Install ")..name)
    if not copy.Parent then copy:Destroy() end
    if warning then return report(msg,true) end
    report(old and (name.." upgraded to "..versions[name]..". Old copy kept as "..old.Name..".")
        or (name.." added to ReplicatedStorage. Undo to remove."))
end

local invalidateCode,updateModuleStatus
do
    local page=pages[7]
    label(page,"Emit Code",13,ink,true,19)
    label(page,"Select one Workspace effect or group.",39,muted)
    local inputs={}
    for i,pair in ipairs({{"Burst","12"},{"Delay (s)","0"},{"Flash (s)","0.25"}}) do
        local col=i-1
        text(node(page,"TextLabel",16-8*col,68,-16,22,nil,col/3,1/3),pair[1],14,muted,true)
        local b=field(page,pair[1].." value",93)
        b.Position=UDim2.new(col/3,16-8*col,0,93)
        b.Size=UDim2.new(1/3,-16,0,32)
        b.Text=pair[2]
        inputs[i]=b
    end
    local stats=label(page,"Particles, beams, trails and lights",133,mint,true)
    local viewport=node(page,"ScrollingFrame",16,355,-32,131,bg,0,1)
    viewport.ScrollBarThickness=5
    viewport.CanvasSize=UDim2.fromOffset(0,0)
    viewport.ClipsDescendants=true
    local output=field(viewport,"Generated Luau",0)
    output.Position=UDim2.fromOffset(0,0)
    viewport.AutomaticCanvasSize=Enum.AutomaticSize.Y
    output.Size=UDim2.new(1,-6,0,131)
    output.TextWrapped=true
    output.AutomaticSize=Enum.AutomaticSize.Y
    output.TextYAlignment=Enum.TextYAlignment.Top
    output.Font=Enum.Font.Code
    output.TextSize=13
    output.TextEditable=true
    output.MultiLine=true
    output.TextTruncate=Enum.TextTruncate.None
    output.ClipsDescendants=true
    output.UIPadding.PaddingTop=UDim.new(0,8)
    local generated=""
    output:GetPropertyChangedSignal("Text"):Connect(function()
        if output.Text~=generated then output.Text=generated end
    end)
    invalidateCode=function()
        generated=""
        viewport.CanvasPosition=Vector2.new(0,0)
        output.Text=""
        stats.Text="Particles, beams, trails and lights"
    end
    for _,b in ipairs(inputs) do b:GetPropertyChangedSignal("Text"):Connect(invalidateCode) end
    local moduleMode=true
    local function installed() return (moduleState("VFXRuntime")) end
    local moduleInfo=label(page,"",245,mint,true,15)
    local installButton
    local function moduleStatus()
        local state,found=moduleState("VFXRuntime")
        moduleInfo.Text=({
            ready="VFXRuntime "..versions.VFXRuntime.."   /   Installed",
            outdated="VFXRuntime "..tostring(found and found:GetAttribute(versionAttr.VFXRuntime) or "old").."   /   Update available",
            conflict="Name in use   /   No overwrite",
            missing="VFXRuntime   /   Install once per place",
        })[state]
        moduleInfo.TextColor3=(state=="ready" or state=="missing") and mint or amber
        if installButton then installButton.Text=state=="outdated" and "Upgrade module" or "Install module" end
    end
    updateModuleStatus=moduleStatus
    moduleStatus()
    installButton=button(page,"Install module",278,function()
        installModule("VFXRuntime")
        moduleStatus()
    end,16,-20,0,0.5)
    local toggle
    toggle=button(page,"Mode: Module",278,function()
        moduleMode=not moduleMode
        toggle.Text=moduleMode and "Mode: Module" or "Mode: Standalone"
        invalidateCode()
        moduleStatus()
        report(moduleMode and "Short code uses VFXRuntime." or "Standalone code needs no module.")
    end,4,-20,0.5,0.5)
    local function generate(previewOnly,quiet)
        local report=quiet and function() end or report
        invalidateCode()
        local selected=Selection:Get()
        if #selected~=1 then return report("Select one Workspace object.",true) end
        local path=pathTo(selected[1])
        if not path then return report("Use a unique path under Workspace. Check sibling names.",true) end
        local n,d,t=tonumber(inputs[1].Text),tonumber(inputs[2].Text),tonumber(inputs[3].Text)
        if not finite(n) or n%1~=0 or n<1 or n>100 or not finite(d) or d<0 or d>30
            or not finite(t) or t<0.01 or t>10 then
            return report("Burst 1–100 (integer), delay 0–30 s, flash 0.01–10 s.",true)
        end
        local all=targets()
        local particles,flashCount={},0
        for _,obj in ipairs(all) do
            if obj:IsA("ParticleEmitter") then table.insert(particles,obj) elseif not obj.Enabled then flashCount=flashCount+1 end
        end
        if #all==0 or #all>200 or #particles*n>1000 then
            return report("Use 1–200 effects and up to 1,000 particles per burst.",true)
        end
        stats.Text=("Effects %d   ·   Particles %d   ·   Flashes %d"):format(#all,#particles*n,flashCount)
        if previewOnly then
            if #particles==0 then return report("Preview requires a particle emitter.",true) end
            local ok=0
            for _,obj in ipairs(particles) do
                if pcall(function() obj:Emit(n) end) then ok=ok+1 end
            end
            return report(("Instant preview: %d of %d emitters."):format(ok,#particles),ok<#particles)
        end
        if moduleMode then
            moduleStatus()
            if installed()=="conflict" then return report("Name conflict. Verify VFXRuntime or choose Standalone.",true) end
            local params={}
            if n~=12 then table.insert(params,"count = "..n) end
            if d~=0 then table.insert(params,"delay = "..d) end
            if t~=0.25 then table.insert(params,"flash = "..t) end
            local options=#params>0 and (", {"..table.concat(params,", ").."}") or ""
            local names=path
            generated='local VFX = require(game.ReplicatedStorage:WaitForChild("VFXRuntime"))\nVFX.emit({'..table.concat(names,", ")..'}'..options..')'
            output.Text=generated
            if installed()~="ready" then return report("Install module once before running this code.",true) end
            return report("Copy both lines into a LocalScript.")
        end
        local steps={"-- VFXToolKits | StarterPlayerScripts","local root = workspace"}
        for _,piece in ipairs(path) do
            table.insert(steps,"root = root:WaitForChild("..piece..", 10)")
            table.insert(steps,'if not root then warn("Missing VFX path") return end')
        end
        table.insert(steps,([=[
local count, delaySec, flashSec = %d, %.8g, %.8g
local function play(effect)
    task.delay(delaySec, function()
        if not effect:IsDescendantOf(workspace) then return end
        local items = effect:GetDescendants()
        table.insert(items, 1, effect)
        local remaining, flashes = 1000, 0
        for _, item in ipairs(items) do
            if item:IsA("ParticleEmitter") and remaining >= count then
                item:Emit(count)
                remaining = remaining - count
            elseif flashes < 200 and (item:IsA("Beam") or item:IsA("Trail") or item:IsA("Light")) and not item.Enabled then
                flashes = flashes + 1
                item.Enabled = true
                task.delay(flashSec, function()
                    if item.Parent then item.Enabled = false end
                end)
            end
        end
    end)
end
play(root)]=]):format(n,d,t))
        generated=table.concat(steps,"\n")
        output.Text=generated
        report("Generated locally. Select all, then copy.")
    end
    -- Keep the snippet in sync with the selection while this tab is open.
    autoCode=function()
        moduleStatus()
        if active==7 and widget.Enabled and #Selection:Get()==1 then pcall(generate,false,true) end
    end
    button(page,"Generate Luau",171,function() generate(false) end,16,-20,0,0.5,mint,bg)
    button(page,"Preview particles",171,function() generate(true) end,4,-20,0.5,0.5)
    label(page,"LocalScript   /   StarterPlayerScripts",321,ink,true,16)
    button(page,"Select code",499,function()
        if output.Text=="" then return report("Generate Luau first.",true) end
        output:CaptureFocus()
        output.CursorPosition=#output.Text+1
        output.SelectionStart=1
        report("Press Ctrl+C or Cmd+C to copy all lines.")
    end)
    label(page,"Module: install once in ReplicatedStorage.",542,muted)
    label(page,"Standalone: paste without a module.",567,muted)
    page.CanvasSize=UDim2.fromOffset(0,618)
end

-- Compare visual settings only within one parent and class. Never destroy instances.
local duplicateFields={
    ParticleEmitter="Acceleration Brightness Color Drag EmissionDirection FlipbookBlendFrames FlipbookFramerate FlipbookLayout FlipbookMode FlipbookSizeX FlipbookSizeY FlipbookStartRandom Lifetime LightEmission LightInfluence LocalTransparencyModifier LockedToPart Orientation Rate Rotation RotSpeed Shape ShapeInOut ShapePartial ShapeStyle Size Speed SpreadAngle Squash Texture TextureContent TimeScale Transparency VelocityInheritance WindAffectsDrag ZOffset",
    Beam="Attachment0 Attachment1 Brightness Color CurveSize0 CurveSize1 FaceCamera LightEmission LightInfluence LocalTransparencyModifier Segments Texture TextureContent TextureLength TextureMode TextureSpeed Transparency Width0 Width1 ZOffset",
    Trail="Attachment0 Attachment1 Brightness Color FaceCamera Lifetime LightEmission LightInfluence LocalTransparencyModifier MaxLength MinLength Texture TextureContent TextureLength TextureMode Transparency WidthScale",
    PointLight="Brightness Color Range Shadows",
    SpotLight="Angle Brightness Color Face Range Shadows",
    SurfaceLight="Angle Brightness Color Face Range Shadows",
}
local function sameLook(a,b)
    for key in duplicateFields[a.ClassName]:gmatch("%S+") do
        if a[key]~=b[key] then return false end
    end
    return true
end
local function analyze(list,limit,mute)
    local result={edits={},copies={},total=0,after=0,protected=0,active=0,beams=0,changes={},unreadable=0}
    local buckets,emitters,retained={}, {},0
    local function change(obj,key,v)
        if v~=obj[key] then
            table.insert(result.edits,{obj,key,v,obj[key]})
            table.insert(result.changes,("%s   %s → %s    %s"):format(key,tostring(obj[key]),tostring(v),obj:GetFullName()))
        end
    end
    for _,o in ipairs(list) do
        if o.Enabled then
            result.active=result.active+1
            local particle=o:IsA("ParticleEmitter")
            if particle then result.total=result.total+o.Rate end
            local locked=not o.Parent or not duplicateFields[o.ClassName] or next(o:GetAttributes())~=nil
                or #o:GetTags()>0 or #o:GetChildren()>0
            if locked then
                result.protected=result.protected+1
                if particle then retained=retained+o.Rate end
            else
                local parent=o.Parent
                buckets[parent]=buckets[parent] or {}
                local key=o.ClassName.."|"..o.Name.."|"..tostring(particle and o.Rate or "")
                local group=buckets[parent][key] or {}
                buckets[parent][key]=group
                local twin
                for _,candidate in ipairs(group) do
                    local ok,equal=pcall(sameLook,candidate,o)
                    if not ok then result.unreadable=result.unreadable+1 break end
                    if equal then twin=candidate break end
                end
                if twin then
                    table.insert(result.copies,{o,twin})
                else
                    table.insert(group,o)
                end
                if twin and mute then
                    change(o,"Enabled",false)
                elseif particle and o.Rate>0 then
                    table.insert(emitters,o)
                elseif o:IsA("Beam") and o.CurveSize0==0 and o.CurveSize1==0 then
                    local floor=math.max(10,#o.Color.Keypoints-1,#o.Transparency.Keypoints-1)
                    if o.Segments>floor then
                        change(o,"Segments",floor)
                        result.beams=result.beams+1
                    end
                end
            end
        end
    end
    local total=0
    for _,o in ipairs(emitters) do total=total+o.Rate end
    local ratio=1
    if total>0 and retained<limit then ratio=math.min(1,(limit-retained)/total) end
    result.after=retained+total*ratio
    result.blocked=retained>=limit and result.after>limit
    for _,o in ipairs(emitters) do
        if ratio<1 then change(o,"Rate",o.Rate*ratio) end
    end
    return result
end
local function samePlan(a,b)
    if not a or not b or #a.edits~=#b.edits or #a.copies~=#b.copies or a.total~=b.total or a.active~=b.active then return false end
    for i,row in ipairs(a.edits) do
        for j=1,4 do if row[j]~=b.edits[i][j] then return false end end
    end
    for i,pair in ipairs(a.copies) do
        if pair[1]~=b.copies[i][1] or pair[2]~=b.copies[i][2] then return false end
    end
    return true
end
local clearAudit
do
    local page=pages[8]
    local mute,reviewed,idx=false,nil,1
    label(page,"VFX optimizer",13,ink,true,19)
    label(page,"Selection + descendants   /   total particles per s",39,muted)
    local limit=field(page,"Rate budget",68)
    limit.Text="120"
    columns(page,{{"Mobile",60},{"Balanced",120},{"High",240}},110,3,function(p) limit.Text=tostring(p[2]) end)
    local switch
    switch=button(page,"Duplicates   /   Keep all",151,function()
        mute=not mute
        switch.Text=mute and "Duplicates   /   Disable copies" or "Duplicates   /   Keep all"
        clearAudit()
    end)
    local info=label(page,"",252,ink,true,17)
    local rates=label(page,"",281,mint,true,16)
    local meter=node(page,"Frame",16,311,-32,8,bg,0,1)
    round(meter,4)
    local bar=node(meter,"Frame",0,0,0,8,mint)
    round(bar,4)
    local details=label(page,"",329,muted)
    local safe=label(page,"",352,muted)
    local row=label(page,"",385,ink,true)
    local change=label(page,"",409,muted)
    local function display(delta)
        if not reviewed then return end
        local n=#reviewed.changes
        if n==0 then row.Text="No proposed changes" change.Text="" return end
        idx=(idx+delta-1)%n+1
        row.Text=("Review   /   %d of %d"):format(idx,n)
        change.Text=reviewed.changes[idx]
    end
    clearAudit=function()
        reviewed=nil
        info.Text="Ready to analyze"
        rates.Text="No changes until you apply."
        details.Text="Tagged effects and attributes are protected."
        safe.Text="Straight beams keep at least 10 segments."
        row.Text,change.Text="",""
        bar.Size=UDim2.fromScale(0,1)
    end
    clearAudit()
    limit:GetPropertyChangedSignal("Text"):Connect(clearAudit)
    local function inspect()
        local cap=tonumber(limit.Text)
        if not finite(cap) or cap<1 or cap>100000 then return nil,"Use a budget of 1–100000." end
        local list=targets()
        if #list==0 or #list>500 then return nil,"Select 1–500 effects, including descendants." end
        return analyze(list,cap,mute)
    end
    button(page,"Analyze",192,function()
        clearAudit()
        local r,err=inspect()
        if not r then return report(err,true) end
        reviewed=r
        idx=1
        info.Text=("Active %d   /   Possible copies %d"):format(r.active,#r.copies)
        rates.Text=("%.1f → %.1f / s     −%.0f%%"):format(r.total,r.after,100*(r.total-r.after)/math.max(r.total,0.001))
        bar.Size=UDim2.fromScale(r.after/math.max(0.001,r.total),1)
        details.Text=("Protected %d   ·   Beams to simplify %d"):format(r.protected,r.beams)
        safe.Text=mute and "Copies will be disabled. Check layered effects." or "Copies kept. No instances will be deleted."
        for _,pair in ipairs(r.copies) do
            table.insert(r.changes,"Possible copy   /   "..pair[1]:GetFullName())
        end
        display(0)
        if r.blocked then return report("Protected emitters use the budget. Rates kept.",true) end
        if r.unreadable>0 then return report("Some duplicate comparisons were unavailable.",true) end
        report(("Changes proposed: %d. Review before applying."):format(#r.edits))
    end,16,-20,0,0.5)
    button(page,"Optimize now",192,function()
        if not reviewed then return report("Analyze the selection before optimizing.",true) end
        local nextPlan,err=inspect()
        local valid=samePlan(reviewed,nextPlan)
        clearAudit()
        if not valid then return report(err or "Effects changed. Analyze again.",true) end
        local msg,warning=commit(nextPlan.edits,"Optimize VFX")
        refresh()
        report(msg,warning)
    end,4,-20,0.5,0.5,mint,bg)
    button(page,"Previous",444,function() display(-1) end,16,-20,0,0.5)
    button(page,"Next",444,function() display(1) end,4,-20,0.5,0.5)
    label(page,"Rate estimate only. Use Undo to restore.",489,muted)
    label(page,"Disabled effects and bursts are excluded.",512,muted)
    page.CanvasSize=UDim2.fromOffset(0,558)
end

do
    local page=pages[10]
    local names={"Impact","Slam","Meteor","Stomp","Quake","Dash","Charge","Fissure","Cone","Spikes","Eruption","Blast","Detonation","LavaBurst","FrostShatter","Rubble","Smash"}
    local modes={"Small crater ahead","Crater at your feet","Large crater at your feet","Ripple at your feet","Wide shockwave","Short path ahead","Heavy path ahead","Straight fissure","Forward cone","Spikes ahead","Large eruption","Explosion ahead","Heavy explosion","Hot debris","Ice fragments","Face a wall to break the surface","Face a wall for a large impact"}
    local function current()
        local state,found=moduleState("Rock")
        if state=="ready" then return found end
        if state=="outdated" then return nil,"Rock update available. Click Install Rock." end
        if state=="conflict" then return nil,"Name conflict: ReplicatedStorage.Rock" end
        return nil
    end
    label(page,"Rock effects",13,ink,true,19)
    local state=label(page,"",39,mint,true)
    local function statusRock()
        local obj,err=current()
        state.Text=err or (obj and "Rock installed   /   ReplicatedStorage" or "Install once per place   ·   17 presets")
    end
    refreshRock=statusRock
    statusRock()
    button(page,"Install Rock",70,function()
        installModule("Rock",function(template) return template:FindFirstChild("Replicate")~=nil end)
        statusRock()
    end,16,-32,0,1,mint,bg)
    label(page,"Choose a preset",133,ink,true,18)
    local chosen=label(page,"",161,mint,true,15)
    local desc=label(page,"",185,muted)
    local example=field(page,"Rock LocalScript",503)
    example.Size=UDim2.new(1,-32,0,99)
    example.MultiLine=true
    example.Font=Enum.Font.Code
    example.TextSize=13
    example.TextWrapped=true
    example.TextYAlignment=Enum.TextYAlignment.Top
    example.UIPadding.PaddingTop=UDim.new(0,8)
    local buttons={}
    local selected=1
    local function pick(index)
        selected=index
        chosen.Text=names[index].."    /    "..index.." of "..#names
        desc.Text=modes[index]
        example.Text='local Rock = require(game.ReplicatedStorage:WaitForChild("Rock"))\nRock.AtPlayer("'..names[index]..'")'
        for i,b in ipairs(buttons) do
            b.BackgroundColor3=i==index and mint or buttonFill
            b.TextColor3=i==index and contrast or ink
        end
    end
    for i,name in ipairs(names) do
        local col=(i-1)%3
        buttons[i]=button(page,name,215+math.floor((i-1)/3)*38,function() pick(i) end,16-8*col,-16,col/3,1/3)
        buttons[i].TextSize=14
    end
    pick(1)
    label(page,"LocalScript   /   StarterPlayerScripts",472,ink,true,16)
    button(page,"Select Rock code",612,function()
        pick(selected)
        example:CaptureFocus()
        example.CursorPosition=#example.Text+1
        example.SelectionStart=1
        local installed,err=current()
        if not installed then return report(err or "Install Rock before running this code.",true) end
        report("Copy with Ctrl+C or Cmd+C. Paste in a LocalScript.")
    end)
    label(page,"Optional   /   custom meshes",675,ink,true,17)
    label(page,"Select the imported RockFragments model.",700,muted)
    button(page,"Use imported stones",733,function()
        local rock,err=current()
        if not rock then return report(err or "Install Rock first.",true) end
        if rock:FindFirstChild("Assets") then return report("Assets already exist. No replacement made.",true) end
        local selection=Selection:Get()
        local model=selection[1]
        if #selection~=1 or not model:IsA("Model") then return report("Select one imported Model.",true) end
        local allowed={}
        for _,prefix in ipairs({"ChipA","ChipB","ChunkA","ChunkB","ChunkC","ShardA","ShardB","ShardC","SlabA","SlabB","SlabC","SlabD","SpikeA","SpikeB"}) do
            allowed[prefix.."Body"]=true
            if prefix:sub(1,5)~="Spike" then allowed[prefix.."Cap"]=true end
        end
        local parts={}
        for _,o in ipairs(model:GetDescendants()) do
            if o:IsA("MeshPart") then
                local name=o.Name:gsub("%.%d+$","")
                if not allowed[name] or parts[name] or not o.Archivable then
                    return report("Check fragment names, duplicates and Archivable.",true)
                end
                parts[name]=o
            end
        end
        for name in pairs(allowed) do
            if not parts[name] then return report("Missing MeshPart: "..name,true) end
        end
        local folder=Instance.new("Folder")
        folder.Name="Assets"
        local bundle=Instance.new("Model")
        bundle.Name="RockFragments"
        bundle.Parent=folder
        for name,source in pairs(parts) do
            local part=source:Clone()
            part:ClearAllChildren()
            part.Name=name
            part.Parent=bundle
        end
        local msg,warning=commit({{folder,"Parent",rock}},"Add imported rock meshes")
        if not folder.Parent then folder:Destroy() end
        report(warning and msg or "26 mesh parts added. Original model kept.",warning)
    end)
    label(page,"Built-in shapes work without the FBX.",775,muted)
    page.CanvasSize=UDim2.fromOffset(0,820)
    updateRockColors=function() pick(selected) end
end

-- Contextual help opens over the current tool. Closing it preserves all drafts.
do
    local guide=node(root,"ScrollingFrame",0,60,0,0,bg,0,1)
    guide.Size=UDim2.new(1,0,1,-104)
    guide.ScrollBarThickness=4
    guide.CanvasSize=UDim2.fromOffset(0,523)
    guide.Visible=false
    local language="EN"
    local ok,v=pcall(function() return plugin:GetSetting("VFXToolKits.HelpLanguage") end)
    if ok and v=="PT" then language=v end
    local help={
        {"Edit","Change one property","Select objects. Choose a quick pick or enter a property and value.","Leave Value empty to see the current value. Use current copies it for editing. Press Enter or Apply changes. One Undo reverts the batch.","Editar uma propriedade","Selecione objetos e escolha um atalho ou digite a propriedade e o valor.","Com Value vazio aparece o valor atual. Use current copia o valor para editar. Enter ou Apply changes aplica. Um Desfazer reverte tudo."},
        {"VFX","Set up an effect","Select a particle emitter, beam, trail or light. Quick setup buttons change matching objects immediately.","Copy selected emitter saves a temporary snapshot. Paste look copies appearance. Paste motion copies movement.","Configurar um efeito","Selecione um emissor, feixe, rastro ou luz. Os atalhos mudam os objetos compatíveis na hora.","Copy selected emitter copia um emissor. Paste look cola o visual. Paste motion cola o movimento."},
        {"Presets","Reuse a single setting","Prepare a value in Edit. Name it here and click Save preset. It stays on this device.","Click a saved row to load it in Edit. Nothing changes in the scene until you apply.","Reutilizar um ajuste","Prepare um valor em Edit. Dê um nome aqui e use Save preset para salvar neste dispositivo.","Clique em um ajuste salvo para abrir em Edit. A cena só muda quando você aplicar."},
        {"Tune","Scale or preview particles","Pick emitters. Scope can include everything inside a model. Size × 1.25 makes particles 25% larger immediately.","Emit once shows a burst. Toolbar Emit FX and Stop FX preview with timing; bind keys in Customize Shortcuts (search VFXToolKits). Undo reverts property changes.","Ajustar partículas","Selecione emissores. Scope inclui objetos dentro do modelo. Size × 1.25 aumenta o tamanho em 25% na hora.","Emit once mostra uma rajada. Emit FX e Stop FX na barra testam com o tempo de cada efeito; crie atalhos em Customize Shortcuts (busque VFXToolKits). Desfazer reverte."},
        {"Style","Design a color or size curve","Time goes from birth (0) to end (1). A point like 0.5:2 sets size 2 halfway through. Add ~0.3 for variation.","From selection and Load curve read the selected effect, so you can tweak instead of retyping. Pick a property to review the draft in Edit.","Desenhar uma curva","O tempo vai de 0 (início) a 1 (fim). O ponto 0.5:2 dá tamanho 2 na metade da vida. Use ~0.3 para variar.","From selection e Load curve leem o efeito selecionado para você ajustar sem redigitar. Escolha a propriedade e confira em Edit."},
        {"Lab","Apply several settings together","Choose a recipe and matching effects. Each line sets one property. Rate=20 means 20 particles per second.","Review recipe compares old and new values. Apply recipe writes them together. Save slot replaces a local recipe.","Combinar vários ajustes","Escolha uma receita e efeitos compatíveis. Cada linha ajusta uma propriedade. Rate=20 significa 20 partículas por segundo.","Review recipe compara os valores. Apply recipe aplica tudo junto. Save slot substitui uma receita local."},
        {"Emit Code","Play an effect in your game","Select one group in Workspace. Burst is particles per emitter. Delay is the wait before firing. Flash is how long disabled lights, beams and trails turn on.","Install module once (Upgrade keeps the old copy renamed). The code updates with your selection: Select code → Ctrl+C → LocalScript. VFX.spawn(template, position) clones, plays and cleans up.","Disparar um efeito no jogo","Selecione um grupo em Workspace. Burst é a quantidade por emissor. Delay é a espera e Flash é a duração das luzes, feixes e rastros desligados.","Use Install module uma vez (Upgrade guarda a cópia antiga renomeada). O código acompanha a seleção: Select code → Ctrl+C → LocalScript. VFX.spawn(modelo, posição) clona, toca e limpa."},
        {"Optimize","Reduce continuous effects","Select a model. Choose a total rate and click Analyze. It estimates particles per second and checks straight beams and possible duplicates.","Review with Next. Optimize now applies changes with Undo. Disable copies is optional. Matching layers can be intentional. No objects are deleted.","Reduzir a emissão","Selecione um modelo. Escolha o limite total e clique em Analyze. Ele estima partículas por segundo e procura feixes retos e possíveis duplicatas.","Confira em Next. Optimize now aplica e permite desfazer. Disable copies é opcional. Camadas iguais podem ser intencionais. Nada é excluído."},
        {"Theme","Customize the workspace","Pick a theme to apply it now. For custom colors type a hex code such as #8BEAD5. Corners changes how rounded controls look.","Auto moves the menu to the side on wide docks. Top keeps it above the tools. Save appearance only changes your local interface.","Personalizar o painel","Clique num tema ou digite cores como #8BEAD5. Corners ajusta os cantos dos controles.","Auto move o menu para a lateral em painéis largos. Top mantém o menu no topo. Save appearance salva apenas a interface local."},
    }
    help[10]={"Rocks","Play a rock effect","Click Install Rock once. Pick a preset. Dash follows your facing direction. For Smash, face a wall.","Select Rock code and copy it into a LocalScript in StarterPlayerScripts. Press Play. The extra FBX is optional.","Usar pedras no jogo","Clique em Install Rock uma vez e escolha um efeito. Dash segue o personagem. Para Smash, fique de frente para uma parede.","Use Select Rock code e copie para um LocalScript em StarterPlayerScripts. Aperte Play. O FBX é opcional."}
    panel(guide,7,6,-14,246)
    local title=label(guide,"",14,mint,true,18)
    local first=label(guide,"",45,ink,false,15)
    local second=label(guide,"",140,ink,false,15)
    for _,l in ipairs({first,second}) do
        l.Size=UDim2.new(1,-32,0,97)
        l.TextWrapped=true
        l.TextTruncate=Enum.TextTruncate.None
        l.TextYAlignment=Enum.TextYAlignment.Top
    end
    local jump=label(guide,"",264,ink,true,17)
    local close,lang,helpButton
    local function syncHelp()
        local data=help[active]
        local j=language=="EN" and 2 or 5
        title.Text=data[j]
        first.Text=data[j+1]
        second.Text=data[j+2]
        jump.Text=j==2 and "Open a tool" or "Abrir ferramenta"
        close.Text=(j==2 and "Back to " or "Voltar para ")..data[1]
        lang.Text=j==2 and "Português" or "English"
    end
    local function leave()
        guide.Visible=false
        for _,t in ipairs(nav) do t.Visible=true end
        show(active)
        helpButton.Text="? Help"
    end
    for i,data in ipairs(help) do
        local col=(i-1)%3
        button(guide,data[1],294+math.floor((i-1)/3)*39,function()
            active=i
            leave()
        end,16-8*col,-16,col/3,1/3)
    end
    close=button(guide,"",462,leave,16,-20,0,0.5,mint,bg)
    lang=button(guide,"",462,function()
        language=language=="EN" and "PT" or "EN"
        syncHelp()
        pcall(function() plugin:SetSetting("VFXToolKits.HelpLanguage",language) end)
    end,4,-20,0.5,0.5)
    helpButton=button(root,"? Help",10,function()
        if guide.Visible then leave() return end
        for _,t in ipairs(nav) do t.Visible=false end
        for i,t in ipairs(tabs) do t.Visible=false pages[i].Visible=false end
        syncHelp()
        guide.CanvasPosition=Vector2.new(0,0)
        guide.Visible=true
        helpButton.Text="×"
    end,-76,66,1,0,surface,mint)
end

-- Independent Studio widgets. Persistent IDs let Studio remember docking and size.
local syncWindows,stopPreview,emitPreview,anyWindow
do
    local windows,notes,readers={},{},{}
    local function create(id,title,width,height)
        local w,host
        if overlay.core then
            w=overlay.gui("Panel."..id)
            host=overlay.window(w,id,title,width,height,id=="Windows")
        else
            local info=DockWidgetPluginGuiInfo.new(Enum.InitialDockState.Float,false,false,width,height,math.min(width,210),math.min(height,110))
            w=plugin:CreateDockWidgetPluginGuiAsync("VFXToolKits.Panel."..id,info)
            w.Title=title
            host=w
        end
        windows[id]=w
        -- However a window is opened (bar, ×, shortcut, restore), it shows the current selection.
        w:GetPropertyChangedSignal("Enabled"):Connect(function()
            if w.Enabled and readers[id] then withTargets(readers[id]) end
        end)
        local pane=node(host,"ScrollingFrame",0,0,0,0,bg,0,1)
        pane.Size=UDim2.fromScale(1,1)
        pane.CanvasSize=UDim2.fromOffset(0,height)
        pane.ScrollBarThickness=4
        local note=label(pane,"",height-32,muted,false,13)
        note.TextWrapped=true
        note.Size=UDim2.new(1,-32,0,32)
        note.TextTruncate=Enum.TextTruncate.None
        notes[id]=note
        return pane
    end
    local function open(id)
        windows[id].Enabled=true
        if readers[id] then readers[id]() end
    end
    local function visible(id)
        return windows[id] and windows[id].Enabled
    end
    notifyWindows=function(msg,warning)
        for id,n in pairs(notes) do
            if visible(id) then
                -- "Ready" is shown once, in the panel; tool windows only show results and warnings.
                n.Text=msg=="Ready" and "" or msg
                n.TextColor3=warning and amber or muted
            end
        end
    end
    local function selected()
        local objects=targets()
        if #objects<1 or #objects>200 then
            report(#objects<1 and "Select an effect, or the part or model that holds it." or "Select at most 200 effects.",true)
            return
        end
        return objects
    end
    local function write(edits,title)
        stopPreview()
        local msg,warning=commit(edits,title)
        refresh()
        syncWindows()
        report(msg,warning)
    end
    local function setEnabled(enabled)
        local list=selected()
        if not list then return end
        local edits={}
        for _,o in ipairs(list) do
            if o.Enabled~=enabled then table.insert(edits,{o,"Enabled",enabled}) end
        end
        write(edits,enabled and "Enable effects" or "Disable effects")
    end
    -- One compact bar: play controls, then the floating tools, then code and the main panel.
    local names={"Properties","Emit Code","Resize","Retime","Color","Guide"}
    local items={
        {"Emit",function() emitPreview() end,true},
        {"Stop",function() stopPreview() report("Preview stopped.") end},
        false,
        {"Timing",function() open("Properties") end},
        {"Resize",function() open("Resize") end},
        {"Retime",function() open("Retime") end},
        {"Color",function() open("Color") end},
        false,
        {"Code",function() open("Emit Code") end},
        {"Panel",function() widget.Enabled=not widget.Enabled end},
        {"?",function() windows.Guide.Enabled=not windows.Guide.Enabled end},
        {"Close",function()
            stopPreview()
            for _,name in ipairs(names) do windows[name].Enabled=false end
        end},
    }
    local x=12
    for _,item in ipairs(items) do x=x+(item and math.max(28,math.floor(12+6.5*#item[1]))+4 or 11) end
    local launch=create("Windows","VFX bar",x+8,70)
    launch.ScrollBarThickness=0
    x=12
    for _,item in ipairs(items) do
        if item then
            local w=math.max(28,math.floor(12+6.5*#item[1]))
            local b=button(launch,item[1],8,item[2],x,w,0,0,item[3] and mint or nil,item[3] and bg or nil)
            b.Size=UDim2.fromOffset(w,30)
            b.TextSize=13
            x=x+w+4
        else
            local bar=node(launch,"Frame",x+3,14,1,18,surface)
            bind(bar,"BackgroundColor3",function() return line end)
            x=x+11
        end
    end
    launch.CanvasSize=UDim2.fromOffset(x+8,76)
    -- "Emit" window: play and stop on top, then the timing it plays with.
    local prop=create("Properties","Emit  ·  timing",320,446)
    local amountLabel=label(prop,"Select effects",10,mint,true,16)
    button(prop,"Emit selection",40,function() emitPreview() end,16,-20,0,0.5,mint,bg)
    button(prop,"Stop",40,function() stopPreview() report("Preview stopped.") end,4,-20,0.5,0.5)
    local input={}
    local attrs={"EmitCount","EmitDelay","EmitDuration"}
    local defaults={12,0,0}
    local function read(o,i)
        local val=o:GetAttribute(attrs[i])
        if not finite(tonumber(val)) then return i==3 and not o:IsA("ParticleEmitter") and 0.25 or defaults[i] end
        return tonumber(val)
    end
    for i,name in ipairs({"Burst count","Delay (s)","Duration (s)"}) do
        local y=88+(i-1)*42
        text(node(prop,"TextLabel",16,y,102,32),name,15,ink,true)
        local box=field(prop,attrs[i],y)
        box.Position=UDim2.fromOffset(122,y)
        box.Size=UDim2.new(1,-138,0,32)
        box.Name=attrs[i] input[i]=box
    end
    label(prop,"Duration 0 = one burst of Burst count.",215,muted)
    label(prop,"Above 0 = emits at Rate for that long.",237,muted)
    readers.Properties=function()
        local list=targets()
        local on=0
        for _,o in ipairs(list) do if o.Enabled then on=on+1 end end
        amountLabel.Text=#list==0 and "Select a part or effect to emit"
            or ("%d %s   ·   %d enabled"):format(#list,#list==1 and "effect" or "effects",on)
        for i,b in ipairs(input) do
            local v=list[1] and read(list[1],i)
            for _,o in ipairs(list) do if v~=read(o,i) then v=nil break end end
            b.Text=v and tostring(v) or ""
            b.PlaceholderText=#list>0 and "Mixed" or "–"
        end
    end
    local function enterApplies(box,fn)
        box.FocusLost:Connect(function(enterPressed)
            if not enterPressed then return end
            local ok,err=pcall(fn)
            if not ok then report("Action failed. Check Output for details.",true) warn("VFXToolKits: "..tostring(err)) end
        end)
    end
    local function applyTiming()
        local list=selected()
        if not list then return end
        local edits={}
        for i,b in ipairs(input) do
            if trim(b.Text)~="" then
                local v=tonumber(b.Text)
                if not finite(v) or v<0 or (i==1 and (v<1 or v>100 or v%1~=0)) or (i>1 and v>30) then
                    return report("Count 1–100 whole. Delay and duration 0–30 s.",true)
                end
                for _,o in ipairs(list) do
                    if (i~=1 or o:IsA("ParticleEmitter")) and o:GetAttribute(attrs[i])~=v then
                        table.insert(edits,{o,attrs[i],v,attribute=true})
                    end
                end
            end
        end
        write(edits,"Set effect timing")
    end
    button(prop,"Apply timing",270,applyTiming,16,-20,0,0.5)
    for _,b in ipairs(input) do enterApplies(b,applyTiming) end
    button(prop,"Clear timing",270,function()
        local list=selected()
        if not list then return end
        local edits={}
        for _,o in ipairs(list) do
            for _,key in ipairs(attrs) do
                if o:GetAttribute(key)~=nil then table.insert(edits,{o,key,nil,attribute=true}) end
            end
        end
        write(edits,"Clear effect timing")
    end,4,-20,0.5,0.5)
    label(prop,"Constant emission   /   changes the scene now",316,ink,true)
    button(prop,"Enable",344,function() setEnabled(true) end,16,-20,0,0.5)
    button(prop,"Disable",344,function() setEnabled(false) end,4,-20,0.5,0.5)
    label(prop,"Applies to the selection and everything inside it.",385,muted)
    local generation=0
    local function discard(o)
        if activeCopies[o] then activeCopies[o]=nil o:Destroy() end
    end
    stopPreview=function()
        generation=generation+1
        for o in pairs(activeCopies) do discard(o) end
    end
    local function preview()
        stopPreview()
        local id=generation
        local list=selected()
        if not list then return end
        local total=0
        for _,o in ipairs(list) do
            local duration=read(o,3)
            local count=read(o,1)
            local delay=read(o,2)
            if duration<0 or duration>30 or delay<0 or delay>30 or
                (o:IsA("ParticleEmitter") and (count<1 or count>100 or count%1~=0)) then
                return report("Check count and timing in Properties.",true)
            end
            if o:IsA("ParticleEmitter") then total=total+(duration>0 and o.Rate*duration or count) end
        end
        if total>1000 then return report("Preview limit: 1,000 estimated particles.",true) end
        report("Preview scheduled. Stop clears copies.")
        for _,source in ipairs(list) do
            local delay,duration,count=read(source,2),read(source,3),read(source,1)
            task.delay(delay,function()
                if generation~=id or not source.Parent then return end
                if duration==0 and not source:IsA("ParticleEmitter") then return end
                local copy
                local ok=pcall(function()
                    copy=source:Clone()
                    activeCopies[copy]=true
                    copy:ClearAllChildren()
                    for _,tag in ipairs(copy:GetTags()) do copy:RemoveTag(tag) end
                    copy.Name="VFXToolKits Preview"
                    copy.Archivable=false
                    local burst=copy:IsA("ParticleEmitter") and duration==0
                    copy.Enabled=not burst
                    copy.Parent=source.Parent
                    if burst then copy:Emit(count) end
                    local tail=copy:IsA("ParticleEmitter") and copy.Lifetime.Max or (copy:IsA("Trail") and copy.Lifetime or 0)
                    task.delay(duration,function()
                        if not activeCopies[copy] then return end
                        copy.Enabled=false
                        task.delay(tail+0.1,function() discard(copy) end)
                    end)
                end)
                if not ok then
                    if copy then discard(copy) end
                    report("Preview failed. Check Archivable and parent.",true)
                end
            end)
        end
    end
    emitPreview=preview
    windows.Windows:GetPropertyChangedSignal("Enabled"):Connect(function() if not visible("Windows") then stopPreview() end end)
    local code=create("Emit Code","Emit Code",440,218)
    label(code,"LocalScript   /   VFXRuntime "..versions.VFXRuntime,9,ink,true,16)
    local snippet=field(code,"Select one Workspace effect or group",38)
    snippet.Size=UDim2.new(1,-32,0,93)
    snippet.TextSize=13
    snippet.Font=Enum.Font.Code
    snippet.TextWrapped=true
    snippet.MultiLine=true
    local generated=""
    readers["Emit Code"]=function()
        local roots=Selection:Get()
        local path=#roots==1 and pathTo(roots[1])
        generated=""
        if path and #targets()>0 then
            generated='local VFX = require(game.ReplicatedStorage:WaitForChild("VFXRuntime"))\nVFX.emit({'..table.concat(path,", ")..'})'
        end
        snippet.Text=generated
        local state=moduleState("VFXRuntime")
        notes["Emit Code"].Text=state=="outdated" and "Upgrade VFXRuntime via Module setup."
            or (state~="ready" and "Install VFXRuntime via Module setup.")
            or (generated~="" and "Uses timing from Properties." or "Select one unique Workspace path.")
    end
    button(code,"Select all",143,function()
        readers["Emit Code"]()
        if generated=="" then return report("Select one effect or model in Workspace.",true) end
        snippet:CaptureFocus()
        snippet.CursorPosition=#generated+1
        snippet.SelectionStart=1
        report("Copy with Ctrl+C or Cmd+C.")
    end,16,-20,0,0.5,mint,bg)
    button(code,"Module setup",143,function() widget.Enabled=true show(7) end,4,-20,0.5,0.5)
    for _,id in ipairs({"Resize","Retime"}) do
        local size=id=="Resize"
        local pane=create(id,id,248,213)
        label(pane,size and "Size and widths" or "Lifetime, delay and duration",8,ink,true,15)
        local factor=field(pane,"Factor",82)
        factor.Text="1"
        columns(pane,{{"0.5"},{"1"},{"2"}},40,3,function(item) factor.Text=item[1] end)

        local slider=node(pane,"TextButton",16,111,-32,20,nil,0,1)
        slider.Text=""
        local track=node(slider,"Frame",0,8,0,4,surface,0,1)
        bind(track,"BackgroundColor3",function() return line end)
        round(track,2)
        local fill=node(slider,"Frame",0,8,0,4,mint,0,0.5)
        local thumb=node(slider,"Frame",-6,4,12,12,mint,0.5,0)
        round(thumb,6)
        local function move()
            local f=tonumber(factor.Text)
            if not finite(f) or f<=0 then return end
            local position=math.max(0,math.min(1,0.5+math.log(f)/math.log(16)))
            thumb.Position=UDim2.new(position,-6,0,4)
            fill.Size=UDim2.new(position,0,0,4)
        end
        local function drag(x)
            local p=math.max(0,math.min(1,(x-slider.AbsolutePosition.X)/math.max(1,slider.AbsoluteSize.X)))
            factor.Text=("%.2f"):format(16^(p-0.5))
        end
        factor:GetPropertyChangedSignal("Text"):Connect(move)
        local dragging=false
        slider.MouseButton1Down:Connect(function(x) dragging=true drag(x) end)
        slider.MouseMoved:Connect(function(x) if dragging then drag(x) end end)
        slider.MouseButton1Up:Connect(function() dragging=false end)
        slider.MouseLeave:Connect(function() dragging=false end)
        local function scaleNow()
            local f=tonumber(factor.Text)
            if not finite(f) or f<0.01 or f>10 then return report("Factor must be 0.01–10.",true) end
            local list=selected()
            if not list then return end
            local edits={}
            local function add(o,key,v,isAttr)
                if isAttr and v>30 then error("Timing exceeds 30 seconds") end
                if isAttr or o[key]~=v then table.insert(edits,{o,key,v,attribute=isAttr}) end
            end
            local ok=pcall(function()
                for _,o in ipairs(list) do
                    if size then
                        if o:IsA("ParticleEmitter") then add(o,"Size",rescale(o.Size,"Size",f))
                        elseif o:IsA("Beam") then add(o,"Width0",o.Width0*f) add(o,"Width1",o.Width1*f)
                        elseif o:IsA("Trail") then add(o,"WidthScale",rescale(o.WidthScale,"Size",f))
                        elseif o:IsA("Light") then add(o,"Range",o.Range*f) end
                    else
                        if o:IsA("ParticleEmitter") then add(o,"Lifetime",rescale(o.Lifetime,"Lifetime",f))
                        elseif o:IsA("Trail") then add(o,"Lifetime",o.Lifetime*f) end
                        for i=2,3 do
                            local old=read(o,i)
                            if old>0 and f~=1 then add(o,attrs[i],old*f,true) end
                        end
                    end
                end
            end)
            if not ok then return report("Check lifetime or timing limits.",true) end
            write(edits,id.." effects")
        end
        button(pane,id.." now",137,scaleNow,16,-104,0,1,mint,bg)
        enterApplies(factor,scaleNow)
        button(pane,"Reset",137,function() factor.Text="1" end,-80,64,1,0)
    end
    local color=create("Color","Color",250,282)
    label(color,"Flat color   /   replaces gradients",8,ink,true)
    local hex=field(color,"#RRGGBB",41)
    hex.Text="#FF9763"
    local chip=node(color,"Frame",16,82,-32,25,rgb(255,151,99),0,1)
    round(chip,7)
    local channels={255,151,99}
    local handles={}
    local function recolor(c)
        chip.BackgroundColor3=c
        channels={math.floor(c.R*255+0.5),math.floor(c.G*255+0.5),math.floor(c.B*255+0.5)}
        for i,h in ipairs(handles) do
            h.Position=UDim2.new(channels[i]/255,-5,0,5)
        end
    end
    for index,component in ipairs({"R","G","B"}) do
        local y=115+(index-1)*29
        text(node(color,"TextLabel",16,y,20,22),component,14,muted,true)
        local pad=node(color,"TextButton",42,y,-64,22,nil,0,1)
        pad.Text=""
        local rail=node(pad,"Frame",0,6,0,10,white,0,1)
        round(rail,5)
        shade(rail,{rgb(24,24,30),({rgb(255,65,74),rgb(51,247,144),rgb(65,153,255)})[index]},0)
        local handle=node(pad,"Frame",-5,5,10,12,white,channels[index]/255,0)
        round(handle,5)
        handles[index]=handle
        local down=false
        local function adjust(x)
            channels[index]=math.floor(0.5+255*math.clamp((x-pad.AbsolutePosition.X)/math.max(1,pad.AbsoluteSize.X),0,1))
            hex.Text=("#%02X%02X%02X"):format(table.unpack(channels))
        end
        pad.MouseButton1Down:Connect(function(x) down=true adjust(x) end)
        pad.MouseMoved:Connect(function(x) if down then adjust(x) end end)
        pad.MouseButton1Up:Connect(function() down=false end)
        pad.MouseLeave:Connect(function() down=false end)
    end
    hex:GetPropertyChangedSignal("Text"):Connect(function()
        local c=parseValue("Color3",hex.Text)
        if c then recolor(c) end
    end)
    do
        local function applyColor()
            local c=parseValue("Color3",hex.Text)
            if not c then return report("Enter a color such as #FF9763.",true) end
            local list=selected()
            if not list then return end
            local edits={}
            for _,o in ipairs(list) do table.insert(edits,{o,"Color",o:IsA("Light") and c or ColorSequence.new(c)}) end
            write(edits,"Color effects")
        end
        button(color,"Apply color",207,applyColor,16,-32,0,1,mint,bg)
        enterApplies(hex,applyColor)
    end
    -- "How it works" card: the whole workflow in four lines, shown once on first open.
    local guide=create("Guide","How it works",330,206)
    for i,line in ipairs({
        {"1   Select","an effect, or the part or model that holds it."},
        {"2   Emit","plays a preview copy here.  Stop clears it."},
        {"3   Tune","with Timing, Resize, Retime and Color. Enter applies, Ctrl+Z undoes."},
        {"4   Code","gives the line that plays it in your game."},
    }) do
        local y=10+(i-1)*42
        text(node(guide,"TextLabel",16,y,74,20),line[1],15,mint,true)
        local body=label(guide,line[2],y,ink,false,14)
        body.Position=UDim2.fromOffset(92,y)
        body.Size=UDim2.new(1,-104,0,38)
        body.TextWrapped=true
        body.TextTruncate=Enum.TextTruncate.None
        body.TextYAlignment=Enum.TextYAlignment.Top
    end
    overlay.bar=function(on)
        windows.Windows.Enabled=on
        if not on then for _,name in ipairs(names) do windows[name].Enabled=false end end
        local seen
        pcall(function() seen=plugin:GetSetting("VFXToolKits.SeenGuide") end)
        if on and not seen then
            windows.Guide.Enabled=true
            pcall(function() plugin:SetSetting("VFXToolKits.SeenGuide",true) end)
        end
    end
    anyWindow=function()
        for id in pairs(readers) do if visible(id) then return true end end
        return false
    end
    -- Readers share one descendant scan per update instead of one each.
    syncWindows=function()
        if not anyWindow() then return end
        withTargets(function()
            for id,fn in pairs(readers) do if visible(id) then fn() end end
        end)
    end
    button(root,"Quick bar",10,function() overlay.bar(not windows.Windows.Enabled) end,-159,77,1,0,surface,mint)
    syncWindows()
end


-- Stale reviews are always cleared. Scans only run for visible tools, once per frame.
local queuedUpdate,queuedFull=false,false
local function update(full)
    queuedFull=queuedFull or full
    if queuedUpdate then return end
    queuedUpdate=true
    defer(function()
        local wasFull=queuedFull
        queuedUpdate,queuedFull=false,false
        syncWindows()
        if not widget.Enabled then return end
        if wasFull then refreshRock() updateModuleStatus() end
        refresh()
        autoCode()
    end)
end
local selectionChanged = Selection.SelectionChanged:Connect(function()
    stopPreview()
    resetLab()
    invalidateCode()
    clearAudit()
    clearScan()
    report("Ready")
    update(false)
end)
local function historyChanged()
    stopPreview() clearAudit() invalidateCode() resetLab() clearScan()
    update(true)
end
local undo = ChangeHistoryService.OnUndo:Connect(historyChanged)
local redo = ChangeHistoryService.OnRedo:Connect(historyChanged)
plugin.Unloading:Connect(function()
    stopPreview()
    selectionChanged:Disconnect()
    undo:Disconnect()
    redo:Disconnect()
    for _,gui in ipairs(overlay) do pcall(function() gui:Destroy() end) end
end)
widget:GetPropertyChangedSignal("Enabled"):Connect(function()
    toolbarButton:SetActive(widget.Enabled)
    if widget.Enabled then refresh() updateModuleStatus() refreshRock() end
end)
-- In the viewport, the toolbar button shows or hides the panel and the quick bar together.
local function toggleWidget()
    local on = not widget.Enabled
    widget.Enabled = on
    if overlay.core then overlay.bar(on) end
end
local function emitSelected()
    local ok,err=pcall(emitPreview)
    if not ok then report("Action failed. Check Output for details.",true) warn("VFXToolKits: "..tostring(err)) end
end
local function stopAll() stopPreview() report("Preview stopped.") end
toolbarButton.Click:Connect(toggleWidget)
emitButton.Click:Connect(emitSelected)
stopButton.Click:Connect(stopAll)
-- Rebindable shortcuts: File > Advanced > Customize Shortcuts, search "VFXToolKits".
pcall(function()
    for _,a in ipairs({
        {"VFXToolKits.EmitSelected","VFXToolKits: Emit selected","Preview the selected effects with their timing",emitSelected},
        {"VFXToolKits.StopPreview","VFXToolKits: Stop preview","Stop and clear every preview copy",stopAll},
        {"VFXToolKits.TogglePanel","VFXToolKits: Toggle panel","Open or close the VFXToolKits dock",toggleWidget},
    }) do
        local action=plugin:CreatePluginAction(a[1],a[2],a[3],"",true)
        action.Triggered:Connect(a[4])
    end
end)
-- The overlay reopens if it was open when Studio last closed, as the old dock did.
if overlay.core then
    local wasOpen
    pcall(function() wasOpen=plugin:GetSetting("VFXToolKits.PanelOpen") end)
    widget:GetPropertyChangedSignal("Enabled"):Connect(function()
        pcall(function() plugin:SetSetting("VFXToolKits.PanelOpen",widget.Enabled) end)
    end)
    if wasOpen==true then toggleWidget() end
end
toolbarButton:SetActive(widget.Enabled)
local savedTab=nil
pcall(function() savedTab=tonumber(plugin:GetSetting(tabKey)) end)
show((savedTab and savedTab%1==0 and pages[savedTab]) and savedTab or 1)
draw()
refresh()
report("Ready")
