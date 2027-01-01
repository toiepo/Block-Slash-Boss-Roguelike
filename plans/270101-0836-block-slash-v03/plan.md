---
title: "Block Slash v0.3 — Dual-Mode Update (Endless + Boss Challenge)"
description: "Add classic Endless high-score mode alongside Boss Challenge with dual autosave slots, Block Blast-style scoring, turn-based pacing, and upgraded 2-card menu."
status: done
priority: high
effort: medium
branch: main
tags: [godot4, gdscript, endless, dual-mode, v03]
created: 2027-01-01
---

# Block Slash — v0.3 Dual-Mode Plan

## Overview

Introduce **Dual-Mode** (`BOSS_CHALLENGE | ENDLESS`) reusing `Bitboard64`, `BoardState`, `GridSeamSlasher`, `DeadlockSolver`, `BoardView`, `CuttingBoardView`, and `DragDropController`, with strictly separated orchestration, HUD, and autosave slots (`< 200` lines per `.gd` file).

## Phases

| Phase | File | Status | Scope |
|---|---|---|---|
| **Phase 01: Dual-Mode & Endless** | [phase-01-dual-mode-endless.md](./phase-01-dual-mode-endless.md) | done | `GameMode`, `color_variant`, dual save slots + stats, `EndlessScoreCalculator`, `EndlessSpawner`, `EndlessSerializer`, `EndlessController`, `EndlessHudView`, `EndlessScreenBridge`, dual-card `MainMenu`, score popups, `run-v03-tests.gd`, `block-slash-v0.3.apk` |

## Core Constraints

- Boss Challenge retains 100% existing 3-floor Boss + 15 Relic mechanics and all existing test suites.
- Every `.gd` file under `scripts/` and `tests/` remains strictly `< 200` raw lines.
- Zero errors / zero warnings in `--headless` across all 9 test suites.
- Boss & Endless autosaves remain completely independent with safe fallback from legacy `block_slash_autosave.json`.
