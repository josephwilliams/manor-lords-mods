-- Manor Lords lookups. Names are from the 0.8.048 header dump; check them on the PC with Ctrl+Shift+F1.
local UE = require("UEHelpers")
local World = {}

local DEER, HOUND, HARE = 8, 14, 20     -- EUnitRole
local BODY = 0                          -- EEquipmentSlot

local function valid(o) return o ~= nil and o:IsValid() end
local function same(a, b) return valid(a) and valid(b) and a:GetAddress() == b:GetAddress() end
World.valid = valid

local function engine()
    local e = FindFirstOf("RTSMultiEngineCPP")
    assert(valid(e), "no RTSMultiEngineCPP, load a village")
    return e
end

function World.player()
    local pc = UE.GetPlayerController()
    assert(valid(pc), "no local controller, load a village")
    local pawn = pc.Pawn
    assert(valid(pawn) and pawn.isMainPlayer == true, "no main PawnCPP on local controller")
    return pawn
end

function World.calendar()
    local weather = FindFirstOf("WeatherMaster")
    assert(valid(weather), "no WeatherMaster, load a village")
    return engine():getDaysTotal(), weather.Year
end

function World.time(pawn)
    return UE.GetGameplayStatics():GetTimeSeconds(pawn)
end

local function units() return FindAllOf("SMUnit") or {} end

local function point(u)
    local p = u.realPos
    return { id = u:GetAddress(), x = p.X, y = p.Y, z = p.Z }
end

-- Wild deer and hares live only in hunting grounds, so their herds mark spots in the woods.
function World.woods(pawn)
    local spots = {}
    for _, u in ipairs(units()) do
        if valid(u) and u.isAnimal == true and u.dead == false and not same(u.ownerPawn, pawn)
            and (u.currentUnitRole == DEER or u.currentUnitRole == HARE) then
            local p = point(u)
            p.region = u.currentRegion
            spots[#spots+1] = p
        end
    end
    return spots
end

function World.alive(u)
    return valid(u) and u.dead == false
end

function World.position(u)
    return point(u)
end

function World.recolour(u, coat)
    u:setVAMPColorSchemeUVsForSlot(BODY, { X = coat[1], Y = coat[2], Z = coat[3] })
end

-- The game's own greyhound, the one hunting camps order, set in a ring around the spot.
function World.spawnPack(pawn, spot, n, config)
    local region = spot.region
    if not valid(region) then
        pawn:getAllCommandedRegions():ForEach(function(_, r) region = r:get() return true end)
    end
    local hounds = {}
    for i = 1, n do
        local a = 2 * math.pi * i / n
        local at = { X = spot.x + config.spread * math.cos(a), Y = spot.y + config.spread * math.sin(a), Z = spot.z }
        local u = engine():spawnAnimal(HOUND, at, region)
        assert(valid(u), "spawnAnimal gave no greyhound")
        if config.coat then World.recolour(u, config.coat) end
        hounds[#hounds+1] = u
    end
    return hounds
end

-- The player's living soldiers.
function World.soldiers(pawn)
    local out, byId = {}, {}
    for _, u in ipairs(units()) do
        if valid(u) and u.dead == false and u.isAnimal == false and same(u.ownerPawn, pawn) and u:isSoldier() == true then
            local p = point(u)
            out[#out+1], byId[p.id] = p, u
        end
    end
    return out, byId
end

function World.killHound(u)
    u:just_die()
end

function World.killSoldier(u)
    -- Without this tag the game records a civilian death and the family grieves.
    u.Tags[#u.Tags+1] = FName("deathInCombat")
    u:just_die()
end

-- The player's finished building of one of the types nearest to a point, or nil.
function World.nearest(pawn, types, at)
    local best, bestD
    engine().buildingArr:ForEach(function(_, entry)
        local b = entry:get()
        if valid(b) and types[b.Data.bType] and b.Data.constructed == true and same(b.ownerPawn, pawn) then
            local p = b:K2_GetActorLocation()
            local d = (p.X - at.x)^2 + (p.Y - at.y)^2
            if not bestD or d < bestD then best, bestD = b, d end
        end
    end)
    return best
end

function World.deposit(building, item, amount)
    building:addToInventory({ Type = item, amt = amount })
end

-- A news feed entry. Clicking it moves the camera to the actor.
function World.notify(pawn, feed, title, body, actor)
    if feed.tag == "" then return end
    local pos = { X = 0.0, Y = 0.0, Z = 0.0 }
    if valid(actor) then
        local at = actor:K2_GetActorLocation()
        pos = { X = at.X + 0.0, Y = at.Y + 0.0, Z = at.Z + 0.0 }
    end
    pawn:addLog(FName(feed.tag), title, body, 0, pos, actor)
end

-- Read-only report for checking this build against the assumptions above.
function World.inspect(log, pack)
    local ok, day, year = pcall(World.calendar)
    log(ok and ("Day %s, year %s"):format(tostring(day), tostring(year)) or ("No calendar: " .. tostring(day)))
    local pawn = World.player()
    log(("Wild deer and hares (spots in the woods): %d"):format(#World.woods(pawn)))
    local hounds = 0
    for _, u in ipairs(units()) do
        if valid(u) and u.currentUnitRole == HOUND then
            hounds = hounds + 1
            local c = u:getVAMPColorSchemeUVsForSlot(BODY)
            log(("Greyhound at %.0f,%.0f: dead=%s owner=%s following=%s coat=%.3f,%.3f,%.3f texture=%s"):format(
                u.realPos.X, u.realPos.Y, tostring(u.dead), valid(u.ownerPawn) and (same(u.ownerPawn, pawn) and "you" or "other") or "none",
                tostring(valid(u.following)), c.X, c.Y, c.Z, tostring(u:getVAMPTextureVariationIDForSlot(BODY))))
        end
    end
    log(("Greyhounds in the world: %d. Feral pack alive: %d"):format(hounds, pack))
end

return World
