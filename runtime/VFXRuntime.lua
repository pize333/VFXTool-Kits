-- VFXRuntime 0.8.0 | PizeVFX | MIT
-- VFX.emit(target, options)          play an effect already in Workspace
-- VFX.spawn(template, where, options) clone a template, play it there, clean up
-- VFX.stop(target)                    cancel pending timing and switch flashes off
-- target: an Instance, a list of names from Workspace, or a "Folder/Effect" path.
local VFX = {}
local flashes = setmetatable({}, {__mode="k"})
local stops = setmetatable({}, {__mode="k"})

local function bounded(value, fallback, low, high)
    if type(value)~="number" or value~=value then return fallback end
    return math.max(low,math.min(high,value))
end

local function resolve(target)
    if typeof(target)=="Instance" then return target end
    if type(target)=="string" then
        local names={}
        for name in target:gmatch("[^/]+") do table.insert(names,name) end
        target=names
    end
    if type(target)~="table" or #target==0 then return nil end
    local current=workspace
    for _,name in ipairs(target) do
        if type(name)~="string" then return nil end
        current=current:WaitForChild(name,10)
        if not current then return nil end
    end
    return current
end

local function pulse(item,seconds)
    if item.Enabled and not flashes[item] then return end
    local ticket={}
    flashes[item]=ticket
    item.Enabled=true
    task.delay(seconds,function()
        if flashes[item]~=ticket then return end
        flashes[item]=nil
        if item.Parent then item.Enabled=false end
    end)
end

local function isEffect(item)
    return item:IsA("ParticleEmitter") or item:IsA("Beam") or item:IsA("Trail") or item:IsA("Light")
end

function VFX.emit(target,options)
    options=options or {}
    local root=resolve(target)
    if not root or not root:IsDescendantOf(workspace) then
        warn("VFXRuntime: check the Workspace path")
        return false
    end
    local count=math.floor(bounded(options.count,12,1,100))
    local delaySec=bounded(options.delay,0,0,30)
    local flashSec=bounded(options.flash,0.25,0.01,10)
    local epoch=stops[root]
    local function live()
        return stops[root]==epoch and root:IsDescendantOf(workspace)
    end
    task.delay(delaySec,function()
        if not live() then return end
        local items=root:GetDescendants()
        table.insert(items,1,root)
        local remaining,fx=1000,0
        for _,item in ipairs(items) do
            if fx>=200 then break end
            local particle=item:IsA("ParticleEmitter")
            if particle or isEffect(item) then
                local duration=bounded(item:GetAttribute("EmitDuration"),particle and 0 or flashSec,0,30)
                local delay=bounded(item:GetAttribute("EmitDelay"),0,0,30)
                local n=math.floor(bounded(item:GetAttribute("EmitCount"),count,1,100))
                local burst=particle and duration==0
                if not burst or remaining>=n then
                    if burst then remaining=remaining-n end
                    fx=fx+1
                    local function fire()
                        if not item.Parent or not live() then return end
                        if item~=root and not item:IsDescendantOf(root) then return end
                        if burst then item:Emit(n)
                        elseif duration>0 then pulse(item,duration) end
                    end
                    if delay>0 then task.delay(delay,fire) else fire() end
                end
            end
        end
    end)
    return true
end

-- Cancels timing that has not fired yet and turns off flashes started by emit.
function VFX.stop(target)
    local root=resolve(target)
    if not root then return false end
    stops[root]=(stops[root] or 0)+1
    local items=root:GetDescendants()
    table.insert(items,1,root)
    for _,item in ipairs(items) do
        if flashes[item] then
            flashes[item]=nil
            item.Enabled=false
        end
    end
    return true
end

-- Longest time any part of the effect stays visible, used for automatic cleanup.
local function span(root,options)
    local longest=bounded(options.delay,0,0,30)
    local items=root:GetDescendants()
    table.insert(items,1,root)
    for _,item in ipairs(items) do
        if isEffect(item) then
            local particle=item:IsA("ParticleEmitter")
            local tail=particle and item.Lifetime.Max or (item:IsA("Trail") and item.Lifetime or 0)
            local duration=bounded(item:GetAttribute("EmitDuration"),particle and 0 or bounded(options.flash,0.25,0.01,10),0,30)
            local delay=bounded(item:GetAttribute("EmitDelay"),0,0,30)
            longest=math.max(longest,bounded(options.delay,0,0,30)+delay+duration+tail)
        end
    end
    return longest
end

local function frame(where)
    local kind=typeof(where)
    if kind=="CFrame" then return where end
    if kind=="Vector3" then return CFrame.new(where) end
    if kind=="Instance" then
        if where:IsA("Attachment") then return where.WorldCFrame end
        if where:IsA("BasePart") then return where.CFrame end
        if where:IsA("Model") then
            local rootPart=where:FindFirstChild("HumanoidRootPart")
            return rootPart and rootPart.CFrame or where:GetPivot()
        end
    end
    return nil
end

-- template: a Model, a BasePart, or a Folder of emitters, beams, lights and attachments.
-- Templates that contain parts should be a Model so the whole group moves together.
-- options: count, delay, flash, parent (default Workspace), keep (skip cleanup),
-- lifetime (seconds before cleanup, default: computed from the effect).
function VFX.spawn(template,where,options)
    options=options or {}
    if typeof(template)~="Instance" then template=resolve(template) end
    local cf=frame(where)
    if not template or not cf then
        warn("VFXRuntime: spawn needs a template Instance and a CFrame, Vector3, part or character")
        return nil
    end
    local copy=template:Clone()
    if not copy then warn("VFXRuntime: set Archivable on the template") return nil end
    local host=copy
    if copy:IsA("Model") then
        copy:PivotTo(cf)
    elseif copy:IsA("BasePart") then
        copy.CFrame=cf
    else
        host=Instance.new("Part")
        host.Name=copy.Name
        host.Transparency=1
        host.Size=Vector3.new(1,1,1)
        host.CFrame=cf
        copy.Parent=host
        -- Emitters, beams and lights only render under a part or attachment.
        local loose=copy:GetDescendants()
        table.insert(loose,1,copy)
        for _,item in ipairs(loose) do
            local parent=item.Parent
            if parent and item:IsA("Attachment") and not parent:IsA("BasePart") then
                item.Parent=host
            elseif parent and isEffect(item) and not (parent:IsA("BasePart") or parent:IsA("Attachment")) then
                item.Parent=host
            end
        end
    end
    local parts=host:GetDescendants()
    table.insert(parts,host)
    for _,part in ipairs(parts) do
        if part:IsA("BasePart") then
            part.Anchored=true
            part.CanCollide=false
            part.CanQuery=false
            part.CanTouch=false
        end
    end
    host.Parent=options.parent or workspace
    VFX.emit(host,options)
    if not options.keep then
        local seconds=bounded(options.lifetime,span(host,options)+0.5,0.1,120)
        task.delay(seconds,function()
            if host.Parent then host:Destroy() end
        end)
    end
    return host
end

return VFX
