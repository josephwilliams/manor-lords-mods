-- Version-sensitive Manor Lords lookups. Never infer hostile from "not mine".
local UE = require("UEHelpers")
local World = {}

function World.valid(obj)
    return obj ~= nil and obj:IsValid()
end

function World.same(a, b)
    return World.valid(a) and World.valid(b) and a:GetAddress() == b:GetAddress()
end

local function number(n, label)
    assert(type(n) == "number" and math.abs(n) < math.huge, "missing/invalid " .. label)
    return n
end

function World.player()
    local pc = UE.GetPlayerController()
    assert(World.valid(pc), "no local controller, load a village")
    local pawn = pc.Pawn
    assert(World.valid(pawn) and pawn.isMainPlayer == true, "no main PawnCPP on local controller")
    return pawn
end

function World.time(pawn)
    return number(UE.GetGameplayStatics():GetTimeSeconds(pawn), "world time")
end

local function squadId(handle)
    if handle == nil then return nil end
    if type(handle) ~= "number" then handle = handle.Value end
    local id = math.tointeger(handle)
    if id and id >= 0 then return id end
end

local function squadSet(array, name)
    assert(array ~= nil, "cannot read PawnCPP." .. name)
    local set = {}
    array:ForEach(function(_, entry)
        local id = squadId(entry:get())
        assert(id, "unknown squad handle in " .. name)
        set[id] = true
    end)
    return set
end

local function factions(pawn)
    local mine = squadSet(pawn.commandedSquads, "commandedSquads")
    local foes = squadSet(pawn.enemySquads, "enemySquads")
    for id in pairs(mine) do assert(not foes[id], "conflicting ownership for squad " .. id) end
    return mine, foes
end

local function point(unit)
    local pos = unit.realPos
    return { id = unit:GetAddress(), x = number(pos.X, "realPos.X"), y = number(pos.Y, "realPos.Y"),
             z = number(pos.Z, "realPos.Z"), yaw = number(unit.realRot.Yaw, "realRot.Yaw") }
end

local function soldier(u, world)
    return World.valid(u) and World.same(u:GetWorld(), world) and u.dead == false
        and u.isAnimal == false and u:isSoldier() == true
end

-- One full scan on a key press. Hold a fixed roster so recycled squad IDs never auto-attach.
function World.scan(pawn)
    local mine, foes = factions(pawn)
    local groups, ids, defenders = {}, {}, {}
    local world = pawn:GetWorld()
    for _, u in ipairs(FindAllOf("SMUnit") or {}) do
        if World.valid(u) then
            local id = squadId(u.assignedSquadID)
            if id and (mine[id] or foes[id]) and soldier(u, world) then
                local owner = u.ownerPawn
                assert(World.valid(owner), "unknown soldier owner")
                if mine[id] then
                    assert(World.same(owner, pawn), "player soldier owner mismatch")
                    defenders[#defenders+1] = u
                else
                    assert(not World.same(owner, pawn) and owner.isMainPlayer == false, "unsafe enemy owner")
                    if not groups[id] then
                        groups[id] = { id = id, owner = owner, units = {} }
                        ids[#ids+1] = id
                    end
                    local group = groups[id]
                    assert(World.same(owner, group.owner), "mixed squad owners")
                    group.units[#group.units+1] = u
                end
            end
        end
    end
    table.sort(ids)
    return groups, ids, defenders
end

local function engine()
    local e = FindFirstOf("RTSMultiEngineCPP")
    assert(World.valid(e), "no RTSMultiEngineCPP, load a village")
    return e
end

function World.calendar()
    local weather = FindFirstOf("WeatherMaster")
    assert(World.valid(weather), "no WeatherMaster, load a village")
    local days = number(engine():getDaysTotal(), "getDaysTotal")
    assert(math.type(days) == "integer", "getDaysTotal is not a whole number")
    return days, number(weather.Year, "WeatherMaster.Year")
end

function World.hostile(pawn)
    local _, foes = factions(pawn)
    return foes
end

-- A zero centre lets the game choose where the raiders enter, as Sandbox Toolbox does on 0.8.117.
function World.summonRaid()
    engine():spawnRaiders(1, { X = 0, Y = 0, Z = 0 })
end

function World.lord(pawn)
    local name = pawn.lordsName:ToString()
    assert(type(name) == "string" and name ~= "", "missing PawnCPP.lordsName")
    return name
end

function World.reward(pawn, gold)
    pawn:ChangeTreasury(gold)
end

-- The player's own finished workplaces of the configured types within reach of a carcass.
function World.workplaces(pawn, pose, work)
    local sites = {}
    engine().buildingArr:ForEach(function(_, entry)
        local b = entry:get()
        if World.valid(b) and work.workplaces[b.Data.bType] and b.Data.constructed == true
            and World.same(b.ownerPawn, pawn) then
            local at = b:K2_GetActorLocation()
            if (at.X - pose.x)^2 + (at.Y - pose.y)^2 <= work.reach^2 then
                sites[#sites+1] = { building = b, families = #b.assignedFamilyIDs }
            end
        end
    end)
    return sites
end

function World.deposit(building, item, amount)
    building:addToInventory({ Type = item, amt = amount })
end

function World.nearOx(pawn)
    local oxen = pawn:getPlayersOxen()
    local ox
    oxen:ForEach(function(_, item)
        local u = item:get()
        if World.valid(u) and World.same(u:GetWorld(), pawn:GetWorld())
            and u.isAnimal == true and u.dead == false then
            ox = u
            return true
        end
    end)
    assert(ox, "no living player ox found")
    local p = point(ox)
    p.y = p.y + 500
    return p
end

local function defender(u, pawn, mine)
    return soldier(u, pawn:GetWorld()) and World.same(u.ownerPawn, pawn)
        and mine[squadId(u.assignedSquadID)] == true
end

function World.sample(session)
    local pawn, group = session.pawn, session.group
    assert(World.valid(pawn) and World.same(pawn:GetWorld(), session.world), "village changed")
    local mine, foes = factions(pawn)
    local members, soldiers, byId = {}, {}, {}
    for _, u in ipairs(group.units) do
        if session.dead[u] then
            assert(not World.valid(u) or u.dead == true, "dead unit reused")
        else
            assert(World.valid(u), "soldier disappeared without a death flag")
            if u.dead == true then
                session.dead[u] = true
            else
                assert(foes[group.id] and soldier(u, session.world) and squadId(u.assignedSquadID) == group.id
                    and World.same(u.ownerPawn, group.owner), "enemy squad changed or disbanded")
                members[#members+1] = point(u)
            end
        end
    end
    for _, u in ipairs(session.defenders) do
        if defender(u, pawn, mine) then
            local p = point(u)
            byId[p.id] = u
            soldiers[#soldiers+1] = p
        end
    end
    return members, soldiers, byId
end

function World.casualty(pawn, u)
    local mine = factions(pawn)
    assert(defender(u, pawn, mine), "target no longer a player soldier")
    -- Without this tag the game records a civilian death and the family grieves.
    u.Tags[#u.Tags+1] = FName("deathInCombat")
    u:just_die()
end

-- Read-only diagnostic for comparing the installed build with the binding assumptions.
function World.inspect(log)
    local ok, day, year = pcall(World.calendar)
    log(ok and ("Day %d, year %d"):format(day, year) or ("No calendar: " .. tostring(day)))
    -- Families and native output of each player workplace, to calibrate carcass work.
    pcall(function()
        local pawn = World.player()
        engine().buildingArr:ForEach(function(_, entry)
            local b = entry:get()
            if World.valid(b) and World.same(b.ownerPawn, pawn) and b.Data.constructed == true then
                local goods = {}
                b:getProducingGoods(true):ForEach(function(_, g) goods[#goods+1] = tostring(g:get()) end)
                if #goods > 0 then
                    log(("Workplace type %d: %d assigned, %d active, max %d families, makes %s"):format(b.Data.bType,
                        #b.assignedFamilyIDs, b.numActiveWorkerFamilies, b:getMaxWorkerFamilies(), table.concat(goods, ",")))
                end
            end
        end)
    end)
    local seen = {}
    for _, name in ipairs({ "PawnCPP", "SquadComponent", "SMUnit" }) do
        local obj = FindFirstOf(name)
        if World.valid(obj) then
            local cls = obj:GetClass()
            while World.valid(cls) and not seen[cls:GetAddress()] do
                seen[cls:GetAddress()] = true
                local matches = {}
                local function include(field)
                    local label = field:GetFName():ToString()
                    local lower = label:lower()
                    for _, term in ipairs({ "squad", "vamp", "banner", "ownerpawn", "ismainplayer",
                        "morale", "attack", "enemy", "realpos", "realrot", "oxen", "dead", "just_die",
                        "issoldier", "isanimal", "rangedatt", "armorpierce", "^att$" }) do
                        if lower:find(term) then matches[#matches+1] = label break end
                    end
                end
                cls:ForEachProperty(include)
                cls:ForEachFunction(include)
                table.sort(matches)
                if #matches > 0 then log(cls:GetFName():ToString() .. " -> " .. table.concat(matches, ", ")) end
                cls = cls:GetSuperStruct()
            end
        else
            log("No instance of " .. name)
        end
    end
end

return World
