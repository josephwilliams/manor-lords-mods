local config = require("hounds.config")
local Arrival = require("hounds.arrival")
local Pack = require("hounds.pack")
local World = require("hounds.world")

local function log(message)
    print("[ManorLordsGreyhounds] " .. message .. "\n")
end

local arrival = Arrival.new(config)
local pack, problem, coat = nil, nil, 0

local function announce(pawn, title, body, actor)
    log(title .. " " .. body)
    local ok, err = pcall(World.notify, pawn, config.feed, title, body, actor)
    if not ok then log("News entry failed: " .. tostring(err)) end
end

local function summon(pawn)
    local spots = World.woods(pawn)
    assert(#spots > 0, "no wild deer or hares on this map to mark the woods")
    local spot = spots[math.random(#spots)]
    local hounds = World.spawnPack(pawn, spot, Pack.size(config), config)
    pack = { hounds = hounds, fight = Pack.new(), killed = 0, goods = {} }
    announce(pawn, "Feral hounds sighted!", ("A pack of %d feral greyhounds roams the woods. Send at least %d men per hound: a man alone will lose.")
        :format(#hounds, config.fight.menPerHound), hounds[1])
end

-- Goods for one hound go to the player's nearest storehouse or granary.
local function loot(pawn, at)
    for _, g in ipairs(Pack.loot(config, 1)) do
        local b = World.nearest(pawn, g.into, at)
        if b then
            World.deposit(b, g.item, g.amount)
            pack.goods[g.name] = (pack.goods[g.name] or 0) + g.amount
        else
            log(("No building for %s, %d lost"):format(g.name, g.amount))
        end
    end
end

local function finish(pawn)
    if pack.killed > 0 then
        local got = {}
        for _, g in ipairs(config.loot) do
            if pack.goods[g.name] then got[#got+1] = ("%d %s"):format(pack.goods[g.name], g.name) end
        end
        announce(pawn, "The feral hounds are dead.", #got > 0 and ("Your men brought back " .. table.concat(got, " and ") .. ".")
            or "There was nowhere to store what they brought back.", nil)
    else
        log("The pack is gone")
    end
    pack = nil
end

local function fight(pawn)
    local now = World.time(pawn)
    local dt = pack.last and math.min(now - pack.last, 1) or 0
    pack.last = now
    local living, byId = {}, {}
    for _, u in ipairs(pack.hounds) do
        if World.alive(u) then
            local p = World.position(u)
            living[#living+1], byId[p.id] = p, u
        end
    end
    if #living == 0 then return finish(pawn) end
    local soldiers, men = World.soldiers(pawn)
    local deadHounds, deadSoldiers = Pack.step(pack.fight, config.fight, living, soldiers, dt)
    for _, id in ipairs(deadSoldiers) do World.killSoldier(men[id]) end
    for _, id in ipairs(deadHounds) do
        local at = World.position(byId[id])
        World.killHound(byId[id])
        pack.killed = pack.killed + 1
        loot(pawn, at)
    end
    if #deadHounds == #living then finish(pawn) end
end

local function tick()
    local pawn = World.player()
    if pack then return fight(pawn) end
    local day, year = World.calendar()
    if arrival:due(day, year) then summon(pawn) end
end

local function watch()
    local ok, err = pcall(tick)
    local text = not ok and tostring(err) or nil
    if text and text ~= problem then log("Check failed: " .. text) end
    problem = text
    ExecuteInGameThreadWithDelay(config.sampleMs, watch)
end

local function bind(key, action)
    RegisterKeyBind(key, {ModifierKey.CONTROL, ModifierKey.SHIFT}, function()
        ExecuteInGameThread(function()
            local ok, err = pcall(action)
            if not ok then log("Failed: " .. tostring(err)) end
        end)
    end)
end

bind(Key.F1, function() World.inspect(log, pack and #pack.hounds or 0) end)
bind(Key.F2, function()
    if pack then return log("A pack is already out") end
    summon(World.player())
end)
-- Tries the next candidate coat on the living pack, to find the darkest one for config.coat.
bind(Key.F5, function()
    assert(pack, "no pack out: summon one with Ctrl+Shift+F2")
    coat = coat % #config.coats + 1
    local c = config.coats[coat]
    for _, u in ipairs(pack.hounds) do
        if World.alive(u) then World.recolour(u, c) end
    end
    log(("Coat %d of %d: { %s, %s, %s }"):format(coat, #config.coats, c[1], c[2], c[3]))
end)

RegisterLoadMapPreHook(function()
    pack, problem, coat = nil, nil, 0
    arrival:reset()
end)

ExecuteInGameThreadWithDelay(config.sampleMs, watch)
log("Loaded. Ctrl+Shift+F1 logs what the game reports, F2 summons a pack, F5 tries the next coat colour.")
