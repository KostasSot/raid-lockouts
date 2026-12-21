-- Overview: puts the data of all modules together for display (the grid UI
-- only draws this). Returns
--   { chars = { c, ... },
--     raids = { row, ... }, dungeons = { row, ... },
--       row = { name, size, heroic, cells = { [charIndex] = lockout } }
--     daily = seconds until the daily reset (nil if unknown),
--     weekly = seconds until the weekly reset (nil if not learned yet),
--     limitCount, limitWait = instances entered in the last hour / wait time }

local _, ns = ...

local Overview = {}
ns.Overview = Overview

local function SortRows(a, b)
    if a.name ~= b.name then return a.name < b.name end
    if a.size ~= b.size then return a.size > b.size end
    return a.heroic and not b.heroic
end

function Overview.Build()
    local chars = ns.Characters.List()
    local byKey, raids, dungeons = {}, {}, {}
    local showDungeons = ns.db.options.showDungeons
    for i, c in ipairs(chars) do
        for key, l in pairs(ns.Lockouts.Active(c)) do
            if l.isRaid or showDungeons then
                local row = byKey[key]
                if not row then
                    row = { name = l.name, size = l.size, heroic = l.heroic, cells = {} }
                    byKey[key] = row
                    tinsert(l.isRaid and raids or dungeons, row)
                end
                row.cells[i] = l
            end
        end
    end
    table.sort(raids, SortRows)
    table.sort(dungeons, SortRows)

    local now = time()
    local daily, weekly = ns.Resets.NextDaily(), ns.Resets.NextWeekly()
    local count, wait = ns.InstanceLimit.Status()
    local weeklyID = ns.Dailies.CurrentWeekly()
    return {
        chars = chars, raids = raids, dungeons = dungeons,
        weeklyBoss = weeklyID and ns.Dailies.WEEKLY_QUESTS[weeklyID], -- this week's quest

        daily = daily and daily - now, weekly = weekly and weekly - now,
        limitCount = count, limitWait = wait,
    }
end
