package.path = "mod/ManorLordsDragon/Scripts/?.lua;tests/?.lua;" .. package.path
local config = require("wyrm.config")
local Encounter = require("wyrm.encounter")
local Arrival = require("wyrm.arrival")
local Carcass = require("wyrm.carcass")
local game = require("game")
local count = 0
local function test(title, run)
    run()
    count = count + 1
    print("ok " .. count .. " - " .. title)
end
local function p(id, x, y, yaw, z) return {id=id, x=x, y=y or 0, yaw=yaw or 0, z=z or 0} end
local unit = { p(1, 0) }
local front = { p(2, 410), p(3, 310) }

test("shipping defaults are read-only", function()
    assert(config.mode == "observe" and config.lethal == false)
end)

test("shipping defaults spawn no dragons", function()
    assert(config.arrival.frequency == "off")
    local a = Arrival.new(config, function() return 0 end)
    a:due(1, 9)
    assert(not a:due(2, 9))
end)

test("arrival rolls once per passed day after the earliest year", function()
    local rolls = 0
    local c = { arrival = { frequency = "normal", earliestYear = 2, averageDays = { normal = 4 } } }
    local a = Arrival.new(c, function() rolls = rolls + 1 return 0.5 end)
    assert(not a:due(10, 1) and not a:due(11, 1) and rolls == 0)
    assert(not a:due(12, 2) and rolls == 1)
    assert(not a:due(14, 2) and rolls == 3)
    assert(not a:due(400, 2) and not a:due(390, 2) and rolls == 3)
    a = Arrival.new(c, function() return 0.2 end)
    a:due(1, 2)
    assert(a:due(2, 2))
end)

test("centroid, angular wraparound, walk and footprint", function()
    local e = Encounter.new(config)
    local f = e:step(0, {p(1,-30,0,179),p(2,30,0,-179)}, {})
    assert(f.pose.x == 0 and math.abs(f.pose.yaw) == 180 and f.clip == "idle" and f.fits)
    f = e:step(1, {p(1,160,-600),p(2,160,600)}, {})
    assert(f.clip == "walk" and f.pose.speed > 140 and f.pose.speed < 160 and not f.fits)
end)

test("a casualty or an about-turn eases the body instead of snapping it", function()
    local e = Encounter.new(config)
    e:step(0, {p(1,-200), p(2,200)}, {})
    local f = e:step(0.1, {p(2,200,0,180)}, {})
    assert(f.pose.x > 0 and f.pose.x < 60)
    assert(math.abs(f.pose.yaw) <= config.turnRate * 0.1 + 1e-6)
    for i = 2, 60 do f = e:step(i / 10, {p(2,200,0,180)}, {}) end
    assert(math.abs(f.pose.x - 200) < 1 and math.abs(f.pose.yaw) > 179 and f.clip == "idle")
end)

test("one straggler is tolerated, a lasting split is not", function()
    local e = Encounter.new(config)
    local squad = { p(1,0), p(2,50), p(3,-50), p(4,0,60), p(5,0,-60) }
    e:step(0, squad, {})
    squad[5] = p(5,0,-600)
    for i = 1, 60 do assert(e:step(i / 10, squad, {}).fits) end
    squad[4] = p(4,0,600)
    local f = e:step(6.1, squad, {})
    assert(not f.fits and not f.scattered)
    assert(e:step(6.2 + config.strayLimit, squad, {}).scattered)
end)

test("bite picks the nearest soldier once and respects recovery", function()
    local e = Encounter.new(config)
    assert(e:step(0, unit, front).clip == "bite")
    assert(#e:step(0.2, unit, front).hits == 0)
    local f = e:step(0.8, unit, front)
    assert(#f.hits == 1 and f.hits[1] == 3)
    assert(#e:step(0.8, unit, front).hits == 0)
    assert(e:step(1.6, unit, front).clip == "idle")
    assert(e:step(2.0, unit, front).clip == "idle")
    assert(e:step(3.0, unit, front).clip == "bite")
end)

test("tail swipe rotates with the body, caps targets and ignores high ground", function()
    local e = Encounter.new(config)
    local facing = { p(1,0,0,90) }
    local men = { p(5,0,-300), p(4,0,-140), p(3,0,-220), p(2,0,-400), p(6,0,160), p(7,0,-30,0,400) }
    assert(e:step(0, facing, men).clip == "swipe")
    assert(table.concat(e:step(1.5, facing, men).hits, ",") == "4,3,5")
end)

test("a dodge during wind-up misses even across a long frame", function()
    local e = Encounter.new(config)
    e:step(0, unit, front)
    local f = e:step(3, unit, {p(2,590), p(3,-100)})
    assert(f.impact == "bite" and #f.hits == 0)
end)

test("death interrupts a pending attack and holds the last pose", function()
    local e = Encounter.new(config)
    e:step(0, unit, front)
    local f = e:step(1, {}, front)
    assert(f.clip == "death" and f.pose.x == 0 and not f.finished and #f.hits == 0)
    assert(e:step(1+config.deathHold, {}, front).finished)
end)

test("observation works without a model and leaves every unit intact", function()
    local g = game()
    g.start()
    g.step(0.9)
    assert(g.logged("1 predicted hits") and not g.actor)
    for _, u in ipairs(g.units) do assert(not u.dead and not u.bHidden and u.att == 17) end
end)

test("ox preview needs only idle and mesh, then cleans up", function()
    local g = game()
    g.missing = "A_Walk"
    g.keys[8]()
    assert(g.actor.pos.Y == 500 and g.actor.pos.X == g.ox.realPos.X and not g.actor.collision)
    assert(g.actor.SkeletalMeshComponent.clip.name:find("A_Idle"))
    g.keys[10]()
    assert(g.actor.destroyed and not g.ox.bHidden)
end)

test("missing clip or mismatched skeleton cannot hide a squad", function()
    for _, problem in ipairs({"missing","badRig"}) do
        local g = game("wrap")
        if problem == "missing" then g.missing = "A_Death" else g.badRig = g.pawn end
        g.start()
        assert(g.logged("Aborting") and not g.actor and not g.a.bHidden and g.a.att == 17)
    end
end)

test("follow moves the visual without mutating the enemy", function()
    local g = game("follow")
    g.start()
    g.a.realPos.X, g.b.realPos.X = 75, 275
    g.step(0.1)
    local last = g.actor.pos.X
    for i = 2, 40 do
        g.step(i / 10)
        assert(g.actor.pos.X >= last and g.actor.pos.X - last < 60)
        last = g.actor.pos.X
    end
    assert(math.abs(last - 175) < 1 and not g.a.bHidden and g.b.att == 17)
end)

test("the visual moves between combat samples", function()
    local g = game("follow")
    g.start()
    g.a.realPos.X, g.b.realPos.X = 0, 200
    g.step(0.1)
    local before, glide = g.actor.pos.X, nil
    for _, fn in ipairs(g.queue) do
        g.now = 0.15
        g.queue = {}
        fn()
        if g.actor.pos.X ~= before then glide = true break end
    end
    assert(glide)
end)

test("clips unloaded by the engine are found again when needed", function()
    local g = game("wrap")
    g.start()
    for _, clip in ipairs(g.clips) do clip.destroyed = true end
    g.a.dead, g.b.dead = true, true
    g.step(0.1)
    assert(not g.logged("Aborting") and g.actor.SkeletalMeshComponent.clip.name:find("A_Death"))
end)

test("mask, reapply and restore slots, banners, stats and prior hidden state", function()
    local g = game("wrap")
    g.b.bHidden, g.b.banner.bHiddenInGame = true, true
    g.start()
    assert(g.a.bHidden and g.a.banner.bHiddenInGame and not g.b.visible[1])
    assert(g.a.morale == config.moraleFloor and g.b.baseAttack == 0)
    assert(not g.player.bHidden and not g.neutral.bHidden and not g.villager.bHidden)
    g.a.visible[1], g.a.att = true, 12
    g.step(0.1)
    assert(not g.a.visible[1] and g.a.att == 0)
    g.loadMap()
    assert(not g.a.bHidden and not g.a.banner.bHiddenInGame and g.a.visible[1] and not g.a.visible[6])
    assert(g.a.att == 17 and g.b.baseAttack == 12 and g.a.morale == 53 and g.actor.destroyed)
    assert(g.b.bHidden and g.b.banner.bHiddenInGame)
    g.step(0.2)
    assert(#g.queue == 1)  -- only the arrival watch keeps running
end)

test("partial mask failure rolls back every touched soldier", function()
    local g = game("wrap")
    function g.b:hideVAMPSLot() error("simulated renderer failure") end
    g.start()
    assert(g.logged("simulated renderer failure") and g.actor.destroyed)
    assert(g.a.visible[0] and not g.a.bHidden and not g.a.banner.bHiddenInGame and g.b.att == 17)
end)

test("unknown or conflicting allegiance fails closed", function()
    for _, field in ipairs({"enemySquads","commandedSquads"}) do
        local g = game("wrap")
        g.pawn[field] = nil
        g.start()
        assert(g.logged("Aborting") and not g.actor)
    end
    local g = game("wrap")
    g.pawn.enemySquads[1] = 1
    g.start()
    assert(g.logged("conflicting ownership") and not g.actor)
end)

test("ownership changes and dispersal both stop and restore", function()
    for _, reason in ipairs({"ownership","dispersal","missing"}) do
        local g = game("wrap")
        g.start()
        if reason == "ownership" then g.a.ownerPawn = g.pawn
        elseif reason == "dispersal" then g.a.realPos.Y = 900
        else g.a.destroyed = true end
        g.step(0.1)
        if reason == "dispersal" then
            assert(not g.logged("Aborting") and g.b.bHidden)
            g.step(0.2 + config.strayLimit)
        end
        assert(g.logged("Aborting") and not g.b.bHidden and g.b.att == 17 and g.actor.destroyed)
    end
end)

test("only explicit wrap damage can kill, driven by the playing clip", function()
    local g = game("observe", true)
    g.start()
    assert(g.logged("lethal requires wrap") and not g.player.dead)
    g = game("wrap", true)
    g.start()
    g.actor.SkeletalMeshComponent.position = 0.4
    g.step(1.5)
    assert(not g.player.dead)
    g.actor.SkeletalMeshComponent.position = 0.9
    g.step(1.6)
    assert(g.player.Tags[1] == "deathInCombat")
    assert(g.player.dead and not g.villager.dead and not g.neutral.dead and not g.ox.dead)
end)

test("a wrapped dragon pays once, then stays as a carcass over hidden bodies", function()
    local g = game("wrap")
    g.start()
    g.a.dead, g.b.dead, g.a.visible[0] = true, true, true
    g.step(0.1)
    assert(not g.a.visible[0] and g.actor.SkeletalMeshComponent.clip.name:find("A_Death"))
    assert(g.treasury == config.carcass.gold and g.logged("Treasury +" .. config.carcass.gold))
    g.step(0.2 + config.deathHold)
    g.step(0.3 + config.deathHold)
    assert(not g.actor.destroyed and not g.a.visible[0] and g.a.bHidden and not g.player.dead)
    assert(g.treasury == config.carcass.gold and g.logged("rot over the coming days"))
    local saved = Carcass.load(g.file)
    assert(#saved == 1 and saved[1].lord == "Ser Test" and saved[1].day == 100 and saved[1].x == 0)
    os.remove(g.file)
end)

test("follow leaves a carcass without gold, observe leaves nothing", function()
    for _, mode in ipairs({ "follow", "observe" }) do
        local g = game(mode)
        g.start()
        g.a.dead, g.b.dead = true, true
        g.step(0.1)
        g.step(0.2 + config.deathHold)
        assert(g.treasury == 0)
        assert(#Carcass.load(g.file) == (mode == "follow" and 1 or 0))
        if mode == "follow" then assert(not g.actor.destroyed) else assert(not g.actor) end
        os.remove(g.file)
    end
end)

test("carcass stages, record format and missing files", function()
    local c = config.carcass
    local r = { day = 10 }
    local s = Carcass.state(r, 10, c)
    assert(s.rot == 0 and s.sink == 0 and not s.gone)
    s = Carcass.state(r, 10 + c.rotDays / 2, c)
    assert(s.rot == 0.5 and s.sink == 0)
    s = Carcass.state(r, 10 + c.rotDays + c.sinkDays / 3, c)
    assert(s.rot == 1 and math.abs(s.sink - c.sinkDepth / 3) < 1e-9 and not s.gone)
    assert(Carcass.state(r, 10 + c.rotDays + c.sinkDays, c).gone)
    local records = { { lord = "Ser\tOdd\nName", day = 7, x = -1.25, y = 2, z = 3, yaw = -179.5 } }
    local back = Carcass.decode(Carcass.encode(records))
    assert(back[1].lord == "Ser Odd Name" and back[1].day == 7 and back[1].x == -1.2 and back[1].yaw == -179.5)
    assert(#Carcass.load("/nonexistent/carcasses.txt") == 0)
    assert(not pcall(Carcass.decode, "broken line\n"))
end)

test("the carcass rots by day, sinks, then rots away and is forgotten", function()
    local g = game("wrap")
    g.start()
    g.a.dead, g.b.dead = true, true
    g.step(0.1)
    g.step(0.2 + config.deathHold)
    local actor, c = g.actor, config.carcass
    local comp = actor.SkeletalMeshComponent
    local alive = 0
    for _, a in ipairs(g.spawned) do if not a.destroyed then alive = alive + 1 end end
    assert(alive == 1, "one dragon body, not a rebuilt copy beside it")
    g.days = 100 + c.rotDays // 2
    g.step(10)
    assert(comp.slots[1].params.Rot == 0.5 and comp.slots[2].params.Rot == 0.5 and actor.pos.Z == 0)
    g.days = 100 + c.rotDays + c.sinkDays // 3
    g.step(11)
    assert(comp.slots[1].params.Rot == 1 and actor.pos.Z == -c.sinkDepth / 3)
    g.days = 100 + c.rotDays + c.sinkDays
    g.step(12)
    assert(actor.destroyed and #Carcass.load(g.file) == 0 and g.logged("rotted away"))
    os.remove(g.file)
end)

test("after a load the carcass returns for its lord only, holding the death pose", function()
    local file = os.tmpname()
    Carcass.save(file, { { lord = "Ser Test", day = 90, x = 5, y = 6, z = 7, yaw = 45 },
                         { lord = "Someone Else", day = 90, x = 1, y = 1, z = 1, yaw = 0 },
                         { lord = "Ser Test", day = 150, x = 9, y = 9, z = 9, yaw = 0 } })
    local g = game("observe", false, file)
    g.step(1)
    local comp = g.actor.SkeletalMeshComponent
    assert(g.actor.pos.X == 5 and comp.clip.name:find("A_Death") and comp.position == 2 and not comp.loop)
    local first = g.actor
    g.loadMap()
    assert(first.destroyed)
    g.step(2)
    assert(g.actor ~= first and g.actor.pos.X == 5 and #Carcass.load(file) == 3)
    os.remove(file)
end)

test("summoning wraps the smallest new hostile squad", function()
    local g = game()
    g.twoSquads = true
    g.keys[11]()
    assert(#g.raids == 1 and g.raids[1].count == 1 and g.raids[1].centre.X == 0)
    assert(g.logged("The dragon is squad 4 with 2 soldiers") and g.logged("Starting observe"))
    g.keys[11]()
    assert(#g.raids == 1 and g.logged("already here"))
end)

test("a scheduled dragon arrives on a new day, a refused raid is given up", function()
    local g = game()
    local cfg = require("wyrm.config")
    cfg.arrival.frequency, cfg.arrival.averageDays.frequent = "frequent", 1
    g.step(1)
    assert(#g.raids == 0)
    g.days = 101
    g.step(2)
    assert(#g.raids == 1 and g.logged("A dragon comes on day 101 of year 3") and g.logged("Starting observe"))
    g = game()
    g.refuse = true
    g.keys[11]()
    g.step(30)
    assert(not g.logged("Starting") and not g.logged("No new hostile"))
    g.step(30 + config.arrival.waitSeconds)
    assert(g.logged("No new hostile squad appeared"))
end)

test("menus without a village stay quiet and keep watching", function()
    local g = game()
    local cfg = require("wyrm.config")
    cfg.arrival.frequency = "rare"
    g.engine = nil
    function FindFirstOf() end
    g.step(1) g.step(2) g.step(3)
    local said = 0
    for _, m in ipairs(g.messages) do if m:find("Arrival check", 1, true) then said = said + 1 end end
    assert(said == 1 and #g.queue == 1)
end)

test("a scheduled dragon that fails mid-start leaves the squad restored", function()
    local g = game("wrap")
    local cfg = require("wyrm.config")
    cfg.arrival.frequency, cfg.arrival.averageDays.frequent = "frequent", 1
    g.failHide = true
    g.step(1)
    g.days = 101
    g.step(2)
    assert(g.logged("Aborting") and not g.raiders[1].bHidden and g.raiders[1].att == 17 and g.actor.destroyed)
end)

test("a broken carcass does not stop dragons from arriving", function()
    local file = os.tmpname()
    Carcass.save(file, { { lord = "Ser Test", day = 90, x = 5, y = 6, z = 7, yaw = 45 } })
    local g = game("observe", false, file)
    g.missing = "A_Death"
    g.loadMap()
    local cfg = require("wyrm.config")
    cfg.arrival.frequency, cfg.arrival.averageDays.frequent = "frequent", 1
    g.step(1)
    g.days = 101
    g.step(2)
    assert(g.logged("Carcass check") and g.logged("Starting observe"))
    os.remove(file)
end)

test("butchery follows the rot windows and runs out", function()
    local w = config.carcass.work
    local r = {}
    local function got(list) local t = {} for _, g in ipairs(list) do t[g.name] = g.amount end return t end
    local t = got(Carcass.harvest(r, 0.1, 3, w))
    assert(t.meat == 12 and t.hides == 3 and not t.dung)
    t = got(Carcass.harvest(r, 0.5, 2, w))
    assert(not t.meat and t.hides == 2 and t.dung == 6)
    assert(#Carcass.harvest(r, 0.5, 0, w) == 0)
    for _ = 1, 20 do Carcass.harvest(r, 0.5, 3, w) end
    assert(r.taken[3] == 20 and r.taken[300] == 60 and r.taken[147] == 12)
    assert(#Carcass.harvest(r, 0.95, 3, w) == 0)
end)

test("goods split in whole units by families", function()
    local p = Carcass.split(7, { 2, 1 })
    assert(p[1] == 5 and p[2] == 2)
    p = Carcass.split(3, { 1, 1, 1 })
    assert(p[1] == 1 and p[2] == 1 and p[3] == 1)
    p = Carcass.split(1, { 1, 3 })
    assert(p[1] == 0 and p[2] == 1)
    assert(next(Carcass.split(5, { 0, 0 })) == nil)
end)

test("work progress survives the record file, old records still load", function()
    local r = { lord = "Ser Test", day = 5, x = 1, y = 2, z = 3, yaw = 4, workedDay = 9, taken = { [147] = 12, [3] = 4 } }
    local back = Carcass.decode(Carcass.encode({ r, { lord = "B", day = 1, x = 0, y = 0, z = 0, yaw = 0 } }))
    assert(back[1].workedDay == 9 and back[1].taken[147] == 12 and back[1].taken[3] == 4)
    assert(back[2].workedDay == nil and next(back[2].taken) == nil)
    local old = Carcass.decode("Ser Test\t5\t1.0\t2.0\t3.0\t4.0\n")
    assert(old[1].day == 5 and old[1].workedDay == nil)
end)

test("nearby families butcher the carcass into their own camps", function()
    local g = game("wrap")
    local near, also = g.building(1000, 2), g.building(-1500, 2)
    local far = g.building(9000, 3)
    local rival = g.building(500, 3, { owner = g.enemy })
    local unbuilt = g.building(500, 3, { unbuilt = true })
    local other = g.building(500, 3, { type = 25 })
    g.start()
    g.a.dead, g.b.dead = true, true
    g.step(0.1)
    g.step(0.2 + config.deathHold)
    g.step(10)
    assert(next(near.stock) == nil)
    g.days = 101
    g.step(11)
    assert(near.stock[147] == 6 and also.stock[147] == 6 and near.stock[3] == 2 and also.stock[3] == 1)
    assert(not near.stock[300] and g.logged("3 families worked the carcass: +12 meat, +3 hides"))
    for _, b in ipairs({ far, rival, unbuilt, other }) do assert(next(b.stock) == nil) end
    g.days = 110
    g.step(12)
    assert(near.stock[147] + also.stock[147] == 48 and near.stock[3] + also.stock[3] == 12)
    assert(near.stock[300] + also.stock[300] == 18)
    local saved = Carcass.load(g.file)[1]
    assert(saved.workedDay == 110 and saved.taken[147] == 48 and saved.taken[300] == 18)
    g.days = 105
    g.step(13)
    assert(near.stock[147] + also.stock[147] == 48)
    os.remove(g.file)
end)

test("the self-check passes in a ready village and changes nothing", function()
    local g = game()
    g.building(500, 2)
    g.keys[1]()
    assert(g.logged("Self-check done: 8 passed, 0 failed"), "every probe passes")
    assert(g.logged("PASS village: lord Ser Test") and g.logged("PASS calendar: day 100, year 3"))
    assert(g.logged("PASS squads: 1 of your soldiers, 1 hostile squads"))
    assert(g.logged("PASS workplaces for carcass work: 1 finished, 2 families"))
    assert(g.logged("PASS dragon model and animations: mesh and 5 clips load"))
    assert(#g.raids == 0 and #g.spawned == 0 and g.treasury == 0, "no raiders, no dragon, no gold")
    assert(not g.a.bHidden and g.a.att == 17, "no squad touched")
end)

test("missing dragon art is one FAIL line and the rest still run", function()
    local g = game()
    g.missing = "SK_Wyrm"
    g.keys[1]()
    assert(g.logged("FAIL dragon model and animations: missing or wrong type: /Game/ManorLordsDragon/SK_Wyrm.SK_Wyrm"))
    assert(g.logged("PASS game fields on this build") and g.logged("Self-check done: 7 passed, 1 failed"))
end)

test("F6 is left to Sandbox Toolbox", function()
    local g = game()
    assert(g.keys[6] == nil and g.keys[1] and g.keys[7] and g.keys[11])
end)

print(count .. " tests passed")
