local config = require("wyrm.config")
local Encounter = require("wyrm.encounter")
local World = require("wyrm.world")
local Visual = require("wyrm.visual")
local Mask = require("wyrm.mask")
local Arrival = require("wyrm.arrival")
local Carcass = require("wyrm.carcass")
local Selfcheck = require("wyrm.selfcheck")

local selected, active, pending
local schedule = Arrival.new(config)
local function log(message)
    print("[ManorLordsDragon] " .. message .. "\n")
end

local here = debug.getinfo(1, "S").source:gsub("^@", ""):gsub("\\", "/")
local store = config.carcass.file or ((here:match("^(.*)/[^/]*/[^/]*$") or ".") .. "/carcasses.txt")
local records = Carcass.load(store)
local carcasses, attached = {}, nil   -- live carcass visuals and the world they belong to

local function stop()
    local old = active
    active, selected = nil, nil
    if not old then return end
    if old.mask then
        local ok, err = pcall(old.mask.restore, old.mask, log)
        if not ok then log("Restore failed: " .. tostring(err)) end
    end
    if old.visual then
        local ok, err = pcall(old.visual.destroy, old.visual)
        if not ok then log("Visual cleanup failed: " .. tostring(err)) end
    end
    log("Stopped")
end

local function guarded(fn)
    local ok, err = pcall(fn)
    if not ok then
        log("Aborting: " .. tostring(err))
        stop()
    end
end

local function selectNext()
    if active then log("Stop with Ctrl+Shift+F10 before selecting") return end
    local pawn = World.player()
    local groups, ids, defenders = World.scan(pawn)
    if #ids == 0 then
        selected = nil
        log("No confirmed enemy soldiers. Run the Ctrl+Shift+F1 self-check")
        return
    end
    local index = 1
    for i, id in ipairs(ids) do
        if selected and id == selected.id then index = i % #ids + 1 end
    end
    selected = groups[ids[index]]
    local unit = selected.units[1]
    log(("Selected enemy %d/%d: squad %d, %d soldiers near (%.0f, %.0f), %d player soldiers")
        :format(index, #ids, selected.id, #selected.units, unit.realPos.X, unit.realPos.Y, #defenders))
end

local function preview()
    stop()
    local pawn = World.player()
    local pose = World.nearOx(pawn)
    active = { visual = Visual.spawn(pawn:GetWorld(), config, pose, "idle") }
    log(("Idle preview near an ox at (%.0f, %.0f, %.0f). Ctrl+Shift+F10 removes it"):format(pose.x, pose.y, pose.z))
end

local function glide(session)
    if session ~= active then return end
    session.visual:glide(World.time(session.pawn))
    ExecuteInGameThreadWithDelay(config.frameMs, function()
        guarded(function() glide(session) end)
    end)
end

-- Gold only for a wrapped squad: in observe and follow it is still an ordinary raid.
local function fallen(session, frame)
    if session.mode == "observe" then return end
    local p = frame.pose
    local record = { lord = World.lord(session.pawn), day = World.calendar(), x = p.x, y = p.y, z = p.z, yaw = p.yaw }
    if session.mode == "wrap" and config.carcass.gold > 0 then
        World.reward(session.pawn, config.carcass.gold)
        log(("The dragon is dead. Treasury +%d"):format(config.carcass.gold))
    end
    records[#records+1] = record
    Carcass.save(store, records)
    session.record = record
end

-- The body stays. The fallen proxy soldiers stay hidden beneath it, so the mask is dropped, not restored.
local function rest(session)
    if session.visual and session.record then
        carcasses[#carcasses+1] = { record = session.record, visual = session.visual }
        attached = attached or session.world
        session.visual = nil
        session.mask = nil
        log("The carcass will rot over the coming days")
    end
    stop()
end

local function tick(session)
    if session ~= active then return end
    local members, soldiers, targets = World.sample(session)
    local now = World.time(session.pawn)
    local visual = session.visual
    local fraction = visual and visual:progress()
    local frame = session.encounter:step(now, members, soldiers, fraction)
    if frame.died then fallen(session, frame) end
    if frame.finished then rest(session) return end
    if session.mode == "wrap" and frame.clip ~= "death" then
        assert(not frame.scattered, "formation exceeds the dragon footprint")
    end
    if session.mode ~= "observe" then
        local first = not visual
        if first then
            visual = Visual.spawn(session.world, config, frame.pose, false)
            session.visual = visual
        end
        visual:show(frame, now)
        if first then glide(session) end
    end
    if session.mode == "wrap" then
        session.mask = session.mask or Mask.new(session.group.units, config)
        session.mask:apply()
    end
    if frame.clip ~= session.lastClip or frame.fits ~= session.lastFit then
        log(("Squad %d: %s, %d standing, footprint %s"):format(session.group.id, frame.clip,
            #members, frame.clip == "death" and "ended" or (frame.fits and "fits" or "too wide")))
        session.lastClip, session.lastFit = frame.clip, frame.fits
    end
    if frame.impact then
        log(("%s impact: %d %s"):format(frame.impact, #frame.hits, session.lethal and "targets" or "predicted hits"))
        if session.lethal then
            for _, id in ipairs(frame.hits) do World.casualty(session.pawn, targets[id]) end
        end
    end
    ExecuteInGameThreadWithDelay(config.sampleMs, function()
        guarded(function() tick(session) end)
    end)
end

local function start()
    if active then log("Already running. Stop with Ctrl+Shift+F10") return end
    assert(selected, "select an enemy squad with Ctrl+Shift+F7")
    assert(config.mode == "observe" or config.mode == "follow" or config.mode == "wrap", "invalid mode")
    assert(not config.lethal or config.mode == "wrap", "lethal requires wrap mode")
    local pawn = World.player()
    local groups, _, defenders = World.scan(pawn)
    local group = groups[selected.id]
    assert(group and World.same(group.owner, selected.owner), "selection expired, scan again")
    local roster = {}
    for _, u in ipairs(selected.units) do
        assert(World.valid(u), "selection expired, scan again")
        roster[u:GetAddress()] = true
    end
    for _, u in ipairs(group.units) do
        assert(roster[u:GetAddress()], "new soldiers in selected squad, scan again")
    end
    active = { pawn = pawn, world = pawn:GetWorld(), group = group, defenders = defenders,
               mode = config.mode, lethal = config.lethal == true, dead = {}, encounter = Encounter.new(config) }
    log("Starting " .. active.mode .. (active.lethal and " with real casualties" or " with simulated hits"))
    tick(active)
end

-- The raid can take a moment to appear. Wrap the smallest new hostile squad, which best fits the body.
local function adopt()
    local pawn = World.player()
    local groups, ids = World.scan(pawn)
    local pick
    for _, id in ipairs(ids) do
        if not pending.before[id] and (not pick or #groups[id].units < #pick.units) then pick = groups[id] end
    end
    if pick then
        pending = nil
        selected = pick
        log(("The dragon is squad %d with %d soldiers"):format(pick.id, #pick.units))
        guarded(start)  -- a failed start must undo the mask, as with the hotkeys
    elseif World.time(pawn) - pending.at > config.arrival.waitSeconds then
        pending = nil
        log("No new hostile squad appeared. The raid may have been refused")
    end
end

local function summon()
    if active or pending then log("A dragon is already here") return end
    local pawn = World.player()
    pending = { before = World.hostile(pawn), at = World.time(pawn) }
    World.summonRaid()
    log("Raid requested, waiting for the new hostile squad")
    adopt()
end

local function forget(record)
    for i, r in ipairs(records) do
        if r == record then table.remove(records, i) break end
    end
    Carcass.save(store, records)
end

-- Once per new day, nearby families butcher the carcass. Days missed while the game was elsewhere
-- are caught up to three at a time. A rewound day does nothing.
local function work(record, pawn, day)
    local w = config.carcass.work
    if day <= (record.workedDay or record.day) then return end
    local sites = World.workplaces(pawn, record, w)
    local shares, families = {}, 0
    for i, s in ipairs(sites) do shares[i], families = s.families, families + s.families end
    families = math.min(families, w.maxFamilies)
    local got = {}
    for d = math.max((record.workedDay or record.day) + 1, day - 2), day do
        local rot = Carcass.state(record, d, config.carcass).rot
        for _, g in ipairs(Carcass.harvest(record, rot, families, w)) do
            for i, part in ipairs(Carcass.split(g.amount, shares)) do
                if part > 0 then World.deposit(sites[i].building, g.item, part) end
            end
            got[#got+1] = ("+%d %s"):format(g.amount, g.name)
        end
    end
    record.workedDay = day
    Carcass.save(store, records)
    if #got > 0 then log(("%d families worked the carcass: %s"):format(families, table.concat(got, ", "))) end
end

-- After a load the old carcass actors are gone with their world. Rebuild this lord's carcasses that
-- died on or before today. A save from before the death shows none.
local function tend()
    if #records == 0 then return end
    local pawn = World.player()
    local world = pawn:GetWorld()
    local day = World.calendar()
    if not World.same(attached, world) then
        for _, c in ipairs(carcasses) do pcall(c.visual.destroy, c.visual) end
        carcasses, attached = {}, world
        local lord = World.lord(pawn)
        for _, r in ipairs(records) do
            -- A dragon still in its death clip becomes this carcass itself (rest), so skip its record.
            if r ~= (active and active.record) and r.lord == lord and day >= r.day
                and not Carcass.state(r, day, config.carcass).gone then
                carcasses[#carcasses+1] = { record = r, visual = Visual.carcass(world, config, r) }
            end
        end
    end
    for i = #carcasses, 1, -1 do
        local c = carcasses[i]
        local s = Carcass.state(c.record, day, config.carcass)
        if s.gone then
            c.visual:destroy()
            table.remove(carcasses, i)
            forget(c.record)
            log("A dragon carcass has rotted away")
        else
            c.visual:decay(c.record, s.rot, s.sink)
            work(c.record, pawn, day)
        end
    end
end

local function arrive()
    if pending then
        adopt()
    elseif not active and config.arrival.frequency ~= "off" then
        local day, year = World.calendar()
        if schedule:due(day, year) then
            log(("A dragon comes on day %d of year %d"):format(day, year))
            summon()
        end
    end
end

-- Each check reports a new problem once, and one failing check never blocks the other.
local problems = {}
local function quietly(name, fn)
    local ok, err = pcall(fn)
    local text = not ok and tostring(err) or nil
    if text and text ~= problems[name] then log(name .. ": " .. text) end
    problems[name] = text
    return ok
end

-- Runs for the whole session, including menus, where reading the village fails quietly.
local function watch()
    quietly("Carcass check", tend)
    if not quietly("Arrival check", arrive) then pending = nil end
    ExecuteInGameThreadWithDelay(1000, watch)
end

local function bind(key, action)
    RegisterKeyBind(key, {ModifierKey.CONTROL, ModifierKey.SHIFT}, function()
        ExecuteInGameThread(function() guarded(action) end)
    end)
end

-- Shared with the other mods in this collection: each one runs its own self-check.
-- F6 stays free: Sandbox Toolbox opens its panel on F6, whatever modifiers are held.
bind(Key.F1, function() Selfcheck.run(log, Selfcheck.probes(log, config, records)) end)
bind(Key.F7, selectNext)
bind(Key.F8, preview)
bind(Key.F9, start)
bind(Key.F10, stop)
bind(Key.F11, summon)
RegisterLoadMapPreHook(function()
    stop()
    for _, c in ipairs(carcasses) do pcall(c.visual.destroy, c.visual) end
    carcasses, attached = {}, nil
    pending = nil
    schedule:reset()
end)
watch()
log(("Ready (%s, dragons %s). Ctrl+Shift plus F1 self-check, F7 select, F8 preview, F9 start, F10 stop, F11 summon")
    :format(config.mode, config.arrival.frequency))
