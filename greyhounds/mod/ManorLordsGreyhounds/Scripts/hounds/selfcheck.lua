-- Ctrl+Shift+F1: tries every game call the mod relies on and logs PASS or FAIL for each.
-- Changes it makes: one pelt added to your storehouse, one news entry, and one test greyhound that is
-- killed after keepMs, so you can look at its coat first.
local World = require("hounds.world")
local Selfcheck = {}

-- Runs each probe in order and logs PASS or FAIL with its detail, then a summary line.
function Selfcheck.run(log, probes)
    local passed, failed = 0, 0
    log("Self-check started")
    for _, p in ipairs(probes) do
        local ok, detail = pcall(p[2])
        if ok then passed = passed + 1 else failed = failed + 1; detail = tostring(detail):gsub("^[^\n]-:%d+: ", "") end
        log(("%s %s%s"):format(ok and "PASS" or "FAIL", p[1], detail ~= nil and (": " .. tostring(detail)) or ""))
    end
    log(("Self-check done: %d passed, %d failed"):format(passed, failed))
    return passed, failed
end

local function fmt(c) return ("%.3f, %.3f, %.3f"):format(c[1], c[2], c[3]) end

function Selfcheck.probes(log, config, keepMs)
    local pawn, spots, store, hound
    return {
        { "village", function()
            pawn = World.player()
            return "lord " .. World.lord(pawn)
        end },
        { "calendar", function()
            local day, year = World.calendar()
            assert(math.type(day) == "integer", "day is not a whole number: " .. tostring(day))
            return ("day %d, year %s"):format(day, tostring(year))
        end },
        { "your regions", function()
            local n = #World.regions(pawn)
            assert(n > 0, "no regions")
            return n
        end },
        { "wild herds mark the woods", function()
            spots = World.woods(pawn)
            assert(#spots > 0, "no wild deer or hares")
            local mine = 0
            for _, s in ipairs(spots) do if s.mine then mine = mine + 1 end end
            return ("%d animals, %d inside your regions"):format(#spots, mine)
        end },
        { "livestock", function()
            local _, counts = World.livestock(pawn, config.livestock.roles)
            local parts = {}
            for role, name in pairs(config.livestock.roles) do
                if counts[role] then parts[#parts+1] = counts[role] .. " " .. name end
            end
            table.sort(parts)
            return #parts > 0 and table.concat(parts, ", ") or "none kept now"
        end },
        { "your soldiers", function() return #World.soldiers(pawn) end },
        { "storage for the loot", function()
            local at, found = spots[1], {}
            for _, g in ipairs(config.loot) do
                local b, _, kind = World.nearest(pawn, g.into, at), next(g.into)
                assert(b, ("no finished %s for %s"):format(kind, g.name))
                if g == config.loot[1] then store = b end
                found[#found+1] = g.name .. " found a building"
            end
            return table.concat(found, ", ")
        end },
        { "deposit", function()
            local g = config.loot[1]
            assert(store, "needs the storage above")
            local before = World.stock(store, g.item)
            World.deposit(store, g.item, 1)
            local after = World.stock(store, g.item)
            assert(after == before + 1, ("stock went from %s to %s"):format(tostring(before), tostring(after)))
            return ("stock of %s went up by 1, and stays"):format(g.name)
        end },
        { "spawn a greyhound", function()
            local s = spots[1]
            hound = World.spawnOne(pawn, { x = s.x + config.spread, y = s.y, z = s.z, region = s.region })
            assert(hound.currentUnitRole == 14, "spawned role " .. tostring(hound.currentUnitRole))
            local p = World.position(hound)
            return ("at %.0f, %.0f"):format(p.x, p.y)
        end },
        { "coat colour", function()
            local before, want = World.coat(hound), config.coat or config.coats[1]
            World.recolour(hound, want)
            local after = World.coat(hound)
            assert(math.abs(after[1] - want[1]) < 1e-3 and math.abs(after[2] - want[2]) < 1e-3,
                "set " .. fmt(want) .. " but read " .. fmt(after))
            return ("changed from %s to %s, texture %s. Click the news entry to see if it looks different")
                :format(fmt(before), fmt(after), tostring(World.texture(hound)))
        end },
        { "news feed", function()
            local before = #World.feed(pawn)
            World.notify(pawn, config.feed, "Greyhounds self-check",
                "If this sentence reads correctly, plain text works in the news feed. Click it to see the test greyhound.", hound)
            local after = #World.feed(pawn)
            assert(after == before + 1, ("feed went from %d to %d entries"):format(before, after))
            return "entry added. Check it reads as written"
        end },
        { "greyhounds in the world", function()
            local parts = {}
            for _, u in ipairs(World.greyhounds()) do
                parts[#parts+1] = ("%s%s"):format(fmt(World.coat(u)), World.alive(u) and "" or " dead")
            end
            return #parts .. " with coats: " .. table.concat(parts, " | ")
        end },
        { ("the test greyhound dies in %d s"):format(keepMs // 1000), function()
            assert(hound, "no test greyhound")
            local h = hound
            ExecuteInGameThreadWithDelay(keepMs, function()
                local ok, err = pcall(function()
                    assert(World.alive(h), "it was already gone")
                    World.killHound(h)
                end)
                if not ok then return log("FAIL killing the test greyhound: " .. tostring(err)) end
                ExecuteInGameThreadWithDelay(3000, function()
                    local valid = World.valid(h)
                    log(("NOTE the killed test greyhound 3 s later: still there %s, dead %s, hidden %s")
                        :format(tostring(valid), valid and tostring(h.dead) or "-", valid and tostring(h.bHidden) or "-"))
                end)
            end)
        end },
    }
end

return Selfcheck
