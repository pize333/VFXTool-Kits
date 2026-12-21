-- Run once in the Studio Command Bar in a blank place in Edit mode.
-- Only adds one named model. Select that model and press F to frame it.
local model = Instance.new("Model")
model.Name = "VFXToolKits Demo"
local emitters = {}
for i, color in ipairs({Color3.fromRGB(93,226,189),Color3.fromRGB(255,162,69),Color3.fromRGB(133,150,255)}) do
    local function ball(name,diameter,y,material,tint)
        local part = Instance.new("Part")
        part.Name = name
        part.Shape = Enum.PartType.Ball
        part.Anchored = true
        part.CanCollide = false
        part.Size = Vector3.new(diameter,diameter,diameter)
        part.Position = Vector3.new(7*(i-2),y,0)
        part.Material = material
        part.Color = tint
        part.Parent = model
        return part
    end
    local core = ball("Core "..i,1.2,4,Enum.Material.Neon,color)
    local shell = ball("Shell "..i,2.5,4,Enum.Material.Glass,color)
    shell.Transparency = 0.72
    local light = Instance.new("PointLight")
    light.Color,light.Range,light.Brightness = color,8,2
    light.Parent = core
    local anchor = Instance.new("Attachment")
    anchor.Parent = core
    local emitter = Instance.new("ParticleEmitter")
    emitter.Name = "Sparks "..i
    emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
    emitter.Color = ColorSequence.new(Color3.new(1,1,1),color)
    emitter.LightEmission = 1
    emitter.Size = NumberSequence.new({
        NumberSequenceKeypoint.new(0,0.1),
        NumberSequenceKeypoint.new(0.2,0.6,0.12),
        NumberSequenceKeypoint.new(1,0)
    })
    emitter.SpreadAngle = Vector2.new(180,180)
    emitter.Speed = NumberRange.new(1.5,3)
    emitter.Lifetime = NumberRange.new(0.6,1.1)
    emitter.Rate = 36
    emitter.Parent = anchor
    table.insert(emitters,emitter)
end
model.Parent = workspace
game:GetService("Selection"):Set(emitters)
