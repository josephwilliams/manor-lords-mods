local config = require("warn.config")
local Forecast = require("warn.forecast")
local World = require("warn.world")
local Selfcheck = require("warn.selfcheck")

local function log(message)
    print("[ManorLordsWarnings] " .. message .. "\n")
end

local state, lastDay, problem = {}, nil, nil

local function announce(pawn, place, w)
    local title, body = Forecast.text(w, place, config.days)
    log(title .. ": " .. body)
    local ok, err = pcall(World.notify, pawn, config.feed, title, body, w.home)
    if not ok then log("News entry failed: " .. tostring(err)) end
end

-- force: repeat every current warning, not only new ones.
local function check(force)
    local pawn, any = World.player(), false
    for _, r in ipairs(World.regions(pawn)) do
        local place = World.name(r)
        local found = Forecast.check(config, World.families(r), function(need) return World.supply(r, need) end)
        local new = Forecast.fresh(state, place, found)
        for _, w in ipairs(force and found or new) do announce(pawn, place, w); any = true end
    end
    if force and not any then log("No shortages coming") end
end

local function daily()
    local day = World.day()
    if day == lastDay then return end
    check(false)
    lastDay = day
end

local function watch()
    local ok, err = pcall(daily)
    local text = not ok and tostring(err) or nil
    if text and text ~= problem then log("Check failed: " .. text) end
    problem = text
    ExecuteInGameThreadWithDelay(config.checkMs, watch)
end

local function bind(key, action)
    RegisterKeyBind(key, {ModifierKey.CONTROL, ModifierKey.SHIFT}, function()
        ExecuteInGameThread(function()
            local ok, err = pcall(action)
            if not ok then log("Failed: " .. tostring(err)) end
        end)
    end)
end

bind(Key.F3, function() check(true) end)
-- Shared with the other mods in this collection: each one runs its own self-check.
bind(Key.F1, function() Selfcheck.run(log, Selfcheck.probes(config)) end)

RegisterLoadMapPreHook(function()
    state, lastDay, problem = {}, nil, nil
end)

ExecuteInGameThreadWithDelay(config.checkMs, watch)
log("Loaded. Ctrl+Shift+F1 self-check, Ctrl+Shift+F3 shows coming shortages.")
