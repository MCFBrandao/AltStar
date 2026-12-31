-- Rested XP estimates for characters that are logged out. No game calls in this file.
local _, ns = ...

local Rested = {}
ns.Rested = Rested

-- These figures come from player guides, not from Blizzard. "/alts check" tests them.
local BASE_CAP = 1.5                        -- levels of rested XP a character can hold
local INN_RATE = 0.05 / (8 * 3600)          -- levels per second in an inn or city
local OUTSIDE_FACTOR = 0.25                 -- share of the inn rate everywhere else
local PERK_PER_RANK = 0.04                  -- Well Rested: faster gain and higher cap
local MAX_RANK = 5

local function Perk(rank)
    return 1 + PERK_PER_RANK * (rank or 0)
end

-- The lowest Well Rested rank that explains an observed amount of rested XP.
function Rested.RankFor(levels)
    for rank = 0, MAX_RANK do
        if levels <= BASE_CAP * Perk(rank) + 0.001 then
            return rank
        end
    end
    return MAX_RANK
end

-- Returns nil for characters that cannot use rested XP. Amounts are in levels (1 = one full level).
function Rested.Estimate(char, now, rank)
    if char.maxed or not char.xpMax or char.xpMax <= 0 then
        return nil
    end

    local cap = BASE_CAP * Perk(rank)
    local rate = INN_RATE * Perk(rank) * (char.resting and 1 or OUTSIDE_FACTOR)
    local saved = math.min((char.rest or 0) / char.xpMax, cap)
    local elapsed = math.max(0, now - (char.lastSeen or now))
    local untilFull = (cap - saved) / rate - elapsed

    local result = {
        levels = math.min(cap, saved + elapsed * rate),
        cap = cap,
        full = untilFull <= 0,
        untilFull = math.max(0, untilFull),
        fullFor = math.max(0, -untilFull),
        perDay = rate * 86400,
    }
    -- A character stops earning when full, so this is what has been missed so far.
    result.wasted = result.fullFor * rate
    return result
end

-- Characters losing rested XP first (most wasted first), then whoever fills up soonest, then the rest.
function Rested.Sort(entries)
    table.sort(entries, function(a, b)
        local x, y = a.rested, b.rested
        if (x ~= nil) ~= (y ~= nil) then
            return x ~= nil
        end
        if x then
            if x.full ~= y.full then
                return x.full
            end
            if x.full and x.wasted ~= y.wasted then
                return x.wasted > y.wasted
            end
            if not x.full and x.untilFull ~= y.untilFull then
                return x.untilFull < y.untilFull
            end
        end
        if a.char.level ~= b.char.level then
            return (a.char.level or 0) > (b.char.level or 0)
        end
        return a.key < b.key
    end)
    return entries
end
