# Phase 01 (v0.2a): Core Roguelike Run

## Context Links
- Overview: [plan.md](./plan.md)
- GDD: [../../plan.md](../../plan.md)
- Architecture: [../../docs/system-architecture.md](../../docs/system-architecture.md)

## Overview
- **Priority:** High
- **Status:** done
- **Description:** Build the complete 3-floor Roguelike Run loop: `SHIELD`/`HEAL` cells, `is_steel` and `cut_adjacent` flags, `CutConstraints` synchronized across Slasher/DeadlockSolver/Spawner, 3 distinct Bosses (`Stone Golem`, `Frost Warden`, `Ironclad`), 14 Relics, 1-of-3 Relic Draft popup, Save v2 (including mid-Draft), and full headless tests.

## Requirements
- **Cells:** `SHIELD` (`+8 Shield`, intersection counted once, absorbs damage before HP, resets each floor), `HEAL` (`+6 HP`, capped at `max_hp = 100`, HP persists across floors), `is_steel: bool`, `cut_adjacent: bool`.
- **Constraints (`CutConstraints`):** `locked_axis` (`NONE` / `HORIZONTAL` / `VERTICAL` — disables locked axis & L-cuts) and `steel_cells` (blocks internal seams adjacent to steel cells). Synced into `GridSeamSlasher`, `DeadlockSolver`, and Smart Block Spawner.
- **3-Floor Bosses:**
  1. `Stone Golem` (`550 HP`, 3 turns): `15 DMG + 2 GARBAGE`, slam `20 DMG`.
  2. `Frost Warden` (`850 HP`, 3 turns): `18 DMG + lock 1 axis for 1 player turn` (alternates V/H), slam `20 DMG`.
  3. `Ironclad` (`1200 HP`, 3 turns): `22 DMG + 1 GARBAGE`, passive `1–2` `is_steel` cells per spawned block (verified playable), slam `25 DMG`.
- **14 Relics:** `sharp_blade`, `perfect_balance`, `single_slash`, `lethal_angle`, `heavy_strike`, `flame_chain`, `armory`, `stone_breaker`, `multi_line`, `thick_armor`, `campfire`, `slam_resist`, `break_cap`, `sacrifice_shard`.
- **Relic Draft & HUD:** 1-of-3 unique draft after Floor 1 & 2 (`0.5s` anti-misclick cooldown), relic icon bar with 1-line tap tooltip, `RUN VICTORY` summary with relics.
- **Save v2:** Persist `floor_index`, `player_shield`, `active_relics`, `sacrifice_used_this_floor`, `active_constraints`, `pending_draft_options`; ignore v1 saves safely.

## Todo List
- [x] Extend `cell-data.gd`, create `cut-constraints.gd`, update `slash-bfs-helper.gd`, `grid-seam-slasher.gd`, `deadlock-solver.gd`, `block-templates.gd`, `damage-calculator.gd`
- [x] Create `boss-database.gd`, `relic-database.gd`, `relic-manager.gd`, `run-serializer.gd`, `run-spawner.gd`, update `boss-controller.gd`, `save-manager.gd`, `game-controller.gd`
- [x] Update `cell-draw-helper.gd`, `board-view.gd`, `slash-input-controller.gd`, `cutting-board-view.gd` (+ `cutting-board-painter.gd`), `hud-view.gd`, `result-popup.gd`, `game-screen.gd`, `game-screen.tscn`; create `relic-bar-view.gd`, `relic-draft-popup.gd`
- [x] Create `tests/run-v02a-tests.gd` + `tests/test-v02a-relics.gd` and verify all 5 test suites pass with every `.gd` file `< 200` lines
- [x] Update `docs/system-architecture.md` and root `plan.md`

## Success Criteria
- All v0.1 + v0.2a headless tests pass (`0 failed`, `0 warnings`).
- Every `.gd` file in `scripts/` and `tests/` is `< 200` lines.
