return {
    -- A pack turns up at random in the woods: about 1 to 5 times in a playthrough. Ctrl+Shift+F2 summons one now.
    arrival = {
        frequency = "normal",   -- off, rare, normal or frequent
        earliestYear = 2,       -- no packs before this year, which the Ctrl+Shift+F1 self-check logs
        averageDays = { rare = 1500, normal = 800, frequent = 400 },   -- mean game days between packs
    },
    -- Livestock draws packs. Keep any of these animals for guaranteeDays in a row and a pack is certain to come,
    -- in a hunting ground inside your region but at least minDistance from every one of them. EUnitRole numbers.
    livestock = {
        roles = { [10] = "sheep", [11] = "lambs", [13] = "goats", [19] = "pigs" },
        guaranteeDays = 720,    -- game days. The self-check logs day and year, to tune this to about two years
        minDistance = 15000,    -- cm
        file = nil,             -- where each village's count is kept. Default: livestock.txt beside the Scripts folder
    },
    size = { 3, 5 },            -- hounds in a pack, smallest and largest
    spread = 300,               -- cm from the deer or hare herd the pack appears beside
    -- The game's own colour palette for the feral coat, as { X, Y, Z }. nil keeps the normal greyhound coat.
    -- Ctrl+Shift+F5 tries the candidates below on a living pack and logs each one; copy the darkest here.
    coat = nil,
    coats = {
        { 0.125, 0.125, 0 }, { 0.375, 0.125, 0 }, { 0.625, 0.125, 0 }, { 0.875, 0.125, 0 },
        { 0.125, 0.375, 0 }, { 0.375, 0.375, 0 }, { 0.625, 0.375, 0 }, { 0.875, 0.375, 0 },
        { 0.125, 0.625, 0 }, { 0.375, 0.625, 0 }, { 0.625, 0.625, 0 }, { 0.875, 0.625, 0 },
        { 0.125, 0.875, 0 }, { 0.375, 0.875, 0 }, { 0.625, 0.875, 0 }, { 0.875, 0.875, 0 },
    },
    -- Each soldier fights the nearest hound within reach. Two or more men on a hound kill it;
    -- a man alone with a hound loses.
    fight = {
        reach = 300,            -- cm
        menPerHound = 2,
        killSeconds = 3,        -- game seconds for enough men to kill a hound
        duelSeconds = 8,        -- game seconds before a lone man is killed
    },
    -- Goods per hound killed, put straight into the player's nearest building of the listed types.
    -- Item and building numbers are from 0.8.048.
    loot = {
        { item = 9,   name = "pelts",      perHound = 1, into = { [72] = "storehouse", [99] = "storehouse" } },
        { item = 330, name = "small game", perHound = 2, into = { [80] = "granary", [68] = "granary" } },
    },
    feed = { tag = "enemy" },   -- news feed tag; click goes to the pack. Empty: UE4SS.log only
    sampleMs = 500,             -- how often fights and arrival are checked
}
