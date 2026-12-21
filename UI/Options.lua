-- Options: panel in Interface -> AddOns -> Raid Lockouts (plain frames, no Ace).
--   display options + the stored characters (show / hide / forget)

local _, ns = ...

local Options = {}
ns.Options = Options

local panel = CreateFrame("Frame", "RaidLockoutsOptions", UIParent)
panel.name = "Raid Lockouts"
panel:Hide()

local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
title:SetPoint("TOPLEFT", 16, -16)
title:SetText("Raid Lockouts")

local version = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
version:SetPoint("LEFT", title, "RIGHT", 8, 0)

local sub = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
sub:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
sub:SetJustifyH("LEFT")
sub:SetText("Hover the Titan Panel / ElvUI info text or the minimap button to see the lockouts. Left-click pins the window.")

----------------------------------------------------------------------
-- Check boxes
----------------------------------------------------------------------
local checks = {}

-- get() returns the current value, set(value) stores it
local function Check(label, tip, get, set)
    local i = #checks + 1
    local cb = CreateFrame("CheckButton", "RaidLockoutsOptionsCheck" .. i, panel, "InterfaceOptionsCheckButtonTemplate")
    cb:SetPoint("TOPLEFT", 14, -56 - (i - 1) * 26)
    _G[cb:GetName() .. "Text"]:SetText(label)
    cb.tooltipText = tip
    cb:SetScript("OnClick", function(self)
        set(self:GetChecked() and true or false)
        ns.Fire("RL_DATA_CHANGED")
    end)
    cb.Refresh = function(self) self:SetChecked(get()) end
    checks[i] = cb
    return cb
end

local function Opt(key) return function() return ns.db.options[key] end end
local function SetOpt(key) return function(v) ns.db.options[key] = v end end

Check("Show minimap button", "The key icon on the minimap.",
    function() return not ns.db.minimap.hide end,
    function(v) ns.MinimapButton.SetShown(v) end)
Check("Show heroic dungeon lockouts", "Besides raids, show heroic 5-man lockouts.",
    Opt("showDungeons"), SetOpt("showDungeons"))
Check("Show characters below level 80", "Low level characters are otherwise only shown when they have a lockout.",
    Opt("showLowLevel"), SetOpt("showLowLevel"))
Check("Show characters of all realms", "Otherwise only characters of the realm you're on.",
    Opt("allRealms"), SetOpt("allRealms"))
Check("Show instances this hour on the bar", "Adds (2/5) to the bar text once you entered an instance this hour.",
    Opt("barLimit"), SetOpt("barLimit"))

----------------------------------------------------------------------
-- Characters (scrollable list)
----------------------------------------------------------------------
local charTitle = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
charTitle:SetPoint("TOPLEFT", 16, -56 - #checks * 26 - 12)
charTitle:SetText("Characters  |cff888888(untick to hide; Forget deletes the stored data)|r")

local scroll = CreateFrame("ScrollFrame", "RaidLockoutsOptionsScroll", panel, "UIPanelScrollFrameTemplate")
scroll:SetPoint("TOPLEFT", charTitle, "BOTTOMLEFT", 0, -6)
scroll:SetPoint("BOTTOMRIGHT", -32, 16)
local list = CreateFrame("Frame", nil, scroll)
list:SetWidth(360); list:SetHeight(10)
scroll:SetScrollChild(list)

local rows = {}
local CHAR_ROW_H = 24

local function Row(i)
    local row = rows[i]
    if row then return row end
    row = CreateFrame("Frame", nil, list)
    row:SetHeight(CHAR_ROW_H)
    row:SetPoint("TOPLEFT", 0, -(i - 1) * CHAR_ROW_H)
    row:SetPoint("RIGHT", list, "RIGHT")

    row.check = CreateFrame("CheckButton", "RaidLockoutsOptionsChar" .. i, row, "InterfaceOptionsCheckButtonTemplate")
    row.check:SetPoint("LEFT", 0, 0)
    row.check:SetScript("OnClick", function(self)
        ns.Characters.SetHidden(row.char, not self:GetChecked())
    end)
    row.label = _G[row.check:GetName() .. "Text"]

    row.forget = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
    row.forget:SetWidth(64); row.forget:SetHeight(20)
    row.forget:SetPoint("RIGHT", 0, 0)
    row.forget:SetText("Forget")
    row.forget:SetScript("OnClick", function()
        ns.Characters.Forget(row.char)
        Options.Refresh()
    end)
    rows[i] = row
    return row
end

function Options.Refresh()
    version:SetText(ns.VERSION)
    for _, cb in ipairs(checks) do cb:Refresh() end
    local chars = ns.Characters.List(true)
    local current = ns.Characters.Current()
    for i, c in ipairs(chars) do
        local row = Row(i)
        row.char = c
        row.check:SetChecked(not c.hidden)
        row.label:SetText(string.format("%s%s|r |cff888888%s - level %s - %d lockout(s)|r",
            ns.ClassColor(c.class), c.name, c.realm, tostring(c.level or "?"), ns.Lockouts.Count(c)))
        if c == current then row.forget:Disable() else row.forget:Enable() end
        row:Show()
    end
    for i = #chars + 1, #rows do rows[i]:Hide() end
    list:SetHeight(math.max(10, #chars * CHAR_ROW_H))
    list:SetWidth(scroll:GetWidth())
end

panel:SetScript("OnShow", Options.Refresh)
InterfaceOptions_AddCategory(panel)

function Options.Open()
    -- 3.3.5 often opens the wrong page on the first call; calling twice is the known fix
    InterfaceOptionsFrame_OpenToCategory(panel)
    InterfaceOptionsFrame_OpenToCategory(panel)
end
