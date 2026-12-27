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
    assert(g.said("FindAllOf failed") == 2, "the key press and one watch report")
end)

test("loading a map forgets the pack", function()
    local g = village(2)
    g.press("F2")
    g.loadMap()
    g.press("F2")
    assert(#g.spawned == 4)
end)

test("F1 reports the woods, the greyhounds and the pack", function()
    local g = village(2)
    g.press("F2")
    g.press("F1")
    assert(g.said("Day 1, year 2") == 1 and g.said("spots in the woods): 1") == 1)
    assert(g.said("Greyhound at") == 2 and g.said("Greyhounds in the world: 2. Feral pack alive: 2") == 1)
end)

io.write(count .. " tests passed\n")
