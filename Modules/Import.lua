-- Import: the server only reports the lockouts of the character you're logged
-- in on, so other characters are known once you've logged in on them. To fill
-- the table right away, this copies what SavedInstances stored (its
-- SavedInstancesDB is loaded first thanks to OptionalDeps in the .toc):
--   SavedInstancesDB.Toons["Name - Realm"] = { Class }
--   SavedInstancesDB.Instances[instance] = { Raid, LFDID, ...,
--       ["Name - Realm"] = { [difficulty] = { ID, Expires (time()) } } }
-- Characters Raid Lockouts has read itself (c.scanned) keep their own data.
-- Runs at every login while SavedInstances is enabled.

local _, ns = ...

local Import = {}
ns.Import = Import

-- difficulty index -> size, heroic
local function SizeAndHeroic(isRaid, difficulty)
    if isRaid then
        return (difficulty == 2 or difficulty == 4) and 25 or 10, difficulty == 3 or difficulty == 4
    end
    return 5, difficulty == 2
end

local function CharFor(key, class)
    local name, realm = key:match("^(.-) %- (.+)$")
    if not name then return nil end
    local c = ns.db.chars[key]
    if not c then
        c = { name = name, realm = realm, lockouts = {} }
        ns.db.chars[key] = c
    end
    c.class = c.class or class
    c.lockouts = c.lockouts or {}
    return c
end

-- Returns the number of lockouts and characters copied.
function Import.FromSavedInstances()
    local si = _G.SavedInstancesDB
    if type(si) ~= "table" or type(si.Instances) ~= "table" then return 0, 0 end

    local now, lockouts, chars = time(), 0, {}
    for key, toon in pairs(si.Toons or {}) do
        if type(toon) == "table" then CharFor(key, toon.Class) end
    end

    for instance, data in pairs(si.Instances) do
        if type(data) == "table" then
            -- raids aren't in the dungeon finder: no LFDID means raid
            local isRaid = data.Raid
            if isRaid == nil then isRaid = data.LFDID == nil end
            isRaid = isRaid and true or false
            for key, perDifficulty in pairs(data) do
                local c = type(perDifficulty) == "table" and ns.db.chars[key]
                if c and not c.scanned then
                    for difficulty, l in pairs(perDifficulty) do
                        if type(difficulty) == "number" and type(l) == "table"
                            and tonumber(l.Expires) and l.Expires > now then
                            local size, heroic = SizeAndHeroic(isRaid, difficulty)
                            c.lockouts[instance .. "|" .. size .. (heroic and "H" or "N")] = {
                                name = instance, size = size, heroic = heroic, isRaid = isRaid,
                                id = l.ID, expires = l.Expires, extended = l.Extended and true or nil,
                            }
                            lockouts = lockouts + 1
                            chars[key] = true
                            if isRaid and not l.Extended and c.realm == ns.realm then
                                ns.Resets.LearnWeekly(l.Expires)
                            end
                        end
                    end
                end
            end
        end
    end

    local n = 0
    for _ in pairs(chars) do n = n + 1 end
    return lockouts, n
end

ns.RegisterEvent("PLAYER_LOGIN", function()
    local lockouts, chars = Import.FromSavedInstances()
    if lockouts > 0 then
        if not ns.db.importedOnce then
            ns.Print(string.format("Imported %d lockout(s) of %d character(s) from SavedInstances.", lockouts, chars))
        end
        ns.db.importedOnce = true
        ns.Fire("RL_DATA_CHANGED")
    end
end)
