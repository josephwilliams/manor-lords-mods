-- Ctrl+Shift+F1: tries every game call the mod relies on and logs PASS or FAIL for each.
-- The only change it makes is one news entry.
local Forecast = require("warn.forecast")
local World = require("warn.world")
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

function Selfcheck.probes(config)
    local pawn, regions, families = nil, nil, {}
    local function each(fn)
        local parts = {}
        for _, need in ipairs(config.needs) do
            if need.on then parts[#parts+1] = need.label .. " " .. fn(need) end
        end
        return table.concat(parts, ", ")
    end
    return {
        { "village", function() pawn = World.player() end },
        { "calendar", function() return "day " .. World.day() end },
        { "your regions", function()
            regions = World.regions(pawn)
            assert(#regions > 0, "no regions")
            local names = {}
            for _, r in ipairs(regions) do names[#names+1] = World.name(r) end
            return table.concat(names, ", ")
        end },
        { "families", function()
            local parts, total = {}, 0
            for _, r in ipairs(regions) do
                for _, f in ipairs(World.families(r)) do families[#families+1] = f end
                parts[#parts+1] = ("%s %d"):format(World.name(r), #families - total)
                total = #families
            end
            assert(total > 0, "no families with a living member")
            return table.concat(parts, ", ")
        end },
        { "countdowns for each need", function()
            local seen, missing = {}, {}
            for _, f in ipairs(families) do
                for _, e in ipairs(f.entries) do seen[e.subcategory] = true end
            end
            for _, need in ipairs(config.needs) do
                if need.on and not seen[need.subcategory] then missing[#missing+1] = need.label .. " " .. need.subcategory end
            end
            local all = {}
            for sub in pairs(seen) do all[#all+1] = tostring(sub) end
            table.sort(all)
            assert(#missing == 0, ("no countdowns for %s. Subcategories seen: %s"):format(table.concat(missing, ", "), table.concat(all, " ")))
            return "subcategories seen: " .. table.concat(all, " ")
        end },
        { "families due within " .. config.days .. " days", function()
            return each(function(need)
                local n = 0
                for _, f in ipairs(families) do if Forecast.due(need, f.entries, config.days) then n = n + 1 end end
                return n
            end)
        end },
        { "first family's house", function()
            assert(families[1], "no families")
            local at = families[1].home:K2_GetActorLocation()
            return ("at %.0f, %.0f"):format(at.X, at.Y)
        end },
        { "market supply in the first region", function()
            return each(function(need)
                local v = World.supply(regions[1], need)
                assert(type(v) == "number" and v >= 0 and v <= 100, need.label .. " supply is " .. tostring(v))
                return v .. "%"
            end)
        end },
        { "news feed", function()
            local before = World.feed(pawn)
            World.notify(pawn, config.feed, "Warnings self-check",
                "If this sentence reads correctly, plain text works in the news feed. Click it to go to a house.", families[1] and families[1].home)
            local after = World.feed(pawn)
            assert(#after == #before + 1, ("feed went from %d to %d entries"):format(#before, #after))
            local tags = {}
            for _, e in ipairs(before) do tags[#tags+1] = e.Tag:ToString() end
            return "entry added. Check it reads as written. Tags already in the feed: " .. (#tags > 0 and table.concat(tags, ", ") or "none")
        end },
    }
end

return Selfcheck
