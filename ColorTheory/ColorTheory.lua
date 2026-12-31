-- ColorTheory.lua
-- Pure graphic-design (RYB) color wheel math and 60-30-10 harmony builder.
-- Safe to run both inside WoW (via vararg `...`) and standalone in Lua 5.1.

local addonName, ns = ...
if type(ns) ~= "table" then
    ns = {}
end

local floor = math.floor
local abs = math.abs

-- Traditional artist/graphic-design RYB hue -> RGB hue stops (0..360).
-- Ensures complements match classic color theory (Red<->Green, Blue<->Orange, Yellow<->Purple).
local RYB_TO_RGB_STOPS = {
    { 0,   0   },
    { 60,  28  },
    { 120, 56  },
    { 180, 125 },
    { 240, 218 },
    { 300, 276 },
    { 360, 360 },
}

local function NormalizeDeg(deg)
    local d = deg % 360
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

local function RgbToHex(r, g, b)
    return string.format("#%02X%02X%02X",
        floor(Clamp(r, 0, 1) * 255 + 0.5),
        floor(Clamp(g, 0, 1) * 255 + 0.5),
        floor(Clamp(b, 0, 1) * 255 + 0.5))
end

local function NameForRybHue(rybDeg)
    local h = NormalizeDeg(rybDeg)
    if h < 15 or h >= 345 then return "Red"
    elseif h < 45 then return "Vermilion"
    elseif h < 75 then return "Orange"
    elseif h < 105 then return "Gold"
    elseif h < 135 then return "Yellow"
    elseif h < 165 then return "Olive-Lime"
    elseif h < 195 then return "Emerald"
    elseif h < 225 then return "Teal"
    elseif h < 255 then return "Cobalt Blue"
    elseif h < 285 then return "Indigo"
    elseif h < 315 then return "Purple"
    else return "Rose"
    end
end

local function MakeColorFromRyb(rybDeg, sat, light, customName)
    local h = NormalizeDeg(rybDeg)
    local rgbHue = RybToRgbHue(h)
    -- Lift lightness slightly near yellow so it reads as sunlit yellow rather than muddy brown.
    local adjL = light
    if h >= 80 and h <= 145 and adjL >= 0.45 then
        adjL = Clamp(adjL + 0.05, 0, 0.72)
    end
    local r, g, b = HslToRgb(rgbHue, sat, adjL)
    return {
        name = customName or NameForRybHue(h),
        r = r,
        g = g,
        b = b,
        hex = RgbToHex(r, g, b),
        ryb = h,
    }
end

local function MakeRgbColor(name, r, g, b)
    return {
        name = name,
        r = r,
        g = g,
        b = b,
        hex = RgbToHex(r, g, b),
    }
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
        entry.hex = RgbToHex(entry.r, entry.g, entry.b)
        entry.temp = "Neutral"
    else
        local c = MakeColorFromRyb(entry.ryb, entry.sat, entry.light, entry.label)
        entry.r, entry.g, entry.b, entry.hex = c.r, c.g, c.b, c.hex
        local h = entry.ryb
        if h <= 135 or h >= 315 then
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
            C("Ivory", 0.90, 0.88, 0.83), C("Warm Taupe", 0.64, 0.58, 0.50), C("Bronze", 0.68, 0.49, 0.26)),
        NeutralRow("Regal Accent", "Classic royal blue & warm gold trim",
            C("Ivory", 0.90, 0.88, 0.83), C("Cobalt Blue", 0.20, 0.40, 0.76), C("Warm Gold", 0.85, 0.68, 0.24)),
        NeutralRow("Cool Jewel", "Cool slate & jewel-tone teal accents",
            C("Ivory", 0.90, 0.88, 0.83), C("Slate Steel", 0.44, 0.49, 0.58), C("Teal", 0.15, 0.62, 0.58)),
        NeutralRow("Metals & Trim", "Trim metal, dark anchor & light highlight",
            C("Warm Gold", 0.85, 0.68, 0.24), C("Espresso", 0.27, 0.19, 0.14), C("Silver", 0.72, 0.75, 0.80), true),
    },
    silver = {
        NeutralRow("Classic Contrast", "Clean cool grey with bold cyan focal pop",
            C("Silver", 0.66, 0.69, 0.74), C("Obsidian", 0.18, 0.20, 0.24), C("Frost Cyan", 0.24, 0.68, 0.84)),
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
            C("Charcoal", 0.19, 0.20, 0.24), C("Gunmetal", 0.36, 0.38, 0.43), C("Crimson", 0.78, 0.18, 0.20)),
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
            C("Brown", 0.45, 0.29, 0.18), C("Forest", 0.22, 0.44, 0.26), C("Amber Gold", 0.84, 0.62, 0.20)),
        NeutralRow("Monochrome", "Warm umber, tan & light cream gradient",
            C("Brown", 0.45, 0.29, 0.18), C("Tan Suede", 0.68, 0.52, 0.36), C("Bone", 0.86, 0.82, 0.72)),
        NeutralRow("Teal Balance", "Warm brown anchored by cool teal pop",
            C("Brown", 0.45, 0.29, 0.18), C("Charcoal", 0.22, 0.23, 0.26), C("Teal", 0.18, 0.60, 0.58)),
        NeutralRow("Heritage", "Deep burgundy paired with warm brass",
            C("Brown", 0.45, 0.29, 0.18), C("Burgundy", 0.52, 0.16, 0.20), C("Brass", 0.78, 0.60, 0.24)),
        NeutralRow("Metals & Trim", "Trim metal, dark anchor & light highlight",
            C("Bronze", 0.74, 0.54, 0.24), C("Dark Umber", 0.26, 0.18, 0.13), C("Cream", 0.88, 0.84, 0.76), true),
    },
}

local function BuildWheelHarmonies(base)
    local h = base.ryb
    local mainColor = MakeColorFromRyb(h, base.sat, base.light, base.label)
    local deepShade = MakeColorFromRyb(h, Clamp(base.sat * 0.60, 0.2, 0.7), 0.26, "Deep " .. base.label)

    local comp = MakeColorFromRyb(h + 180, base.sat, 0.46)
    local analogA = MakeColorFromRyb(h - 30, base.sat * 0.90, 0.46)
    local analogB = MakeColorFromRyb(h + 30, base.sat * 0.95, 0.50)
    local splitA = MakeColorFromRyb(h + 150, base.sat * 0.78, 0.42)
    local splitB = MakeColorFromRyb(h + 210, base.sat * 0.88, 0.48)
    local triadA = MakeColorFromRyb(h + 120, base.sat * 0.88, 0.48)
    local triadB = MakeColorFromRyb(h + 240, base.sat * 0.88, 0.48)

    local isWarm = (base.temp == "Warm")
    local metalTrim = isWarm
        and MakeRgbColor("Warm Gold", 0.84, 0.66, 0.24)
        or MakeRgbColor("Silver", 0.72, 0.76, 0.82)
    local darkAnchor = isWarm
        and MakeRgbColor("Espresso", 0.25, 0.18, 0.14)
        or MakeRgbColor("Obsidian", 0.18, 0.20, 0.25)
    local lightHighlight = isWarm
        and MakeRgbColor("Warm Ivory", 0.90, 0.86, 0.77)
        or MakeRgbColor("Frost White", 0.86, 0.90, 0.95)

    return {
        {
            kind = "Complementary",
            desc = "Opposite on color wheel: bold 10% focal accent",
            colors = { mainColor, deepShade, comp },
        },
        {
            kind = "Analogous",
            desc = "Neighbor hues: smooth, natural 2-3 tone blend",
            colors = { mainColor, analogA, analogB },
        },
        {
            kind = "Split-Comp",
            desc = "Opposite neighbors: balanced 3-color harmony",
            colors = { mainColor, splitA, splitB },
        },
        {
            kind = "Triadic",
            desc = "Even 120-deg triangle: vibrant 3-way contrast",
            colors = { mainColor, triadA, triadB },
        },
        {
            kind = "Metals & Trim",
            desc = "Trim metal, dark anchor & light highlight",
            isNeutralRow = true,
            colors = { metalTrim, darkAnchor, lightHighlight },
        },
    }
end

function ns.GetBaseColorById(id)
    for _, entry in ipairs(ns.BASE_COLORS) do
        if entry.id == id then
            return entry
        end
    end
    return ns.BASE_COLORS[1]
end

function ns.BuildPalettes(baseId)
    local base = ns.GetBaseColorById(baseId)
    local rows = base.neutral and NEUTRAL_PALETTES[base.id] or BuildWheelHarmonies(base)
    return base, rows
end

function ns.RunSelfTests()
    assert(#ns.BASE_COLORS == 16, "expected 16 base swatches")
    assert(abs(RybToRgbHue(0) - 0) < 0.01, "RYB 0 -> RGB 0")
    assert(abs(RybToRgbHue(180) - 125) < 0.01, "RYB 180 -> RGB 125 (Green)")
    assert(abs(RybToRgbHue(240) - 218) < 0.01, "RYB 240 -> RGB 218 (Blue)")

    local red, redRows = ns.BuildPalettes("red")
    assert(red.id == "red" and red.temp == "Warm", "red lookup failed")
    assert(#redRows == 5, "expected 5 harmony rows for red")
    assert(redRows[1].colors[3].name == "Emerald",
        "red complement should be Emerald, got " .. redRows[1].colors[3].name)
    assert(redRows[4].colors[2].name == "Yellow", "red triad A should be Yellow")
    assert(redRows[4].colors[3].name == "Cobalt Blue", "red triad B should be Cobalt Blue")

    local blue, blueRows = ns.BuildPalettes("blue")
    assert(blue.temp == "Cool", "blue should be Cool")
    assert(blueRows[1].colors[3].name == "Orange", "blue complement should be Orange")
    assert(blueRows[5].colors[1].name == "Silver", "cool hue should recommend Silver metal")

    local purple, purpleRows = ns.BuildPalettes("purple")
    assert(purple.id == "purple")
    assert(purpleRows[1].colors[3].name == "Yellow", "purple complement should be Yellow")

    for _, entry in ipairs(ns.BASE_COLORS) do
        local b, rows = ns.BuildPalettes(entry.id)
        assert(b and #rows == 5, "every base color must yield 5 rows")
        for _, row in ipairs(rows) do
            assert(#row.colors == 3, "every row must have 3 colors")
            for _, c in ipairs(row.colors) do
                assert(c.r >= 0 and c.r <= 1, "R out of 0..1")
                assert(c.g >= 0 and c.g <= 1, "G out of 0..1")
                assert(c.b >= 0 and c.b <= 1, "B out of 0..1")
                assert(type(c.hex) == "string" and #c.hex == 7, "invalid hex")
            end
        end
    end
    return 16 + 7
end

if type(arg) == "table" and arg[1] == "--test" then
    local n = ns.RunSelfTests()
    print("ColorTheory self-tests passed (" .. tostring(n) .. " checks).")
end

_G[addonName or "ColorTheory"] = ns
