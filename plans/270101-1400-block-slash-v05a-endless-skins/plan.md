---
title: Block Slash v0.5a — Endless Visual Overhaul & 3-Style Skin Selector
description: Visual overhaul for Endless mode with 3 selectable skins (chunky_toy, cyber_neon, dark_fantasy), SettingsPopup with live mini-previews, and slash/board juice.
status: done
priority: high
effort: medium
branch: main
tags: [v0.5a, endless, skins, ui, shaders]
created: 2027-01-01
---

# Block Slash v0.5a — Endless Visual Overhaul & 3-Style Skin Selector

## Scope
- **3 Endless skins:** `chunky_toy` (default), `cyber_neon`, `dark_fantasy`.
- **Settings persistence:** `endless_skin` field in `settings.json` with safe fallback to `chunky_toy`.
- **Isolated to Endless:** Boss Challenge keeps its 6 Biome visual system untouched for `v0.5b`.
- **Live hot-swap:** Switching skins mid-game updates Backdrop, HUD, Board, Cutting Tray, Drag Overlay, and Undo Button without resetting run state.
- **Slash & board juice:** Additive tapered `slash-glow.gdshader`, multi-layer seam trail, 32ms hit-stop, spring split pop, placement bounce (`1.08 -> 1.0`), glowing line-clear preview edges, and skin-colored bursts.

## Key Modules
- `scripts/ui/endless-skin-config.gd`
- `scripts/ui/block-skin-painter.gd`
- `scripts/ui/endless-backdrop.gd`
- `scripts/ui/settings-popup.gd`
- `tests/run-v05a-tests.gd`
