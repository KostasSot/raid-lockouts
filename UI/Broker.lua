-- Broker: the LibDataBroker data source "RaidLockouts". Titan Panel, ElvUI
-- info texts and other broker displays pick it up and show "Lockouts: 3".
--   hover: grid popup   left-click: pin it   right-click: options
-- (In Titan Panel right-click is Titan's own menu, so we don't open options there.)

local _, ns = ...

local LDB = LibStub("LibDataBroker-1.1")

local function IsTitan(frame)
    local name = frame and frame.GetName and frame:GetName()
    return name and name:find("^TitanPanel") ~= nil
end

local obj = LDB:NewDataObject("RaidLockouts", {
    type = "data source",
    tocname = "RaidLockouts", -- Titan reads the version / category from the .toc
    label = "Lockouts",
    text = "-",
    icon = ns.ICON,
    OnEnter = function(self) ns.Grid.ShowFor(self) end,
    OnLeave = function() ns.Grid.HideHover() end,
    OnClick = function(self, button)
        if button == "RightButton" then
            if not IsTitan(self) then ns.Options.Open() end
        else
            ns.Grid.TogglePinned(self)
        end
    end,
})

-- "3" = raid lockouts of this character; "(2/5)" = instances entered this hour
local function UpdateText()
    local c = ns.Characters.Current()
    local text = tostring(c and ns.Lockouts.Count(c, true) or 0)
    if ns.db.options.barLimit then
        local count, wait = ns.InstanceLimit.Status()
        if wait then
            text = text .. " |cffff4444(" .. count .. "/" .. ns.InstanceLimit.MAX .. ")|r"
        elseif count > 0 then
            text = text .. " |cffaaaaaa(" .. count .. "/" .. ns.InstanceLimit.MAX .. ")|r"
        end
    end
    obj.text = text
end

ns.On("RL_DATA_CHANGED", UpdateText)
ns.RegisterEvent("PLAYER_LOGIN", function()
    UpdateText()
    ns.Repeat("brokerText", 30, UpdateText) -- the hourly limit counts down
end)
