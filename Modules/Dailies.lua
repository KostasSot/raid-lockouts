-- Dailies: daily random heroic and the weekly raid quest, per character.
--   c.randomHeroicUntil  time() until which today's random heroic is done
--   c.weekly = { title, doneUntil, inLog }  weekly raid quest (Archmage Lan'dalock)
--
-- Random heroic: GetLFGDungeonRewards(id) returns doneToday once the LFD data
-- is loaded (RequestLFDPlayerLockInfo -> LFG_UPDATE_RANDOM_INFO).
-- Weekly: detected from the quest log (accepted) and when you hand it in.

local _, ns = ...

local Dailies = {}
ns.Dailies = Dailies

Dailies.RANDOM_HEROIC = 262 -- "Random Lich King Heroic" in LFGDungeons

-- "<Boss> Must Die!" weekly raid quests of Archmage Lan'dalock (Dalaran)
Dailies.WEEKLY_QUESTS = {
    [24579] = true, [24580] = true, [24581] = true, [24582] = true,
    [24583] = true, [24584] = true, [24585] = true, [24586] = true,
    [24587] = true, [24588] = true, [24589] = true, [24590] = true,
}

-- true for a weekly raid quest: known ID, or (English client) "... Must Die!"
function Dailies.IsWeekly(id, title)
    if id and Dailies.WEEKLY_QUESTS[id] then return true end
    return title ~= nil and title:find("Must Die!$") ~= nil
end

local pending -- weekly quest on the open "complete quest" frame: { id, title }

local function Current()
    return ns.Characters.Current()
end

local function NextDaily()
    return ns.Resets.NextDaily() or (time() + (GetQuestResetTime() or 0))
end

----------------------------------------------------------------------
-- Random heroic
----------------------------------------------------------------------
local function UpdateRandom()
    local c = Current()
    if not c or UnitLevel("player") < ns.MAX_LEVEL then return end
    local doneToday = GetLFGDungeonRewards(Dailies.RANDOM_HEROIC)
    if doneToday then
        c.randomHeroicUntil = NextDaily()
    elseif c.randomHeroicUntil and c.randomHeroicUntil > time() then
        c.randomHeroicUntil = nil -- the server says it's not done
    end
    ns.Fire("RL_DATA_CHANGED")
end

function Dailies.RandomHeroicDone(c)
    return c.randomHeroicUntil ~= nil and c.randomHeroicUntil > time()
end

ns.RegisterEvent("LFG_UPDATE_RANDOM_INFO", UpdateRandom)
ns.RegisterEvent("PLAYER_LOGIN", function()
    ns.Schedule("lfdInfo", 5, function() RequestLFDPlayerLockInfo() end)
end)
-- finished a dungeon finder run: ask again for the new state
ns.RegisterEvent("LFG_COMPLETION_REWARD", function()
    ns.Schedule("lfdReward", 2, function() RequestLFDPlayerLockInfo() end)
end)

----------------------------------------------------------------------
-- Weekly raid quest
----------------------------------------------------------------------
local function QuestID(logIndex)
    local link = GetQuestLink(logIndex)
    return link and tonumber(link:match("|Hquest:(%d+)"))
end

-- Weekly quest in the log: { id, title } or nil
local function WeeklyInLog()
    for i = 1, GetNumQuestLogEntries() do
        local title, _, _, _, isHeader = GetQuestLogTitle(i)
        if not isHeader then
            local id = QuestID(i)
            if Dailies.IsWeekly(id, title) then return id, title end
        end
    end
end

local function ScanLog()
    local c = Current()
    if not c then return end
    c.weekly = c.weekly or {}
    local _, title = WeeklyInLog()
    if c.weekly.inLog ~= title then
        c.weekly.inLog = title
        ns.Fire("RL_DATA_CHANGED")
    end
end

-- weekly done: { title, doneUntil } if done this week
function Dailies.Weekly(c)
    local w = c.weekly
    if not w then return nil end
    if w.doneUntil and w.doneUntil > time() then return "done", w.title end
    if w.inLog then return "inLog", w.inLog end
    return nil
end

ns.RegisterEvent("QUEST_LOG_UPDATE", function()
    ns.Schedule("questLog", 1, ScanLog)
end)

-- The "complete quest" frame opened: is it a weekly raid quest?
ns.RegisterEvent("QUEST_COMPLETE", function()
    pending = nil
    local title = GetTitleText()
    for i = 1, GetNumQuestLogEntries() do
        local logTitle, _, _, _, isHeader = GetQuestLogTitle(i)
        if not isHeader and logTitle == title then
            local id = QuestID(i)
            if Dailies.IsWeekly(id, title) then pending = { id = id, title = title } end
            break
        end
    end
end)

-- Clicking "Complete Quest" calls GetQuestReward.
hooksecurefunc("GetQuestReward", function()
    local c = Current()
    if not pending or not c then return end
    c.weekly = c.weekly or {}
    c.weekly.title = pending.title
    c.weekly.doneUntil = ns.Resets.NextWeekly() or (time() + 7 * 86400)
    c.weekly.inLog = nil
    pending = nil
    ns.Fire("RL_DATA_CHANGED")
end)

ns.RegisterEvent("QUEST_FINISHED", function()
    -- frame closed; GetQuestReward (if clicked) already ran
    ns.Schedule("questPendingClear", 0.5, function() pending = nil end)
end)
