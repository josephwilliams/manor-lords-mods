-- Game lookups. Bindings are from the 0.8.048 header dump; region.workerFamilies and
-- ConsumptionStatus are also read by the co-op mod on 0.8.117. Confirm the rest with Ctrl+Shift+F4.
local UE = require("UEHelpers")
local World = {}

local function valid(obj)
    return obj ~= nil and obj:IsValid()
end

local function list(array, label)
    assert(array ~= nil, "cannot read " .. label)
    local out = {}
    array:ForEach(function(_, e) out[#out+1] = e:get() end)
    return out
end

function World.player()
    local pc = UE.GetPlayerController()
    assert(valid(pc), "no local controller, load a village")
    local pawn = pc.Pawn
    assert(valid(pawn) and pawn.isMainPlayer == true, "no main PawnCPP on local controller")
    return pawn
end

function World.day()
    local engine = FindFirstOf("RTSMultiEngineCPP")
    assert(valid(engine), "no RTSMultiEngineCPP, load a village")
    local day = engine:getDaysTotal()
    assert(math.type(day) == "integer", "getDaysTotal is not a whole number")
    return day
end

function World.regions(pawn)
    local out = {}
    for _, r in ipairs(list(pawn:getAllCommandedRegions(), "getAllCommandedRegions")) do
        if valid(r) then out[#out+1] = r end
    end
    return out
end

function World.name(region)
    return region:getRegionName():ToString()
end

local function familyId(family)
    for _, u in ipairs(list(family.familyMembers, "familyMembers")) do
        if valid(u) then return u.workerFamilyID end
    end
end

-- Each family that still has a living member: its house and its consumption countdowns.
function World.families(region)
    local out = {}
    for _, f in ipairs(list(region.workerFamilies, "workerFamilies")) do
        local id = familyId(f)
        if id then
            local entries = {}
            for _, e in ipairs(list(region:GetFamilyConsumptionData(id), "GetFamilyConsumptionData")) do
                entries[#entries+1] = { category = e.itemCategory, subcategory = e.ItemSubcategory, daysLeft = e.daysLeft }
            end
            out[#out+1] = { home = f.familyHome, entries = entries }
        end
    end
    return out
end

function World.supply(region, need)
    return region:getMarketPercentageSupplied(need.market[1], need.market[2])
end

-- An entry in the game's news feed. Clicking it moves the camera to the house, as the co-op mod's
-- addLog(FName("injury"), ..., building) does on 0.8.117.
function World.notify(pawn, feed, title, body, home)
    if feed.tag == "" then return end
    local pos, actor = { X = 0.0, Y = 0.0, Z = 0.0 }, nil
    if valid(home) then
        local at = home:K2_GetActorLocation()
        pos, actor = { X = at.X + 0.0, Y = at.Y + 0.0, Z = at.Z + 0.0 }, home
    end
    pawn:addLog(FName(feed.tag), title, body, 0, pos, actor)
end

local function feedTags(pawn)
    local out = {}
    for _, e in ipairs(list(pawn:getLog(), "getLog")) do
        out[#out+1] = e.Tag:ToString() .. " (" .. e.LogText:ToString() .. ")"
    end
    return out
end

-- Everything needed to set config.lua on the installed build, written to UE4SS.log.
function World.inspect(log, config)
    local pawn = World.player()
    local ok, day = pcall(World.day)
    log(ok and ("Day " .. day) or ("No day count: " .. tostring(day)))
    for _, r in ipairs(World.regions(pawn)) do
        local families = World.families(r)
        log(("Region %s: %d families"):format(World.name(r), #families))
        if families[1] then
            for _, e in ipairs(families[1].entries) do
                log(("  first family: category %s, subcategory %s, %s days left"):format(
                    tostring(e.category), tostring(e.subcategory), tostring(e.daysLeft)))
            end
        end
        for _, need in ipairs(config.needs) do
            local soonest, due = nil, 0
            for _, f in ipairs(families) do
                local hit = false
                for _, e in ipairs(f.entries) do
                    if e.subcategory == need.subcategory then
                        soonest = math.min(soonest or e.daysLeft, e.daysLeft)
                        hit = hit or (e.daysLeft >= 0 and e.daysLeft <= config.days)
                    end
                end
                if hit then due = due + 1 end
            end
            local okSupply, supply = pcall(World.supply, r, need)
            log(("  %s%s: %d due within %d days, soonest %s, market %s"):format(need.label, need.on and "" or " (off)",
                due, config.days, tostring(soonest), okSupply and (tostring(supply) .. "%") or ("unreadable: " .. tostring(supply))))
        end
    end
    local okTags, tags = pcall(feedTags, pawn)
    log(okTags and ("News feed now: " .. table.concat(tags, ", ")) or ("News feed unreadable: " .. tostring(tags)))
end

return World
