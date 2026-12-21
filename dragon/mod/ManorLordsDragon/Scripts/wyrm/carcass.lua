-- Pure Lua apart from file access. The game does not save actors spawned by a script, so the mod
-- keeps its own record of each carcass and rebuilds it after a load.
local Carcass = {}

-- Rot climbs to 1 over rotDays, then the body sinks over sinkDays and is gone.
function Carcass.state(record, day, c)
    local age = math.max(0, day - record.day)
    local sinking = math.max(0, age - c.rotDays)
    return { rot = math.min(1, age / c.rotDays),
             sink = math.min(1, sinking / c.sinkDays) * c.sinkDepth,
             gone = age >= c.rotDays + c.sinkDays }
end

-- One day of butchery. Every good whose rot window is open yields perFamily for each family,
-- until that good's total is used up. Updates record.taken.
function Carcass.harvest(record, rot, families, work)
    record.taken = record.taken or {}
    local out = {}
    if families <= 0 then return out end
    for _, y in ipairs(work.yields) do
        if rot >= y.from and rot < y.to then
            local amount = math.min(y.total - (record.taken[y.item] or 0), y.perFamily * families)
            if amount > 0 then
                record.taken[y.item] = (record.taken[y.item] or 0) + amount
                out[#out+1] = { item = y.item, name = y.name, amount = amount }
            end
        end
    end
    return out
end

-- Whole units in proportion to shares. The remainder goes to the largest shares first.
function Carcass.split(amount, shares)
    local total, parts, order = 0, {}, {}
    for i, s in ipairs(shares) do total, order[i] = total + s, i end
    if total == 0 then return parts end
    local given = 0
    for i, s in ipairs(shares) do
        parts[i] = amount * s // total
        given = given + parts[i]
    end
    table.sort(order, function(a, b) return shares[a] > shares[b] or (shares[a] == shares[b] and a < b) end)
    for k = 1, amount - given do parts[order[k]] = parts[order[k]] + 1 end
    return parts
end

-- One carcass per line: lord, death day, x, y, z, yaw, last worked day (-1 for none) and goods taken
-- as item:amount pairs (- for none). Tabs and line breaks in names become spaces.
function Carcass.encode(records)
    local lines = {}
    for _, r in ipairs(records) do
        local taken = {}
        for item, amount in pairs(r.taken or {}) do taken[#taken+1] = ("%d:%d"):format(item, amount) end
        table.sort(taken)
        lines[#lines+1] = table.concat({ (r.lord:gsub("[\t\r\n]", " ")), ("%d"):format(r.day),
            ("%.1f"):format(r.x), ("%.1f"):format(r.y), ("%.1f"):format(r.z), ("%.1f"):format(r.yaw),
            ("%d"):format(r.workedDay or -1), #taken > 0 and table.concat(taken, ",") or "-" }, "\t")
    end
    return table.concat(lines, "\n") .. (#lines > 0 and "\n" or "")
end

function Carcass.decode(text)
    local records = {}
    for line in text:gmatch("[^\n]+") do
        local f = {}
        for field in (line .. "\t"):gmatch("([^\t]*)\t") do f[#f+1] = field end
        local r = { lord = f[1], day = math.tointeger(tonumber(f[2] or "")), x = tonumber(f[3] or ""),
                    y = tonumber(f[4] or ""), z = tonumber(f[5] or ""), yaw = tonumber(f[6] or ""), taken = {} }
        assert((#f == 6 or #f == 8) and r.day and r.x and r.y and r.z and r.yaw, "unreadable carcass record: " .. line)
        if #f == 8 then
            local worked = math.tointeger(tonumber(f[7]))
            assert(worked, "unreadable carcass record: " .. line)
            r.workedDay = worked >= 0 and worked or nil
            if f[8] ~= "-" then
                for item, amount in f[8]:gmatch("(%d+):(%d+)") do r.taken[tonumber(item)] = tonumber(amount) end
            end
        end
        records[#records+1] = r
    end
    return records
end

function Carcass.load(path)
    local file = io.open(path, "r")
    if not file then return {} end
    local text = file:read("a")
    file:close()
    return Carcass.decode(text)
end

function Carcass.save(path, records)
    local file = assert(io.open(path, "w"))
    file:write(Carcass.encode(records))
    file:close()
end

return Carcass
