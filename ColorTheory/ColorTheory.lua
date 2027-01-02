-- ColorTheory.lua
-- RYB & perceptual OKLCH color-wheel math, 60-30-10 lightness hierarchy,
-- tone presets, WCAG contrast, and CVD collision checks.
-- Safe to run both inside WoW (via vararg `...`) and standalone in Lua 5.1.

local addonName, ns = ...
if type(ns) ~= "table" then
    ns = {}
end

local floor = math.floor
local abs = math.abs
local max = math.max
local min = math.min
local sqrt = math.sqrt
local cos = math.cos
local sin = math.sin
local atan2 = math.atan2
local rad = math.rad
local deg = math.deg

-- Traditional artist/graphic-design RYB hue -> RGB hue stops (0..360).
-- Preserves classic painter complements (Red<->Green, Blue<->Orange, Yellow<->Purple).
local RYB_TO_RGB_STOPS = {
    { 0,   0   },
    { 60,  28  },
    { 120, 56  },
    { 180, 125 },
    { 240, 218 },
    { 300, 276 },
    { 360, 360 },
}

ns.MODES = { "ryb", "oklch" }
ns.TONES = { "standard", "muted", "deep" }

local TONE_CONFIG = {
    standard = { chromaScale = 1.00, lShift =  0.00 },
    muted    = { chromaScale = 0.56, lShift =  0.03 },
    deep     = { chromaScale = 0.88, lShift = -0.10 },
}

local function NormalizeDeg(d)
    d = d % 360
    if d < 0 then
        d = d + 360
    end
    return d
end

local function Clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

local function Cbrt(x)
    if x >= 0 then
        return x ^ (1 / 3)
    end
    return -((-x) ^ (1 / 3))
end

local function SrgbToLinear(c)
    c = Clamp(c, 0, 1)
    if c <= 0.04045 then
        return c / 12.92
    end
    return ((c + 0.055) / 1.055) ^ 2.4
end

local function LinearToSrgb(c)
    c = Clamp(c, 0, 1)
    if c <= 0.0031308 then
        return 12.92 * c
    end
    return 1.055 * (c ^ (1 / 2.4)) - 0.055
end

local function RelativeLuminance(r, g, b)
    return 0.2126 * SrgbToLinear(r) + 0.7152 * SrgbToLinear(g) + 0.0722 * SrgbToLinear(b)
end

local function ContrastRatio(c1, c2)
    local y1 = c1.Y or RelativeLuminance(c1.r, c1.g, c1.b)
    local y2 = c2.Y or RelativeLuminance(c2.r, c2.g, c2.b)
    local hi = max(y1, y2)
    local lo = min(y1, y2)
    return (hi + 0.05) / (lo + 0.05)
end

local function SrgbToOklab(r, g, b)
    local rl, gl, bl = SrgbToLinear(r), SrgbToLinear(g), SrgbToLinear(b)
    local l = 0.4122214708 * rl + 0.5363325363 * gl + 0.0514459929 * bl
    local m = 0.2119034982 * rl + 0.6806995451 * gl + 0.1073969566 * bl
    local s = 0.0883024619 * rl + 0.2817188376 * gl + 0.6299787005 * bl
    local l_ = Cbrt(l)
    local m_ = Cbrt(m)
    local s_ = Cbrt(s)
    local L = 0.2104542553 * l_ + 0.7936177850 * m_ - 0.0040720468 * s_
    local a = 1.9779984951 * l_ - 2.4285922050 * m_ + 0.4505937099 * s_
    local b_ = 0.0259040371 * l_ + 0.7827717662 * m_ - 0.8086757660 * s_
    return L, a, b_
end

local function OklabToLinearSrgb(L, a, b)
    local l_ = L + 0.3963377774 * a + 0.2158037573 * b
    local m_ = L - 0.1055613458 * a - 0.0638541728 * b
    local s_ = L - 0.0894841775 * a - 1.2914855480 * b
    local l = l_ * l_ * l_
    local m = m_ * m_ * m_
    local s = s_ * s_ * s_
    return  4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
           -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
           -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s
end

local function InLinearSrgb(rl, gl, bl)
    return rl >= 0 and rl <= 1 and gl >= 0 and gl <= 1 and bl >= 0 and bl <= 1
end

local function SrgbToOklch(r, g, b)
    local L, a, b_ = SrgbToOklab(r, g, b)
    local C = sqrt(a * a + b_ * b_)
    local h = (C < 1e-6) and 0 or NormalizeDeg(deg(atan2(b_, a)))
    return L, C, h
end

-- Gamut-map into sRGB by bisecting chroma down at fixed L and hue.
local function OklchToSrgb(L, C, hDeg)
    L = Clamp(L, 0, 1)
    C = max(0, C)
    local hRad = rad(NormalizeDeg(hDeg))
    local cosH = cos(hRad)
    local sinH = sin(hRad)
    local rl, gl, bl = OklabToLinearSrgb(L, C * cosH, C * sinH)
    if not InLinearSrgb(rl, gl, bl) then
        local lo, hi = 0, C
        for _ = 1, 14 do
            local mid = (lo + hi) * 0.5
            local tr, tg, tb = OklabToLinearSrgb(L, mid * cosH, mid * sinH)
            if InLinearSrgb(tr, tg, tb) then
                lo = mid
            else
                hi = mid
            end
        end
        rl, gl, bl = OklabToLinearSrgb(L, lo * cosH, lo * sinH)
    end
    return LinearToSrgb(rl), LinearToSrgb(gl), LinearToSrgb(bl)
end

local function OkLabDistanceRgb(r1, g1, b1, r2, g2, b2)
    local L1, a1, b1_ = SrgbToOklab(r1, g1, b1)
    local L2, a2, b2_ = SrgbToOklab(r2, g2, b2)
    local dL, da, db = L1 - L2, a1 - a2, b1_ - b2_
    return sqrt(dL * dL + da * da + db * db)
end

-- Linear-sRGB CVD approximations (severity 1.0) for collision warnings.
local function SimDeutan(r, g, b)
    local rl, gl, bl = SrgbToLinear(r), SrgbToLinear(g), SrgbToLinear(b)
    return LinearToSrgb(0.367322 * rl + 0.860646 * gl - 0.227968 * bl),
           LinearToSrgb(0.280085 * rl + 0.672501 * gl + 0.047413 * bl),
           LinearToSrgb(-0.011820 * rl + 0.042940 * gl + 0.968881 * bl)
end

local function SimProtan(r, g, b)
    local rl, gl, bl = SrgbToLinear(r), SrgbToLinear(g), SrgbToLinear(b)
    return LinearToSrgb(0.152286 * rl + 1.052583 * gl - 0.204868 * bl),
           LinearToSrgb(0.114503 * rl + 0.786281 * gl + 0.099216 * bl),
           LinearToSrgb(-0.003882 * rl - 0.048116 * gl + 1.051998 * bl)
end

local function RgbToHex(r, g, b)
    return string.format("#%02X%02X%02X",
        floor(Clamp(r, 0, 1) * 255 + 0.5),
        floor(Clamp(g, 0, 1) * 255 + 0.5),
        floor(Clamp(b, 0, 1) * 255 + 0.5))
end

local function HexToWowCode(hex)
    return "|cff" .. string.sub(hex, 2)
end

local function RybToRgbHue(rybDeg)
    local h = NormalizeDeg(rybDeg)
    for i = 1, #RYB_TO_RGB_STOPS - 1 do
        local a = RYB_TO_RGB_STOPS[i]
        local b = RYB_TO_RGB_STOPS[i + 1]
        if h >= a[1] and h <= b[1] then
            local t = (h - a[1]) / (b[1] - a[1])
            return a[2] + t * (b[2] - a[2])
        end
    end
    return 0
end

local function HueToRgbChannel(p, q, t)
    if t < 0 then t = t + 1 end
    if t > 1 then t = t - 1 end
    if t < 1 / 6 then return p + (q - p) * 6 * t end
    if t < 1 / 2 then return q end
    if t < 2 / 3 then return p + (q - p) * (2 / 3 - t) * 6 end
    return p
end

local function HslToRgb(hDeg, s, l)
    local h = NormalizeDeg(hDeg) / 360
    s = Clamp(s, 0, 1)
    l = Clamp(l, 0, 1)
    if s == 0 then
        return l, l, l
    end
    local q = (l < 0.5) and (l * (1 + s)) or (l + s - l * s)
    local p = 2 * l - q
    return HueToRgbChannel(p, q, h + 1 / 3),
           HueToRgbChannel(p, q, h),
           HueToRgbChannel(p, q, h - 1 / 3)
end

-- Smooth raised-cosine lift centered on RYB yellow so dark splits never turn abruptly muddy.
local function SmoothYellowLift(rybDeg, baseL)
    local h = NormalizeDeg(rybDeg)
    local dist = abs(((h - 112.5 + 180) % 360) - 180)
    if dist >= 47.5 then
        return baseL
    end
    local w = 0.5 * (1 + cos(rad((dist / 47.5) * 180)))
    return Clamp(baseL + 0.065 * w, 0, 0.78)
end

local function NameForRybHue(rybDeg)
    local h = NormalizeDeg(rybDeg)
    if h < 15 or h >= 345 then return "Red"
    elseif h < 45 then return "Vermilion"
    elseif h < 75 then return "Orange"
    elseif h < 105 then return "Gold"
    elseif h < 135 then return "Yellow"
    elseif h < 165 then return "Olive"
    elseif h < 195 then return "Emerald"
    elseif h < 225 then return "Teal"
    elseif h < 255 then return "Cobalt Blue"
    elseif h < 285 then return "Indigo"
    elseif h < 315 then return "Purple"
    else return "Rose"
    end
end

local function NameForOklchHue(hDeg)
    local h = NormalizeDeg(hDeg)
    if h < 15 or h >= 350 then return "Crimson"
    elseif h < 35 then return "Red"
    elseif h < 55 then return "Vermilion"
    elseif h < 75 then return "Amber"
    elseif h < 95 then return "Gold"
    elseif h < 118 then return "Yellow"
    elseif h < 138 then return "Lime"
    elseif h < 162 then return "Emerald"
    elseif h < 185 then return "Teal"
    elseif h < 215 then return "Cyan"
    elseif h < 245 then return "Cerulean"
    elseif h < 272 then return "Cobalt Blue"
    elseif h < 292 then return "Indigo"
    elseif h < 322 then return "Violet"
    else return "Magenta"
    end
end

local function EnrichColor(color)
    local hex = RgbToHex(color.r, color.g, color.b)
    local L, C, h = SrgbToOklch(color.r, color.g, color.b)
    color.hex = hex
    color.wowCode = HexToWowCode(hex)
    color.Y = RelativeLuminance(color.r, color.g, color.b)
    color.L = L
    color.C = C
    color.h = h
    return color
end

local function MakeColorFromRyb(rybDeg, sat, light, customName)
    local h = NormalizeDeg(rybDeg)
    local rgbHue = RybToRgbHue(h)
    local adjL = SmoothYellowLift(h, light)
    local r, g, b = HslToRgb(rgbHue, sat, adjL)
    return EnrichColor({
        name = customName or NameForRybHue(h),
        r = r,
        g = g,
        b = b,
        ryb = h,
    })
end

local function MakeColorFromOklch(L, C, hDeg, customName)
    local h = NormalizeDeg(hDeg)
    local r, g, b = OklchToSrgb(L, C, h)
    return EnrichColor({
        name = customName or NameForOklchHue(h),
        r = r,
        g = g,
        b = b,
    })
end

local function MakeRgbColor(name, r, g, b)
    return EnrichColor({
        name = name,
        r = r,
        g = g,
        b = b,
    })
end

local function ApplyToneAndLightness(color, targetL, chromaScale)
    local c = MakeColorFromOklch(
        Clamp(targetL, 0.20, 0.92),
        color.C * chromaScale,
        color.h,
        color.name
    )
    c.ryb = color.ryb
    return c
end

local function ComputeRowDiagnostics(colors)
    local maxCR = 1
    local minCR = math.huge
    local worstCvd = math.huge
    local cvdDetail
    for i = 1, #colors - 1 do
        for j = i + 1, #colors do
            local a, b = colors[i], colors[j]
            local cr = ContrastRatio(a, b)
            if cr > maxCR then maxCR = cr end
            if cr < minCR then minCR = cr end
            local dr1, dg1, db1 = SimDeutan(a.r, a.g, a.b)
            local dr2, dg2, db2 = SimDeutan(b.r, b.g, b.b)
            local dDeut = OkLabDistanceRgb(dr1, dg1, db1, dr2, dg2, db2)
            if dDeut < worstCvd then
                worstCvd = dDeut
                if dDeut < 0.08 then
                    cvdDetail = a.name .. " / " .. b.name .. " (deutan)"
                end
            end
            local pr1, pg1, pb1 = SimProtan(a.r, a.g, a.b)
            local pr2, pg2, pb2 = SimProtan(b.r, b.g, b.b)
            local dProt = OkLabDistanceRgb(pr1, pg1, pb1, pr2, pg2, pb2)
            if dProt < worstCvd then
                worstCvd = dProt
                if dProt < 0.08 then
                    cvdDetail = a.name .. " / " .. b.name .. " (protan)"
                end
            end
        end
    end
    if minCR == math.huge then minCR = 1 end
    return {
        maxContrast = maxCR,
        minPairContrast = minCR,
        cvdWarn = (worstCvd < 0.08),
        cvdDetail = cvdDetail,
        worstCvd = worstCvd,
    }
end

local function AttachDiagnostics(row)
    local diag = ComputeRowDiagnostics(row.colors)
    row.maxContrast = diag.maxContrast
    row.minPairContrast = diag.minPairContrast
    row.cvdWarn = diag.cvdWarn
    row.cvdDetail = diag.cvdDetail
    return row
end

-- 16 curated base swatches: 12 RYB wheel steps (every 30 deg) + 4 design neutrals.
ns.BASE_COLORS = {
    { id = "red",       label = "Red",       ryb = 0,   sat = 0.72, light = 0.47 },
    { id = "vermilion", label = "Vermilion", ryb = 30,  sat = 0.76, light = 0.50 },
    { id = "orange",    label = "Orange",    ryb = 60,  sat = 0.78, light = 0.50 },
    { id = "gold",      label = "Gold",      ryb = 90,  sat = 0.74, light = 0.49 },
    { id = "yellow",    label = "Yellow",    ryb = 120, sat = 0.74, light = 0.52 },
    { id = "lime",      label = "Olive",     ryb = 150, sat = 0.58, light = 0.44 },
    { id = "green",     label = "Emerald",   ryb = 180, sat = 0.64, light = 0.40 },
    { id = "teal",      label = "Teal",      ryb = 210, sat = 0.68, light = 0.39 },
    { id = "blue",      label = "Blue",      ryb = 240, sat = 0.68, light = 0.46 },
    { id = "indigo",    label = "Indigo",    ryb = 270, sat = 0.62, light = 0.47 },
    { id = "purple",    label = "Purple",    ryb = 300, sat = 0.62, light = 0.45 },
    { id = "rose",      label = "Rose",      ryb = 330, sat = 0.66, light = 0.47 },
    { id = "ivory",     label = "Ivory",     neutral = true, r = 0.90, g = 0.88, b = 0.83 },
    { id = "silver",    label = "Silver",    neutral = true, r = 0.66, g = 0.69, b = 0.74 },
    { id = "charcoal",  label = "Charcoal",  neutral = true, r = 0.19, g = 0.20, b = 0.24 },
    { id = "brown",     label = "Brown",     neutral = true, r = 0.45, g = 0.29, b = 0.18 },
}

for _, entry in ipairs(ns.BASE_COLORS) do
    if entry.neutral then
        EnrichColor(entry)
        entry.temp = "Neutral"
    else
        local c = MakeColorFromRyb(entry.ryb, entry.sat, entry.light, entry.label)
        entry.r, entry.g, entry.b = c.r, c.g, c.b
        entry.hex, entry.wowCode = c.hex, c.wowCode
        entry.L, entry.C, entry.h, entry.Y = c.L, c.C, c.h, c.Y
        local ry = entry.ryb
        -- Green and purple are spectrally transitional rather than strictly warm or cool.
        if ry == 150 then
            entry.temp = "Neutral-Warm"
        elseif ry == 180 or ry == 300 then
            entry.temp = "Neutral-Cool"
        elseif ry <= 135 or ry >= 315 then
            entry.temp = "Warm"
        else
            entry.temp = "Cool"
        end
    end
end

local C = MakeRgbColor

local function NeutralRow(kind, desc, c1, c2, c3, isNeutralRow)
    return {
        kind = kind,
        desc = desc,
        isNeutralRow = isNeutralRow,
        colors = { c1, c2, c3 },
    }
end

local NEUTRAL_PALETTES = {
    ivory = {
        NeutralRow("Classic Contrast", "Crisp dark & crimson pop on warm ivory",
            C("Ivory", 0.90, 0.88, 0.83), C("Charcoal", 0.20, 0.21, 0.25), C("Crimson", 0.76, 0.18, 0.20)),
        NeutralRow("Monochrome", "Tonal parchment, bone & taupe layers",
            C("Ivory", 0.90, 0.88, 0.83), C("Warm Taupe", 0.68, 0.62, 0.54), C("Bronze", 0.50, 0.34, 0.16)),
        NeutralRow("Regal Accent", "Classic royal blue & warm gold trim",
            C("Ivory", 0.90, 0.88, 0.83), C("Cobalt Blue", 0.20, 0.40, 0.76), C("Warm Gold", 0.85, 0.68, 0.24)),
        NeutralRow("Cool Jewel", "Cool slate & jewel-tone teal accents",
            C("Ivory", 0.90, 0.88, 0.83), C("Slate Steel", 0.26, 0.32, 0.42), C("Teal", 0.14, 0.68, 0.63)),
        NeutralRow("Metals & Trim", "Trim metal, dark anchor & light highlight",
            C("Warm Gold", 0.85, 0.68, 0.24), C("Espresso", 0.27, 0.19, 0.14), C("Silver", 0.72, 0.75, 0.80), true),
    },
    silver = {
        NeutralRow("Classic Contrast", "Clean cool grey with bold cyan focal pop",
            C("Silver", 0.66, 0.69, 0.74), C("Obsidian", 0.18, 0.20, 0.24), C("Frost Cyan", 0.24, 0.78, 0.92)),
        NeutralRow("Monochrome", "Layered gunmetal, pewter & bright ice",
            C("Silver", 0.66, 0.69, 0.74), C("Gunmetal", 0.36, 0.39, 0.44), C("Bright Ice", 0.88, 0.92, 0.96)),
        NeutralRow("Warm Accent", "Cool silver paired with fiery crimson",
            C("Silver", 0.66, 0.69, 0.74), C("Dark Slate", 0.25, 0.27, 0.32), C("Crimson", 0.76, 0.18, 0.20)),
        NeutralRow("Violet Accent", "Neutral steel paired with vivid violet",
            C("Silver", 0.66, 0.69, 0.74), C("Navy Steel", 0.20, 0.28, 0.44), C("Purple", 0.56, 0.28, 0.74)),
        NeutralRow("Metals & Trim", "Trim metal, dark anchor & cool accent",
            C("Platinum", 0.82, 0.85, 0.90), C("Obsidian", 0.16, 0.17, 0.20), C("Navy Blue", 0.22, 0.34, 0.56), true),
    },
    charcoal = {
        NeutralRow("Crimson Edge", "Deep charcoal with vivid crimson accent",
            C("Charcoal", 0.19, 0.20, 0.24), C("Gunmetal", 0.42, 0.44, 0.50), C("Crimson", 0.92, 0.36, 0.34)),
        NeutralRow("Monochrome", "Dark slate, ash & brushed silver contrast",
            C("Charcoal", 0.19, 0.20, 0.24), C("Slate", 0.38, 0.40, 0.46), C("Silver", 0.74, 0.77, 0.82)),
        NeutralRow("Emerald Pop", "Dark base with crisp emerald highlights",
            C("Charcoal", 0.19, 0.20, 0.24), C("Deep Moss", 0.20, 0.32, 0.24), C("Emerald", 0.20, 0.72, 0.36)),
        NeutralRow("Royal Plum", "Deep plum bridge with warm gold accent",
            C("Charcoal", 0.19, 0.20, 0.24), C("Deep Plum", 0.34, 0.19, 0.42), C("Warm Gold", 0.86, 0.68, 0.22)),
        NeutralRow("Metals & Trim", "Trim metal, mid-tone & light highlight",
            C("Burnished Gold", 0.82, 0.64, 0.24), C("Ash Grey", 0.45, 0.47, 0.52), C("Bone", 0.86, 0.83, 0.75), true),
    },
    brown = {
        NeutralRow("Botanical", "Earthy brown with forest green & amber",
            C("Brown", 0.45, 0.29, 0.18), C("Forest", 0.16, 0.44, 0.24), C("Amber Gold", 0.90, 0.70, 0.24)),
        NeutralRow("Monochrome", "Warm umber, tan & light cream gradient",
            C("Brown", 0.45, 0.29, 0.18), C("Tan Suede", 0.68, 0.52, 0.36), C("Bone", 0.86, 0.82, 0.72)),
        NeutralRow("Teal Balance", "Warm brown anchored by cool teal pop",
            C("Brown", 0.45, 0.29, 0.18), C("Charcoal", 0.22, 0.23, 0.26), C("Teal", 0.18, 0.60, 0.58)),
        NeutralRow("Heritage", "Deep burgundy paired with warm brass",
            C("Brown", 0.45, 0.29, 0.18), C("Burgundy", 0.36, 0.10, 0.14), C("Brass", 0.86, 0.68, 0.28)),
        NeutralRow("Metals & Trim", "Trim metal, dark anchor & light highlight",
            C("Bronze", 0.74, 0.54, 0.24), C("Dark Umber", 0.26, 0.18, 0.13), C("Cream", 0.88, 0.84, 0.76), true),
    },
}

-- Separate 30% bridge and 10% accent in OKLab lightness so every row reads in grayscale.
local function RoleLightnessTargets(mainL)
    if mainL >= 0.67 then
        return Clamp(mainL - 0.30, 0.30, 0.54), Clamp(mainL - 0.14, 0.48, 0.72)
    elseif mainL <= 0.48 then
        return Clamp(mainL - 0.14, 0.24, 0.38), Clamp(mainL + 0.26, 0.64, 0.80)
    end
    return Clamp(mainL - 0.18, 0.30, 0.50), Clamp(mainL + 0.17, 0.66, 0.80)
end

-- Place yellow-leaning hues in the lighter role so they never collapse into dark olive-brown.
local function IsYellowishOkHue(hDeg)
    local h = NormalizeDeg(hDeg)
    return h >= 75 and h <= 125
end

local function BuildWheelHarmonies(base, mode, tone)
    local cfg = TONE_CONFIG[tone] or TONE_CONFIG.standard
    local useOklch = (mode == "oklch")
    local h = base.ryb
    local baseL = Clamp(base.L + cfg.lShift, 0.30, 0.86)
    local baseC = base.C * cfg.chromaScale
    local mainColor = MakeColorFromOklch(baseL, baseC, base.h, base.label)
    mainColor.ryb = h

    local lMid, lPop = RoleLightnessTargets(mainColor.L)
    local deepShade = MakeColorFromOklch(lMid, max(0.03, baseC * 0.72), base.h, "Deep " .. base.label)
    deepShade.ryb = h

    local function ResolveHue(offsetDeg)
        if useOklch then
            return NormalizeDeg(base.h + offsetDeg), nil, max(0.03, baseC)
        end
        local rybH = NormalizeDeg(h + offsetDeg)
        local rgbH = RybToRgbHue(rybH)
        local refR, refG, refB = HslToRgb(rgbH, base.sat, SmoothYellowLift(rybH, base.light))
        local _, refC, refOkH = SrgbToOklch(refR, refG, refB)
        return refOkH, rybH, max(0.03, refC * cfg.chromaScale)
    end

    local function MakeHarmonyColor(offsetDeg, targetL, chromaFactor)
        local okH, rybH, refC = ResolveHue(offsetDeg)
        local name = useOklch and NameForOklchHue(okH) or NameForRybHue(rybH)
        local c = MakeColorFromOklch(targetL, max(0.03, refC * chromaFactor), okH, name)
        c.ryb = rybH
        return c
    end

    local function MakePair(offA, offB, chromaA, chromaB)
        local hA = ResolveHue(offA)
        local hB = ResolveHue(offB)
        if IsYellowishOkHue(hA) and not IsYellowishOkHue(hB) then
            return MakeHarmonyColor(offA, lPop, chromaB), MakeHarmonyColor(offB, lMid, chromaA)
        end
        return MakeHarmonyColor(offA, lMid, chromaA), MakeHarmonyColor(offB, lPop, chromaB)
    end

    local comp = MakeHarmonyColor(180, lPop, 1.00)
    local analogA, analogB = MakePair(-30, 30, 0.80, 0.94)
    local splitA, splitB   = MakePair(150, 210, 0.80, 0.94)
    local triadA, triadB   = MakePair(120, 240, 0.84, 0.94)

    local isWarmFamily = (base.temp == "Warm" or base.temp == "Neutral-Warm")
    local metalTrim = isWarmFamily
        and MakeRgbColor("Warm Gold", 0.84, 0.66, 0.24)
        or MakeRgbColor("Silver", 0.72, 0.76, 0.82)
    local darkAnchor = isWarmFamily
        and MakeRgbColor("Espresso", 0.25, 0.18, 0.14)
        or MakeRgbColor("Obsidian", 0.18, 0.20, 0.25)
    local lightHighlight = isWarmFamily
        and MakeRgbColor("Warm Ivory", 0.90, 0.86, 0.77)
        or MakeRgbColor("Frost White", 0.86, 0.90, 0.95)

    if tone ~= "standard" then
        metalTrim = ApplyToneAndLightness(metalTrim, metalTrim.L + cfg.lShift * 0.5, cfg.chromaScale)
        darkAnchor = ApplyToneAndLightness(darkAnchor, darkAnchor.L + cfg.lShift * 0.3, cfg.chromaScale)
        lightHighlight = ApplyToneAndLightness(lightHighlight, lightHighlight.L + cfg.lShift * 0.3, cfg.chromaScale)
    end

    local compDesc = useOklch
        and "Optical OKLCH +180° opposite with value split"
        or "RYB opposite hue with 60-30-10 value split"

    return {
        AttachDiagnostics({
            kind = "Complementary",
            desc = compDesc,
            colors = { mainColor, deepShade, comp },
        }),
        AttachDiagnostics({
            kind = "Analogous",
            desc = "Neighbor hues stepped dark/light for readability",
            colors = { mainColor, analogA, analogB },
        }),
        AttachDiagnostics({
            kind = "Split-Comp",
            desc = "Opposite neighbors with dark bridge & light pop",
            colors = { mainColor, splitA, splitB },
        }),
        AttachDiagnostics({
            kind = "Triadic",
            desc = "Even 120° triangle balanced by lightness",
            colors = { mainColor, triadA, triadB },
        }),
        AttachDiagnostics({
            kind = "Metals & Trim",
            desc = "Trim metal, dark anchor & light highlight",
            isNeutralRow = true,
            colors = { metalTrim, darkAnchor, lightHighlight },
        }),
    }
end

local function BuildNeutralHarmonies(base, tone)
    local cfg = TONE_CONFIG[tone] or TONE_CONFIG.standard
    local source = NEUTRAL_PALETTES[base.id]
    local rows = {}
    for i, row in ipairs(source) do
        local colors = {}
        for j, col in ipairs(row.colors) do
            if tone == "standard" then
                colors[j] = col
            else
                local shift = (j == 1 and cfg.lShift * 0.4 or cfg.lShift * 0.5)
                colors[j] = ApplyToneAndLightness(col, col.L + shift, cfg.chromaScale)
            end
        end
        rows[i] = AttachDiagnostics({
            kind = row.kind,
            desc = row.desc,
            isNeutralRow = row.isNeutralRow,
            colors = colors,
        })
    end
    return rows
end

function ns.NormalizeMode(mode)
    if mode == "oklch" then return "oklch" end
    return "ryb"
end

function ns.NormalizeTone(tone)
    if TONE_CONFIG[tone] then return tone end
    return "standard"
end

function ns.GetBaseColorById(id)
    for _, entry in ipairs(ns.BASE_COLORS) do
        if entry.id == id then
            return entry
        end
    end
    return ns.BASE_COLORS[1]
end

function ns.BuildPalettes(baseId, mode, tone)
    local base = ns.GetBaseColorById(baseId)
    local m = ns.NormalizeMode(mode)
    local t = ns.NormalizeTone(tone)
    local rows = base.neutral and BuildNeutralHarmonies(base, t) or BuildWheelHarmonies(base, m, t)
    return base, rows
end

ns.SrgbToOklch = SrgbToOklch
ns.OklchToSrgb = OklchToSrgb
ns.RelativeLuminance = RelativeLuminance
ns.ContrastRatio = ContrastRatio

function ns.RunSelfTests()
    local checks = 0
    local function Check(cond, msg)
        assert(cond, msg)
        checks = checks + 1
    end

    Check(#ns.BASE_COLORS == 16, "expected 16 base swatches")
    Check(abs(RybToRgbHue(0) - 0) < 0.01, "RYB 0 -> RGB 0")
    Check(abs(RybToRgbHue(180) - 125) < 0.01, "RYB 180 -> RGB 125 (Green)")
    Check(abs(RybToRgbHue(240) - 218) < 0.01, "RYB 240 -> RGB 218 (Blue)")
    Check(NameForRybHue(150) == ns.GetBaseColorById("lime").label, "Olive naming consistent")

    -- OKLCH round-trip and gamut-mapping checks
    local r0, g0, b0 = 0.78, 0.24, 0.56
    local L0, C0, h0 = SrgbToOklch(r0, g0, b0)
    local r1, g1, b1 = OklchToSrgb(L0, C0, h0)
    Check(abs(r0 - r1) < 0.002 and abs(g0 - g1) < 0.002 and abs(b0 - b1) < 0.002,
        "OKLCH round-trip accuracy")
    local gr, gg, gb = OklchToSrgb(0.70, 0.38, 150)
    Check(gr >= 0 and gr <= 1 and gg >= 0 and gg <= 1 and gb >= 0 and gb <= 1,
        "out-of-gamut OKLCH clamps cleanly")

    -- Yellow lift continuity around old 0.45 boundary
    local yLo = SmoothYellowLift(120, 0.449)
    local yHi = SmoothYellowLift(120, 0.451)
    Check(abs(yHi - yLo) < 0.01, "yellow lift has no discontinuity at 0.45")

    -- Classic RYB identities
    local red, redRows = ns.BuildPalettes("red", "ryb", "standard")
    Check(red.id == "red" and red.temp == "Warm", "red lookup failed")
    Check(#redRows == 5, "expected 5 harmony rows for red")
    Check(redRows[1].colors[3].name == "Emerald",
        "red RYB complement should be Emerald, got " .. redRows[1].colors[3].name)
    Check(redRows[4].colors[2].name == "Yellow", "red triad A should be Yellow")
    Check(redRows[4].colors[3].name == "Cobalt Blue", "red triad B should be Cobalt Blue")

    -- OKLCH optical complement check (~180 deg away from Red)
    local _, redOkRows = ns.BuildPalettes("red", "oklch", "standard")
    local dH = abs(((redOkRows[1].colors[3].h - redOkRows[1].colors[1].h + 180) % 360) - 180)
    Check(dH > 170, "red OKLCH complement should be ~180 deg away, got " .. tostring(dH))

    -- Neutral-Warm / Neutral-Cool metal sanity checks
    local olive, oliveRows = ns.BuildPalettes("lime", "ryb", "standard")
    Check(olive.temp == "Neutral-Warm", "olive should be Neutral-Warm")
    Check(oliveRows[5].colors[1].name == "Warm Gold", "olive should pair with Warm Gold")

    local blue, blueRows = ns.BuildPalettes("blue", "ryb", "standard")
    Check(blue.temp == "Cool", "blue should be Cool")
    Check(blueRows[1].colors[3].name == "Orange", "blue complement should be Orange")
    Check(blueRows[5].colors[1].name == "Silver", "cool hue should recommend Silver metal")

    local purple, purpleRows = ns.BuildPalettes("purple", "ryb", "standard")
    Check(purple.id == "purple" and purple.temp == "Neutral-Cool", "purple temp check")
    Check(purpleRows[1].colors[3].name == "Yellow", "purple complement should be Yellow")

    -- Sweep all base colors x modes x tones for bounds, metadata, and value hierarchy
    for _, mode in ipairs(ns.MODES) do
        for _, tone in ipairs(ns.TONES) do
            for _, entry in ipairs(ns.BASE_COLORS) do
                local b, rows = ns.BuildPalettes(entry.id, mode, tone)
                Check(b and #rows == 5, "every base color must yield 5 rows")
                for _, row in ipairs(rows) do
                    Check(#row.colors == 3, "every row must have 3 colors")
                    Check(row.maxContrast >= 2.0,
                        string.format("%s/%s/%s/%s flat contrast %.2f",
                            entry.id, mode, tone, row.kind, row.maxContrast))
                    for _, c in ipairs(row.colors) do
                        Check(c.r >= 0 and c.r <= 1 and c.g >= 0 and c.g <= 1 and c.b >= 0 and c.b <= 1,
                            "RGB out of 0..1")
                        Check(type(c.hex) == "string" and #c.hex == 7, "invalid hex")
                        Check(type(c.wowCode) == "string" and #c.wowCode == 10, "invalid wowCode")
                        Check(type(c.Y) == "number" and c.Y >= 0 and c.Y <= 1, "invalid luminance")
                    end
                end
            end
        end
    end
    return checks
end

if type(arg) == "table" and arg[1] == "--test" then
    local n = ns.RunSelfTests()
    print("ColorTheory self-tests passed (" .. tostring(n) .. " checks).")
end

_G[addonName or "ColorTheory"] = ns