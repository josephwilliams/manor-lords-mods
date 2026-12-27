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

function Arrival:reset()
    self.day = nil
end

return Arrival
