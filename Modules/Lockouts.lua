-- Lockouts: reads the logged-in character's saved instances and stores them.
--   lockout = { name, size, heroic, isRaid, id, expires (time()), extended }
-- RequestRaidInfo() asks the server; UPDATE_INSTANCE_INFO answers. The handler
-- only reads (never requests again), so there is no event loop.

local _, ns = ...

local Lockouts = {}
ns.Lockouts = Lockouts

local REQUEST_THROTTLE = 10 -- seconds between server requests
local lastRequest = 0

-- true if the difficulty index means heroic
local function IsHeroic(isRaid, difficulty)
    if isRaid then return difficulty == 3 or difficulty == 4 end
    return difficulty == 2
end

local function Scan()
    local c = ns.Characters.Current()
    if not c then return end
    local now = time()
    wipe(c.lockouts)
    for i = 1, GetNumSavedInstances() do
        local name, id, reset, difficulty, locked, extended, _, isRaid, maxPlayers =
            GetSavedInstanceInfo(i)
        if name and reset and reset > 0 and (locked or extended) then
            if isRaid == nil then isRaid = (maxPlayers or 5) > 5 end
            local heroic = IsHeroic(isRaid, difficulty)
            local size = maxPlayers
            if not size or size == 0 then
                size = isRaid and ((difficulty == 2 or difficulty == 4) and 25 or 10) or 5
            end
            local key = name .. "|" .. size .. (heroic and "H" or "N")
            c.lockouts[key] = {
                name = name, size = size, heroic = heroic, isRaid = isRaid and true or false,
                id = id, expires = now + reset, extended = extended and true or nil,
            }
            if isRaid and not extended then ns.Resets.LearnWeekly(now + reset) end
        end
    end
    c.scanned = now
    ns.Fire("RL_SCAN")
    ns.Fire("RL_DATA_CHANGED")
end

-- Ask the server for fresh lockouts (at most every 10s).
function Lockouts.Request()
    if GetTime() - lastRequest < REQUEST_THROTTLE then return end
    lastRequest = GetTime()
    RequestRaidInfo()
end

-- Active (not expired) lockouts of a character, as an iterator-friendly table.
function Lockouts.Active(c)
    local now, list = time(), {}
    for key, l in pairs(c.lockouts or {}) do
        if l.expires > now then list[key] = l end
    end
    return list
end

function Lockouts.Count(c, raidsOnly)
    local n = 0
    for _, l in pairs(Lockouts.Active(c)) do
        if l.isRaid or not raidsOnly then n = n + 1 end
    end
    return n
end

-- Remove expired lockouts of all characters.
local function Prune()
    local now = time()
    for _, c in pairs(ns.db.chars) do
        for key, l in pairs(c.lockouts or {}) do
            if l.expires <= now then c.lockouts[key] = nil end
        end
    end
end

ns.On("RL_READY", Prune)
ns.RegisterEvent("UPDATE_INSTANCE_INFO", Scan)
ns.RegisterEvent("PLAYER_LOGIN", function()
    ns.Schedule("lockoutsLogin", 3, Lockouts.Request)
end)
-- zoning (e.g. leaving a raid after a kill) and the raid welcome message
ns.RegisterEvent("PLAYER_ENTERING_WORLD", function()
    ns.Schedule("lockoutsZone", 2, Lockouts.Request)
end)
ns.RegisterEvent("RAID_INSTANCE_WELCOME", function()
    ns.Schedule("lockoutsWelcome", 2, Lockouts.Request)
end)
-- "You are now saved to this instance" and boss kills (loot) come as system messages
ns.RegisterEvent("CHAT_MSG_SYSTEM", function()
    if IsInInstance() then ns.Schedule("lockoutsSystem", 5, Lockouts.Request) end
end)
