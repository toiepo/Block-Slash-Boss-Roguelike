---
title: "Block Slash v0.4.0 — Boss Tower Expansion"
description: "10-floor Boss Tower with Overdrive (T11+), 12 distinct Bosses (with SVG avatars), 4 Floor Affixes, Relic Lv.1-3 stacking, 2-Door Intermission (Loot vs Rest/Forge), and Boss Save v3."
status: done
priority: high
effort: high
branch: main
tags: [godot4, gdscript, boss-tower, v04, roguelike]
created: 2027-01-01
---

# Block Slash — v0.4.0 Boss Tower Expansion

## Overview

Expand **Boss Challenge** from 3 fixed floors into a replayable **10-floor Tower + Overdrive (T11+)** featuring a **12-Boss pool**, **4 Floor Affixes**, **Relic Lv.1–3 stacking**, **2-Door Intermission (Loot vs Rest/Forge)**, next-Boss previews, and **Boss Save v3** (without touching **Endless** mode or its v2 save slot).

## Phases

| Phase | File | Status | Scope |
|---|---|---|---|
| **Phase 01: Boss Tower Expansion** | [phase-01-boss-tower-expansion.md](./phase-01-boss-tower-expansion.md) | done | 9 new Boss SVGs, `BossDatabase` (12 Bosses + 4 Affixes), `TowerGenerator`, `BossMechanicsHelper`, `CutConstraints` (`forbid_straight`/`forbid_uncut`), Relic Lv.1–3 + Forge, `TowerFlowHelper`, `IntermissionPopup`, Boss Shield/Phase 2 HUD, Save v3, `run-v04-tests.gd`, `block-slash-v0.4.0.apk` |

## Core Constraints

- Every `.gd` file under `scripts/` and `tests/` remains strictly `< 200` raw lines.
- Endless mode and `block_slash_autosave_endless.json` remain untouched (`save_version = 2`).
- Zero errors / zero warnings in `--headless` across all 10 test suites.
