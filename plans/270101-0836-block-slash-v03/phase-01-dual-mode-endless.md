# Phase 01 — Dual-Mode & Endless High-Score Mode

## Context Links
- Overview: [plan.md](./plan.md)
- Architecture: [../../docs/system-architecture.md](../../docs/system-architecture.md)

## Overview
- **Priority:** High
- **Status:** Done
- **Goal:** Ship a polished *Block Blast*-style Endless mode with cutting mechanics alongside Boss Challenge.

## Requirements
- **Dual-Mode Architecture:** `GameMode` (`BOSS_CHALLENGE | ENDLESS`) routes `GameScreen` to `GameController`/`HudView` or `EndlessController`/`EndlessHudView` while sharing core bitboard, slasher, solver, and drag/board views.
- **Endless Rules:** Empty 8x8 start (`0` cells); immediate `GAME_OVER` on True Deadlock or Mid-turn Stuck (no HP, no `clear_3x3`); cells restricted to `NORMAL` (6 vibrant color variants), `DOUBLE`, and rare `BOMB` (no `SWORD`, `HEAL`, `SHIELD`, `FREEZE`, or Relics).
- **Scoring (`EndlessScoreCalculator`):**
  - Placement: `+10`/cell.
  - Line clear: `round(base_multi_line * combo_mult * double_mult * slash_mult)` with `base_multi_line` = `200 / 600 / 1,400 / 2,800`, `combo_mult = 1.0 + 0.5 * max(0, combo - 1)`, `MAX_ENDLESS_DOUBLE_MULT = 8.0`, `slash_mult` (`1.5` uncut, `1.2` equal_sizes, `1.0` other).
  - `ALL CLEAR` (`board == 0`): `+5,000 * combo_mult`.
- **Turn-Based Pacing (`EndlessSpawner` + `EndlessController`):**
  - Turns `1–12`: compact 7–8 cell templates, high Smart Spawner support, no steel.
  - Turns `13–28`: all 14 templates, moderate support, no steel.
  - Turns `29+`: ~22% chance of 1 verified `is_steel` cell; 5 consecutive non-clear turns spawn `1 GARBAGE`.
- **Dual Auto-Save & Stats (`SaveManager`):**
  - `user://block_slash_autosave_boss.json` (fallback read from legacy `user://block_slash_autosave.json`).
  - `user://block_slash_autosave_endless.json`.
  - `user://block_slash_stats.json` (`endless_best_score`, `endless_best_combo`, `boss_clears_count`).
- **UI & FX:**
  - `EndlessHudView` (rolling counter `0.35s`, live `BEST` + `★ KỶ LỤC MỚI`, `COMBO xN`, 3 compact icon buttons).
  - Tiered floating score popups (`< 1,000` white, `1,000–4,999` gold, `>= 5,000` / `ALL CLEAR` glowing orange-red + praise text).
  - Dual-card `MainMenu` with independent Continue/New buttons and stats.
  - `ResultPopup.show_endless_result()` keeping `0.7s` cooldown.

## Todo List
- [x] Commit & push `v0.2.2`
- [x] Add `GameMode`, `CellData.color_variant`, `BoardState` variant serialization, and `SaveManager` dual-slot + stats API
- [x] Implement `EndlessScoreCalculator`, `EndlessSpawner`, `EndlessSerializer`, `EndlessController`
- [x] Implement `EndlessHudView`, `EndlessScreenBridge`, `BoardView` endless preview, `FxController` tiered scores, `ResultPopup` endless view, `ThemePalette` endless theme, `CellDrawHelper` 6 colors, Dual-Card `MainMenu`
- [x] Create `tests/run-v03-tests.gd` and pass all 9 headless suites (0 errors, 0 warnings)
- [x] Verify every `.gd` file `< 200` raw lines
- [x] Export & sign `builds/block-slash-v0.3.apk` (`versionName="0.3.0"`, `version/code=5`)
- [x] Update `plan.md` and `docs/system-architecture.md`

## Success Criteria
- All 9 headless test suites pass with 0 failures and 0 warnings.
- Every `.gd` file under `scripts/` and `tests/` has `< 200` raw lines.
- `builds/block-slash-v0.3.apk` built, signed, and verified.
