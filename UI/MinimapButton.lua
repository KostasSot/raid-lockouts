-- MinimapButton: icon on the minimap edge.
--   Hover: lockout grid.  Left-click: pin it.  Right-click: options.  Drag: move.
-- Position (angle) and visibility are saved in ns.db.minimap.
-- Works with round minimaps and square ones (e.g. ElvUI) via GetMinimapShape().

local _, ns = ...

local MinimapButton = {}
ns.MinimapButton = MinimapButton

local ICON = ns.ICON

local button = CreateFrame("Button", "RaidLockoutsMinimapButton", Minimap)
button:SetWidth(31); button:SetHeight(31)
button:SetFrameStrata("MEDIUM")
button:SetFrameLevel(8)
button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
button:RegisterForDrag("LeftButton")
button:Hide() -- shown once saved settings are loaded

local background = button:CreateTexture(nil, "BACKGROUND")
background:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
background:SetWidth(20); background:SetHeight(20)
background:SetPoint("TOPLEFT", 7, -5)

local icon = button:CreateTexture(nil, "ARTWORK")
icon:SetTexture(ICON)
icon:SetWidth(20); icon:SetHeight(20)
icon:SetPoint("TOPLEFT", 7, -5)
icon:SetTexCoord(0.05, 0.95, 0.05, 0.95)

local border = button:CreateTexture(nil, "OVERLAY")
border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
border:SetWidth(53); border:SetHeight(53)
border:SetPoint("TOPLEFT")

----------------------------------------------------------------------
-- Position
----------------------------------------------------------------------
local function UpdatePosition()
    local angle = math.rad(ns.db.minimap.angle)
    local x, y = math.cos(angle), math.sin(angle)
    local w = Minimap:GetWidth() / 2 + 5
    local h = Minimap:GetHeight() / 2 + 5
    local shape = GetMinimapShape and GetMinimapShape() or "ROUND"
    if shape == "SQUARE" then
        -- push out along the diagonal, then clamp to the square's edges
        local dw, dh = math.sqrt(2 * w * w) - 10, math.sqrt(2 * h * h) - 10
        x = math.max(-w, math.min(x * dw, w))
        y = math.max(-h, math.min(y * dh, h))
    else
        x, y = x * w, y * h
    end
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

local function OnDragUpdate()
    local mx, my = Minimap:GetCenter()
    local px, py = GetCursorPosition()
    local scale = Minimap:GetEffectiveScale()
    px, py = px / scale, py / scale
    ns.db.minimap.angle = math.deg(math.atan2(py - my, px - mx)) % 360
    UpdatePosition()
end

button:SetScript("OnDragStart", function(self)
    self:LockHighlight()
    self:SetScript("OnUpdate", OnDragUpdate)
end)

button:SetScript("OnDragStop", function(self)
    self:SetScript("OnUpdate", nil)
    self:UnlockHighlight()
end)

----------------------------------------------------------------------
-- Click + tooltip
----------------------------------------------------------------------
button:SetScript("OnClick", function(self, mouseButton)
    if mouseButton == "RightButton" then
        ns.Options.Open()
    else
        ns.Grid.TogglePinned(self)
    end
end)

-- hover shows the lockout grid (it has the version and hints too)
button:SetScript("OnEnter", function(self)
    ns.Grid.ShowFor(self)
end)

button:SetScript("OnLeave", function()
    ns.Grid.HideHover()
end)

-- don't keep the hover grid open while dragging
button:HookScript("OnDragStart", function() ns.Grid.HideHover() end)

----------------------------------------------------------------------
-- Show / hide
----------------------------------------------------------------------
local function ApplyVisibility()
    if ns.db.minimap.hide then
        button:Hide()
    else
        UpdatePosition()
        button:Show()
    end
end

function MinimapButton.SetShown(show)
    ns.db.minimap.hide = not show or nil
    ApplyVisibility()
end

function MinimapButton.Toggle()
    ns.db.minimap.hide = not ns.db.minimap.hide
    ApplyVisibility()
    ns.Print(ns.db.minimap.hide
        and "Minimap button hidden. /lockouts minimap to show it again."
        or "Minimap button shown.")
end

ns.On("RL_READY", ApplyVisibility)
-- UI addons (e.g. ElvUI) may resize/reshape the minimap after we load: re-place then.
ns.RegisterEvent("PLAYER_ENTERING_WORLD", function()
    if ns.db and not ns.db.minimap.hide then UpdatePosition() end
end)
