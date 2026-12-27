local config = require("hounds.config")
local Arrival = require("hounds.arrival")
local Pack = require("hounds.pack")
local World = require("hounds.world")
local Selfcheck = require("hounds.selfcheck")

local function log(message)
    print("[ManorLordsGreyhounds] " .. message .. "\n")
end

local arrival = Arrival.new(config)
local pack, problem, coat, lastDay = nil, nil, 0, nil
local here = debug.getinfo(1, "S").source:gsub("^@", ""):gsub("\\", "/")
local store = config.livestock.file or ((here:match("^(.*)/[^/]*/[^/]*$") or ".") .. "/livestock.txt")
local records = Arrival.load(store)

local function announce(pawn, title, body, actor)
    log(title .. " " .. body)
    local ok, err = pcall(World.notify, pawn, config.feed, title, body, actor)
    if not ok then log("News entry failed: " .. tostring(err)) end
end

-- animals: the livestock that drew the pack, or nil for a random one.
local function summon(pawn, animals)
    local spots = World.woods(pawn)
    assert(#spots > 0, "no wild deer or hares on this map to mark the woods")
    local spot, where = Pack.spot(config, spots, animals or {}, animals ~= nil)
    log("Pack placed " .. where)
    local hounds = World.spawnPack(pawn, spot, Pack.size(config), config)
    pack = { hounds = hounds, fight = Pack.new(), killed = 0, goods = {} }
    announce(pawn, "Feral hounds sighted!", ("%s pack of %d feral greyhounds roams the woods. Send at least %d men per hound: a man alone will lose.")
        :format(animals and "Drawn by your livestock, a" or "A", #hounds, config.fight.menPerHound), hounds[1])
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

-- Once a game day: a random pack, or one drawn by livestock kept for long enough.
local function arrive(pawn)
    local day, year = World.calendar()
    if day == lastDay then return end
    lastDay = day
    local lord = World.lord(pawn)
    local animals = World.livestock(pawn, config.livestock.roles)
    local since, drawn = Arrival.drawn(config, records[lord], day, year, #animals > 0)
    local random = arrival:due(day, year)
    if drawn or random then
        summon(pawn, drawn and animals or nil)
        since = day
    end
    if records[lord] ~= since then
        records[lord] = since
        Arrival.save(store, records)
    end
end

local function tick()
    local pawn = World.player()
    if pack then return fight(pawn) end
    arrive(pawn)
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

-- Shared with the other mods in this collection: each one runs its own self-check.
bind(Key.F1, function() Selfcheck.run(log, Selfcheck.probes(log, config, 60000)) end)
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
    pack, problem, coat, lastDay = nil, nil, 0, nil
    arrival:reset()
end)

ExecuteInGameThreadWithDelay(config.sampleMs, watch)
log("Loaded. Ctrl+Shift+F1 self-check, F2 summons a pack, F5 tries the next coat colour.")
