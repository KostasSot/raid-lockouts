-- Debug: /lockouts debug writes what the game reports to the SavedVariables
-- (ns.db.debugLog, last 5 runs), readable after /reload in
-- WTF\Account\<ACCOUNT>\SavedVariables\RaidLockouts.lua

local _, ns = ...

local Debug = {}
ns.Debug = Debug

local MAX_RUNS = 5

function Debug.Run()
    local lines = {}
    local function Log(fmt, ...)
        tinsert(lines, select("#", ...) > 0 and string.format(fmt, ...) or fmt)
    end

    Log("=== debug run %s | %s - %s | v%s ===", date("%Y-%m-%d %H:%M"),
        tostring(UnitName("player")), tostring(ns.realm), ns.VERSION)

    Log("Saved instances (GetSavedInstanceInfo): %d", GetNumSavedInstances())
    for i = 1, GetNumSavedInstances() do
        local name, id, reset, difficulty, locked, extended, mostSig, isRaid, maxPlayers, diffName =
            GetSavedInstanceInfo(i)
        Log("  #%d %s id=%s reset=%s diff=%s locked=%s ext=%s raid=%s max=%s diffName=%s",
            i, tostring(name), tostring(id), tostring(reset), tostring(difficulty), tostring(locked),
            tostring(extended), tostring(isRaid), tostring(maxPlayers), tostring(diffName))
    end

    Log("Resets: questReset=%s nextDaily=%s nextWeekly=%s", tostring(GetQuestResetTime()),
        tostring(ns.Resets.NextDaily() and ns.FormatTime(ns.Resets.NextDaily() - time())),
        tostring(ns.Resets.NextWeekly() and ns.FormatTime(ns.Resets.NextWeekly() - time())))

    -- random dungeons the LFD tool knows, and their "done today" state
    if GetNumRandomDungeons then
        for i = 1, GetNumRandomDungeons() do
            local id, name = GetLFGRandomDungeonInfo(i)
            Log("Random dungeon %s %s doneToday=%s", tostring(id), tostring(name),
                tostring(id and GetLFGDungeonRewards(id)))
        end
    end
    Log("Random heroic id %d doneToday=%s", ns.Dailies.RANDOM_HEROIC,
        tostring(GetLFGDungeonRewards(ns.Dailies.RANDOM_HEROIC)))

    for i = 1, GetNumQuestLogEntries() do
        local title, _, _, _, isHeader = GetQuestLogTitle(i)
        local link = not isHeader and GetQuestLink(i)
        local id = link and tonumber(link:match("|Hquest:(%d+)"))
        if not isHeader and ns.Dailies.IsWeekly(id, title) then Log("Weekly in log: %s %s", tostring(id), title) end
    end
    local cw, near = ns.Dailies.completedWeekly, ns.Dailies.completedNear
    Log("Completed quests query: weekly=%s  ids 24500-24700=%s",
        cw and (#cw > 0 and table.concat(cw, ",") or "none") or "no answer yet",
        near and (#near > 0 and table.concat(near, ",") or "none") or "-")
    local cur = ns.Dailies.CurrentWeekly()
    Log("This week's weekly: %s %s (from %s)", tostring(cur), tostring(cur and ns.Dailies.WEEKLY_QUESTS[cur]),
        cur and (ns.Resets.Realm().weeklyQuestFrom or "this client") or "-")

    local count, wait = ns.InstanceLimit.Status()
    Log("Instances last hour: %d (wait %s)", count, tostring(wait))
    for _, e in ipairs(ns.InstanceLimit.Recent()) do
        Log("  %s %s by %s", date("%H:%M", e.at), e.key, tostring(e.char))
    end
    local inInstance, kind = IsInInstance()
    Log("Now: inInstance=%s type=%s instance=%s", tostring(inInstance), tostring(kind),
        tostring((GetInstanceInfo())))

    Log("Stored characters:")
    for _, c in ipairs(ns.Characters.List(true)) do
        local w, wt = ns.Dailies.Weekly(c)
        local seen = {}
        for id, weekEnd in pairs(c.weekly and c.weekly.seen or {}) do
            tinsert(seen, id .. (weekEnd > time() and "(this week)" or "(old)"))
        end
        wt = tostring(wt) .. " seen=" .. table.concat(seen, ",")
        Log("  %s - %s lvl%s %s hidden=%s lockouts=%d randomHeroic=%s weekly=%s %s",
            c.name, c.realm, tostring(c.level), tostring(c.class), tostring(c.hidden),
            ns.Lockouts.Count(c), tostring(ns.Dailies.RandomHeroicDone(c)), tostring(w), tostring(wt))
    end

    ns.db.debugLog = ns.db.debugLog or {}
    tinsert(ns.db.debugLog, lines)
    while #ns.db.debugLog > MAX_RUNS do tremove(ns.db.debugLog, 1) end
    ns.Print(string.format("Debug info saved (%d lines). /reload to write it to disk.", #lines))
end
