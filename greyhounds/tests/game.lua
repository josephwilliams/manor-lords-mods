-- A fake UE4SS and Manor Lords, just enough for the greyhounds mod.
local MAIN = "mod/ManorLordsGreyhounds/Scripts/main.lua"

local function arr(t)
    return { ForEach = function(_, f) for i, v in ipairs(t) do if f(i, { get = function() return v end }) then break end end end }
end

-- tweak(config) runs before the mod loads. file: the livestock record file, a fresh temp file if nil.
-- Returns the fake game state g.
return function(tweak, file)
    local g = { logs = {}, queue = {}, keys = {}, feed = {}, hooks = {}, units = {}, buildings = {},
                spawned = {}, day = 1, year = 2, time = 0 }
    local nextId = 0
    local function obj(t)
        nextId = nextId + 1
        t = t or {}
        t.id = nextId
        t.GetAddress = function(self) return self.id end
        t.IsValid = function(self) return not self.gone end
        return t
    end
    g.obj = obj

    g.lord = "Lord Test"
    g.pawn = obj({ isMainPlayer = true })
    g.pawn.lordsName = { ToString = function() return g.lord end }
    g.pawn.getLog = function() return arr(g.feed) end
    g.region = obj({})
    g.pawn.getAllCommandedRegions = function() return arr({ g.region }) end
    g.pawn.addLog = function(_, tag, text, descr, opens, pos, actor)
        g.feed[#g.feed+1] = { tag = tag.name, text = text, descr = descr, opens = opens, pos = pos, actor = actor }
    end

    -- kind: "soldier" or "villager" (the player's), "sheep" or "goat" (the player's), "deer", "hare" or "hound".
    -- fields: anything to set on the unit, such as currentRegion.
    function g.unit(kind, x, y, fields)
        local roles = { deer = 8, hare = 20, hound = 14, sheep = 10, goat = 13 }
        local mine = kind == "soldier" or kind == "villager" or kind == "sheep" or kind == "goat"
        local u = obj({ realPos = { X = x, Y = y or 0, Z = 10 }, dead = false, Tags = {}, bHidden = false,
                        isAnimal = roles[kind] ~= nil, currentUnitRole = roles[kind] or 0,
                        ownerPawn = mine and g.pawn or nil, coat = { X = 0.5, Y = 0.5, Z = 0 } })
        for k, v in pairs(fields or {}) do u[k] = v end
        u.isSoldier = function(self) return kind == "soldier" end
        u.just_die = function(self) self.dead = true end
        u.K2_GetActorLocation = function(self) return self.realPos end
        u.setVAMPColorSchemeUVsForSlot = function(self, slot, c) self.coatSlot, self.coat = slot, c end
        u.getVAMPColorSchemeUVsForSlot = function(self) return self.coat end
        u.getVAMPTextureVariationIDForSlot = function() return 0 end
        g.units[#g.units+1] = u
        return u
    end

    -- type: EBuildingType number. Records what goes in.
    function g.building(bType, x, constructed)
        local b = obj({ Data = { bType = bType, constructed = constructed ~= false }, ownerPawn = g.pawn, got = {} })
        b.K2_GetActorLocation = function() return { X = x, Y = 0, Z = 0 } end
        b.addToInventory = function(self, good) self.got[good.Type] = (self.got[good.Type] or 0) + good.amt end
        b.getStockOfGood = function(self, item) return (self.got[item] or 0) end
        g.buildings[#g.buildings+1] = b
        return b
    end

    g.engine = obj({ getDaysTotal = function() return g.day end })
    g.engine.buildingArr = { ForEach = function(_, f) for i, b in ipairs(g.buildings) do f(i, { get = function() return b end }) end end }
    g.engine.spawnAnimal = function(_, role, at, region)
        if g.noSpawn then return nil end
        local u = g.unit("hound", at.X, at.Y)
        u.spawnRole, u.spawnRegion = role, region
        g.spawned[#g.spawned+1] = u
        return u
    end
    g.weather = obj({ Year = 2 })

    Key = setmetatable({}, { __index = function(_, k) return k end })
    ModifierKey = { CONTROL = "CONTROL", SHIFT = "SHIFT" }
    RegisterKeyBind = function(key, _, fn) g.keys[key] = fn end
    ExecuteInGameThread = function(fn) fn() end
    ExecuteInGameThreadWithDelay = function(_, fn) g.queue[#g.queue+1] = fn end
    RegisterLoadMapPreHook = function(fn) g.hooks[#g.hooks+1] = fn end
    FName = function(s) return { name = s } end
    FindFirstOf = function(name)
        if name == "RTSMultiEngineCPP" then return g.engine end
        if name == "WeatherMaster" then g.weather.Year = g.year return g.weather end
    end
    FindAllOf = function(name)
        if name ~= "SMUnit" then return nil end
        if g.broken then error("FindAllOf failed") end
        return g.units
    end
    print = function(s) g.logs[#g.logs+1] = (s:gsub("\n$", "")) end
    package.loaded["UEHelpers"] = {
        GetPlayerController = function() return obj({ Pawn = g.pawn }) end,
        GetGameplayStatics = function() return { GetTimeSeconds = function() return g.time end } end,
    }

    for k in pairs(package.loaded) do if k:match("^hounds%.") then package.loaded[k] = nil end end
    g.config = require("hounds.config")
    g.file = file or os.tmpname()
    g.config.livestock.file = g.file
    if tweak then tweak(g.config) end
    dofile(MAIN)

    -- Run everything scheduled so far, once, after seconds of game time.
    function g.step(seconds)
        g.time = g.time + (seconds or 0)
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
