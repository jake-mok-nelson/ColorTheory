# AGENTS.md

Instructions for coding agents working in the **ColorTheory** World of Warcraft addon repository (`## Interface: 16001`).

> **Keep `AGENTS.md` current:** Whenever changes alter files, commands, SavedVariables, or tooling—or whenever you spot drift against the repo—update `AGENTS.md` in the same change.

## Repository Structure
- `ColorTheory/` — **Clean shipping addon folder.** Contains only `.toc`, `.lua`, `.xml`, `.tga`, `.blp`, `.ttf`, `.otf`, plus `OFL.txt`/`LICENSE*` if bundled. Never place scripts, screenshots, PNGs, JPGs, or scratch files here.
  - `ColorTheory/ColorTheory.toc` — Manifest (`## Interface: 16001`, `## SavedVariables: ColorTheoryDB`).
  - `ColorTheory/ColorTheory.lua` — Pure RYB color-wheel math, 16 base presets, 60-30-10 harmony generator, and `ns.RunSelfTests()` (runs standalone under `lua5.1 --test` and in-game via `/palette test`).
  - `ColorTheory/ColorTheoryUI.lua` — Movable UI (`ColorTheoryFrame`), minimap toggle (`ColorTheoryMinimapButton`), and `/colortheory` / `/palette` slash commands.
- `scripts/verify_addon.py` — Off-client verifier (stdlib only): clean folder, TOC `Interface`/`Version`, exact Linux casing, XML well-formedness, TGA headers, static TTF headers + `cmap` glyph coverage, Lua balance, and `16001` anti-patterns.
- `scripts/install.sh` — Safely syncs `ColorTheory/` to WoW `AddOns/ColorTheory` (refuses to target `AddOns/` directly or missing parent directories).
- `Makefile` — Auto-discovers `ColorTheory/ColorTheory.toc` (`test`, `install`, `build`, `clean`).
- `.luacheckrc` — Lua 5.1 lint config (`ColorTheory`, `ColorTheoryDB`, `SLASH_COLORTHEORY1/2`, `SlashCmdList`).
- `.github/workflows/ci-release.yml` — Runs `make test` first (fail fast), then headless `wowless` (`elune` taint-aware Lua 5.1, `wowf`), and publishes a serialized GitHub Release ZIP when `## Version:` in `ColorTheory.toc` has no matching `v<version>` tag.

## Commands
```bash
make test      # Run scripts/verify_addon.py, lua5.1 unit tests, and luacheck
make install   # Verify and sync ColorTheory/ to WoW AddOns dir (DEST or WOW_ADDONS_DIR)
make build     # Verify and package dist/ColorTheory-<version>.zip
make clean     # Remove dist/ and __pycache__/
```
- **Reload vs restart:** `.lua`/`.xml` edits apply with `/reload`. Adding/modifying `.tga`, `.blp`, `.ttf`, or `.toc` requires a **full WoW client restart**.
- **Single source of truth for version:** Edit `## Version:` in `ColorTheory/ColorTheory.toc` only. `Makefile` and CI read the `.toc`, and pushing a new version to `main` automatically tags and publishes a GitHub Release.

## WoW (`16001` / 12.0-Engine) Guardrails
1. **Never mutate Blizzard global tables/strings/colors.** Calling `NORMAL_FONT_COLOR:SetRGB(...)` or rewriting global strings taints combat execution. Use local RGB values on custom textures/FontStrings instead.
2. **No custom fields or `HookScript` on secure combat frames.** Store per-frame state in local weak-keyed tables (`setmetatable({}, { __mode = "k" })`) and wrap any `hooksecurefunc` callbacks in `pcall`.
3. **Guard secret values.** Check `issecretvalue ~= nil and issecretvalue(val)` before comparing, indexing, or branching on unit/aura values. Skip `EnumerateFrames()` scans during `InCombatLockdown()`.
4. **Lua traps:** Never use `ipairs({ _G.Foo, _G.Bar })` (stops at first `nil`). Never write `cond and boolExpr or true`. Never mix `SecureActionButtonTemplate` with `BackdropTemplate` (use a non-secure parent holder).
5. **UI compatibility:** Guard `BackdropTemplateMixin and "BackdropTemplate" or nil`, register popup/dialog frames in `UISpecialFrames`, and support `GetMinimapShape and GetMinimapShape() == "SQUARE"` on minimap buttons.
6. **Textures & fonts:** Use uncompressed 32-bit RGBA power-of-two `.tga` files, static `.ttf` fonts (no `fvar`), and bundle `OFL.txt` inside `ColorTheory/` whenever shipping SIL OFL fonts.
7. **Exact Linux casing:** Match `.toc` and asset paths identically.
