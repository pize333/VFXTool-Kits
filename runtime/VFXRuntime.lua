-- VFXRuntime 0.7.0 | PizeVFX | MIT
-- Call VFX.emit(instance) or pass a list of names relative to Workspace.
local VFX = {}
local flashes = setmetatable({}, {__mode="k"})

local function bounded(value, fallback, low, high)
    if type(value)~="number" or value~=value then return fallback end
    return math.max(low,math.min(high,value))
end

local function resolve(target)
    if typeof(target)=="Instance" then return target end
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
    task.delay(delaySec,function()
        if not root:IsDescendantOf(workspace) then return end
        local items=root:GetDescendants()
        table.insert(items,1,root)
        local remaining,fx=1000,0
        for _,item in ipairs(items) do
            if fx>=200 then break end
            local particle=item:IsA("ParticleEmitter")
            if particle or item:IsA("Beam") or item:IsA("Trail") or item:IsA("Light") then
                local duration=bounded(item:GetAttribute("EmitDuration"),particle and 0 or flashSec,0,30)
                local delay=bounded(item:GetAttribute("EmitDelay"),0,0,30)
                local n=math.floor(bounded(item:GetAttribute("EmitCount"),count,1,100))
                local burst=particle and duration==0
                if not burst or remaining>=n then
                    if burst then remaining=remaining-n end
                    fx=fx+1
                    local function fire()
                        if not item.Parent or not root:IsDescendantOf(workspace) then return end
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

return VFX
