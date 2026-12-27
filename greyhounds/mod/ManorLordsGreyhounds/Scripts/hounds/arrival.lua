-- Pure Lua. Decides on which game days a pack arrives. Same rule as the dragon's arrival.
local Arrival = {}
Arrival.__index = Arrival

function Arrival.new(config, random)
    return setmetatable({ config = config.arrival, random = random or math.random }, Arrival)
end

-- Call with the game's running day count. One roll per day that passed. A jump of more than a few
-- days (loading a save, another village) resynchronises without rolling.
function Arrival:due(day, year)
    local c, last = self.config, self.day
    self.day = day
    local passed = last and day - last or 0
    local every = c.averageDays[c.frequency]
    if passed < 1 or passed > 3 or not every or year < c.earliestYear then return false end
    for _ = 1, passed do
        if self.random() < 1 / every then return true end
    end
    return false
end

-- Livestock: since is the day the village's current run of keeping livestock began, or its last pack,
-- whichever is later. Returns the new since and whether a pack is due. Without livestock the run starts over.
function Arrival.drawn(config, since, day, year, livestock)
    if not livestock or not since or since > day then return day, false end
    return since, year >= config.arrival.earliestYear and day - since >= config.livestock.guaranteeDays
end

-- The game doesn't save script state, so each village's since lives in a file, one "lord<TAB>day" a line.
function Arrival.load(path)
    local out, f = {}, io.open(path, "r")
    if not f then return out end
    for line in f:lines() do
        local lord, day = line:match("^(.-)\t(%-?%d+)$")
        if lord then out[lord] = tonumber(day) end
    end
    f:close()
    return out
end

function Arrival.save(path, records)
    local lords = {}
    for lord in pairs(records) do lords[#lords+1] = lord end
    table.sort(lords)
    local f = assert(io.open(path, "w"))
    for _, lord in ipairs(lords) do f:write(lord, "\t", records[lord], "\n") end
    f:close()
end

function Arrival:reset()
    self.day = nil
end

return Arrival
