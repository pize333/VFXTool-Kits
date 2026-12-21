-- VFXToolKits 0.2.0 | PizeVFX | MIT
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
local bg, surface, line = rgb(27,29,33), rgb(40,43,49), rgb(60,64,72)
local ink, muted, mint, amber = rgb(239,242,245), rgb(171,179,190), rgb(113,226,193), rgb(255,186,117)
local function node(parent, kind, x, y, w, h, color, scale, fraction)
    local obj = Instance.new(kind)
    obj.BorderSizePixel = 0
    obj.Position = UDim2.new(scale or 0, x, 0, y)
    obj.Size = UDim2.new(fraction or 0, w, 0, h)
    obj.BackgroundColor3 = color or bg
    obj.BackgroundTransparency = color and 0 or 1
    obj.Parent = parent
    return obj
end

local function text(obj, str, size, color, bold, align)
    obj.Text = str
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
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0,4)
    corner.Parent = obj
    return text(obj,str,15,color,true,Enum.TextXAlignment.Center)
end

local function button(parent, str, y, fn, x,w,scale,fraction,fill,color)
    local b = control(parent,"TextButton",str,x or 16,y,w or -32,scale or 0,fraction or 1,fill,color)
    b.Activated:Connect(fn)
    return b
end

local function field(parent, hint, y)
    local box = control(parent,"TextBox","",16,y,-32,0,1,rgb(18,20,23),ink)
    box.TextXAlignment = Enum.TextXAlignment.Left
    box.Font = Enum.Font.SourceSans
    box.ClearTextOnFocus = false
    box.PlaceholderText = hint
    box.PlaceholderColor3 = muted
    local padding = Instance.new("UIPadding")
    padding.PaddingLeft = UDim.new(0,10)
    padding.PaddingRight = UDim.new(0,10)
    padding.Parent = box
    box.Focused:Connect(function() box.BackgroundColor3 = rgb(22,47,44) end)
    box.FocusLost:Connect(function() box.BackgroundColor3 = rgb(18,20,23) end)
    return box
end

local root = node(widget,"Frame",0,0,0,0,bg,0,1)
root.Size = UDim2.fromScale(1,1)
for i, offset in ipairs({10,3,13}) do
    node(root,"Frame",16,14+i*6,21,2,mint)
    node(root,"Frame",16+offset,12+i*6,4,6,mint)
end
text(node(root,"TextLabel",47,10,-150,30,nil,0,1),"VFXToolKits",20,ink,true)
text(node(root,"TextLabel",-102,10,86,30,nil,1,0),"PizeVFX",14,muted,true,Enum.TextXAlignment.Right)
local summary = label(root,"",48,mint,true,15)
node(root,"Frame",0,116,0,1,line,0,1)
local status = label(root,"",0,muted,false,14)
status.Position = UDim2.new(0,16,1,-42)
status.Size = UDim2.new(1,-32,0,40)
status.TextWrapped = true
status.TextTruncate = Enum.TextTruncate.None
local divider = node(root,"Frame",0,0,0,1,line,0,1)
divider.Position = UDim2.new(0,0,1,-44)
local function report(message, warning)
    status.Text = message
    status.TextColor3 = warning and amber or muted
end

local pages, tabs = {}, {}
local function show(index)
    for i, page in ipairs(pages) do
        page.Visible = i == index
        tabs[i].TextColor3 = i == index and mint or muted
        tabs[i].BackgroundTransparency = i == index and 0 or 1
    end
end
for i, name in ipairs({"Edit","VFX","Presets","Tune"}) do
    tabs[i] = button(root,name,77, function() show(i) end,10-(i-1)*4,-8,(i-1)/4,1/4)
    local page = node(root,"ScrollingFrame",0,117,0,0,bg,0,1)
    page.Size = UDim2.new(1,0,1,-161)
    page.ScrollBarThickness = 4
    page.ScrollBarImageColor3 = muted
    page.CanvasSize = UDim2.fromOffset(0,412)
    pages[i] = page
end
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
            err = "Replaces all sequence keys with a flat value."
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
node(tune,"Frame",16,297,-32,1,line,0,1)
label(tune,"Burst preview",312,ink,true,18)
label(tune,"12 particles per emitter, up to 50 emitters.",335,muted)
button(tune,"Emit once",370,function()
    local targets = emitters()
    if #targets == 0 or #targets > 50 then return report("Preview requires 1–50 emitters.",true) end
    local count = 0
    for _, obj in ipairs(targets) do
        if pcall(function() obj:Emit(12) end) then count = count+1 end
    end
    report(("Emit requested on %d of %d emitters."):format(count,#targets),count<#targets)
end,16,-32,0,1,mint,bg)

local selectionChanged = Selection.SelectionChanged:Connect(function()
    report("Ready")
    refresh()
end)
local undo = ChangeHistoryService.OnUndo:Connect(refresh)
local redo = ChangeHistoryService.OnRedo:Connect(refresh)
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
