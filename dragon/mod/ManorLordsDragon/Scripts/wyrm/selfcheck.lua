-- Ctrl+Shift+F1: tries every game call the mod relies on and logs PASS or FAIL for each. Changes nothing.
-- Summoning raiders (F11) and wrapping a squad (F7, F9) are left to their own keys.
local World = require("wyrm.world")
local Visual = require("wyrm.visual")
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

-- records: the saved carcasses.
function Selfcheck.probes(log, config, records)
    local pawn
    return {
        { "village", function()
            pawn = World.player()
            return "lord " .. World.lord(pawn)
        end },
        { "calendar", function()
            local day, year = World.calendar()
            return ("day %d, year %s"):format(day, tostring(year))
        end },
        { "squads", function()
            local _, ids, defenders = World.scan(pawn)
            return ("%d of your soldiers, %d hostile squads"):format(#defenders, #ids)
        end },
        { "an ox for the F8 preview", function()
            local p = World.nearOx(pawn)
            return ("dragon would stand at %.0f, %.0f"):format(p.x, p.y)
        end },
        { "workplaces for carcass work", function()
            local sites = World.workplaces(pawn, { x = 0, y = 0 },
                { workplaces = config.carcass.work.workplaces, reach = math.huge })
            local families = 0
            for _, s in ipairs(sites) do families = families + s.families end
            return ("%d finished, %d families"):format(#sites, families)
        end },
        { "saved carcasses", function() return #records end },
        { "dragon model and animations", function()
            local _, clips = Visual.check(config)
            return ("mesh and %d clips load"):format(clips)
        end },
        { "game fields on this build", function()
            World.inspect(log)
            return "listed above"
        end },
    }
end

return Selfcheck
