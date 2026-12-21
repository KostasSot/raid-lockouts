-- Core: shared namespace, helpers, event/message bus, timers, SavedVariables.
-- Loaded first (after the libraries); every file gets the same `ns` via `local _, ns = ...`.

local ADDON_NAME, ns = ...

ns.ADDON_NAME = ADDON_NAME
ns.TITLE = "Raid Lockouts"
ns.VERSION = GetAddOnMetadata(ADDON_NAME, "Version") or "0.0.0" -- from the .toc
-- releases of the (public) repo
ns.RELEASES_URL = "https://github.com/KostasSot/raid-lockouts/releases/latest"
ns.ICON = "Interface\\Icons\\INV_Misc_Key_03"
ns.MAX_LEVEL = 80

function ns.Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99Raid Lockouts|r: " .. tostring(msg))
end

-- 200000 -> "2d 7h", 4000 -> "1h 6m", 300 -> "5m", 20 -> "<1m"
function ns.FormatTime(seconds)
    seconds = math.floor(seconds or 0)
    if seconds < 60 then return "<1m" end
    local d = math.floor(seconds / 86400)
    local h = math.floor((seconds % 86400) / 3600)
    local m = math.floor((seconds % 3600) / 60)
    if d > 0 then return string.format("%dd %dh", d, h) end
    if h > 0 then return string.format("%dh %dm", h, m) end
    return string.format("%dm", m)
end

-- "|cffRRGGBB" for a class file name ("MAGE"), white if unknown
function ns.ClassColor(class)
    local c = class and RAID_CLASS_COLORS[class]
    if not c then return "|cffffffff" end
    return string.format("|cff%02x%02x%02x", c.r * 255, c.g * 255, c.b * 255)
end

----------------------------------------------------------------------
-- Event / message bus
--   ns.RegisterEvent("WOW_EVENT", fn)  game events, fn(...) gets the event args
--   ns.On("RL_MESSAGE", fn)            internal messages
--   ns.Fire("RL_MESSAGE", ...)         send an internal message
-- Handlers run in registration order, i.e. in .toc file order.
----------------------------------------------------------------------
local frame = CreateFrame("Frame")
local handlers = {}

local function AddHandler(name, fn)
    local list = handlers[name]
    if not list then
        list = {}
        handlers[name] = list
    end
    tinsert(list, fn)
end

function ns.RegisterEvent(event, fn)
    frame:RegisterEvent(event)
    AddHandler(event, fn)
end

function ns.On(message, fn)
    AddHandler(message, fn)
end

function ns.Fire(name, ...)
    local list = handlers[name]
    if not list then return end
    for i = 1, #list do
        list[i](...)
    end
end

frame:SetScript("OnEvent", function(_, event, ...)
    ns.Fire(event, ...)
end)

----------------------------------------------------------------------
-- Timers (3.3.5 has no C_Timer)
--   ns.Schedule(key, seconds, fn)  run fn once after `seconds`;
--                                  does nothing if `key` is already pending
--   ns.IsScheduled(key)
--   ns.Repeat(key, seconds, fn)    run fn every `seconds`
----------------------------------------------------------------------
local timers = {}
local due = {}

function ns.Schedule(key, delay, fn)
    if timers[key] then return false end
    timers[key] = { left = delay, fn = fn }
    return true
end

function ns.IsScheduled(key)
    return timers[key] ~= nil
end

function ns.Repeat(key, interval, fn)
    local function tick()
        fn()
        ns.Schedule(key, interval, tick)
    end
    ns.Schedule(key, interval, tick)
end

frame:SetScript("OnUpdate", function(_, elapsed)
    if not next(timers) then return end
    for key, t in pairs(timers) do
        t.left = t.left - elapsed
        if t.left <= 0 then
            due[key] = t
        end
    end
    -- run outside the loop: callbacks may schedule new timers
    for key, t in pairs(due) do
        due[key] = nil
        timers[key] = nil
        t.fn()
    end
end)

----------------------------------------------------------------------
-- SavedVariables (account-wide)
--   chars[charKey]  per character data, see Modules\Characters.lua
--   realms[realm]   daily / weekly reset times, see Modules\Resets.lua
--   history         instances entered, see Modules\InstanceLimit.lua
--   options, minimap
----------------------------------------------------------------------
local DEFAULTS = {
    chars = {},
    realms = {},
    history = {},
    minimap = { angle = 200 },
    options = {
        showDungeons = true,  -- heroic dungeon lockouts
        showLowLevel = false, -- characters below max level without lockouts
        allRealms = false,    -- characters of other realms
        barLimit = true,      -- instances in the last hour on the bar text
    },
}

local function ApplyDefaults(db, defaults)
    for k, v in pairs(defaults) do
        if db[k] == nil then
            if type(v) == "table" then
                db[k] = {}
                ApplyDefaults(db[k], v)
            else
                db[k] = v
            end
        elseif type(v) == "table" and type(db[k]) == "table" then
            ApplyDefaults(db[k], v)
        end
    end
end

ns.RegisterEvent("ADDON_LOADED", function(name)
    if name ~= ADDON_NAME then return end
    RaidLockoutsDB = RaidLockoutsDB or {}
    ns.db = RaidLockoutsDB
    ApplyDefaults(ns.db, DEFAULTS)
    ns.realm = GetRealmName()
    ns.Fire("RL_READY") -- ns.db is usable from here on
end)
