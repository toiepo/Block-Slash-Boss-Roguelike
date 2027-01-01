# Phase 01 — Boss Tower Expansion (v0.4.0)

## Context Links
- Overview: [plan.md](./plan.md)
- Architecture: [../../docs/system-architecture.md](../../docs/system-architecture.md)

## Scope
1. **12-Boss Pool & 9 new SVGs:** Stone Golem, Ember Stalker, Rift Crawler, Crystal Golem (Ch.1); Frost Warden, Void Weaver, Plague Maw, Mirror Phantom (Ch.2); Ironclad, Magma Core (Ch.3); Obsidian Overlord, Abyssal Architect (Final 2-phase Bosses).
2. **TowerGenerator (T1–T10 + T11+ Overdrive):** No duplicate Bosses per chapter, 4 Floor Affixes (`iron_plating`, `ruined_board`, `blood_frenzy`, `frost_wall`), HP curve `[350..5800]` then `1.3x`/floor.
3. **CutConstraints Extensions:** `forbid_straight` (Void Weaver) and `forbid_uncut` (Abyssal Architect P2) synced into `GridSeamSlasher`, `DeadlockSolver`, and `RunSpawner` with fast-paths when false.
4. **Relic Lv.1–3 Stacking & 2-Door Intermission:** Loot (`1-of-3` new or upgrade Lv.2/Lv.3) vs Rest/Forge (`+35 HP`, Forge permanent bonus, `+20 Max HP & +20 HP`), always showing next Boss preview.
5. **Boss Save v3 & UI:** Boss Shield bar + `[PHA 2]` tag + 4th theme (*Obsidian Sanctum*) + `ResultPopup` Overdrive button (`T11+`) + `boss_best_floor` stat.

## Todo List
- [x] Create 9 Boss SVG avatars matching `boss-stone-golem.svg`
- [x] Extend `CutConstraints`, `GridSeamSlasher`, `DeadlockSolver`, `BoardState`
- [x] Implement `BossDatabase` (12 Bosses), `TowerGenerator`, `BossMechanicsHelper`, upgrade `BossController`
- [x] Upgrade `RelicManager` (Lv.1–3 + Forge), `RunSpawner`, add `TowerFlowHelper`, update `GameController`, `SaveManager` (v3 Boss / v2 Endless), `RunSerializer`
- [x] Upgrade `ThemePalette`, `HudView`, `RelicBarView`, `RelicDraftPopup`, add `IntermissionPopup`, update `ResultPopup`, `game-screen.tscn`, `game-screen.gd`
- [x] Update impacted legacy assertions, create `tests/run-v04-tests.gd`, run all 10 headless suites & benchmark
- [x] Verify all `.gd` files `< 200` raw lines, export `builds/block-slash-v0.4.0.apk`, update docs
