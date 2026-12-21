-- Resets: next daily and weekly reset per realm (ns.db.realms[realm]).
--   daily:  from GetQuestResetTime() (seconds until the daily quest reset)
--   weekly: learned from raid lockouts; all WotLK raids reset at the weekly
--           reset, so a non-extended raid lockout's expiry IS the weekly reset.
-- Stored times are moved forward by 1 / 7 days once they've passed, so they
-- stay right for characters/realms you haven't logged into for a while.

local _, ns = ...

local Resets = {}
ns.Resets = Resets

local DAY, WEEK = 86400, 7 * 86400

-- Per-realm table in ns.db.realms (created on first use). Also holds the
-- current weekly raid quest, see Modules\Dailies.lua.
function Resets.Realm(realm)
    realm = realm or ns.realm
    local r = ns.db.realms[realm]
    if not r then
        r = {}
        ns.db.realms[realm] = r
    end
    return r
end

local function Forward(t, step)
    if not t then return nil end
    local now = time()
    while t <= now do t = t + step end
    return t
end

-- Time (time() based) of the next daily reset, nil if unknown.
function Resets.NextDaily(realm)
    local r = Resets.Realm(realm)
    r.daily = Forward(r.daily, DAY)
    return r.daily
end

-- Time of the next weekly reset, nil if not learned yet.
function Resets.NextWeekly(realm)
    local r = Resets.Realm(realm)
    r.weekly = Forward(r.weekly, WEEK)
    return r.weekly
end

-- Called by Lockouts for every non-extended raid lockout of this realm.
function Resets.LearnWeekly(expires)
    local now = time()
    if expires > now and expires - now <= WEEK + 60 then
        Resets.Realm().weekly = expires
    end
end

local function UpdateDaily()
    local left = GetQuestResetTime()
    if left and left > 0 then
        Resets.Realm().daily = time() + left
    end
end

ns.RegisterEvent("PLAYER_LOGIN", UpdateDaily)
ns.On("RL_SCAN", UpdateDaily) -- whenever lockouts are scanned
