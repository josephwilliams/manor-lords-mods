local World = require("wyrm.world")
local Visual = {}
Visual.__index = Visual

local function asset(config, name, class)
    local path = config.assetRoot .. name .. "." .. name
    local obj = StaticFindObject(path)
    if not World.valid(obj) then obj = LoadAsset(path) end
    assert(World.valid(obj) and obj:IsA("/Script/Engine." .. class), "missing or wrong type: " .. path)
    return obj
end

local function transform(p, config)
    return { X = p.x, Y = p.y, Z = p.z + config.groundOffset },
           { Pitch = 0, Roll = 0, Yaw = p.yaw }
end

-- Loads the mesh and checks the clips fit it. only names the single clip a preview or a carcass needs.
-- Without it every clip is checked. Returns the mesh and how many clips were checked.
function Visual.check(config, only)
    local mesh, n = asset(config, config.mesh, "SkeletalMesh"), 0
    for kind, name in pairs(config.clips) do
        if not only or kind == only then
            local clip = asset(config, name, "AnimSequence")
            assert(World.same(mesh:GetSkeleton(), clip.Skeleton), "incompatible skeleton: " .. name)
            assert(clip:GetPlayLength() > 0, "empty clip: " .. name)
            n = n + 1
        end
    end
    return mesh, n
end

function Visual.spawn(world, config, pose, only)
    local mesh = Visual.check(config, only)
    local actorClass = StaticFindObject("/Script/Engine.SkeletalMeshActor")
    assert(World.valid(actorClass), "SkeletalMeshActor unavailable")
    local position, rotation = transform(pose, config)
    local actor = world:SpawnActor(actorClass, position, rotation)
    assert(World.valid(actor), "could not spawn dragon")
    local self = setmetatable({ actor = actor, config = config }, Visual)
    local ok, err = pcall(function()
        actor:SetActorEnableCollision(false)
        local s = config.scale
        actor:SetActorScale3D({ X = s, Y = s, Z = s })
        self.component = actor.SkeletalMeshComponent
        self.component:SetSkeletalMeshAsset(mesh)
        assert(World.same(self.component:GetSkeletalMeshAsset(), mesh), "mesh assignment failed")
        self:show({ clip = only or "idle", pose = pose }, 0)
    end)
    if not ok then self:destroy() error(err) end
    return self
end

function Visual:place(pose)
    assert(World.valid(self.actor) and World.valid(self.component), "lost dragon visual")
    local position, rotation = transform(pose, self.config)
    assert(self.actor:K2_SetActorLocationAndRotation(position, rotation, false, {}, true), "dragon move failed")
    self.at = pose
end

-- Cover the distance to the newest sample in the time the last sample took, at any game speed.
function Visual:glide(now)
    local from, to = self.from, self.to
    local f = self.span > 0 and math.min(1, (now - self.shownAt) / self.span) or 1
    local turn = (to.yaw - from.yaw + 180) % 360 - 180
    self:place({ x = from.x + (to.x - from.x) * f, y = from.y + (to.y - from.y) * f,
                 z = from.z + (to.z - from.z) * f, yaw = from.yaw + turn * f })
end

function Visual:show(frame, now)
    if not self.at then self:place(frame.pose) end
    self.span = self.shownAt and now - self.shownAt or 0
    self.from, self.to, self.shownAt = self.at, frame.pose, now
    local kind = frame.clip
    if kind ~= self.kind then
        -- Look the clip up on every change. Lua references do not stop Unreal from unloading
        -- an idle asset. The component keeps the mesh and the playing clip alive.
        local clip = asset(self.config, self.config.clips[kind], "AnimSequence")
        self.length = clip:GetPlayLength()
        self.component:PlayAnimation(clip, kind == "idle" or kind == "walk")
        assert(self.component:IsPlaying(), "could not play " .. kind)
        self.kind = kind
    end
    local rate = kind == "walk" and math.max(0.25, math.min(2.5, frame.pose.speed / self.config.walkSpeed)) or 1
    self.component:SetPlayRate(rate)
end

function Visual:progress()
    if self.kind == "swipe" or self.kind == "bite" then
        assert(World.valid(self.component), "lost dragon visual")
        return self.component:GetPosition() / self.length
    end
end

-- A carcass holds the last frame of the death clip.
function Visual.carcass(world, config, pose)
    local self = Visual.spawn(world, config, pose, "death")
    local ok, err = pcall(function() self.component:SetPosition(self.length, false) end)
    if not ok then self:destroy() error(err) end
    return self
end

-- Materials without the rot parameter ignore it. The dynamic instances belong to the component.
function Visual:decay(pose, rot, sink)
    if not self.materials then
        self.materials = {}
        for i = 0, self.component:GetNumMaterials() - 1 do
            local m = self.component:CreateDynamicMaterialInstance(i, self.component:GetMaterial(i), FName("WyrmRot" .. i))
            assert(World.valid(m), "cannot make a dynamic material for slot " .. i)
            self.materials[#self.materials+1] = m
        end
    end
    for _, m in ipairs(self.materials) do m:SetScalarParameterValue(FName(self.config.carcass.rotParameter), rot) end
    self:place({ x = pose.x, y = pose.y, z = pose.z - sink, yaw = pose.yaw })
end

function Visual:destroy()
    if World.valid(self.actor) then self.actor:K2_DestroyActor() end
end

return Visual
