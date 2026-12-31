-- ColorTheoryUI.lua
-- Compact graphic-design color theory UI for WoW Forever (## Interface: 16001).

local addonName, ns = ...

local DEFAULT_DB = {
    selectedId = "red",
    minimapAngle = 215,
    showMinimap = true,
}

local ROLE_TIPS = {
    "60% Dominant: Primary surface or base layer",
    "30% Secondary: Supporting contrast or bridge",
    "10% Accent: Small focal details and highlights",
}

local NEUTRAL_TIPS = {
    "Trim / Metal: Borders, clasps, or frame accents",
    "Dark Anchor: Grounding shadows or base layers",
    "Light Highlight: Crisp edges and focal pops",
}

local BACKDROP_TEMPLATE = BackdropTemplateMixin and "BackdropTemplate" or nil

local mainFrame
local minimapBtn
local swatchButtons = {}
local harmonyRows = {}
local selectedPreview
local selectedText

local function EnsureDB()
    if type(ColorTheoryDB) ~= "table" then
        ColorTheoryDB = {}
    end
    for k, v in pairs(DEFAULT_DB) do
        if ColorTheoryDB[k] == nil then
            ColorTheoryDB[k] = v
        end
    end
end

local function ApplyBackdrop(frame, bgR, bgG, bgB, bgA, edgeR, edgeG, edgeB, edgeA)
    if not frame.SetBackdrop then return end
    frame:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8x8",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = false,
        edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    frame:SetBackdropColor(bgR, bgG, bgB, bgA)
    frame:SetBackdropBorderColor(edgeR, edgeG, edgeB, edgeA)
end

local function ShowSwatchTooltip(anchor, color, roleTip)
    GameTooltip:SetOwner(anchor, "ANCHOR_RIGHT")
    GameTooltip:AddLine(color.name, 1, 0.85, 0.25)
    GameTooltip:AddLine("Hex: " .. color.hex, 0.82, 0.84, 0.88)
    if roleTip then
        GameTooltip:AddLine(roleTip, 0.65, 0.88, 0.68, true)
    end
    GameTooltip:Show()
end

local function HideTooltip()
    GameTooltip:Hide()
end

local function UpdatePaletteUI(baseId)
    ColorTheoryDB.selectedId = baseId
    local base, rows = ns.BuildPalettes(baseId)

    for _, btn in ipairs(swatchButtons) do
        local isSelected = (btn.colorId == base.id)
        if isSelected then
            btn.border:SetColorTexture(1, 0.84, 0.20, 1)
        else
            btn.border:SetColorTexture(0.04, 0.04, 0.05, 1)
        end
    end

    selectedPreview:SetColorTexture(base.r, base.g, base.b, 1)
    selectedText:SetText(string.format("%s  (%s · %s)", base.label, base.hex, base.temp))

    for i, rowUI in ipairs(harmonyRows) do
        local data = rows[i]
        rowUI.title:SetText(data.kind)
        rowUI.desc:SetText(data.desc)
        local tips = data.isNeutralRow and NEUTRAL_TIPS or ROLE_TIPS
        for j = 1, 3 do
            local cell = rowUI.cells[j]
            local c = data.colors[j]
            cell.colorData = c
            cell.roleTip = tips[j]
            cell.fill:SetColorTexture(c.r, c.g, c.b, 1)
            cell.label:SetText(c.name)
        end
    end
end

local function CreateSwatchCell(parent, width, height)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(width, height)
    f:EnableMouse(true)

    local border = f:CreateTexture(nil, "BACKGROUND")
    border:SetAllPoints()
    border:SetColorTexture(0.05, 0.05, 0.07, 1)

    local fill = f:CreateTexture(nil, "ARTWORK")
    fill:SetPoint("TOPLEFT", 1, -1)
    fill:SetPoint("BOTTOMRIGHT", -1, 1)

    local label = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    label:SetPoint("TOP", f, "BOTTOM", 0, -2)
    label:SetWidth(width + 14)
    label:SetJustifyH("CENTER")

    f.fill = fill
    f.label = label
    f:SetScript("OnEnter", function(self)
        if self.colorData then
            ShowSwatchTooltip(self, self.colorData, self.roleTip)
        end
    end)
    f:SetScript("OnLeave", HideTooltip)
    return f
end

local function CreateMainFrame()
    local f = CreateFrame("Frame", "ColorTheoryFrame", UIParent, BACKDROP_TEMPLATE)
    f:SetSize(446, 444)
    f:SetPoint("CENTER")
    f:SetFrameStrata("DIALOG")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    ApplyBackdrop(f, 0.08, 0.09, 0.12, 0.96, 0.36, 0.39, 0.46, 0.95)
    table.insert(UISpecialFrames, "ColorTheoryFrame")

    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -12)
    title:SetText("ColorTheory")

    local closeBtn = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    closeBtn:SetPoint("TOPRIGHT", -4, -4)

    local subtitle = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    subtitle:SetPoint("TOPLEFT", 16, -34)
    subtitle:SetText("Pick a base color (60% dominant) for color-theory pairings:")
    subtitle:SetTextColor(0.75, 0.78, 0.84)

    -- Base color swatch grid (2 rows x 8 columns)
    local cols = 8
    local swW, swH = 48, 22
    local gapX, gapY = 4, 4
    local startX, startY = 16, -54

    for idx, entry in ipairs(ns.BASE_COLORS) do
        local col = (idx - 1) % cols
        local row = math.floor((idx - 1) / cols)
        local btn = CreateFrame("Button", nil, f)
        btn:SetSize(swW, swH)
        btn:SetPoint("TOPLEFT", startX + col * (swW + gapX), startY - row * (swH + gapY))

        local border = btn:CreateTexture(nil, "BACKGROUND")
        border:SetAllPoints()
        border:SetColorTexture(0.04, 0.04, 0.05, 1)

        local fill = btn:CreateTexture(nil, "ARTWORK")
        fill:SetPoint("TOPLEFT", 2, -2)
        fill:SetPoint("BOTTOMRIGHT", -2, 2)
        fill:SetColorTexture(entry.r, entry.g, entry.b, 1)

        btn.colorId = entry.id
        btn.colorEntry = entry
        btn.border = border
        btn:SetScript("OnClick", function(self)
            UpdatePaletteUI(self.colorId)
        end)
        btn:SetScript("OnEnter", function(self)
            local e = self.colorEntry
            ShowSwatchTooltip(self, { name = e.label, hex = e.hex }, ROLE_TIPS[1])
        end)
        btn:SetScript("OnLeave", HideTooltip)

        table.insert(swatchButtons, btn)
    end

    -- Active selection bar
    local selBorder = f:CreateTexture(nil, "BACKGROUND")
    selBorder:SetSize(28, 18)
    selBorder:SetPoint("TOPLEFT", 16, -110)
    selBorder:SetColorTexture(0.02, 0.02, 0.03, 1)

    selectedPreview = f:CreateTexture(nil, "ARTWORK")
    selectedPreview:SetPoint("TOPLEFT", selBorder, "TOPLEFT", 1, -1)
    selectedPreview:SetPoint("BOTTOMRIGHT", selBorder, "BOTTOMRIGHT", -1, 1)

    selectedText = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    selectedText:SetPoint("LEFT", selBorder, "RIGHT", 8, 0)

    local div = f:CreateTexture(nil, "ARTWORK")
    div:SetHeight(1)
    div:SetPoint("TOPLEFT", 16, -136)
    div:SetPoint("TOPRIGHT", -16, -136)
    div:SetColorTexture(0.28, 0.30, 0.36, 0.9)

    -- Column headers for harmonies
    local colHeaders = {
        { text = "Harmony",        x = 16,  w = 148, align = "LEFT" },
        { text = "60% Main",       x = 176, w = 80,  align = "CENTER" },
        { text = "30% Secondary",  x = 264, w = 80,  align = "CENTER" },
        { text = "10% Accent",     x = 352, w = 80,  align = "CENTER" },
    }
    for _, h in ipairs(colHeaders) do
        local lbl = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        lbl:SetPoint("TOPLEFT", h.x, -144)
        lbl:SetWidth(h.w)
        lbl:SetJustifyH(h.align)
        lbl:SetText(h.text)
    end

    -- 5 harmony rows
    local rowTop = -164
    local rowStep = 50
    for i = 1, 5 do
        local y = rowTop - (i - 1) * rowStep
        local rowBg = f:CreateTexture(nil, "BACKGROUND")
        rowBg:SetPoint("TOPLEFT", 14, y + 3)
        rowBg:SetSize(418, 44)
        if i % 2 == 1 then
            rowBg:SetColorTexture(0.12, 0.13, 0.17, 0.65)
        else
            rowBg:SetColorTexture(0.09, 0.10, 0.14, 0.45)
        end

        local rTitle = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        rTitle:SetPoint("TOPLEFT", 18, y - 2)
        rTitle:SetWidth(150)
        rTitle:SetJustifyH("LEFT")

        local rDesc = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        rDesc:SetPoint("TOPLEFT", 18, y - 17)
        rDesc:SetWidth(152)
        rDesc:SetJustifyH("LEFT")
        rDesc:SetTextColor(0.68, 0.72, 0.78)

        local cells = {}
        local cellXs = { 181, 269, 357 }
        for j = 1, 3 do
            local cell = CreateSwatchCell(f, 70, 20)
            cell:SetPoint("TOPLEFT", cellXs[j], y - 3)
            cells[j] = cell
        end

        harmonyRows[i] = { title = rTitle, desc = rDesc, cells = cells }
    end

    local footer = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    footer:SetPoint("BOTTOMLEFT", 16, 10)
    footer:SetText("/colortheory or /palette to toggle  ·  minimap to toggle icon  ·  Hover for tips")

    f:Hide()
    return f
end

local function ToggleFrame()
    if not mainFrame then
        mainFrame = CreateMainFrame()
        UpdatePaletteUI(ColorTheoryDB.selectedId)
    end
    if mainFrame:IsShown() then
        mainFrame:Hide()
    else
        UpdatePaletteUI(ColorTheoryDB.selectedId)
        mainFrame:Show()
    end
end

local function PositionMinimapButton()
    if not minimapBtn then return end
    local rad = math.rad(ColorTheoryDB.minimapAngle or 215)
    local isSquare = (GetMinimapShape and GetMinimapShape() == "SQUARE")
    local x, y
    if isSquare then
        local r = 80
        local cx = math.cos(rad) * r
        local cy = math.sin(rad) * r
        local maxComp = math.max(math.abs(cx), math.abs(cy))
        if maxComp > 0 then
            local scale = r / maxComp
            cx = cx * scale
            cy = cy * scale
        end
        x, y = cx, cy
    else
        x = math.cos(rad) * 80
        y = math.sin(rad) * 80
    end
    minimapBtn:ClearAllPoints()
    minimapBtn:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

local function CreateMinimapButton()
    local btn = CreateFrame("Button", "ColorTheoryMinimapButton", Minimap)
    btn:SetSize(31, 31)
    btn:SetFrameStrata("MEDIUM")
    btn:SetFrameLevel(8)
    btn:RegisterForClicks("LeftButtonUp")
    btn:RegisterForDrag("LeftButton")
    btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local icon = btn:CreateTexture(nil, "BACKGROUND")
    icon:SetSize(20, 20)
    icon:SetPoint("CENTER", 0, 1)
    icon:SetTexture("Interface\\Icons\\INV_Misc_Gem_Pearl_05")
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    local border = btn:CreateTexture(nil, "OVERLAY")
    border:SetSize(52, 52)
    border:SetPoint("TOPLEFT")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

    btn:SetScript("OnClick", ToggleFrame)
    btn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine("ColorTheory", 1, 0.85, 0.25)
        GameTooltip:AddLine("Click to open color wheel palette.", 0.85, 0.85, 0.85)
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", HideTooltip)
    btn:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local cx, cy = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale()
            cx, cy = cx / scale, cy / scale
            ColorTheoryDB.minimapAngle = math.deg(math.atan2(cy - my, cx - mx))
            PositionMinimapButton()
        end)
    end)
    btn:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
    end)

    minimapBtn = btn
    PositionMinimapButton()
    if ColorTheoryDB.showMinimap then
        minimapBtn:Show()
    else
        minimapBtn:Hide()
    end
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:SetScript("OnEvent", function(self, event, loadedName)
    if event == "ADDON_LOADED" and loadedName == addonName then
        self:UnregisterEvent("ADDON_LOADED")
        EnsureDB()
        CreateMinimapButton()
    end
end)

SLASH_COLORTHEORY1 = "/colortheory"
SLASH_COLORTHEORY2 = "/palette"
SlashCmdList["COLORTHEORY"] = function(msg)
    local cmd = string.lower(string.gsub(msg or "", "^%s*(.-)%s*$", "%1"))
    if cmd == "test" then
        local count = ns.RunSelfTests()
        print("|cffFFD100ColorTheory:|r Self-tests passed (" .. tostring(count) .. " checks).")
    elseif cmd == "minimap" then
        ColorTheoryDB.showMinimap = not ColorTheoryDB.showMinimap
        if minimapBtn then
            if ColorTheoryDB.showMinimap then
                minimapBtn:Show()
            else
                minimapBtn:Hide()
            end
        end
        print("|cffFFD100ColorTheory:|r Minimap icon " .. (ColorTheoryDB.showMinimap and "shown." or "hidden."))
    else
        ToggleFrame()
    end
end
