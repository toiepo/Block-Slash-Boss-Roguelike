---
title: "Block Slash v0.2 Implementation Plan"
description: "2-stage roadmap for Block Slash v0.2: v0.2a (Core Roguelike Run: 3 Boss floors, 14 Relics, Shield/Heal/Steel, CutConstraints, Save v2) and v0.2b (Mobile Feel & Visual Polish)."
status: done
priority: high
effort: high
branch: main
tags: [godot4, gdscript, roguelike, v02, mobile]
created: 2026-12-31
---

# Block Slash — v0.2 Roadmap

## Overview

Expand the validated MVP v0.1 core loop into a full replayable **3-floor Boss Roguelike Run** while preserving strict modularity (`kebab-case.gd`, every `.gd` file `< 200` lines, pure `scripts/core/` decoupled from UI, 100% headless test coverage).

## Stages

| Stage | File | Status | Scope |
|---|---|---|---|
| **v0.2a: Core Roguelike Run** | [phase-01-v02a-core-roguelike-run.md](./phase-01-v02a-core-roguelike-run.md) | done | `SHIELD`/`HEAL`/`is_steel`/`cut_adjacent`, `CutConstraints`, 3 Boss floors, 14 Relics, Relic Draft popup, Save v2, `run-v02a-tests.gd` |
| **v0.2b: Mobile Feel & Visual Polish** | [phase-02-v02b-mobile-feel-and-visual-polish.md](./phase-02-v02b-mobile-feel-and-visual-polish.md) | done | Custom Theme/9-slice/Font, `GPUParticles2D`, 2D Shaders, Boss animations, floating DMG numbers, Android Haptics, Main Menu, 3-step Tutorial, custom App Icon, `block-slash-v0.2.apk` |
| **v0.2.1: Visual Polish** | (pushed `92abf09`) | done | 3 Boss SVG avatars, colored HP/Shield bars, Vietnamese theme font, floor-synced cutting board, menu hierarchy, `block-slash-v0.2.1.apk` |
| **v0.2.2: Special Cells & Sustain** | (pending review) | done | `BOMB` (3x3 chain BFS) & `FREEZE` (`+2` turn cap), `1 HEAL + 1 SHIELD` initial board, `HEAL +8 HP`, `+15 HP` floor clear heal, Adaptive Heal (`HP <= 50%`), 15th Relic `vampire_fang` (**Nanh Huyết**), Shape Language, multi-stat Ghost Preview, FX/SFX, `run-v022-tests.gd`, `block-slash-v0.2.2.apk` |

## Core Constraints

- Preserve all 422 v0.1 headless test assertions (updated only where v0.2a intentionally adjusts Floor 1 HP `600 -> 550` and final-floor Victory `floor_index = 2`).
- Synchronize `CutConstraints` (`locked_axis`, `steel_cells`) across `GridSeamSlasher`, `DeadlockSolver`, and Smart Block Spawner so constrained turns never generate unfair deadlocks.
- Bump `SaveManager.SAVE_VERSION` to `2` with safe ignore/fallback for v1 files and mid-Draft persistence (no save-scum rerolling).
