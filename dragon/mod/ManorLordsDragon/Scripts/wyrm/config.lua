return {
    -- observe = logs only, follow = add the mesh, wrap = also hide and weaken the squad.
    mode = "observe",
    lethal = false,  -- Only valid with wrap. Actual casualties cannot be undone.
    -- A dragon arrives as one raider squad and is wrapped automatically. Ctrl+Shift+F11 summons one now.
    arrival = {
        frequency = "off",      -- off, rare, normal or frequent
        earliestYear = 2,       -- compared with the game's year, which the Ctrl+Shift+F1 self-check logs
        averageDays = { rare = 1000, normal = 500, frequent = 200 },
        waitSeconds = 60,       -- game seconds to wait for the raid to appear
    },
    sampleMs = 100,         -- combat and formation sampling
    frameMs = 16,           -- visual movement between samples
    assetRoot = "/Game/ManorLordsDragon/",
    mesh = "SK_Wyrm",
    clips = { idle = "A_Idle", walk = "A_Walk", bite = "A_Bite",
              swipe = "A_TailSwipe", death = "A_Death" },
    scale = 1.0,
    groundOffset = 0,       -- cm, mesh origin at the ground
    walkSpeed = 125,        -- cm/s covered by one second of in-place walking
    settle = 0.35,          -- seconds, lag behind the squad that absorbs jostling and casualties
    turnRate = 70,          -- maximum body turn, degrees per second
    moraleFloor = 1000,     -- experimental, tune against the target build
    halfLength = 460,       -- tolerated formation around the mesh, in cm
    halfWidth = 230,
    maxHeightDifference = 175,
    strayFraction = 0.25,   -- share of the squad allowed outside that footprint
    strayLimit = 3,         -- seconds beyond that share before wrap gives up
    deathHold = 6,          -- seconds of death animation before the body becomes a carcass
    carcass = {
        gold = 100,             -- treasury paid once when a wrapped dragon dies. Tune against mercenary prices
        rotDays = 30,           -- game days for the material's rot value to climb from 0 to 1
        sinkDays = 15,          -- then days for the body to sink and disappear
        sinkDepth = 150,        -- cm
        rotParameter = "Rot",   -- scalar parameter in the dragon's materials
        file = nil,             -- record file. Default: carcasses.txt beside the Scripts folder
        -- Families assigned to the player's own finished workplaces near the carcass butcher it once a day.
        -- Goods go into those workplaces' storage. Item numbers are from 0.8.048: check them with the Ctrl+Shift+F1 self-check.
        work = {
            workplaces = { [14] = "hunting camp" },   -- EBuildingType numbers
            reach = 4000,           -- cm from the carcass to the workplace
            maxFamilies = 3,        -- across all workplaces in reach
            yields = {              -- rot window [from, to), per family per day, and the carcass's total
                { item = 147, name = "meat",  from = 0,   to = 0.35, perFamily = 4, total = 120 },
                { item = 3,   name = "hides", from = 0,   to = 0.7,  perFamily = 1, total = 20 },
                { item = 300, name = "dung",  from = 0.3, to = 0.9,  perFamily = 3, total = 60 },
            },
        },
    },
    -- impact is a fraction of the actual clip. Seconds are for observation without assets.
    bite  = { range = 560, halfAngle = 40,  limit = 1, impact = 0.43, seconds = 1.5 },
    swipe = { range = 590, halfAngle = 100, limit = 3, impact = 0.57, seconds = 2.2 },
    recovery = 1.25,
}
