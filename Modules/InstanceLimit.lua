-- InstanceLimit: the server allows entering 5 different instances per hour
-- (per account). Records every instance you enter in ns.db.history:
--   { at = time(), realm, key = "name|difficulty", name, char }
-- Entering the same instance again doesn't count, until it is reset.

local _, ns = ...

local InstanceLimit = {}
ns.InstanceLimit = InstanceLimit

InstanceLimit.MAX = 5
local HOUR = 3600

local open = {} -- key -> true: instances entered since their last reset (this session)

local function Prune()
    local now, history = time(), ns.db.history
    for i = #history, 1, -1 do
        if now - history[i].at >= HOUR then tremove(history, i) end
    end
end

-- Entries of this realm within the last hour (oldest first).
function InstanceLimit.Recent()
    Prune()
    local list = {}
    for _, e in ipairs(ns.db.history) do
        if e.realm == ns.realm then tinsert(list, e) end
    end
    return list
end

-- count in the last hour, seconds until one more is allowed (nil if not at the limit)
function InstanceLimit.Status()
    local recent = InstanceLimit.Recent()
    local wait
    if #recent >= InstanceLimit.MAX then
        wait = recent[#recent - InstanceLimit.MAX + 1].at + HOUR - time()
    end
    return #recent, wait
end

local function OnZone()
    local inInstance, kind = IsInInstance()
    if not inInstance or (kind ~= "party" and kind ~= "raid") then return end
    local name, _, difficulty = GetInstanceInfo()
    if not name then return end
    local key = name .. "|" .. tostring(difficulty)
    if open[key] then return end
    -- also the same instance if entered within the last hour by this character
    for _, e in ipairs(InstanceLimit.Recent()) do
        if e.key == key and e.char == UnitName("player") then
            open[key] = true
            return
        end
    end
    open[key] = true
    tinsert(ns.db.history, { at = time(), realm = ns.realm, key = key, name = name, char = UnitName("player") })
    ns.Fire("RL_DATA_CHANGED")
end

-- After a reset the next entry is a new instance.
hooksecurefunc("ResetInstances", function() wipe(open) end)

local RESET_PATTERN -- "%s has been reset." -> "^(.+) has been reset%.$"
if INSTANCE_RESET_SUCCESS then
    RESET_PATTERN = "^" .. INSTANCE_RESET_SUCCESS:gsub("%%s", "(.+)"):gsub("%.$", "%%.") .. "$"
end

ns.RegisterEvent("CHAT_MSG_SYSTEM", function(msg)
    if not RESET_PATTERN then return end
    local name = msg:match(RESET_PATTERN)
    if not name then return end
    -- the group leader reset it: forget it, and drop it from this character's "same instance" check
    for key in pairs(open) do
        if key:find(name, 1, true) == 1 then open[key] = nil end
    end
    for _, e in ipairs(ns.db.history) do
        if e.name == name then e.char = nil end
    end
end)

ns.RegisterEvent("PLAYER_ENTERING_WORLD", function()
    ns.Schedule("instanceZone", 1, OnZone)
end)
ns.RegisterEvent("ZONE_CHANGED_NEW_AREA", function()
    ns.Schedule("instanceZone", 1, OnZone)
end)
