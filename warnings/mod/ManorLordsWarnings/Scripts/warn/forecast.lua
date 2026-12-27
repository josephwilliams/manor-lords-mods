-- Pure rules: which needs will run out soon with nothing in the market. No game calls.
local Forecast = {}

-- Days until one family needs this good, if that is inside the window; otherwise nil.
-- entries: the family's consumption countdowns, { category, subcategory, daysLeft }.
function Forecast.due(need, entries, days)
    local soonest
    for _, e in ipairs(entries) do
        if e.subcategory == need.subcategory and e.daysLeft >= 0 and e.daysLeft <= days then
            soonest = math.min(soonest or e.daysLeft, e.daysLeft)
        end
    end
    return soonest
end

-- families: list of { home = <house>, entries = {...} }. supply(need) returns the market percent
-- and is only asked when some family is due. Each warning carries the house that runs out first.
function Forecast.check(config, families, supply)
    local found = {}
    for _, need in ipairs(config.needs) do
        if need.on then
            local n, first, home = 0, nil, nil
            for _, f in ipairs(families) do
                local d = Forecast.due(need, f.entries, config.days)
                if d then
                    n = n + 1
                    if first == nil or d < first then first, home = d, f.home end
                end
            end
            if n > 0 then
                local percent = supply(need)
                if percent <= config.marketBelow then
                    found[#found+1] = { key = need.key, label = need.label, families = n, supply = percent, home = home }
                end
            end
        end
    end
    return found
end

-- Keep only warnings that were not active last check. state[place] remembers what was.
function Forecast.fresh(state, place, found)
    local before, now, new = state[place] or {}, {}, {}
    for _, w in ipairs(found) do
        now[w.key] = true
        if not before[w.key] then new[#new+1] = w end
    end
    state[place] = now
    return new
end

-- Worded like the game's own "Running out of Food!".
function Forecast.text(w, place, days)
    local who = w.families == 1 and "1 family" or (w.families .. " families")
    local verb = w.families == 1 and "needs" or "need"
    local market = w.supply <= 0 and "the market has none" or ("the market covers only " .. w.supply .. "%")
    local title = "Running out of " .. w.label:sub(1, 1):upper() .. w.label:sub(2) .. "!"
    return title, ("%s in %s %s %s within %d days, and %s."):format(who, place, verb, w.label, days, market)
end

return Forecast
