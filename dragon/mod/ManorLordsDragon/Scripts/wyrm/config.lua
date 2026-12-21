return {
    -- observe = logs only, follow = add the mesh, wrap = also hide and weaken the squad.
    mode = "observe",
    lethal = false,  -- Only valid with wrap. Actual casualties cannot be undone.
    -- A dragon arrives as one raider squad and is wrapped automatically. Ctrl+Shift+F11 summons one now.
    arrival = {
        frequency = "off",      -- off, rare, normal or frequent
        earliestYear = 2,       -- compared with the game's year, which Ctrl+Shift+F6 logs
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
    deathHold = 6,          -- seconds to leave the fallen dragon visible
    -- impact is a fraction of the actual clip. Seconds are for observation without assets.
    bite  = { range = 560, halfAngle = 40,  limit = 1, impact = 0.43, seconds = 1.5 },
    swipe = { range = 590, halfAngle = 100, limit = 3, impact = 0.57, seconds = 2.2 },
    recovery = 1.25,
}
