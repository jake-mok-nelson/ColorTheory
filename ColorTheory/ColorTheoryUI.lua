-- ColorTheoryUI.lua
-- Compact graphic-design color theory UI for WoW Forever (## Interface: 16001).

local addonName, ns = ...

local DEFAULT_DB = {
    selectedId = "red",
    mode = "ryb",
    tone = "standard",
    grayscale = false,
    minimapAngle = 215,
    showMinimap = true,
    framePos = nil,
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

local MODE_LABELS = {
    ryb = "Mode: RYB",
    oklch = "Mode: OKLCH",
}

local TONE_LABELS = {
    standard = "Tone: Standard",
    muted = "Tone: Muted",
    deep = "Tone: Deep",
}

local HARMONY_TIPS = {
    ["Complementary"] = "Opposite hues on the wheel. High contrast for bold 10% focal accents (UI highlights, gems, trim).",
    ["Analogous"] = "Neighboring hues next to each other. Smooth, cohesive blends for calm layered outfits or frames.",
    ["Split-Comp"] = "Your base color plus the two neighbors of its opposite. Strong contrast with less tension than pure complements.",
    ["Triadic"] = "Three hues evenly spaced (120°) around the wheel. Lively variety—keep one color dominant at 60%.",
    ["Metals & Trim"] = "Supporting metal, dark anchor, and light highlight chosen to match your base color's warmth.",
    ["Classic Contrast"] = "A high-contrast dark anchor paired with one crisp focal accent.",
    ["Monochrome"] = "Light, mid, and dark variations of the same neutral family for subtle layered depth.",
    ["Regal Accent"] = "Neutral ivory anchored by royal blue and warm gold trim.",
    ["Cool Jewel"] = "Cool slate bridge paired with a vivid jewel-tone teal accent.",
    ["Warm Accent"] = "Cool silver contrasted against a bold warm crimson pop.",
    ["Violet Accent"] = "Cool steel gray paired with a vivid violet highlight.",
    ["Crimson Edge"] = "Dark charcoal base lifted by gunmetal and a sharp crimson accent.",
    ["Emerald Pop"] = "Dark charcoal base grounded by deep moss and bright emerald accents.",
    ["Royal Plum"] = "Dark charcoal paired with deep plum and warm gold highlights.",
    ["Botanical"] = "Earthy brown paired with forest green and sunlit amber gold.",
    ["Teal Balance"] = "Warm brown cooled down by dark charcoal and a teal accent.",
    ["Heritage"] = "Rich brown grounded by deep burgundy and warm brass.",
}

local MODE_TIPS = {
    ryb = "Current: RYB (classic painter wheel). Red sits opposite Green; Blue opposite Orange.",
    oklch = "Current: OKLCH (perceptual wheel). Red sits opposite Cyan, with more even hue spacing.",
}

local TONE_TIPS = {
    standard = "Current: Standard. Balanced saturation and lightness.",
    muted = "Current: Muted. Lower chroma for calmer, softer palettes.",
    deep = "Current: Deep. Darker, richer tones with stronger mood.",
}

local BORDER_DEFAULT = { 0.30, 0.33, 0.40, 1 }
local BORDER_HOVER   = { 0.72, 0.76, 0.84, 1 }
local BORDER_ACTIVE  = { 1.00, 0.84, 0.20, 1 }

local BACKDROP_TEMPLATE = BackdropTemplateMixin and "BackdropTemplate" or nil

local mainFrame
local minimapBtn
local swatchButtons = {}
local harmonyRows = {}
local selectedPreview
local selectedText
local modeBtn
local toneBtn
local grayBtn
local ROLE_SHORT = { "60%", "30%", "10%" }
local NEUTRAL_SHORT = { "Trim", "Dark", "Light" }

local copyPreview
local copyNameText
local lastCopySlot = { row = 0, col = 0 }
local activeMainColor
local hexBox
local wowBox
local copyLock = false

local function EnsureDB()
    if type(ColorTheoryDB) ~= "table" then
        ColorTheoryDB = {}
    end
    for k, v in pairs(DEFAULT_DB) do
        if ColorTheoryDB[k] == nil then
            ColorTheoryDB[k] = v
        end
    end
    ColorTheoryDB.mode = ns.NormalizeMode(ColorTheoryDB.mode)
    ColorTheoryDB.tone = ns.NormalizeTone(ColorTheoryDB.tone)
    ColorTheoryDB.grayscale = not not ColorTheoryDB.grayscale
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

-- Convert WCAG relative luminance Y into display sRGB gray for accurate tonal checks.
local function LuminanceToSrgbGray(y)
    if y <= 0.0031308 then
        return 12.92 * y
    end
    return 1.055 * (y ^ (1 / 2.4)) - 0.055
end

local function DisplayRgb(color)
    if ColorTheoryDB and ColorTheoryDB.grayscale then
        local g = LuminanceToSrgbGray(color.Y or ns.RelativeLuminance(color.r, color.g, color.b))
        return g, g, g
    end
    return color.r, color.g, color.b
end

local function ShowSwatchTooltip(anchor, color, roleTip, rowData, colIdx)
    GameTooltip:SetOwner(anchor, "ANCHOR_RIGHT")
    GameTooltip:AddLine(color.name, 1, 0.85, 0.25)
    GameTooltip:AddLine(string.format("Hex: %s   WoW: %s", color.hex, color.wowCode or ""), 0.86, 0.88, 0.92)
    if color.L and color.Y then
        GameTooltip:AddLine(string.format("OKLab L: %d%%   Luminance Y: %.2f",
            math.floor(color.L * 100 + 0.5), color.Y), 0.72, 0.78, 0.88)
    end
    if roleTip then
        GameTooltip:AddLine(roleTip, 0.65, 0.88, 0.68, true)
    end
    if rowData then
        if colIdx and rowData.colors then
            local labels = rowData.isNeutralRow and NEUTRAL_SHORT or ROLE_SHORT
            local parts = {}
            for k = 1, #rowData.colors do
                if k ~= colIdx then
                    parts[#parts + 1] = string.format("vs %s: %.1f:1",
                        labels[k], ns.ContrastRatio(color, rowData.colors[k]))
                end
            end
            GameTooltip:AddLine("Contrast " .. table.concat(parts, "  ·  "), 0.78, 0.82, 0.88)
        else
            GameTooltip:AddLine(string.format("Row max contrast: %.1f:1", rowData.maxContrast or 1), 0.78, 0.82, 0.88)
        end
        if rowData.cvdWarn and rowData.cvdDetail then
            GameTooltip:AddLine("CVD caution: " .. rowData.cvdDetail, 1.0, 0.68, 0.28, true)
        end
    end
    GameTooltip:AddLine("Click to populate copy boxes.", 0.60, 0.64, 0.72)
    GameTooltip:Show()
end

local function HideTooltip()
    GameTooltip:Hide()
end

local function ShowInfoTooltip(anchor, title, lines)
    GameTooltip:SetOwner(anchor, "ANCHOR_RIGHT")
    GameTooltip:AddLine(title, 1, 0.85, 0.25)
    for _, line in ipairs(lines) do
        if type(line) == "table" then
            GameTooltip:AddLine(line[1], line[2], line[3], line[4], true)
        else
            GameTooltip:AddLine(line, 0.84, 0.87, 0.92, true)
        end
    end
    GameTooltip:Show()
end

local function ShowRowTooltip(anchor, rowData)
    if not rowData then return end
    local lines = {}
    local desc = HARMONY_TIPS[rowData.kind] or rowData.desc
    if desc then
        lines[#lines + 1] = desc
    end
    local cr = rowData.maxContrast or 1
    local crNote = cr >= 4.5 and "readable for text" or (cr >= 3.0 and "good visual separation" or "subtle contrast")
    lines[#lines + 1] = {
        string.format("Contrast %.1f:1 (lightest vs darkest pair; %s).", cr, crNote),
        0.72, 0.82, 0.90,
    }
    if rowData.cvdWarn and rowData.cvdDetail then
        lines[#lines + 1] = {
            "!CVD caution: " .. rowData.cvdDetail .. " may look similar with color-vision deficiency.",
            1.0, 0.68, 0.28,
        }
    end
    ShowInfoTooltip(anchor, rowData.kind, lines)
end

local function SetCopyColor(color, focusHex, rowIdx, colIdx)
    if not color or not hexBox or not wowBox then return end
    if rowIdx ~= nil and colIdx ~= nil then
        lastCopySlot.row = rowIdx
        lastCopySlot.col = colIdx
    end
    local r, g, b = DisplayRgb(color)
    copyPreview:SetColorTexture(r, g, b, 1)
    copyNameText:SetText(color.name)
    copyLock = true
    hexBox.savedText = color.hex
    hexBox:SetText(color.hex)
    local wc = color.wowCode or ("|cff" .. string.sub(color.hex, 2))
    wowBox.savedText = wc
    wowBox:SetText(wc)
    copyLock = false
    if focusHex then
        hexBox:SetFocus()
        hexBox:HighlightText()
    end
end

local function UpdateControlLabels()
    if not modeBtn then return end
    modeBtn:SetText(MODE_LABELS[ColorTheoryDB.mode] or MODE_LABELS.ryb)
    toneBtn:SetText(TONE_LABELS[ColorTheoryDB.tone] or TONE_LABELS.standard)
    if ColorTheoryDB.grayscale then
        grayBtn:SetText("Grayscale: ON")
    else
        grayBtn:SetText("Grayscale: OFF")
    end
end

local function UpdatePaletteUI(baseId)
    local mode = ns.NormalizeMode(ColorTheoryDB.mode)
    local tone = ns.NormalizeTone(ColorTheoryDB.tone)
    ColorTheoryDB.mode = mode
    ColorTheoryDB.tone = tone

    local base, rows = ns.BuildPalettes(baseId, mode, tone)
    ColorTheoryDB.selectedId = base.id
    local mainColor = (rows[1] and rows[1].colors and rows[1].colors[1]) or base
    activeMainColor = mainColor

    UpdateControlLabels()

    for _, btn in ipairs(swatchButtons) do
        local e = btn.colorEntry
        local r, g, b = DisplayRgb(e)
        btn.fill:SetColorTexture(r, g, b, 1)
        if btn.colorId == base.id then
            btn.border:SetColorTexture(unpack(BORDER_ACTIVE))
        else
            btn.border:SetColorTexture(unpack(BORDER_DEFAULT))
        end
    end

    local br, bg, bb = DisplayRgb(mainColor)
    selectedPreview:SetColorTexture(br, bg, bb, 1)
    selectedText:SetText(string.format("%s  ·  %s  ·  %s", base.label, mainColor.hex, base.temp))

    for i, rowUI in ipairs(harmonyRows) do
        local data = rows[i]
        rowUI.rowData = data
        rowUI.title:SetText(data.kind)
        rowUI.desc:SetText(data.desc)

        local cr = data.maxContrast or 1
        if data.cvdWarn then
            rowUI.badge:SetText(string.format("%.1f:1 !CVD", cr))
            rowUI.badge:SetTextColor(1.0, 0.70, 0.30)
        elseif cr >= 3.0 then
            rowUI.badge:SetText(string.format("%.1f:1", cr))
            rowUI.badge:SetTextColor(0.58, 0.86, 0.62)
        else
            rowUI.badge:SetText(string.format("%.1f:1", cr))
            rowUI.badge:SetTextColor(0.76, 0.78, 0.84)
        end

        local tips = data.isNeutralRow and NEUTRAL_TIPS or ROLE_TIPS
        for j = 1, 3 do
            local cell = rowUI.cells[j]
            local c = data.colors[j]
            local r, g, b = DisplayRgb(c)
            cell.colorData = c
            cell.roleTip = tips[j]
            cell.rowData = data
            cell.rowIdx = i
            cell.colIdx = j
            cell.fill:SetColorTexture(r, g, b, 1)
            cell.label:SetText(c.name)
            rowUI.barSegs[j]:SetColorTexture(r, g, b, 1)
        end
    end

    if copyNameText then
        local copyColor = mainColor
        if lastCopySlot.row > 0 and rows[lastCopySlot.row] and rows[lastCopySlot.row].colors[lastCopySlot.col] then
            copyColor = rows[lastCopySlot.row].colors[lastCopySlot.col]
        end
        SetCopyColor(copyColor, false)
    end
end

local function CreateSwatchCell(parent, width, height)
    local btn = CreateFrame("Button", nil, parent)
    btn:SetSize(width, height)

    local border = btn:CreateTexture(nil, "BACKGROUND")
    border:SetAllPoints()
    border:SetColorTexture(unpack(BORDER_DEFAULT))

    local fill = btn:CreateTexture(nil, "ARTWORK")
    fill:SetPoint("TOPLEFT", 1, -1)
    fill:SetPoint("BOTTOMRIGHT", -1, 1)

    local label = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    label:SetPoint("TOP", btn, "BOTTOM", 0, -2)
    label:SetWidth(width + 14)
    label:SetJustifyH("CENTER")

    btn.border = border
    btn.fill = fill
    btn.label = label
    btn:SetScript("OnClick", function(self)
        if self.colorData then
            SetCopyColor(self.colorData, true, self.rowIdx, self.colIdx)
        end
    end)
    btn:SetScript("OnEnter", function(self)
        self.border:SetColorTexture(unpack(BORDER_HOVER))
        if self.colorData then
            ShowSwatchTooltip(self, self.colorData, self.roleTip, self.rowData, self.colIdx)
        end
    end)
    btn:SetScript("OnLeave", function(self)
        self.border:SetColorTexture(unpack(BORDER_DEFAULT))
        HideTooltip()
    end)
    return btn
end

local function CreateCopyEditBox(parent, width, tipTitle, tipLine)
    local box = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    box:SetSize(width, 20)
    box:SetAutoFocus(false)
    box.savedText = ""
    box:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
    end)
    box:SetScript("OnEnterPressed", function(self)
        self:ClearFocus()
    end)
    box:SetScript("OnEditFocusGained", function(self)
        self:HighlightText()
    end)
    box:SetScript("OnEnter", function(self)
        ShowInfoTooltip(self, tipTitle, {
            tipLine,
            { "Click box and press Ctrl+C to copy.", 0.65, 0.88, 0.68 },
        })
    end)
    box:SetScript("OnLeave", HideTooltip)
    box:SetScript("OnTextChanged", function(self, userInput)
        if userInput and not copyLock and self.savedText then
            copyLock = true
            self:SetText(self.savedText)
            self:HighlightText()
            copyLock = false
        end
    end)
    return box
end

local function CreateMainFrame()
    local f = CreateFrame("Frame", "ColorTheoryFrame", UIParent, BACKDROP_TEMPLATE)
    f:SetSize(474, 520)
    local pos = ColorTheoryDB.framePos
    if type(pos) == "table" and type(pos.point) == "string" and type(pos.x) == "number" and type(pos.y) == "number" then
        f:SetPoint(pos.point, UIParent, pos.relPoint or pos.point, pos.x, pos.y)
    else
        f:SetPoint("CENTER")
    end
    f:SetFrameStrata("DIALOG")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint()
        if point and x and y then
            ColorTheoryDB.framePos = { point = point, relPoint = relPoint or point, x = x, y = y }
        end
    end)
    ApplyBackdrop(f, 0.08, 0.09, 0.12, 0.96, 0.36, 0.39, 0.46, 0.95)
    table.insert(UISpecialFrames, "ColorTheoryFrame")

    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -12)
    title:SetText("ColorTheory")

    local closeBtn = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    closeBtn:SetPoint("TOPRIGHT", -4, -4)

    local subtitle = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    subtitle:SetPoint("TOPLEFT", 16, -34)
    subtitle:SetText("Pick a base color (60% main). Hover labels or buttons for info:")
    subtitle:SetTextColor(0.75, 0.78, 0.84)

    -- Base color swatch grid (2 rows x 8 columns)
    local cols = 8
    local swW, swH = 50, 22
    local gapX, gapY = 5, 4
    local startX, startY = 18, -52

    for idx, entry in ipairs(ns.BASE_COLORS) do
        local col = (idx - 1) % cols
        local row = math.floor((idx - 1) / cols)
        local btn = CreateFrame("Button", nil, f)
        btn:SetSize(swW, swH)
        btn:SetPoint("TOPLEFT", startX + col * (swW + gapX), startY - row * (swH + gapY))

        local border = btn:CreateTexture(nil, "BACKGROUND")
        border:SetAllPoints()
        border:SetColorTexture(unpack(BORDER_DEFAULT))

        local fill = btn:CreateTexture(nil, "ARTWORK")
        fill:SetPoint("TOPLEFT", 2, -2)
        fill:SetPoint("BOTTOMRIGHT", -2, 2)
        fill:SetColorTexture(entry.r, entry.g, entry.b, 1)

        btn.colorId = entry.id
        btn.colorEntry = entry
        btn.border = border
        btn.fill = fill
        btn:SetScript("OnClick", function(self)
            lastCopySlot.row = 0
            lastCopySlot.col = 0
            UpdatePaletteUI(self.colorId)
        end)
        btn:SetScript("OnEnter", function(self)
            if self.colorId ~= ColorTheoryDB.selectedId then
                self.border:SetColorTexture(unpack(BORDER_HOVER))
            end
            local tipColor = (self.colorId == ColorTheoryDB.selectedId and activeMainColor) or self.colorEntry
            ShowSwatchTooltip(self, tipColor, ROLE_TIPS[1])
        end)
        btn:SetScript("OnLeave", function(self)
            if self.colorId == ColorTheoryDB.selectedId then
                self.border:SetColorTexture(unpack(BORDER_ACTIVE))
            else
                self.border:SetColorTexture(unpack(BORDER_DEFAULT))
            end
            HideTooltip()
        end)

        table.insert(swatchButtons, btn)
    end

    -- Active selection bar
    local selBorder = f:CreateTexture(nil, "BACKGROUND")
    selBorder:SetSize(28, 18)
    selBorder:SetPoint("TOPLEFT", 18, -108)
    selBorder:SetColorTexture(unpack(BORDER_DEFAULT))

    selectedPreview = f:CreateTexture(nil, "ARTWORK")
    selectedPreview:SetPoint("TOPLEFT", selBorder, "TOPLEFT", 1, -1)
    selectedPreview:SetPoint("BOTTOMRIGHT", selBorder, "BOTTOMRIGHT", -1, 1)

    selectedText = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    selectedText:SetPoint("LEFT", selBorder, "RIGHT", 8, 0)

    -- Mode, character tone, and luminance grayscale controls
    modeBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    modeBtn:SetSize(112, 22)
    modeBtn:SetPoint("TOPLEFT", 18, -134)
    modeBtn:SetScript("OnClick", function(self)
        ColorTheoryDB.mode = (ColorTheoryDB.mode == "ryb") and "oklch" or "ryb"
        UpdatePaletteUI(ColorTheoryDB.selectedId)
        if self:IsMouseOver() then
            ShowInfoTooltip(self, "Color Wheel Mode", {
                MODE_TIPS[ColorTheoryDB.mode] or MODE_TIPS.ryb,
                "RYB matches traditional art wheels; OKLCH uses modern perceptual opposites.",
                { "Click to toggle RYB / OKLCH.", 0.65, 0.88, 0.68 },
            })
        end
    end)
    modeBtn:SetScript("OnEnter", function(self)
        ShowInfoTooltip(self, "Color Wheel Mode", {
            MODE_TIPS[ColorTheoryDB.mode] or MODE_TIPS.ryb,
            "RYB matches traditional art wheels; OKLCH uses modern perceptual opposites.",
            { "Click to toggle RYB / OKLCH.", 0.65, 0.88, 0.68 },
        })
    end)
    modeBtn:SetScript("OnLeave", HideTooltip)

    toneBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    toneBtn:SetSize(124, 22)
    toneBtn:SetPoint("LEFT", modeBtn, "RIGHT", 6, 0)
    toneBtn:SetScript("OnClick", function(self)
        local cur = ColorTheoryDB.tone
        if cur == "standard" then
            ColorTheoryDB.tone = "muted"
        elseif cur == "muted" then
            ColorTheoryDB.tone = "deep"
        else
            ColorTheoryDB.tone = "standard"
        end
        UpdatePaletteUI(ColorTheoryDB.selectedId)
        if self:IsMouseOver() then
            ShowInfoTooltip(self, "Palette Tone", {
                TONE_TIPS[ColorTheoryDB.tone] or TONE_TIPS.standard,
                "Changes overall mood via saturation and lightness while keeping hues related.",
                { "Click to cycle Standard / Muted / Deep.", 0.65, 0.88, 0.68 },
            })
        end
    end)
    toneBtn:SetScript("OnEnter", function(self)
        ShowInfoTooltip(self, "Palette Tone", {
            TONE_TIPS[ColorTheoryDB.tone] or TONE_TIPS.standard,
            "Changes overall mood via saturation and lightness while keeping hues related.",
            { "Click to cycle Standard / Muted / Deep.", 0.65, 0.88, 0.68 },
        })
    end)
    toneBtn:SetScript("OnLeave", HideTooltip)

    grayBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    grayBtn:SetSize(112, 22)
    grayBtn:SetPoint("LEFT", toneBtn, "RIGHT", 6, 0)
    grayBtn:SetScript("OnClick", function(self)
        ColorTheoryDB.grayscale = not ColorTheoryDB.grayscale
        UpdatePaletteUI(ColorTheoryDB.selectedId)
        if self:IsMouseOver() then
            ShowInfoTooltip(self, "Grayscale Contrast Check", {
                ColorTheoryDB.grayscale and "Current: ON (showing brightness-accurate gray)." or "Current: OFF (showing full color).",
                "Converts colors by true luminance (Y). If swatches blend together in gray, they lack contrast.",
                { "Click to toggle grayscale preview.", 0.65, 0.88, 0.68 },
            })
        end
    end)
    grayBtn:SetScript("OnEnter", function(self)
        ShowInfoTooltip(self, "Grayscale Contrast Check", {
            ColorTheoryDB.grayscale and "Current: ON (showing brightness-accurate gray)." or "Current: OFF (showing full color).",
            "Converts colors by true luminance (Y). If swatches blend together in gray, they lack contrast.",
            { "Click to toggle grayscale preview.", 0.65, 0.88, 0.68 },
        })
    end)
    grayBtn:SetScript("OnLeave", HideTooltip)

    local div = f:CreateTexture(nil, "ARTWORK")
    div:SetHeight(1)
    div:SetPoint("TOPLEFT", 16, -162)
    div:SetPoint("TOPRIGHT", -16, -162)
    div:SetColorTexture(0.28, 0.30, 0.36, 0.9)

    -- Column headers for harmonies
    local colHeaders = {
        { text = "Harmony",        x = 18,  w = 172, align = "LEFT" },
        { text = "60% Main",       x = 200, w = 76,  align = "CENTER" },
        { text = "30% Secondary",  x = 290, w = 76,  align = "CENTER" },
        { text = "10% Accent",     x = 380, w = 76,  align = "CENTER" },
    }
    for _, h in ipairs(colHeaders) do
        local lbl = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        lbl:SetPoint("TOPLEFT", h.x, -170)
        lbl:SetWidth(h.w)
        lbl:SetJustifyH(h.align)
        lbl:SetText(h.text)
    end

    -- 5 harmony rows with proportional 60-30-10 bar
    local rowTop = -190
    local rowStep = 55
    for i = 1, 5 do
        local y = rowTop - (i - 1) * rowStep
        local rowBg = f:CreateTexture(nil, "BACKGROUND")
        rowBg:SetPoint("TOPLEFT", 14, y + 4)
        rowBg:SetSize(446, 50)
        if i % 2 == 1 then
            rowBg:SetColorTexture(0.12, 0.13, 0.17, 0.65)
        else
            rowBg:SetColorTexture(0.09, 0.10, 0.14, 0.45)
        end

        local rowHit = CreateFrame("Frame", nil, f)
        rowHit:SetPoint("TOPLEFT", 14, y + 4)
        rowHit:SetSize(180, 50)
        rowHit:EnableMouse(true)
        rowHit:SetScript("OnEnter", function(self)
            ShowRowTooltip(self, harmonyRows[i] and harmonyRows[i].rowData)
        end)
        rowHit:SetScript("OnLeave", HideTooltip)

        local rTitle = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        rTitle:SetPoint("TOPLEFT", 18, y)
        rTitle:SetWidth(104)
        rTitle:SetJustifyH("LEFT")

        local rBadge = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        rBadge:SetPoint("TOPRIGHT", rowBg, "TOPRIGHT", -268, -5)
        rBadge:SetJustifyH("RIGHT")

        local rDesc = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        rDesc:SetPoint("TOPLEFT", 18, y - 15)
        rDesc:SetWidth(172)
        rDesc:SetJustifyH("LEFT")
        rDesc:SetTextColor(0.68, 0.72, 0.78)

        local cells = {}
        local cellXs = { 200, 290, 380 }
        for j = 1, 3 do
            local cell = CreateSwatchCell(f, 76, 18)
            cell:SetPoint("TOPLEFT", cellXs[j], y - 1)
            cells[j] = cell
        end

        -- Proportional 60-30-10 preview strip (152 + 1 + 76 + 1 + 26 = 256px)
        local barBorder = f:CreateTexture(nil, "BORDER")
        barBorder:SetPoint("TOPLEFT", 199, y - 33)
        barBorder:SetSize(258, 9)
        barBorder:SetColorTexture(0.24, 0.26, 0.32, 0.95)

        local seg1 = f:CreateTexture(nil, "ARTWORK")
        seg1:SetPoint("TOPLEFT", 200, y - 34)
        seg1:SetSize(152, 7)

        local seg2 = f:CreateTexture(nil, "ARTWORK")
        seg2:SetPoint("LEFT", seg1, "RIGHT", 1, 0)
        seg2:SetSize(76, 7)

        local seg3 = f:CreateTexture(nil, "ARTWORK")
        seg3:SetPoint("LEFT", seg2, "RIGHT", 1, 0)
        seg3:SetSize(26, 7)

        harmonyRows[i] = {
            title = rTitle,
            badge = rBadge,
            desc = rDesc,
            cells = cells,
            barSegs = { seg1, seg2, seg3 },
        }
    end

    -- Copy color codes bar (labeled Hex and WoW escape code)
    local copyDiv = f:CreateTexture(nil, "ARTWORK")
    copyDiv:SetHeight(1)
    copyDiv:SetPoint("BOTTOMLEFT", 16, 52)
    copyDiv:SetPoint("BOTTOMRIGHT", -16, 52)
    copyDiv:SetColorTexture(0.28, 0.30, 0.36, 0.9)

    local copyBorder = f:CreateTexture(nil, "BACKGROUND")
    copyBorder:SetSize(16, 16)
    copyBorder:SetPoint("BOTTOMLEFT", 18, 30)
    copyBorder:SetColorTexture(unpack(BORDER_DEFAULT))

    copyPreview = f:CreateTexture(nil, "ARTWORK")
    copyPreview:SetPoint("TOPLEFT", copyBorder, "TOPLEFT", 1, -1)
    copyPreview:SetPoint("BOTTOMRIGHT", copyBorder, "BOTTOMRIGHT", -1, 1)

    copyNameText = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    copyNameText:SetPoint("LEFT", copyBorder, "RIGHT", 6, 0)
    copyNameText:SetWidth(106)
    copyNameText:SetJustifyH("LEFT")

    local hexLbl = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    hexLbl:SetPoint("LEFT", copyNameText, "RIGHT", 8, 0)
    hexLbl:SetText("Hex:")

    hexBox = CreateCopyEditBox(f, 78, "Hex Color Code",
        "Standard #RRGGBB code for web tools, ElvUI, or external design apps.")
    hexBox:SetPoint("LEFT", hexLbl, "RIGHT", 8, 0)

    local wowLbl = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    wowLbl:SetPoint("LEFT", hexBox, "RIGHT", 14, 0)
    wowLbl:SetText("WoW:")

    wowBox = CreateCopyEditBox(f, 110, "WoW Color Code",
        "|cffRRGGBB escape code for WoW macros, chat text, addons, and WeakAuras.")
    wowBox:SetPoint("LEFT", wowLbl, "RIGHT", 8, 0)

    local footer = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    footer:SetPoint("BOTTOMLEFT", 16, 10)
    footer:SetText("/palette  ·  /palette minimap  ·  Click any swatch to fill codes  ·  Esc to close")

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