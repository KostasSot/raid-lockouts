-- Grid: the characters x instances table. Only draws ns.Overview.Build().
--   Grid.ShowFor(owner)      hover popup next to a bar / minimap button
--   Grid.HideHover()         hide it again (unless pinned)
--   Grid.TogglePinned(owner) pin as a movable window (close with X or Escape)

local _, ns = ...

local Grid = {}
ns.Grid = Grid

local PAD, ROW_H, COL_GAP = 10, 15, 14
local REFRESH = 5 -- seconds between redraws while shown (countdowns)

local f = CreateFrame("Frame", "RaidLockoutsGrid", UIParent)
f:SetFrameStrata("TOOLTIP")
f:SetClampedToScreen(true)
f:SetBackdrop({
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 16,
    insets = { left = 4, right = 4, top = 4, bottom = 4 },
})
f:SetBackdropColor(0, 0, 0, 0.92)
f:SetBackdropBorderColor(0.6, 0.6, 0.6)
f:SetMovable(true)
f:RegisterForDrag("LeftButton")
f:SetScript("OnDragStart", function(self) if self.pinned then self:StartMoving() end end)
f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
f:Hide()
tinsert(UISpecialFrames, "RaidLockoutsGrid") -- Escape closes it

local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
close:SetWidth(24); close:SetHeight(24)
close:SetPoint("TOPRIGHT", 0, 0)
close:Hide()

----------------------------------------------------------------------
-- Font string pool + layout
----------------------------------------------------------------------
local pool, used = {}, 0

local function FS(font)
    used = used + 1
    local s = pool[used]
    if not s then
        s = f:CreateFontString(nil, "OVERLAY")
        pool[used] = s
    end
    s:SetFontObject(font or GameFontHighlightSmall)
    s:SetWidth(0) -- unconstrained, so GetStringWidth measures the full text
    s:ClearAllPoints()
    s:Show()
    return s
end

-- lines: { cells = { text, ... } } (aligned columns, first one left-aligned)
--     or { text = "..." } (free line); optional font, gap (space below)
local function Render(lines)
    used = 0
    local widths, textWidth = {}, 0
    for _, line in ipairs(lines) do
        if line.cells then
            line.fs = {}
            for j, text in ipairs(line.cells) do
                local s = FS(line.font)
                s:SetText(text)
                line.fs[j] = s
                widths[j] = math.max(widths[j] or 0, s:GetStringWidth())
            end
        else
            local s = FS(line.font)
            s:SetText(line.text)
            line.fs = s
            textWidth = math.max(textWidth, s:GetStringWidth())
        end
    end

    local xs, total = {}, 0
    for j = 1, #widths do
        xs[j] = total
        total = total + widths[j] + (j < #widths and COL_GAP or 0)
    end
    total = math.max(total, textWidth)

    local y = -PAD
    for _, line in ipairs(lines) do
        if line.cells then
            for j, s in ipairs(line.fs) do
                s:SetWidth(widths[j] + 1); s:SetHeight(ROW_H)
                s:SetJustifyH(j == 1 and "LEFT" or "CENTER")
                s:SetPoint("TOPLEFT", f, "TOPLEFT", PAD + xs[j], y)
            end
        else
            line.fs:SetWidth(total); line.fs:SetHeight(ROW_H)
            line.fs:SetJustifyH("LEFT")
            line.fs:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, y)
        end
        y = y - ROW_H - (line.gap or 0)
    end
    for i = used + 1, #pool do pool[i]:Hide() end
    f:SetWidth(math.max(total + 2 * PAD, 180))
    f:SetHeight(-y + PAD)
end

----------------------------------------------------------------------
-- Content
----------------------------------------------------------------------
local GREY, GREEN, YELLOW, ORANGE, BLUE, RED =
    "|cff666666", "|cff00ff00", "|cffffff00", "|cffffaa33", "|cff66ccff", "|cffff4444"

local function LockoutCell(l, now)
    if not l then return GREY .. "-|r" end
    local color = l.extended and BLUE or ORANGE
    return color .. ns.FormatTime(l.expires - now) .. "|r"
end

local function InstanceLabel(row)
    local tag = row.heroic and (RED .. "H|r") or ""
    if row.size > 5 then
        return row.name .. " |cffaaaaaa" .. row.size .. "|r" .. tag
    end
    return row.name .. (row.heroic and "" or " |cffaaaaaaN|r")
end

local function Section(title, n)
    local cells = { "|cffffd100" .. title .. "|r" }
    for i = 1, n do cells[i + 1] = "" end
    return { cells = cells, font = GameFontNormalSmall }
end

local function BuildLines()
    local o = ns.Overview.Build()
    local now, n = time(), #o.chars
    local multiRealm = ns.db.options.allRealms and ns.Characters.MultipleRealms()
    local lines = {}

    tinsert(lines, { text = "Raid Lockouts |cff888888" .. ns.VERSION .. "|r", font = GameFontNormal, gap = 4 })

    local header = { "" }
    for i, c in ipairs(o.chars) do
        local name = ns.ClassColor(c.class) .. c.name .. "|r"
        if c.level and c.level < ns.MAX_LEVEL then name = name .. " |cff888888" .. (c.level or "?") .. "|r" end
        if multiRealm then name = name .. "|cff888888-" .. c.realm .. "|r" end
        header[i + 1] = name
    end
    tinsert(lines, { cells = header, gap = 2 })

    local function Rows(title, rows)
        if #rows == 0 then return end
        tinsert(lines, Section(title, n))
        for _, row in ipairs(rows) do
            local cells = { InstanceLabel(row) }
            for i = 1, n do cells[i + 1] = LockoutCell(row.cells[i], now) end
            tinsert(lines, { cells = cells })
        end
    end
    Rows("Raids", o.raids)
    Rows("Dungeons", o.dungeons)
    if #o.raids == 0 and #o.dungeons == 0 then
        tinsert(lines, { text = GREY .. "No lockouts - all instances are free.|r" })
    end

    tinsert(lines, Section("Daily & weekly", n))
    local weeklyLabel = o.weeklyBoss and ("Weekly: |cffffffff" .. o.weeklyBoss .. "|r") or "Weekly raid quest"
    local random, weekly = { "Random heroic" }, { weeklyLabel }
    for i, c in ipairs(o.chars) do
        if c.level and c.level < ns.MAX_LEVEL then
            random[i + 1], weekly[i + 1] = "", ""
        else
            random[i + 1] = ns.Dailies.RandomHeroicDone(c) and (GREEN .. "Done|r") or (GREY .. "-|r")
            local state = ns.Dailies.Weekly(c)
            weekly[i + 1] = (state == "done" and (GREEN .. "Done|r"))
                or (state == "inLog" and (YELLOW .. "In log|r"))
                or (state == "unknown" and "|cffaaaaaa?|r") or (GREY .. "-|r")
        end
    end
    tinsert(lines, { cells = random })
    tinsert(lines, { cells = weekly, gap = 6 })
    if not o.weeklyBoss then
        tinsert(lines, { text = "|cff888888This week's weekly isn't known yet: it's learned when any character picks it up from Archmage Lan'dalock|r" })
    end

    tinsert(lines, { text = string.format("Daily reset: |cffffffff%s|r    Weekly reset: |cffffffff%s|r",
        o.daily and ns.FormatTime(o.daily) or "?",
        o.weekly and ns.FormatTime(o.weekly) or "? (needs a raid lockout)"), font = GameFontNormalSmall })
    local limit = string.format("Instances this hour: %s%d/%d|r",
        o.limitWait and RED or "|cffffffff", o.limitCount, ns.InstanceLimit.MAX)
    if o.limitWait then limit = limit .. "  -  next in " .. RED .. ns.FormatTime(o.limitWait) .. "|r" end
    tinsert(lines, { text = limit, font = GameFontNormalSmall })

    if not f.pinned then
        tinsert(lines, { text = "|cff888888Left-click: pin window   /lockouts options|r" })
    end
    return lines
end

local function Redraw()
    Render(BuildLines())
end

local elapsed = 0
f:SetScript("OnUpdate", function(_, e)
    elapsed = elapsed + e
    if elapsed >= REFRESH then
        elapsed = 0
        Redraw()
    end
end)

f:SetScript("OnHide", function(self)
    self.pinned = false
    self:SetFrameStrata("TOOLTIP")
    self:EnableMouse(false)
    close:Hide()
end)

ns.On("RL_DATA_CHANGED", function()
    if f:IsShown() then Redraw() end
end)

----------------------------------------------------------------------
-- Showing
----------------------------------------------------------------------
local function AnchorTo(owner)
    f:ClearAllPoints()
    if not owner then
        f:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
        return
    end
    local _, y = owner:GetCenter()
    if y and y > UIParent:GetHeight() / 2 then
        f:SetPoint("TOP", owner, "BOTTOM", 0, -4) -- bar at the top: open downwards
    else
        f:SetPoint("BOTTOM", owner, "TOP", 0, 4)
    end
end

function Grid.ShowFor(owner)
    ns.Lockouts.Request()
    if f.pinned then return end
    Redraw()
    AnchorTo(owner)
    f:Show()
end

function Grid.HideHover()
    if not f.pinned then f:Hide() end
end

function Grid.TogglePinned(owner)
    if f.pinned then
        f:Hide()
        return
    end
    if not f:IsShown() then AnchorTo(owner) end
    f.pinned = true
    f:SetFrameStrata("DIALOG")
    f:EnableMouse(true)
    close:Show()
    ns.Lockouts.Request()
    Redraw()
    f:Show()
end
