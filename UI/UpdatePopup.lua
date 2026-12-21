-- UpdatePopup: shows how to update, with the release link ready to copy.
-- (Addons can't open a browser or download files, so this is as far as WoW allows.)

local _, ns = ...

local UpdatePopup = {}
ns.UpdatePopup = UpdatePopup

local POPUP = "RAIDLOCKOUTS_UPDATE"

local function EditBoxOf(popup)
    return popup.editBox or _G[popup:GetName() .. "EditBox"]
end

local function SelectLink(editBox)
    editBox:SetText(ns.RELEASES_URL)
    editBox:SetFocus()
    editBox:HighlightText()
end

StaticPopupDialogs[POPUP] = {
    text = "|cff33ff99Raid Lockouts|r %s\n\n"
        .. "1. Press Ctrl+C to copy the link below and open it in your browser.\n"
        .. "2. Download |cffffd100RaidLockouts.zip|r.\n"
        .. "3. Close WoW, extract it into Interface\\AddOns (replace the files), start WoW.",
    button1 = OKAY,
    hasEditBox = 1,
    editBoxWidth = 350,
    OnShow = function(self)
        SelectLink(EditBoxOf(self))
    end,
    EditBoxOnTextChanged = function(self)
        -- keep the link intact if the player types into the box
        if self:GetText() ~= ns.RELEASES_URL then SelectLink(self) end
    end,
    EditBoxOnEnterPressed = function(self) self:GetParent():Hide() end,
    EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
    timeout = 0,
    whileDead = 1,
    hideOnEscape = 1,
}

function UpdatePopup.Show()
    local latest = ns.VersionCheck.latest
    local line
    if latest then
        line = string.format("version |cff00ff00%s|r is available (you have %s).", latest, ns.VERSION)
    else
        line = string.format("you have version %s, no newer version seen in your guild.", ns.VERSION)
    end
    StaticPopup_Show(POPUP, line)
end
