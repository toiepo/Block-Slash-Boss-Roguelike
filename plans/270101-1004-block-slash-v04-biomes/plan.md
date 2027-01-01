---
title: "Block Slash v0.4 — 6 Biomes, 22 Bosses & Dynamic Tower"
description: "2-stage roadmap: v0.4a (Data-Driven 6 Biomes, 22 Bosses, RunDirector, TerrainGrid, 3-Layer Visuals) and v0.4b (Items, Bounty/Cursed/Blitz rewards, Daily Seed)."
status: done
priority: high
effort: high
branch: main
tags: [godot4, gdscript, biomes, bosses, data-driven, v04]
created: 2027-01-01
---

# Block Slash — v0.4 Roadmap

## Overview

Refactor Boss Challenge into a **Data-Driven (`res://data/*.json`) 6-Biome + 22-Boss** roguelike tower where each seeded Run selects **3 of 6 Biomes + 1 of 4 Final Bosses**, introduces a decoupled **8x8 `TerrainGrid`** layer, **Floor Scenarios** (`STANDARD`/`BLITZ`/`BOUNTY`/`CURSED`), and **3-Layer dynamic visual theming** — keeping every `.gd` file `< 200` raw lines.

## Stages

| Stage | File | Status | Scope |
|---|---|---|---|
| **v0.4a: Biomes, 22 Bosses & Terrain** | [phase-01-v04a-biomes-22-bosses.md](./phase-01-v04a-biomes-22-bosses.md) | done | `data/biomes.json`, `data/bosses.json`, 10 new Boss SVGs (22 total), `RunDirector`, `TerrainGrid`, `AmbientBackdrop`, `TerrainDrawHelper`, `run-v04a-tests.gd` |
| **v0.4b: Consumables & Scenario Rewards** | [phase-02-v04b-items-and-progression.md](./phase-02-v04b-items-and-progression.md) | done | `data/items-and-relics.json`, 6 Consumables (2 slots), 12 Biome Relics, 6 Boss Signature Relics (33 total), 4 Crossroads Stations, `BOUNTY` x2 drafts, `BLITZ` drops, Save v3, `run-v04b-tests.gd`, `block-slash-v0.4.0.apk` |

## Constraints
- Preserve all existing test suites (`Phase 1` → `v0.4.0`), No-Undo rules, capped alternating Boss Shield, and isolated Endless v2 save.
- Keep the 6 functional cell colors (`SWORD`, `DOUBLE`, `HEAL`, `SHIELD`, `BOMB`, `FREEZE`) invariant across all 7 themes.
