# Phase 01 — v0.4a: Data-Driven Biomes, 22 Bosses & Terrain

## Context Links
- Overview: [plan.md](./plan.md)
- Architecture: [../../docs/system-architecture.md](../../docs/system-architecture.md)

## Requirements
- `res://data/biomes.json` (6 playable Biomes + `obsidian_spire` for T10) & `res://data/bosses.json` (22 Bosses with `intro_quote`).
- `RunDirector` seeded generation: 3/6 Biomes (`T1–T9`) + 1/4 Final Boss (`T10`), zero duplicates, Floor Scenarios (`STANDARD`, `BLITZ`, `BOUNTY`, `CURSED`), and `T11+` Overdrive.
- `TerrainGrid` decoupled from `Bitboard64`: 6 Biome terrain tiles + `GOLD_CHEST` (`BOUNTY`) + themed initial formations (`22–29` cells, `0` full lines, `1 HEAL + 1 SHIELD`).
- 22/22 Boss SVGs + mechanics hooks (`quake_titan`, `glacier_hag`, `spore_hydra`, `blight_leech`, `sand_wraith`, `dune_colossus`, `mirage_sphinx`, `null_sentinel`, `chrono_lich`, `apex_amalgam`, plus all 12 existing).
- 3-Layer visuals: `AmbientBackdrop` (7 themes, 3 depth levels, vignette, Phase 2 rage, scenario trim, headless-safe particles) + `TerrainDrawHelper`.

## Todo List
- [x] Create `data/biomes.json`, `data/bosses.json`, and 10 new Boss SVGs (22 total)
- [x] Extend `CellData` (`is_frostbitten`), refactor `BossDatabase` to load JSON, create `RunDirector`, wrap `TowerGenerator`
- [x] Create `TerrainGrid` and `TerrainDrawHelper`
- [x] Extend `BossMechanicsHelper` & `BossController` for all 22 Bosses
- [x] Wire `RunDirector`, `TerrainGrid`, scenarios & `intro_quote` into `TowerFlowHelper`, `GameController`, `RunSerializer`
- [x] Upgrade `ThemePalette`, create `AmbientBackdrop`, update `BoardView`, `CellDrawHelper`, `HudView`, `GameScreen`
- [x] Create `tests/run-v04a-tests.gd`, run all 11 headless suites & benchmark, confirm all `.gd` `< 200` lines
