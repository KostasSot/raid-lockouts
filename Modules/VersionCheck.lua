-- VersionCheck: finds out if a guildmate runs a newer version of the addon.
--
-- On login every client sends its version to the guild over the hidden
-- addon channel ("RLO", "VER:x.y.z"). Whoever has a newer version whispers it
-- back to clients with an older one. The newest version ever seen is saved,
-- so the notice also appears when nobody with the new version is online.
-- Fires RL_UPDATE_AVAILABLE(version) and prints a chat message once per session.

local _, ns = ...

local VersionCheck = {}
ns.VersionCheck = VersionCheck

local PREFIX = "RLO"
local ANNOUNCE_DELAY = 15 -- seconds after login (guild data needs a moment)

VersionCheck.latest = nil -- newest version seen, if newer than ours

local notified = false
local repliedTo = {}      -- sender -> true, answer each older client once

-- "1.2.10" -> 1, 2, 10 (nil if it isn't a version)
local function Parse(v)
    local a, b, c = tostring(v or ""):match("^(%d+)%.(%d+)%.?(%d*)")
    if not a then return nil end
    return tonumber(a), tonumber(b), tonumber(c) or 0
end

-- true if version a is newer than version b
function VersionCheck.IsNewer(a, b)
    local a1, a2, a3 = Parse(a)
    local b1, b2, b3 = Parse(b)
    if not a1 or not b1 then return false end
    if a1 ~= b1 then return a1 > b1 end
    if a2 ~= b2 then return a2 > b2 end
    return a3 > b3
end

local function Notify()
    if notified or not VersionCheck.latest then return end
    notified = true
    ns.Print(string.format("Version %s is available (you have %s). |cff71d5ff|Hrlo:update|h[Update]|h|r",
        VersionCheck.latest, ns.VERSION))
end

-- Remember a newer version (saved) and tell the player.
local function Found(version)
    if not VersionCheck.IsNewer(version, ns.VERSION) then return end
    if VersionCheck.latest and not VersionCheck.IsNewer(version, VersionCheck.latest) then return end
    VersionCheck.latest = version
    ns.db.latestVersion = version
    ns.Fire("RL_UPDATE_AVAILABLE", version)
    Notify()
end

-- Testing aid (/lockouts testupdate): pretend a newer version exists, this session only.
function VersionCheck.Simulate()
    local major, minor = Parse(ns.VERSION)
    VersionCheck.latest = string.format("%d.%d.0", major or 0, (minor or 0) + 1)
    notified = false
    ns.Fire("RL_UPDATE_AVAILABLE", VersionCheck.latest)
    Notify()
end

local function Send(channel, target)
    SendAddonMessage(PREFIX, "VER:" .. ns.VERSION, channel, target)
end

ns.On("RL_READY", function()
    -- a newer version seen in an earlier session?
    local saved = ns.db.latestVersion
    if saved and VersionCheck.IsNewer(saved, ns.VERSION) then
        VersionCheck.latest = saved
        ns.Fire("RL_UPDATE_AVAILABLE", saved)
    else
        ns.db.latestVersion = nil -- already updated
    end
end)

ns.RegisterEvent("PLAYER_LOGIN", function()
    ns.Schedule("versionAnnounce", ANNOUNCE_DELAY, function()
        Notify() -- saved from an earlier session (chat is ready by now)
        if IsInGuild() then Send("GUILD") end
    end)
end)

ns.RegisterEvent("CHAT_MSG_ADDON", function(prefix, message, channel, sender)
    if prefix ~= PREFIX or sender == UnitName("player") then return end
    local version = message:match("^VER:(.+)$")
    if not version then return end

    if VersionCheck.IsNewer(version, ns.VERSION) then
        Found(version)
    elseif VersionCheck.IsNewer(ns.VERSION, version) and not repliedTo[sender] then
        -- they're behind: tell them (once per session)
        repliedTo[sender] = true
        Send("WHISPER", sender)
    end
end)

-- Make the [Update] chat link clickable.
local origSetItemRef = SetItemRef
SetItemRef = function(link, ...)
    if link == "rlo:update" then
        ns.UpdatePopup.Show()
        return
    end
    return origSetItemRef(link, ...)
end
