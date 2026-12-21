-- Characters: one entry per character in ns.db.chars, keyed "Name - Realm".
--   { name, realm, class, level, hidden,
--     lockouts = { [key] = lockout },   (Modules\Lockouts.lua)
--     randomHeroicUntil, weekly = {...} (Modules\Dailies.lua) }

local _, ns = ...

local Characters = {}
ns.Characters = Characters

local current -- entry of the logged-in character

function Characters.Current()
    return current
end

function Characters.Key(name, realm)
    return name .. " - " .. realm
end

local function Update()
    local name = UnitName("player")
    if not name or name == UNKNOWNOBJECT then return end
    local key = Characters.Key(name, ns.realm)
    local c = ns.db.chars[key] or { lockouts = {} }
    ns.db.chars[key] = c
    c.name, c.realm = name, ns.realm
    c.class = select(2, UnitClass("player"))
    c.level = UnitLevel("player")
    c.lockouts = c.lockouts or {}
    current = c
end

-- Characters to show, current one first, then by level and name.
--   all = true: ignore the visibility options (for the options panel)
function Characters.List(all)
    local opts, list = ns.db.options, {}
    for _, c in pairs(ns.db.chars) do
        local show = all
        if not show and not c.hidden and (opts.allRealms or c.realm == ns.realm) then
            show = c == current or opts.showLowLevel or (c.level or ns.MAX_LEVEL) >= ns.MAX_LEVEL
                or ns.Lockouts.Count(c) > 0
        end
        if show then tinsert(list, c) end
    end
    table.sort(list, function(a, b)
        if a == current then return true end
        if b == current then return false end
        if a.realm ~= b.realm then return a.realm < b.realm end
        if (a.level or 0) ~= (b.level or 0) then return (a.level or 0) > (b.level or 0) end
        return a.name < b.name
    end)
    return list
end

-- true if characters of more than one realm are stored
function Characters.MultipleRealms()
    local realm
    for _, c in pairs(ns.db.chars) do
        if realm and c.realm ~= realm then return true end
        realm = c.realm
    end
    return false
end

function Characters.SetHidden(c, hidden)
    c.hidden = hidden or nil
    ns.Fire("RL_DATA_CHANGED")
end

-- Delete a stored character (not the one you're logged in on).
function Characters.Forget(c)
    if c == current then return end
    for key, entry in pairs(ns.db.chars) do
        if entry == c then ns.db.chars[key] = nil end
    end
    ns.Fire("RL_DATA_CHANGED")
end

ns.On("RL_READY", Update)
ns.RegisterEvent("PLAYER_LOGIN", function()
    Update()
    ns.Fire("RL_DATA_CHANGED")
end)
ns.RegisterEvent("PLAYER_LEVEL_UP", function(level)
    Update()
    if current then current.level = level end
    ns.Fire("RL_DATA_CHANGED")
end)
