-- VFXToolKits 0.4.0 | PizeVFX | MIT
assert(plugin, "VFXToolKits must run as a Roblox Studio plugin")

local Selection = game:GetService("Selection")
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local HttpService = game:GetService("HttpService")

local toolbar = plugin:CreateToolbar("VFXToolKits")
local toolbarButton = toolbar:CreateButton(
    "VFXToolKits",
    "Open VFXToolKits",
    "",
    "VFXToolKits"
)
toolbarButton.ClickableWhenViewportHidden = true

local widgetInfo = DockWidgetPluginGuiInfo.new(
    Enum.InitialDockState.Right,
    false,
    false,
    390,
    620,
    320,
    420
)

local widget = plugin:CreateDockWidgetPluginGuiAsync(
    "VFXToolKits.Main",
    widgetInfo
)
widget.Title = "VFXToolKits"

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
        local wrote = pcall(function() item[1][item[2]] = item[3] end)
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
local rgb = Color3.fromRGB
local bg, surface, line = rgb(25,43,37), rgb(105,131,119), rgb(113,139,126)
local ink, muted, mint, amber = rgb(250,255,252), rgb(219,232,224), rgb(182,247,210), rgb(255,217,164)
local accents = {mint, rgb(141,196,255),rgb(206,178,255),rgb(255,176,123),rgb(255,158,194)}
local names = {"Mint","Sky","Lilac","Copper","Rose"}
local okAccent, savedAccent = pcall(function() return plugin:GetSetting("VFXToolKits.Accent") end)
local accent = okAccent and type(savedAccent)=="number" and accents[savedAccent] and savedAccent or 1
mint = accents[accent]
local themed = setmetatable({},{__mode="k"})
local function node(parent, kind, x, y, w, h, color, scale, fraction)
    local obj = Instance.new(kind)
    obj.BorderSizePixel = 0
    obj.Position = UDim2.new(scale or 0, x, 0, y)
    obj.Size = UDim2.new(fraction or 0, w, 0, h)
    if color==mint then themed[obj]="BackgroundColor3" end
    obj.BackgroundColor3 = color or bg
    obj.BackgroundTransparency = color and 0 or 1
    obj.Parent = parent
    return obj
end

-- Native glass surfaces: opaque backdrop, translucent cards, directional rim.
local white=rgb(255,255,255)
local function shade(parent,colors,angle)
    local gradient=Instance.new("UIGradient")
    local keys={}
    for i,c in ipairs(colors) do
        keys[i]=ColorSequenceKeypoint.new((i-1)/(#colors-1),c)
    end
    gradient.Color=ColorSequence.new(keys)
    gradient.Rotation=angle
    gradient.Parent=parent
end
local function round(obj,radius)
    local corner=Instance.new("UICorner")
    corner.CornerRadius=UDim.new(0,radius)
    corner.Parent=obj
end
local function glass(obj,radius,opacity)
    round(obj,radius)
    obj.BackgroundTransparency=1-opacity
    local rim=Instance.new("UIStroke")
    rim.ApplyStrokeMode=Enum.ApplyStrokeMode.Border
    rim.Thickness=1
    rim.Color=white
    rim.Transparency=0.34
    shade(rim,{white,rgb(125,155,136),rgb(58,79,68),rgb(149,177,160)},62)
    rim.Parent=obj
end
local function panel(parent,x,y,w,h)
    local card=node(parent,"Frame",x,y,w,h,rgb(110,132,122),0,1)
    glass(card,16,0.70)
    shade(card,{rgb(255,255,255),rgb(154,170,161),rgb(128,145,138),rgb(109,126,117),rgb(175,189,182)},38)
    return card
end
local function text(obj, str, size, color, bold, align)
    obj.Text = str
    if color==mint then themed[obj]="TextColor3" end
    obj.TextColor3 = color or ink
    obj.TextSize = size or 14
    obj.Font = bold and Enum.Font.SourceSansBold or Enum.Font.SourceSans
    obj.TextXAlignment = align or Enum.TextXAlignment.Left
    obj.TextTruncate = Enum.TextTruncate.AtEnd
    return obj
end

local function label(parent, str, y, color, bold, size)
    return text(node(parent, "TextLabel", 16,y,-32,22,nil,0,1),str,size,color,bold)
end

local function control(parent, kind, str, x,y,w,scale,fraction,fill,color)
    local obj = node(parent,kind,x,y,w,32,fill or surface,scale,fraction)
    glass(obj,11,fill==mint and 0.98 or (kind=="TextBox" and 0.72 or 0.48))
    if kind=="TextButton" then
        shade(obj,{white,rgb(225,239,233),rgb(205,220,212)},72)
    end
    return text(obj,str,15,color,true,Enum.TextXAlignment.Center)
end

local function button(parent, str, y, fn, x,w,scale,fraction,fill,color)
    local b = control(parent,"TextButton",str,x or 16,y,w or -32,scale or 0,fraction or 1,fill,color)
    b.Activated:Connect(fn)
    return b
end

local function field(parent, hint, y)
    local box = control(parent,"TextBox","",16,y,-32,0,1,rgb(27,47,40),ink)
    box.TextXAlignment = Enum.TextXAlignment.Left
    box.Font = Enum.Font.SourceSans
    box.ClearTextOnFocus = false
    box.PlaceholderText = hint
    box.PlaceholderColor3 = muted
    local padding = Instance.new("UIPadding")
    padding.PaddingLeft = UDim.new(0,10)
    padding.PaddingRight = UDim.new(0,10)
    padding.Parent = box
    box.Focused:Connect(function() box.BackgroundColor3 = rgb(39,71,57) end)
    box.FocusLost:Connect(function() box.BackgroundColor3 = rgb(27,47,40) end)
    return box
end

local root = node(widget,"Frame",0,0,0,0,bg,0,1)
root.Size = UDim2.fromScale(1,1)
root.BackgroundColor3=white
shade(root,{rgb(91,113,96),rgb(208,222,202),rgb(57,80,68),rgb(33,51,46),
    rgb(47,68,57),rgb(183,204,172)},52)
panel(root,7,6,-14,64)
local nav=panel(root,7,76,-14,36)
local footer=panel(root,7,0,-14,36)
footer.Position=UDim2.new(0,7,1,-40)
for i, offset in ipairs({10,3,13}) do
    node(root,"Frame",16,14+i*6,21,2,mint)
    node(root,"Frame",16+offset,12+i*6,4,6,mint)
end
text(node(root,"TextLabel",47,10,-150,30,nil,0,1),"VFXToolKits",20,ink,true)
local summary = label(root,"",40,mint,true,14)

local status = label(root,"",0,muted,false,14)
status.Position = UDim2.new(0,16,1,-42)
status.Size = UDim2.new(1,-32,0,40)
status.TextWrapped = true
status.TextTruncate = Enum.TextTruncate.None

local function report(message, warning)
    status.Text = message
    status.TextColor3 = warning and amber or muted
end

local pages, tabs = {}, {}
local sections={
    {{4,241},{250,157}},{{4,399},{409,143}},{{4,147}},
    {{4,286},{303,120},{430,122},{565,204}},
    {{4,224},{239,281},{526,101}},{{4,337},{345,193},{553,103}},
}
local function layout()
    local wide=root.AbsoluteSize.X>=520
    nav.Position=UDim2.fromOffset(7,76)
    nav.Size=wide and UDim2.fromOffset(102,292) or UDim2.new(1,-14,0,36)
    for i,page in ipairs(pages) do
        local tab=tabs[i]
        tab.Position=wide and UDim2.fromOffset(14,84+(i-1)*47)
            or UDim2.new((i-1)/6,11-(i-1)*3,0,79)
        tab.Size=wide and UDim2.fromOffset(88,41) or UDim2.new(1/6,-7,0,30)
        page.Position=wide and UDim2.fromOffset(112,72) or UDim2.fromOffset(0,112)
        page.Size=wide and UDim2.new(1,-112,1,-116) or UDim2.new(1,0,1,-156)
    end
end
local function show(index)
    for i, page in ipairs(pages) do
        page.Visible = i == index
        tabs[i].TextColor3 = i == index and mint or muted
        tabs[i].BackgroundTransparency = i == index and 0.67 or 1
        tabs[i].UIStroke.Enabled = i==index
    end
end
for i, name in ipairs({"Edit","VFX","Presets","Tune","Style","Lab"}) do
    tabs[i] = button(root,name,77, function() show(i) end,4-(i-1),-3,(i-1)/6,1/6)
    tabs[i].TextSize = 14
    tabs[i].BackgroundColor3=rgb(183,221,197)
    local page = node(root,"ScrollingFrame",0,117,0,0,bg,0,1)
    page.BackgroundTransparency=1
    for _,bounds in ipairs(sections[i]) do panel(page,7,bounds[1],-14,bounds[2]) end
    page.ScrollBarThickness = 4
    page.ScrollBarImageColor3 = muted
    page.CanvasSize = UDim2.fromOffset(0,412)
    pages[i] = page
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
    hint.Text = err or "Studio checks write permissions on apply."
    hint.TextColor3 = err and amber or muted
end

button(edit,"Apply changes",204,function()
    local objects = Selection:Get()
    local key = trim(property.Text)
    local edits, err = plan(objects,key,value.Text)
    if #objects == 0 then return report("Select objects first.",true) end
    if #edits == 0 and err then return report(err,true) end
    report(commit(edits,"Edit "..key))
    refresh()
end,16,-32,0,1,mint,bg)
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
        if obj:IsA("ParticleEmitter") and not seen[obj] then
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
plot:GetPropertyChangedSignal("AbsoluteSize"):Connect(graph)
curve:GetPropertyChangedSignal("Text"):Connect(graph)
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
            if seen[obj] or not obj:IsA(kind) then return end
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

local themeButton
themeButton = button(root,names[accent],9,function()
    accent = accent%#accents+1
    mint = accents[accent]
    for obj, key in pairs(themed) do
        if obj.Parent and not (obj.Parent==strip) then obj[key]=mint end
    end
    for i, page in ipairs(pages) do
        tabs[i].TextColor3 = page.Visible and mint or muted
    end
    themeButton.Text = names[accent]
    local ok = pcall(function() plugin:SetSetting("VFXToolKits.Accent",accent) end)
    report(ok and "Interface accent: "..names[accent] or "Accent changed for this session only.",not ok)
end,-90,74,1,0,surface,mint)
local selectionChanged = Selection.SelectionChanged:Connect(function()
    resetLab()
    clearScan()
    report("Ready")
    refresh()
end)
local function historyChanged() resetLab() clearScan() refresh() end
local undo = ChangeHistoryService.OnUndo:Connect(historyChanged)
local redo = ChangeHistoryService.OnRedo:Connect(historyChanged)
plugin.Unloading:Connect(function()
    selectionChanged:Disconnect()
    undo:Disconnect()
    redo:Disconnect()
end)
widget:GetPropertyChangedSignal("Enabled"):Connect(function()
    toolbarButton:SetActive(widget.Enabled)
    if widget.Enabled then refresh() end
end)
toolbarButton.Click:Connect(function() widget.Enabled = not widget.Enabled end)
toolbarButton:SetActive(widget.Enabled)
show(1)
draw()
refresh()
report("Ready")
