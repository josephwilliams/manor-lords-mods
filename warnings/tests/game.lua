-- A fake UE4SS and Manor Lords, just enough for the warnings mod.
local MAIN = "mod/ManorLordsWarnings/Scripts/main.lua"

local function arr(t)
    return { ForEach = function(_, f) for i, v in ipairs(t) do f(i, { get = function() return v end }) end end }
end
local function obj(t)
    t = t or {}
    if t.IsValid == nil then t.IsValid = function() return true end end
    return t
end

-- tweak(config) runs before the mod loads. Returns the fake game state g.
return function(tweak)
    local g = { logs = {}, queue = {}, keys = {}, feed = {}, hooks = {}, day = 1, regions = {}, homes = {} }

    -- families: list of { {category=, subcategory=, daysLeft=}, ..., dead = bool }. Family i lives in
    -- house g.homes[name][i], at X = 1000 * i.
    -- supply: { ["requirement:subcategory"] = percent }, missing means 0.
    function g.region(name, families, supply)
        local r = obj({ supplyCalls = 0, supply = supply or {} })
        r.getRegionName = function() return { ToString = function() return name end } end
        local list, data = {}, {}
        g.homes[name] = {}
        for i, f in ipairs(families) do
            local unit = obj({ workerFamilyID = 100 + i })
            if f.dead then unit.IsValid = function() return false end end
            local home = obj({ K2_GetActorLocation = function() return { X = 1000 * i, Y = 5, Z = 7 } end })
            g.homes[name][i] = home
            list[#list+1] = { familyMembers = arr({ unit }), familyHome = home }
            data[100 + i] = f
        end
        r.workerFamilies = arr(list)
        r.GetFamilyConsumptionData = function(_, id)
            if g.broken then error("GetFamilyConsumptionData missing") end
            local out = {}
            for _, e in ipairs(data[id]) do out[#out+1] = { itemCategory = e.category, ItemSubcategory = e.subcategory, daysLeft = e.daysLeft } end
            return arr(out)
        end
        r.getMarketPercentageSupplied = function(_, req, sub)
            r.supplyCalls = r.supplyCalls + 1
            return r.supply[req .. ":" .. sub] or 0
        end
        g.regions[#g.regions+1] = r
        return r
    end

    g.pawn = obj({ isMainPlayer = true })
    g.pawn.getAllCommandedRegions = function() return arr(g.regions) end
    g.pawn.addLog = function(_, tag, text, descr, opens, pos, actor)
        g.feed[#g.feed+1] = { tag = tag.name, text = text, descr = descr, opens = opens, pos = pos, actor = actor }
    end
    g.pawn.getLog = function()
        local out = {}
        for _, e in ipairs(g.feed) do out[#out+1] = { Tag = { ToString = function() return e.tag end } } end
        return arr(out)
    end
    g.engine = obj({ getDaysTotal = function() return g.day end })

    Key = setmetatable({}, { __index = function(_, k) return k end })
    ModifierKey = { CONTROL = "CONTROL", SHIFT = "SHIFT" }
    RegisterKeyBind = function(key, _, fn) g.keys[key] = fn end
    ExecuteInGameThread = function(fn) fn() end
    ExecuteInGameThreadWithDelay = function(_, fn) g.queue[#g.queue+1] = fn end
    RegisterLoadMapPreHook = function(fn) g.hooks[#g.hooks+1] = fn end
    FName = function(s) return { name = s } end
    FindFirstOf = function(name) if name == "RTSMultiEngineCPP" then return g.engine end end
    StaticFindObject = function() return nil end
    print = function(s) g.logs[#g.logs+1] = (s:gsub("\n$", "")) end
    package.loaded["UEHelpers"] = { GetPlayerController = function() return obj({ Pawn = g.pawn }) end }

    for k in pairs(package.loaded) do if k:match("^warn%.") then package.loaded[k] = nil end end
    g.config = require("warn.config")
    if tweak then tweak(g.config) end
    dofile(MAIN)

    -- Run everything scheduled so far, once.
    function g.step()
        local due = g.queue
        g.queue = {}
        for _, fn in ipairs(due) do fn() end
    end
    function g.press(key) g.keys[key]() end
    function g.loadMap() for _, h in ipairs(g.hooks) do h() end end
    function g.said(pattern)
        local n = 0
        for _, l in ipairs(g.logs) do if l:find(pattern, 1, true) then n = n + 1 end end
        return n
    end
    return g
end
