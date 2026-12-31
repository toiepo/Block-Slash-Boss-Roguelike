---
title: "Block Slash MVP v0.1 Implementation Plan"
description: "4-phase Godot 4 (GDScript) implementation plan for Block Slash core loop, bitboard slash/deadlock engine, portrait mobile UX, boss combat, and auto-save."
status: pending
priority: high
effort: medium
branch: main
tags: [godot4, gdscript, puzzle, roguelike, mvp-v01]
created: 2026-12-31
---

# Block Slash — MVP v0.1 Plan

## Overview

Build a playable portrait mobile MVP (`720x1280`, stretch `canvas_items`) in **Godot 4 (GDScript)** validating the core loop: *slash 1 large block (7–10 cells) into 2 pieces → fit both onto an 8x8 board → clear lines to damage Boss*.

**Architecture:** Decouple pure game logic (`scripts/core/`, zero Node/UI dependencies, testable headlessly via `godot --headless --script`) from rendering/input (`scripts/ui/`, `scenes/`) and procedural audio (`scripts/audio/`).

## Standards

- **Naming:** `kebab-case` descriptive filenames (`grid-seam-slasher.gd`, `deadlock-solver.gd`).
- **Modularity:** Keep every GDScript file `< 200` lines; split cleanly by responsibility.
- **No Premature Scope:** Defer Relic shop, multi-Boss tiers, Steel cells, procedural large-block generator, IAP/Ads, and final art to v0.2+.
- **Design Source:** [plan.md](../../plan.md)

## Phases

| Phase | File | Status | Depends On |
|---|---|---|---|
| 1. Project Setup & Core Data | [phase-01-project-setup-and-core-data.md](./phase-01-project-setup-and-core-data.md) | done | — |
| 2. Slash Engine & Deadlock Solver | [phase-02-slash-engine-and-deadlock-solver.md](./phase-02-slash-engine-and-deadlock-solver.md) | pending | Phase 1 |
| 3. Board UI, Slash & Drag UX | [phase-03-board-ui-slash-and-drag-ux.md](./phase-03-board-ui-slash-and-drag-ux.md) | pending | Phase 2 |
| 4. Combat, Boss, Auto-save & Polish | [phase-04-combat-boss-autosave-and-polish.md](./phase-04-combat-boss-autosave-and-polish.md) | pending | Phase 3 |

## Directory Blueprint

```
project.godot
scenes/main-game.tscn
scripts/
  core/    bitboard-64.gd, cell-data.gd, block-piece.gd, block-templates.gd,
           board-state.gd, grid-seam-slasher.gd, deadlock-solver.gd,
           damage-calculator.gd, boss-controller.gd, game-controller.gd, save-manager.gd
  ui/      board-view.gd, cutting-board-view.gd, drag-controller.gd,
           hud-view.gd, result-popup.gd
  audio/   procedural-sfx.gd
tests/     run-core-tests.gd
```

## Key Technical Pitfalls

1. **GDScript signed 64-bit `int`:** `bit 63` is the sign bit. Never use arithmetic `>>` on board masks; always test bits with `(board & (1 << idx)) != 0` and precompute row/col masks carefully.
2. **1-thumb L-cut usability:** Small cells on a `4x5` cutting board get obscured by the thumb. Use generous seam-vertex hit slop, bounding-box exterior start/end edges, and an extended slash indicator line.
3. **Turn-1 fairness & board init:** Random 35–45% occupancy must reject pre-filled full rows/cols and guarantee the Turn-1 block has at least one valid cut (or 0-cut) placement.
4. **Mid-turn Deadlock rule:** If Piece 1 is placed and Piece 2 has no legal placement, immediately trigger Boss slam (`20 DMG`, break combo, clear densest `3x3`, spawn new block).

## Success Criteria (MVP v0.1)

- All headless core unit tests pass (`tests/run-core-tests.gd`).
- Playable end-to-end on desktop mouse and Android touch (via Godot export).
- Zero timer pressure, smooth seam snapping + live split preview, Touch Offset `1.5–2` cells, and reliable `user://autosave.json` resume.
