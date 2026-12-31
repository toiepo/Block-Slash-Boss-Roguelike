# Phase 04: Combat, Boss, Auto-save & Polish

## Context Links

- Overview: [plan.md](./plan.md)
- Previous: [phase-03-board-ui-slash-and-drag-ux.md](./phase-03-board-ui-slash-and-drag-ux.md)
- GDD Spec: [../../plan.md](../../plan.md) (Sections 3, 5, 6.1, 8, 9)

## Overview

- **Priority:** High
- **Status:** done
- **Description:** Connect all core systems via the `GameController` state machine, add the sample Boss (`300 HP`, 3-turn intent: `15 DMG + 2 garbage`), implement `user://autosave.json` persistence, build `HUDView` and `ResultPopup` (with `0.7s` anti-misclick cooldown), and add procedural SFX + hit-stop/shake/flash juice.

## Key Insights

- **Turn State Machine clarity:**
  - `WAIT_CUT` (root block un-cut; `root_has_play` checked on spawn -> if `false`, trigger True Deadlock immediately after brief telegraph)
  - `SPLIT_HOLD_BOTH` (2 pieces ready; `Undo Cut` enabled; if pair cannot fit -> `Soft-Stuck` highlights `Undo Cut`)
  - `SPLIT_HOLD_ONE` (1 piece placed; `Undo Cut` disabled; check `is_mid_turn_deadlocked` -> if `true`, trigger Mid-turn Deadlock Boss slam!)
  - `RESOLVING` (hit-stop, line-clear flash, DMG float, Boss attack/slam animation)
  - `VICTORY` / `GAME_OVER` (show `ResultPopup` with `0.7s` button cooldown)
- **Boss Turn Timing:** Boss turn counter decrements **after a full player turn completes** (either both split pieces placed, or 1 whole 0-cut block placed). If Boss hits `0 HP` during the player's turn, Victory triggers immediately before Boss acts.
- **Auto-save Safety:** Write `user://autosave.json` after every state transition (spawn, valid cut, undo cut, piece placement, Boss action) using write-to-temp + rename (or validated JSON with `schema_version = 1`). Delete/clear save on `VICTORY` / `GAME_OVER` or explicit Restart.
- **Silent Mode Respect:** Godot respects mobile silent/ring switches on standard audio playback; keep a mute toggle accessible and never force audio override flags.

## Requirements

### Functional
- `BossController` (`scripts/core/boss-controller.gd`):
  - Stats: `max_hp = 300`, `hp = 300`, `turn_interval = 3`, `turns_left = 3`, `attack_dmg = 15`, `garbage_count = 2`.
  - Exposes `apply_damage(dmg)`, `tick_turn() -> Dictionary` (returns `{acted, dmg, garbage_count}`), `get_intent_text()`, `to_dict()` / `from_dict()`.
- `GameController` (`scripts/core/game-controller.gd`):
  - Orchestrates `BoardState`, `BossController`, `DamageCalculator`, `DeadlockSolver`, `SaveManager`, and emits clean signals to UI.
  - Player HP starts at `100`, `combo = 0`, `turn_had_clear = false`.
  - Combo increments once if at least 1 line cleared during the turn; resets to `0` at end of turn if no clear occurred (or on Deadlock slam).
  - Handles **True Deadlock** (on new block spawn) and **Mid-turn Deadlock** (after Piece 1 leaves Piece 2 unplaceable): `-20 HP`, `combo = 0`, clear densest `3x3` zone, spawn new block (check Game Over if HP `<= 0`).
- `SaveManager` (`scripts/core/save-manager.gd`):
  - Saves/loads `user://autosave.json` with `schema_version = 1`.
  - Validates required keys & types on load; gracefully falls back to fresh run if corrupted/outdated.
- `HUDView` (`scripts/ui/hud-view.gd`):
  - Top ~20% panel: Boss graphic placeholder (geometric/icon with hurt flash), Boss HP bar, public intent badge (`"ATK 15 + 2 Trash in X"`), Player HP bar, Combo badge, Mute toggle, Restart button.
- `ResultPopup` (`scripts/ui/result-popup.gd`):
  - Victory / Game Over overlay showing stats (turns, max combo, damage dealt).
  - Enforces **`0.7s` Input Cooldown** before enabling `Play Again` button (anti-misclick UX rule).
- `ProceduralSFX` (`scripts/audio/procedural-sfx.gd`):
  - Generates lightweight procedural PCM waveforms (`AudioStreamWAV`) — slash whoosh, snap click, line-clear chime with combo pitch scaling, Boss hit thud, Boss slam rumble — zero external audio assets needed for v0.1!
  - Triggers brief hit-stop (`0.04s`), micro screen shake, and floating damage numbers via `Tween`.

### Non-Functional
- Every file `< 200` lines.
- No timers pressuring player input; cooldown only applies to `ResultPopup` buttons.
- Save file stays local only (`user://`).

## Architecture

```
GameController (state machine, signals)
  ├── BoardState / BlockTemplates / DeadlockSolver / DamageCalculator
  ├── BossController
  ├── SaveManager (user://autosave.json)
  └── main-game.tscn binds signals ──▶ HUDView, BoardView, CuttingBoardView,
                                       DragController, ResultPopup, ProceduralSFX
```

## Related Code Files

- **Create:** `scripts/core/boss-controller.gd`
- **Create:** `scripts/core/game-controller.gd`
- **Create:** `scripts/core/save-manager.gd`
- **Create:** `scripts/ui/hud-view.gd`
- **Create:** `scripts/ui/result-popup.gd`
- **Create:** `scripts/audio/procedural-sfx.gd`
- **Create:** `scripts/ui/main-game.gd` (thin scene binder connecting nodes to `GameController`)
- **Modify:** `scenes/main-game.tscn` (wire HUD, ResultPopup, Audio, MainGame script)
- **Modify:** `tests/run-core-tests.gd` (add Boss, SaveManager, and GameController headless flow tests)

## Implementation Steps

1. Implement `scripts/core/boss-controller.gd` with HP/intent tracking and serialization.
2. Implement `scripts/core/save-manager.gd` writing JSON to `user://autosave.json.tmp` then renaming over `user://autosave.json`; add strict `schema_version` and key/range validation in `load_save()`.
3. Implement `scripts/core/game-controller.gd`:
   - Full state transitions: `start_new_run()`, `try_resume_run()`, `apply_cut(path)`, `undo_cut()`, `place_piece(slot_id, ox, oy)`.
   - Enforce **Mid-turn Deadlock** right after Piece 1 placement if Piece 2 cannot fit anywhere on the updated board.
   - Enforce **True Deadlock** right after spawning a new block if `not has_any_valid_play(board, root_piece)` (if a slam still leaves `root_piece` unplayable, loop capped cleanly or reroll a fresh block guaranteed playable).
   - Ensure Boss action runs only if Boss HP `> 0` after turn completes.
   - Save state automatically after every transition.
4. Implement `scripts/ui/hud-view.gd` (clean portrait hierarchy, clear public Boss intent badge, Player HP bar, combo counter, mute toggle).
5. Implement `scripts/ui/result-popup.gd` with `0.7s` disabled cooldown timer before accepting `Play Again` taps.
6. Implement `scripts/audio/procedural-sfx.gd` synthesizing simple tones/noise envelopes (`AudioStreamWAV`) with combo-scaled pitch for line clears.
7. Implement `scripts/ui/main-game.gd` and finalize `scenes/main-game.tscn` adding brief hit-stop (`create_timer`), tweened screen shake, slash flash, and floating damage popups.
8. Add headless tests in `tests/run-core-tests.gd` verifying:
   - Boss 3-turn cycle triggers `15 DMG + 2 garbage` (and caps garbage if `< 2` empty cells).
   - Player victory triggers immediately at Boss HP `0` before Boss attacks.
   - Mid-turn Deadlock reduces player HP by `20`, resets combo, clears densest `3x3`, spawns new block.
   - True Deadlock triggers same penalty and spawns playable block.
   - `SaveManager` round-trip preserves exact board, HP, Boss intent, cut pieces, and handles corrupt JSON safely.

## Todo List

- [x] Implement `boss-controller.gd` and `save-manager.gd`
- [x] Implement `game-controller.gd` (full state machine + deadlock slams + victory priority)
- [x] Implement `hud-view.gd` and `result-popup.gd` (`0.7s` cooldown)
- [x] Implement `procedural-sfx.gd` (combo pitch, mute toggle, headless-safe)
- [x] Refactor `game-screen.gd` and update `scenes/game-screen.tscn`
- [x] Extend and pass all 4 headless test suites (`run-phase4-tests.gd`)
- [ ] End-to-end manual playthrough (desktop + Android APK export test if SDK configured)

## Success Criteria

- Complete playable loop from Start → Slash/Fit/Clear → Boss attacks/garbage → Soft-Stuck & Deadlock slams → Victory / Game Over → Restart.
- Killing and reopening the app mid-turn restores exact board, HP, Boss intent, and current cut state.
- `ResultPopup` ignores accidental taps during the first `0.7s`.
- All headless unit tests pass and no GDScript file exceeds 200 lines.

## Risk Assessment

- **Corrupt/partial autosave on mobile force-kill:** Mitigated by write-to-temp + rename and strict schema validation fallback.
- **Repeated deadlock loop after `3x3` clear:** Mitigated by retrying/filtering spawned block against `has_any_valid_play` (with safety cap so game never hangs).
- **Audio clicks/pops on procedural WAV:** Apply short 5–10ms fade-in/out envelope when generating PCM buffers.

## Security Considerations

- Strictly validate all deserialized values from `user://autosave.json` (types, array lengths `== 64`, enum bounds, non-negative HP).

## Next Steps

After MVP v0.1 playtesting validates *Core Feel*, plan **v0.2**:
- Multi-floor Boss progression + 1-of-3 upgrade draft.
- Relics tied to slicing (*Sharp Blade*, *Perfect Balance*, *Single Cut*, *Sacrifice Shard*).
- Steel/locked cells, Boss cut-restrictions, Shield/Heal cells, and procedural large-block generator.
