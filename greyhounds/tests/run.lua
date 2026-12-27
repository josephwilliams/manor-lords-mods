package.path = "mod/ManorLordsGreyhounds/Scripts/?.lua;tests/?.lua;" .. package.path
local Arrival = require("hounds.arrival")
local Pack = require("hounds.pack")
local game = require("game")
local count = 0
local function test(title, run)
    run()
    count = count + 1
    io.write("ok " .. count .. " - " .. title .. "\n")
end

local fight = { reach = 300, menPerHound = 2, killSeconds = 3, duelSeconds = 8 }
local function at(id, x, y) return { id = id, x = x, y = y or 0 } end

-- A pack of size n, beside one deer, with a storehouse and a granary. Returns g and the hounds.
local function village(n, tweak)
    local g = game(function(c)
        c.size = { n, n }
        if tweak then tweak(c) end
    end)
    g.unit("deer", 10000, 0)
    g.store = g.building(72, 12000)
    g.granary = g.building(80, 9000)
    return g
end

-- Puts the player's soldiers next to a hound.
local function men(g, hound, n)
    local list = {}
    for i = 1, n do list[i] = g.unit("soldier", hound.realPos.X + 50 * i, hound.realPos.Y) end
    return list
end

test("shipping defaults: sparse packs of 3 to 5, two men per hound", function()
    local c = require("hounds.config")
    assert(c.arrival.frequency == "normal" and c.arrival.earliestYear == 2)
    assert(c.size[1] == 3 and c.size[2] == 5)
    assert(c.fight.menPerHound == 2 and c.fight.duelSeconds > c.fight.killSeconds)
    assert(c.coat == nil, "keep the game's coat until a darker one is picked on the PC")
    assert(c.loot[1].item == 9 and c.loot[2].item == 330, "pelts and small game")
    assert(c.feed.tag == "enemy")
end)

test("arrival rolls once per passed day, only from the earliest year", function()
    local rolls = 0
    local a = Arrival.new({ arrival = { frequency = "normal", earliestYear = 2, averageDays = { normal = 800 } } },
        function() rolls = rolls + 1; return 0.5 end)
    assert(not a:due(10, 2) and rolls == 0, "first call only syncs")
    assert(not a:due(12, 2) and rolls == 2)
    assert(not a:due(13, 1) and rolls == 2, "too early in the game")
    assert(not a:due(40, 2) and rolls == 2, "a jump resyncs")
    local yes = Arrival.new({ arrival = { frequency = "normal", earliestYear = 2, averageDays = { normal = 800 } } },
        function() return 0.0001 end)
    yes:due(1, 2)
    assert(yes:due(2, 2))
    local off = Arrival.new({ arrival = { frequency = "off", earliestYear = 0, averageDays = { normal = 1 } } },
        function() return 0 end)
    off:due(1, 5)
    assert(not off:due(2, 5))
end)

test("two men kill a hound; one man alone loses", function()
    local s = Pack.new()
    local h = { at("h", 0) }
    local dh, ds = Pack.step(s, fight, h, { at("a", 100), at("b", -100) }, 2)
    assert(#dh == 0 and #ds == 0)
    dh, ds = Pack.step(s, fight, h, { at("a", 100), at("b", -100) }, 1)
    assert(dh[1] == "h" and #ds == 0)
    s = Pack.new()
    for _ = 1, 7 do dh, ds = Pack.step(s, fight, h, { at("a", 100) }, 1); assert(#ds == 0 and #dh == 0) end
    dh, ds = Pack.step(s, fight, h, { at("a", 100) }, 1)
    assert(ds[1] == "a" and #dh == 0, "the hound wins and lives")
end)

test("each man fights only his nearest hound", function()
    local s = Pack.new()
    local hounds = { at("h1", 0), at("h2", 200) }
    local dh, ds = Pack.step(s, fight, hounds, { at("a", 10), at("b", 20) }, 3)
    assert(#dh == 1 and dh[1] == "h1", "two men cannot kill both hounds at once")
    s = Pack.new()
    for _ = 1, 8 do dh, ds = Pack.step(s, fight, hounds, { at("a", -10), at("b", 210) }, 1) end
    assert(#ds == 2 and #dh == 0, "split one per hound, both men lose")
end)

test("men out of reach do not fight, and leaving starts the fight over", function()
    local s = Pack.new()
    local h = { at("h", 0) }
    local dh, ds = Pack.step(s, fight, h, { at("a", 301), at("b", 0, 400) }, 5)
    assert(#dh == 0 and #ds == 0)
    Pack.step(s, fight, h, { at("a", 100) }, 7)
    Pack.step(s, fight, h, {}, 1)
    dh, ds = Pack.step(s, fight, h, { at("a", 100) }, 7)
    assert(#ds == 0, "the duel restarted")
end)

test("a summoned pack appears in the woods as the game's greyhounds, with a news entry", function()
    local g = village(4)
    g.press("F2")
    assert(#g.spawned == 4)
    for _, u in ipairs(g.spawned) do
        assert(u.spawnRole == 14 and u.spawnRegion == g.region)
        local d = math.sqrt((u.realPos.X - 10000)^2 + u.realPos.Y^2)
        assert(math.abs(d - 300) < 1, "in a ring beside the deer")
        assert(u.coatSlot == nil, "coat left alone by default")
    end
    local e = g.feed[1]
    assert(e.tag == "enemy" and e.text == "Feral hounds sighted!" and e.opens == 0)
    assert(e.descr:find("pack of 4", 1, true) and e.descr:find("at least 2 men", 1, true))
    assert(e.actor == g.spawned[1], "click goes to the pack")
    g.press("F2")
    assert(#g.spawned == 4 and g.said("already out") == 1)
end)

test("a set coat darkens every hound in the pack", function()
    local g = village(3, function(c) c.coat = { 0.1, 0.2, 0 } end)
    g.press("F2")
    for _, u in ipairs(g.spawned) do assert(u.coatSlot == 0 and u.coat.X == 0.1 and u.coat.Y == 0.2) end
end)

test("F5 tries each candidate coat on the pack and logs it", function()
    local g = village(3)
    g.press("F5")
    assert(g.said("no pack out") == 1)
    g.press("F2")
    g.press("F5")
    local c = g.config.coats[1]
    assert(g.spawned[2].coat.X == c[1] and g.spawned[2].coat.Y == c[2])
    assert(g.said(("Coat 1 of %d"):format(#g.config.coats)) == 1)
    for _ = 2, #g.config.coats do g.press("F5") end
    g.press("F5")
    assert(g.said(("Coat 1 of %d"):format(#g.config.coats)) == 2, "wraps around")
end)

test("killing a hound puts pelts in the storehouse and small game in the granary", function()
    local g = village(2)
    g.press("F2")
    g.step(0)
    men(g, g.spawned[1], 2)
    g.step(1); g.step(1); g.step(1)
    assert(g.spawned[1].dead and not g.spawned[2].dead)
    assert(g.store.got[9] == 1 and g.granary.got[330] == 2)
    assert(g.store.got[330] == nil, "each good goes to its own kind of building")
end)

test("a lone man is killed as a soldier, and the hound lives", function()
    local g = village(1)
    g.press("F2")
    g.step(0)
    local m = men(g, g.spawned[1], 1)[1]
    for _ = 1, 8 do g.step(1) end
    assert(m.dead and m.Tags[1].name == "deathInCombat", "a combat death, so no family grief")
    assert(not g.spawned[1].dead)
end)

test("a villager is no second man", function()
    local g = village(1)
    g.press("F2")
    g.step(0)
    local v = g.unit("villager", g.spawned[1].realPos.X + 20, g.spawned[1].realPos.Y)
    local m = men(g, g.spawned[1], 1)[1]
    for _ = 1, 8 do g.step(1) end
    assert(not g.spawned[1].dead and m.dead and not v.dead)
end)

test("a paused game stops the fight", function()
    local g = village(1)
    g.press("F2")
    g.step(0)
    local m = men(g, g.spawned[1], 1)[1]
    for _ = 1, 20 do g.step(0) end
    assert(not m.dead)
end)

test("the whole pack dead: one closing entry with the haul, and packs can come again", function()
    local g = village(2, function(c) c.arrival.averageDays.normal = 1 end)
    g.step(0)
    g.step(0)
    g.day = 2
    g.step(0)
    assert(#g.spawned == 2, "arrived on its own")
    for _, h in ipairs(g.spawned) do men(g, h, 2) end
    g.step(0); g.step(1); g.step(1); g.step(1)
    assert(g.spawned[1].dead and g.spawned[2].dead)
    local last = g.feed[#g.feed]
    assert(last.text == "The feral hounds are dead." and last.descr == "Your men brought back 2 pelts and 4 small game.")
    g.day = 3
    g.step(0)
    assert(#g.spawned == 4, "next pack")
end)

test("goods with nowhere to go are logged as lost", function()
    local g = game(function(c) c.size = { 1, 1 } end)
    g.unit("deer", 0, 0)
    g.building(72, 500, false)
    g.press("F2")
    g.step(0)
    men(g, g.spawned[1], 2)
    g.step(1); g.step(1); g.step(1)
    assert(g.said("No building for pelts, 1 lost") == 1 and g.said("No building for small game, 2 lost") == 1)
    assert(g.feed[#g.feed].descr == "There was nowhere to store what they brought back.")
end)

test("a pack that dies some other way is dropped quietly", function()
    local g = village(2)
    g.press("F2")
    g.spawned[1].dead, g.spawned[2].gone = true, true
    g.step(0)
    assert(g.said("The pack is gone") == 1 and #g.feed == 1)
    g.press("F2")
    assert(#g.spawned == 4)
end)

test("no woods or a failed spawn is reported, and a broken call is logged once", function()
    local g = game()
    g.press("F2")
    assert(g.said("no wild deer or hares") == 1)
    g.unit("hare", 0, 0)
    g.noSpawn = true
    g.press("F2")
    assert(g.said("spawnAnimal gave no greyhound") == 1)
    g.noSpawn = false
    g.broken = true
    g.press("F2")
    g.step(0); g.step(0)
    g.press("F2")
    assert(g.said("FindAllOf failed") == 3, "two key presses and one report from the daily check")
end)

test("loading a map forgets the pack", function()
    local g = village(2)
    g.press("F2")
    g.loadMap()
    g.press("F2")
    assert(#g.spawned == 4)
end)

-- The self-check's queued work (killing the test greyhound, then looking at it) runs on later steps.
local function settle(g) for _ = 1, 3 do g.step(0) end end

test("the self-check passes in a ready village and leaves only what it says", function()
    local g = village(3)
    g.unit("sheep", 0, 0)
    local before = #g.units
    g.press("F1")
    assert(g.said("Self-check done: 13 passed, 0 failed") == 1, "every probe passes")
    assert(g.said("PASS village: lord Lord Test") == 1 and g.said("PASS calendar: day 1, year 2") == 1)
    assert(g.said("PASS livestock: 1 sheep") == 1)
    assert(g.store.got[9] == 1 and g.granary.got[330] == nil, "one pelt, nothing else")
    local e = g.feed[1]
    assert(#g.feed == 1 and e.text == "Greyhounds self-check" and e.descr:find("plain text works", 1, true))
    local h = g.spawned[1]
    assert(#g.spawned == 1 and #g.units == before + 1 and e.actor == h, "one test greyhound, and the entry goes to it")
    assert(h.coatSlot == 0 and h.coat.X == g.config.coats[1][1], "first candidate coat while no coat is set")
    assert(not h.dead, "kept alive to look at")
    settle(g)
    assert(h.dead and g.said("NOTE the killed test greyhound 3 s later: still there true, dead true, hidden false") == 1)
end)

test("a failing call is a FAIL line and the rest still run", function()
    local g = game()
    g.unit("hare", 0, 0)
    g.press("F1")
    assert(g.said("FAIL storage for the loot: no finished storehouse for pelts") == 1)
    assert(g.said("FAIL deposit: needs the storage above") == 1)
    assert(g.said("PASS spawn a greyhound") == 1 and g.said("PASS news feed") == 1)
    assert(g.said("Self-check done: 11 passed, 2 failed") == 1)
end)

test("a deposit that doesn't land fails the check", function()
    local g = village(3)
    g.store.addToInventory = function() end
    g.press("F1")
    assert(g.said("FAIL deposit: stock went from 0 to 0") == 1)
end)

test("a coat that doesn't stick fails the check", function()
    local g = village(3)
    g.engine.spawnAnimal = function(_, _, at)
        local u = g.unit("hound", at.X, at.Y)
        u.setVAMPColorSchemeUVsForSlot = function() end
        return u
    end
    g.press("F1")
    assert(g.said("FAIL coat colour: set 0.125, 0.125, 0.000 but read 0.500, 0.500, 0.000") == 1)
end)

test("a news entry that doesn't appear fails the check", function()
    local g = village(3)
    g.pawn.addLog = function() end
    g.press("F1")
    assert(g.said("FAIL news feed: feed went from 0 to 0 entries") == 1)
end)

local lsConfig = { arrival = { earliestYear = 2 }, livestock = { guaranteeDays = 5, minDistance = 1000 } }

test("livestock kept for long enough guarantees a pack", function()
    local since, due = Arrival.drawn(lsConfig, nil, 10, 2, true)
    assert(since == 10 and not due, "the run starts today")
    since, due = Arrival.drawn(lsConfig, 10, 14, 2, true)
    assert(since == 10 and not due)
    since, due = Arrival.drawn(lsConfig, 10, 15, 2, true)
    assert(since == 10 and due)
    since, due = Arrival.drawn(lsConfig, 10, 15, 1, true)
    assert(not due, "not before the earliest year")
    since, due = Arrival.drawn(lsConfig, 10, 15, 2, false)
    assert(since == 15 and not due, "no livestock starts the run over")
    since, due = Arrival.drawn(lsConfig, 40, 15, 2, true)
    assert(since == 15 and not due, "an older save starts over")
end)

test("a pack drawn by livestock appears in your region, away from the animals", function()
    local spots = { { x = 0, y = 0, mine = true }, { x = 5000, y = 0, mine = false }, { x = 3000, y = 0, mine = true } }
    local sheep = { { x = 100, y = 0 } }
    local first = function() return 1 end
    local s, why = Pack.spot(lsConfig, spots, sheep, true, first)
    assert(s == spots[3] and why == "in your region, away from your livestock")
    sheep[2] = { x = 3200, y = 0 }
    s, why = Pack.spot(lsConfig, spots, sheep, true, first)
    assert(s == spots[2] and why:find("outside your regions", 1, true))
    sheep[3] = { x = 5100, y = 0 }
    s, why = Pack.spot(lsConfig, spots, sheep, true, first)
    assert(s == spots[1] and why:find("every herd is close", 1, true))
    s, why = Pack.spot(lsConfig, spots, sheep, false, first)
    assert(s == spots[1] and why == "anywhere in the woods", "a random pack ignores livestock")
end)

-- A village with sheep at 0, a herd close to them and one far away inside the region. Packs come only from livestock.
local function farm(file)
    local g = game(function(c)
        c.size = { 2, 2 }
        c.arrival.frequency = "off"
        c.livestock.guaranteeDays = 5
    end, file)
    g.unit("sheep", 0, 0)
    g.unit("deer", 1000, 0, { currentRegion = g.region })
    g.far = g.unit("deer", 40000, 0, { currentRegion = g.region })
    return g
end

local function days(g, from, to)
    for d = from, to do g.day = d; g.step(0) end
end

test("keeping sheep brings a pack on the guaranteed day, far from them", function()
    local g = farm()
    days(g, 10, 14)
    assert(#g.spawned == 0)
    days(g, 15, 15)
    assert(#g.spawned == 2, "five days of sheep")
    assert(math.abs(g.spawned[1].realPos.X - 40000) < 400, "beside the far herd")
    assert(g.feed[1].descr:find("Drawn by your livestock", 1, true))
    assert(g.said("Pack placed in your region, away from your livestock") == 1)
end)

test("the livestock count survives a reload and restarts after a pack", function()
    local g = farm()
    days(g, 10, 13)
    local again = farm(g.file)
    days(again, 14, 14)
    assert(#again.spawned == 0)
    days(again, 15, 15)
    assert(#again.spawned == 2, "counted from day 10 across the reload")
    for _, h in ipairs(again.spawned) do h.dead = true end
    days(again, 16, 19)
    assert(#again.spawned == 2, "the run restarted on the pack's day")
end)

test("without livestock of your own no pack is drawn", function()
    local g = farm()
    g.units[1].dead = true
    g.unit("sheep", 0, 0, { ownerPawn = g.obj({}) })
    days(g, 10, 30)
    assert(#g.spawned == 0)
end)

io.write(count .. " tests passed\n")
