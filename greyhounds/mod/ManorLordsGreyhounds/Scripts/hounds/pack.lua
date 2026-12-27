-- Pure Lua. Decides who dies in a fight between soldiers and a pack. Positions are Unreal centimetres.
local Pack = {}

function Pack.new()
    return { wound = {}, duel = {} }
end

-- Each soldier within reach fights only the nearest hound, so two men cannot kill a whole pack at once.
local function assign(fight, hounds, soldiers)
    local on = {}
    for _, s in ipairs(soldiers) do
        local best, bestD
        for _, h in ipairs(hounds) do
            local d = (h.x - s.x)^2 + (h.y - s.y)^2
            if d <= fight.reach^2 and (not bestD or d < bestD) then best, bestD = h, d end
        end
        if best then
            on[best.id] = on[best.id] or {}
            table.insert(on[best.id], s)
        end
    end
    return on
end

-- hounds and soldiers: living ones, { id=, x=, y= }. dt: game seconds since the last step.
-- Returns the ids of the hounds and the soldiers that die now.
function Pack.step(state, fight, hounds, soldiers, dt)
    local on = assign(fight, hounds, soldiers)
    local deadHounds, deadSoldiers = {}, {}
    local wound, duel = {}, {}
    for _, h in ipairs(hounds) do
        local men = on[h.id] or {}
        if #men >= fight.menPerHound then
            wound[h.id] = (state.wound[h.id] or 0) + dt
            if wound[h.id] >= fight.killSeconds then
                wound[h.id] = nil
                deadHounds[#deadHounds+1] = h.id
            end
        elseif #men == 1 then
            local s = men[1].id
            duel[s] = (state.duel[s] or 0) + dt
            if duel[s] >= fight.duelSeconds then
                duel[s] = nil
                deadSoldiers[#deadSoldiers+1] = s
            end
        end
    end
    -- Whoever is not fighting right now starts over.
    state.wound, state.duel = wound, duel
    return deadHounds, deadSoldiers
end

-- Goods for the hounds killed, one entry per loot kind.
function Pack.loot(config, killed)
    local out = {}
    for _, l in ipairs(config.loot) do
        out[#out+1] = { item = l.item, name = l.name, amount = l.perHound * killed, into = l.into }
    end
    return out
end

-- Where a pack appears. spots: wild herds, { x=, y=, mine = inside one of your regions }.
-- A pack drawn by livestock keeps minDistance from every animal and prefers your regions;
-- a random pack can be anywhere. Returns the spot and how it was chosen.
function Pack.spot(config, spots, animals, drawn, random)
    random = random or math.random
    if not drawn then return spots[random(#spots)], "anywhere in the woods" end
    local far, mine = {}, {}
    for _, s in ipairs(spots) do
        local clear = true
        for _, a in ipairs(animals) do
            if (s.x - a.x)^2 + (s.y - a.y)^2 < config.livestock.minDistance^2 then clear = false break end
        end
        if clear then
            far[#far+1] = s
            if s.mine then mine[#mine+1] = s end
        end
    end
    if #mine > 0 then return mine[random(#mine)], "in your region, away from your livestock" end
    if #far > 0 then return far[random(#far)], "away from your livestock, outside your regions" end
    return spots[random(#spots)], "anywhere: every herd is close to your livestock"
end

function Pack.size(config, random)
    return (random or math.random)(config.size[1], config.size[2])
end

return Pack
