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

function World.regions(pawn)
    local out = {}
    pawn:getAllCommandedRegions():ForEach(function(_, r) out[#out+1] = r:get() end)
    return out
end

local function inside(region, regions)
    for _, r in ipairs(regions) do if same(region, r) then return true end end
    return false
end

-- Wild deer and hares live only in hunting grounds, so their herds mark spots in the woods.
function World.woods(pawn)
    local regions, spots = World.regions(pawn), {}
    for _, u in ipairs(units()) do
        if valid(u) and u.isAnimal == true and u.dead == false and not same(u.ownerPawn, pawn)
            and (u.currentUnitRole == DEER or u.currentUnitRole == HARE) then
            local p = point(u)
            p.region, p.mine = u.currentRegion, inside(u.currentRegion, regions)
            spots[#spots+1] = p
        end
    end
    return spots
end

-- The player's living livestock of the given roles: owned by the player or standing in one of their regions.
-- Returns their positions and a count per role.
function World.livestock(pawn, roles)
    local regions, out, counts = World.regions(pawn), {}, {}
    for _, u in ipairs(units()) do
        if valid(u) and u.isAnimal == true and u.dead == false and roles[u.currentUnitRole]
            and (same(u.ownerPawn, pawn) or inside(u.currentRegion, regions)) then
            out[#out+1] = point(u)
            counts[u.currentUnitRole] = (counts[u.currentUnitRole] or 0) + 1
        end
    end
    return out, counts
end

function World.lord(pawn)
    local name = pawn.lordsName:ToString()
    assert(type(name) == "string" and name ~= "", "missing PawnCPP.lordsName")
    return name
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

function World.spawnOne(pawn, spot)
    local region = valid(spot.region) and spot.region or World.regions(pawn)[1]
    local u = engine():spawnAnimal(HOUND, { X = spot.x, Y = spot.y, Z = spot.z }, region)
    assert(valid(u), "spawnAnimal gave no greyhound")
    return u
end

-- The game's own greyhound, the one hunting camps order, set in a ring around the spot.
function World.spawnPack(pawn, spot, n, config)
    local hounds = {}
    for i = 1, n do
        local a = 2 * math.pi * i / n
        local u = World.spawnOne(pawn, { x = spot.x + config.spread * math.cos(a), y = spot.y + config.spread * math.sin(a),
                                         z = spot.z, region = spot.region })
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

function World.stock(building, item)
    return building:getStockOfGood(item, false, false)
end

function World.feed(pawn)
    local out = {}
    pawn:getLog():ForEach(function(_, e) out[#out+1] = e:get() end)
    return out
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

function World.greyhounds()
    local out = {}
    for _, u in ipairs(units()) do
        if valid(u) and u.currentUnitRole == HOUND then out[#out+1] = u end
    end
    return out
end

function World.coat(u)
    local c = u:getVAMPColorSchemeUVsForSlot(BODY)
    return { c.X, c.Y, c.Z }
end

function World.texture(u)
    return u:getVAMPTextureVariationIDForSlot(BODY)
end

World.same = same

return World
