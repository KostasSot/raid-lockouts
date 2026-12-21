-- Dailies: daily random heroic and the weekly raid quest, per character.
--   c.randomHeroicUntil  time() until which today's random heroic is done
--   c.weekly = { seen = { [questID] = weekEnd (1 = old week) }, queried, inLog, handedIn }
--
-- Random heroic: GetLFGDungeonRewards(id) returns doneToday once the LFD data
-- is loaded (RequestLFDPlayerLockInfo -> LFG_UPDATE_RANDOM_INFO).
--
-- Weekly: Archmage Lan'dalock offers ONE of 12 quests per week. The server's
-- completed-quests list (QueryQuestsCompleted) keeps old weeks' completions
-- forever, so two things are tracked:
--   1. this week's quest per realm (realms[realm].weeklyQuest), learned when a
--      weekly is handed in, offered by Lan'dalock, in the quest log, newly
--      completed, shared by a guildmate (see Guild sharing), or set with
--      /lockouts weekly <boss>
--   2. per character, the week each completion was FIRST seen (seen[id] =
--      end of that week). Done = this week's quest, first seen this week.
-- A character's very first query counts its completions as this week's
-- (it can't know better), except a quest that is in the log again; from then
-- on only new completions count.

local _, ns = ...

local Dailies = {}
ns.Dailies = Dailies

Dailies.RANDOM_HEROIC = 262 -- "Random Lich King Heroic" in LFGDungeons

-- "<Boss> Must Die!" weekly raid quests of Archmage Lan'dalock (Dalaran)
Dailies.WEEKLY_QUESTS = {
    [24579] = "Sartharion",       [24580] = "Anub'Rekhan",
    [24581] = "Noth the Plaguebringer", [24582] = "Instructor Razuvious",
    [24583] = "Patchwerk",        [24584] = "Malygos",
    [24585] = "Flame Leviathan",  [24586] = "Razorscale",
    [24587] = "Ignis the Furnace Master", [24588] = "XT-002 Deconstructor",
    [24589] = "Lord Jaraxxus",    [24590] = "Lord Marrowgar",
}

-- quest title -> id (English titles, "<Boss> Must Die!")
local function IDFromTitle(title)
    if not title then return nil end
    for id, boss in pairs(Dailies.WEEKLY_QUESTS) do
        if title == boss .. " Must Die!" then return id end
    end
end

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


-- End of the current week (the next weekly reset).
local function WeekEnd()
    return ns.Resets.NextWeekly() or (time() + 7 * 86400)
end

local OLD = 1 -- seen[id] value for a completion known to be from an earlier week

local function WeeklyData(c)
    c.weekly = c.weekly or {}
    c.weekly.seen = c.weekly.seen or {}
    return c.weekly
end

-- This week's weekly quest ID of a realm, nil if not known yet.
function Dailies.CurrentWeekly(realm)
    local r = ns.Resets.Realm(realm)
    if r.weeklyQuest and r.weeklyQuestUntil and r.weeklyQuestUntil > time() then
        return r.weeklyQuest
    end
end

local Share -- guild sharing, below

-- from = guildmate's name if it came from the guild, nil if seen by this client
local function SetCurrentWeekly(id, from, weekEnd)
    if not id or not Dailies.WEEKLY_QUESTS[id] then return end
    local r = ns.Resets.Realm()
    weekEnd = weekEnd or WeekEnd()
    if r.weeklyQuest ~= id or r.weeklyQuestUntil ~= weekEnd then
        r.weeklyQuest, r.weeklyQuestUntil, r.weeklyQuestFrom = id, weekEnd, from
        ns.Fire("RL_DATA_CHANGED")
        if not from then ns.Schedule("weeklyShare", 2, function() Share("GUILD") end) end
    end
end

-- /lockouts weekly <boss>: set this week's quest by (part of) the boss name.
-- Returns the boss name, or nil if nothing matched.
function Dailies.SetCurrentWeeklyByName(text)
    text = (text or ""):lower()
    if text == "" then return nil end
    for id, boss in pairs(Dailies.WEEKLY_QUESTS) do
        if boss:lower():find(text, 1, true) then
            SetCurrentWeekly(id)
            return boss
        end
    end
end

-- State of a character's weekly:
--   "done", boss    this week's quest, handed in this week
--   "inLog", title  a weekly quest is in the quest log
--   "unknown"       completed something this week, but this week's quest isn't known
--   nil             not done
function Dailies.Weekly(c)
    local w = c.weekly
    if not w then return nil end
    local now, cur = time(), Dailies.CurrentWeekly(c.realm)
    if cur and w.seen and w.seen[cur] and w.seen[cur] > now then
        return "done", Dailies.WEEKLY_QUESTS[cur]
    end
    if w.inLog then return "inLog", w.inLog end
    if not cur and w.seen then
        for _, weekEnd in pairs(w.seen) do
            if weekEnd > now then return "unknown" end
        end
    end
    return nil
end

local function ScanLog()
    local c = Current()
    if not c then return end
    local w = WeeklyData(c)
    local id, title = WeeklyInLog()
    -- a weekly you picked up is (almost always) this week's
    if id and not Dailies.CurrentWeekly() then SetCurrentWeekly(id) end
    -- in the log = not handed in this week, so a completion of it is an old week's
    -- (unless it was handed in a moment ago and the log hasn't caught up)
    if id and w.seen[id] and w.seen[id] > time() and time() - (w.handedIn or 0) > 10 then
        w.seen[id] = OLD
        ns.Fire("RL_DATA_CHANGED")
    end
    if w.inLog ~= title then
        w.inLog = title
        ns.Fire("RL_DATA_CHANGED")
    end
end

ns.RegisterEvent("QUEST_LOG_UPDATE", function()
    ns.Schedule("questLog", 1, ScanLog)
end)

-- Completed quests of this character (QueryQuestsCompleted -> QUEST_QUERY_COMPLETE).
Dailies.completedWeekly = nil -- weekly quest IDs of the last answer (for /lockouts debug)

ns.RegisterEvent("QUEST_QUERY_COMPLETE", function()
    local c = Current()
    if not c or not GetQuestsCompleted then return end
    local completed = {}
    GetQuestsCompleted(completed)
    Dailies.completedWeekly = {}
    Dailies.completedNear = {} -- IDs 24500-24700, to check the weekly IDs in /lockouts debug
    for id in pairs(completed) do
        if id >= 24500 and id <= 24700 then tinsert(Dailies.completedNear, id) end
    end
    table.sort(Dailies.completedNear)

    local w, weekEnd, new = WeeklyData(c), WeekEnd(), {}
    local inLog = WeeklyInLog()
    for id in pairs(Dailies.WEEKLY_QUESTS) do
        if completed[id] then
            tinsert(Dailies.completedWeekly, id)
            if id == inLog then
                w.seen[id] = OLD -- picked up again, so the completion is an old week's
            elseif not w.seen[id] then
                w.seen[id] = weekEnd -- first seen now = done this week (see top)
                tinsert(new, id)
            end
        end
    end
    -- exactly one NEW completion since an earlier query: that's this week's quest
    if w.queried and #new == 1 then SetCurrentWeekly(new[1]) end
    w.queried = true
    ns.Fire("RL_DATA_CHANGED")
end)

ns.RegisterEvent("PLAYER_LOGIN", function()
    if QueryQuestsCompleted then
        ns.Schedule("questsCompleted", 3, function() QueryQuestsCompleted() end)
    end
end)

-- Lan'dalock offering a weekly = this week's quest.
local function ScanTitles(...)
    for i = 1, select("#", ...) do
        local v = select(i, ...)
        if type(v) == "string" then
            local id = IDFromTitle(v)
            if id then SetCurrentWeekly(id) end
        end
    end
end
ns.RegisterEvent("GOSSIP_SHOW", function() ScanTitles(GetGossipAvailableQuests()) end)
ns.RegisterEvent("QUEST_DETAIL", function() ScanTitles(GetTitleText()) end)

-- The "complete quest" frame opened: is it a weekly raid quest?
ns.RegisterEvent("QUEST_COMPLETE", function()
    pending = nil
    local title = GetTitleText()
    for i = 1, GetNumQuestLogEntries() do
        local logTitle, _, _, _, isHeader = GetQuestLogTitle(i)
        if not isHeader and logTitle == title then
            local id = QuestID(i) or IDFromTitle(title)
            if Dailies.IsWeekly(id, title) then pending = { id = id, title = title } end
            break
        end
    end
end)

-- Clicking "Complete Quest" calls GetQuestReward: done this week, and it's this week's quest.
hooksecurefunc("GetQuestReward", function()
    local c = Current()
    if not pending or not c then return end
    local w = WeeklyData(c)
    if pending.id then
        w.seen[pending.id] = WeekEnd()
        w.handedIn = time()
        SetCurrentWeekly(pending.id)
    end
    w.inLog = nil
    pending = nil
    ns.Fire("RL_DATA_CHANGED")
end)

ns.RegisterEvent("QUEST_FINISHED", function()
    -- frame closed; GetQuestReward (if clicked) already ran
    ns.Schedule("questPendingClear", 0.5, function() pending = nil end)
end)

----------------------------------------------------------------------
-- Guild sharing: guildmates with the addon tell each other this week's quest
-- over the hidden addon channel (same prefix as VersionCheck):
--   "WEEKLY:<id>:<seconds until the weekly reset>"  this week's quest
--   "WEEKLY?"                                        asks for it (answered by whisper)
-- Seconds left (not a timestamp) so different PC clocks don't matter. What a
-- client sees itself always wins over what it hears from the guild.
----------------------------------------------------------------------
local PREFIX = "RLO"
local LOGIN_DELAY = 20 -- after the completed-quests query (8s)
local answered = {}    -- sender -> true, answer each "WEEKLY?" once per session

Share = function(channel, target)
    if channel == "GUILD" and not IsInGuild() then return end
    local cur = Dailies.CurrentWeekly()
    if not cur then return end
    local left = ns.Resets.Realm().weeklyQuestUntil - time()
    if left <= 0 then return end
    SendAddonMessage(PREFIX, string.format("WEEKLY:%d:%d", cur, left), channel, target)
end

local function Received(id, left, sender)
    if not Dailies.WEEKLY_QUESTS[id] or not left or left < 60 or left > 8 * 86400 then return end
    if Dailies.CurrentWeekly() then return end -- already known here
    local weekEnd = time() + left
    local ours = ns.Resets.NextWeekly()
    if ours then
        -- must be about the same week as ours, else it's stale/wrong data
        if math.abs(ours - weekEnd) > 3600 then return end
        weekEnd = ours
    end
    SetCurrentWeekly(id, sender, weekEnd)
end

ns.RegisterEvent("CHAT_MSG_ADDON", function(prefix, message, channel, sender)
    if prefix ~= PREFIX or sender == UnitName("player") then return end
    if message == "WEEKLY?" then
        if Dailies.CurrentWeekly() and not answered[sender] then
            answered[sender] = true
            Share("WHISPER", sender)
        end
        return
    end
    local id, left = message:match("^WEEKLY:(%d+):(%d+)$")
    if id then Received(tonumber(id), tonumber(left), sender) end
end)

ns.RegisterEvent("PLAYER_LOGIN", function()
    ns.Schedule("weeklyLogin", LOGIN_DELAY, function()
        if not IsInGuild() then return end
        if Dailies.CurrentWeekly() then
            Share("GUILD")
        else
            SendAddonMessage(PREFIX, "WEEKLY?", "GUILD")
        end
    end)
end)

-- 1.0.1 stored "done until" for any old completion; drop that.
ns.On("RL_READY", function()
    for _, c in pairs(ns.db.chars) do
        if c.weekly then c.weekly.doneUntil, c.weekly.title = nil, nil end
    end
end)
