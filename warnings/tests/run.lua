package.path = "mod/ManorLordsWarnings/Scripts/?.lua;tests/?.lua;" .. package.path
local Forecast = require("warn.forecast")
local game = require("game")
local count = 0
local function test(title, run)
    run()
    count = count + 1
    io.write("ok " .. count .. " - " .. title .. "\n")
end

-- Consumption entries as World.families returns them (EItemCategory, EItemSubcategory).
local function e(category, subcategory, d) return { category = category, subcategory = subcategory, daysLeft = d } end
local function clothes(d) return e(4, 19, d) end
local function ale(d) return e(4, 21, d) end

test("shipping defaults: clothes, shoes and ale on, entries in the news feed", function()
    local c = require("warn.config")
    assert(c.days == 10 and c.marketBelow == 0 and c.feed.tag == "storage")
    local keys = {}
    for _, n in ipairs(c.needs) do assert(n.on); keys[#keys+1] = n.key end
    assert(table.concat(keys, ",") == "clothes,shoes,ale", "food and fuel are the game's own warnings")
end)

test("a family is due inside the window only", function()
    local need = { subcategory = 19 }
    assert(Forecast.due(need, { clothes(10) }, 10) == 10)
    assert(Forecast.due(need, { clothes(8), clothes(3) }, 10) == 3, "the soonest countdown")
    assert(not Forecast.due(need, { clothes(11) }, 10))
    assert(not Forecast.due(need, { clothes(-1) }, 10))
    assert(not Forecast.due(need, { ale(1) }, 10), "another subcategory")
end)

test("the market is asked only when someone is due, and stocked goods stay quiet", function()
    local cfg = { days = 10, marketBelow = 0, needs = { { key = "clothes", label = "clothes", on = true, subcategory = 19 } } }
    local asked = 0
    local function fam(home, ...) return { home = home, entries = { ... } } end
    local found = Forecast.check(cfg, { fam("a", clothes(30)) }, function() asked = asked + 1; return 0 end)
    assert(#found == 0 and asked == 0)
    local three = { fam("a", clothes(5)), fam("b", clothes(2)), fam("c", clothes(40)) }
    found = Forecast.check(cfg, three, function() asked = asked + 1; return 60 end)
    assert(#found == 0 and asked == 1)
    found = Forecast.check(cfg, three, function() return 0 end)
    assert(#found == 1 and found[1].families == 2 and found[1].supply == 0)
    assert(found[1].home == "b", "points at the house that runs out first")
end)

test("a warning turned off is never checked", function()
    local cfg = { days = 10, marketBelow = 0, needs = { { key = "ale", label = "ale", on = false, subcategory = 21 } } }
    local found = Forecast.check(cfg, { { home = "a", entries = { ale(1) } } }, function() error("asked the market") end)
    assert(#found == 0)
end)

test("message text", function()
    local title, body = Forecast.text({ label = "clothes", families = 4, supply = 0 }, "Wirnitz", 10)
    assert(title == "Running out of Clothes!", title)
    assert(body == "4 families in Wirnitz need clothes within 10 days, and the market has none.", body)
    _, body = Forecast.text({ label = "ale", families = 1, supply = 20 }, "Hof", 7)
    assert(body == "1 family in Hof needs ale within 7 days, and the market covers only 20%.", body)
end)

test("warns once per shortage, checks once per day, warns again if it comes back", function()
    local g = game()
    local r = g.region("Wirnitz", { { clothes(3) }, { clothes(5) }, { ale(50) } })
    g.step()
    assert(g.said("Running out of Clothes!: 2 families in Wirnitz need clothes") == 1)
    local calls = r.supplyCalls
    g.step()
    assert(r.supplyCalls == calls, "same day: no second check")
    g.day = 2; g.step()
    assert(g.said("Running out of Clothes") == 1, "still short: no repeat")
    r.supply["3:19"] = 100; g.day = 3; g.step()
    r.supply["3:19"] = 0; g.day = 4; g.step()
    assert(g.said("Running out of Clothes") == 2, "cleared, then short again")
end)

test("a news entry that takes you to the house running out first", function()
    local g = game()
    g.region("Hof", { { ale(6) }, { ale(2) }, { clothes(40) } })
    g.step()
    assert(#g.feed == 1, "one entry per shortage, not one per house")
    local e = g.feed[1]
    assert(e.tag == "storage" and e.text == "Running out of Ale!" and e.opens == 0)
    assert(e.descr == "2 families in Hof need ale within 10 days, and the market has none.", e.descr)
    assert(e.actor == g.homes.Hof[2] and e.pos.X == 2000 and e.pos.Y == 5 and e.pos.Z == 7)
end)

test("an empty tag keeps warnings in the log only", function()
    local g = game(function(c) c.feed.tag = "" end)
    g.region("Hof", { { ale(1) } })
    g.step()
    assert(#g.feed == 0 and g.said("Running out of Ale") == 1)
end)

test("a failing news entry still leaves the log line", function()
    local g = game()
    g.pawn.addLog = function() error("bad tag") end
    g.region("Hof", { { ale(1) } })
    g.step()
    assert(g.said("Running out of Ale") == 1 and g.said("News entry failed") == 1)
end)

test("Ctrl+Shift+F3 repeats current shortages, or says there are none", function()
    local g = game()
    g.press("F3")
    assert(g.said("No shortages coming") == 1)
    g.region("Hof", { { ale(1) } })
    g.step()
    g.press("F3")
    assert(g.said("Running out of Ale") == 2)
end)

test("a broken game call is logged once and checking continues", function()
    local g = game()
    g.region("Hof", { { ale(1) } })
    g.broken = true
    g.step(); g.step(); g.step()
    assert(g.said("Check failed") == 1 and #g.queue == 1)
    g.broken = false; g.step()
    assert(g.said("Running out of Ale") == 1, "recovers on the same day")
end)

test("loading a map forgets old warnings", function()
    local g = game()
    g.region("Hof", { { ale(1) } })
    g.step()
    g.loadMap(); g.step()
    assert(g.said("Running out of Ale") == 2)
end)

test("families with no living member are skipped", function()
    local g = game()
    g.region("Hof", { { ale(1), dead = true } })
    g.step()
    assert(g.said("Running out") == 0 and g.said("Check failed") == 0)
end)

test("each region is warned separately", function()
    local g = game()
    g.region("Hof", { { ale(1) } })
    g.region("Wirnitz", { { ale(2) } })
    g.step()
    assert(g.said("in Hof needs ale") == 1 and g.said("in Wirnitz needs ale") == 1)
end)

test("the self-check passes in a ready village and adds one news entry", function()
    local g = game()
    g.region("Wirnitz", { { clothes(5), e(4, 20, 30), ale(2) }, { clothes(40) } }, { ["3:19"] = 0, ["3:20"] = 40, ["3:21"] = 100 })
    g.region("Brennen", { { ale(1) } })
    g.press("F1")
    assert(g.said("Self-check done: 9 passed, 0 failed") == 1, "every probe passes")
    assert(g.said("PASS your regions: Wirnitz, Brennen") == 1 and g.said("PASS families: Wirnitz 2, Brennen 1") == 1)
    assert(g.said("PASS countdowns for each need: subcategories seen: 19 20 21") == 1)
    assert(g.said("PASS families due within 10 days: clothes 1, shoes 0, ale 2") == 1)
    assert(g.said("PASS market supply in the first region: clothes 0%, shoes 40%, ale 100%") == 1)
    assert(#g.feed == 1 and g.feed[1].text == "Warnings self-check" and g.feed[1].actor == g.homes.Wirnitz[1])
end)

test("the self-check names what is missing and keeps going", function()
    local g = game()
    g.region("Wirnitz", { { clothes(5) } }, { ["3:19"] = 250 })
    g.press("F1")
    assert(g.said("FAIL countdowns for each need: no countdowns for shoes 20, ale 21. Subcategories seen: 19") == 1)
    assert(g.said("FAIL market supply in the first region: clothes supply is 250") == 1)
    assert(g.said("PASS news feed") == 1 and g.said("Self-check done: 7 passed, 2 failed") == 1)
end)

test("the self-check without families fails those probes only", function()
    local g = game()
    g.region("Wirnitz", { { clothes(5), dead = true } })
    g.press("F1")
    assert(g.said("FAIL families: no families with a living member") == 1)
    assert(g.said("FAIL first family's house: no families") == 1)
    assert(g.said("PASS news feed") == 1)
end)

test("a news entry that doesn't appear fails the check", function()
    local g = game()
    g.region("Wirnitz", { { clothes(5) } })
    g.pawn.addLog = function() end
    g.press("F1")
    assert(g.said("FAIL news feed: feed went from 0 to 0 entries") == 1)
end)

io.write(count .. " tests passed\n")
