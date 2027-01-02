# ColorTheory

Lightweight World of Warcraft addon (`## Interface: 16001`) displaying color theory harmonies (**Complementary**, **Analogous**, **Split-Complementary**, **Triadic**, and **Metals & Trim**) using **RYB** or perceptual **OKLCH** color wheels and the 60-30-10 rule.

## Features
- **16 curated base swatches:** 12 wheel hues plus 4 neutrals (Ivory, Silver, Charcoal, Brown) with high-visibility borders.
- **RYB & OKLCH modes + character tones:** Toggle between classic artist (`RYB`) and perceptually uniform (`OKLCH`) harmonies, plus `Standard`, `Muted`, and `Deep` tone presets.
- **Value hierarchy & proportional 60-30-10 bars:** Separates 60% / 30% / 10% roles in OKLab lightness, displays a proportional 60-30-10 strip per row, and includes a photometric **Grayscale (Y)** preview.
- **Contrast, CVD checks & copy bar:** Shows max row WCAG contrast ratio, flags deutan/protan collisions (`!CVD`), and populates `#RRGGBB` and `|cffRRGGBB` copy boxes when you click any swatch.
- **Draggable minimap icon** (supports round and square minimaps) and `Esc` to close.

## Slash Commands
- `/colortheory` or `/palette` — Toggle the ColorTheory window
- `/palette minimap` — Show or hide the minimap button
- `/palette test` — Run built-in Lua self-tests

## Development
```bash
make test      # Run scripts/verify_addon.py, lua5.1 unit tests, and luacheck
make install   # Verify and sync ColorTheory/ to WoW Interface/AddOns/ColorTheory
make build     # Verify and package dist/ColorTheory-<version>.zip
make clean     # Remove dist/ and __pycache__/
```
