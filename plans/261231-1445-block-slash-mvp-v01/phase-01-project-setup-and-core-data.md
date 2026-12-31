# Phase 01: Project Setup & Core Data

## Context Links

- Overview: [plan.md](./plan.md)
- GDD Spec: [../../plan.md](../../plan.md) (Sections 7.1, 9)

## Overview

- **Priority:** High
- **Status:** done
- **Description:** Initialize the Godot 4 project configured for portrait mobile (`720x1280`), implement the 64-bit bitboard helpers, cell/piece data structures, 12–15 fixed 7–10 cell block templates, 8x8 board state with safe random initialization, and a headless test runner.

## Key Insights

- GDScript `int` is signed 64-bit. Bit indices `0..63` map cleanly to `idx = y * 8 + x`, **except** `1 << 63` equals `-9223372036854775808`. Mask equality, `&`, `|`, `^`, and `~` work bitwise cleanly, while arithmetic right-shift `>>` sign-extends bit 63. Always avoid `>>` on board masks.
- Fixed templates (10–15 shapes, 7–10 cells each, fitting inside `4x4` or `4x5`) let us validate slashing and deadlock logic deterministically before building a procedural generator in v0.2+.
- Random board seeding (35–45% occupancy = 22–29 cells) must never spawn a pre-completed row or column.

## Requirements

### Functional
- Godot 4 project with `720x1280` portrait viewport, `canvas_items` stretch, `expand` aspect, and touch emulation from mouse for rapid desktop testing.
- `Bitboard64`: pure static helpers for bit set/test/clear, row/col masks, full-line detection, line clearing, `popcount`, and `3x3` densest-zone finding.
- `CellData`: `cell_type` enum (`EMPTY`, `NORMAL`, `SWORD`, `DOUBLE`, `GARBAGE`), `base_dmg` (`0`, `5`, `15`, `5`, `0`), dictionary serialization.
- `BlockPiece`: local `width`, `height`, `cells` dictionary/array of `{x, y, CellData}`, bounding-box normalization, and conversion to offset 8x8 bitboard mask at `(origin_x, origin_y)`.
- `BlockTemplates`: 12–15 curated 7–10 cell shapes (max `4x5`) with cell-type assignment helper (mostly `NORMAL`, occasional `SWORD` / `DOUBLE`).
- `BoardState`: holds `board: int` + `cells: Array[CellData]` (size 64), placement check, apply placement + clear lines (returning cleared cells + count), spawn garbage, clear `3x3`, safe initial seeding, serialization.

### Non-Functional
- All files under `scripts/core/` must be pure GDScript (`extends RefCounted`), zero SceneTree/Node dependencies.
- Each file `< 200` lines.

## Architecture

```
BoardState ──uses──▶ Bitboard64 (static bit ops, row/col masks, popcount, 3x3 finder)
    │
    └──stores──▶ Array[CellData] (64)
BlockTemplates ──builds──▶ BlockPiece ──contains──▶ Array[CellData] + Vector2i coords
```

## Related Code Files

- **Create:** `project.godot`
- **Create:** `scripts/core/bitboard-64.gd`
- **Create:** `scripts/core/cell-data.gd`
- **Create:** `scripts/core/block-piece.gd`
- **Create:** `scripts/core/block-templates.gd`
- **Create:** `scripts/core/board-state.gd`
- **Create:** `tests/run-core-tests.gd`

## Implementation Steps

1. Create `project.godot` for Godot 4.x with portrait display (`720x1280`), stretch mode `canvas_items`, aspect `expand`, `emulate_touch_from_mouse=true`, and main scene placeholder pointing to `res://scenes/main-game.tscn` (created in Phase 3).
2. Implement `scripts/core/bitboard-64.gd`:
   - Precompute `ROW_MASKS[8]` and `COL_MASKS[8]` using `(1 << (y * 8 + x))`.
   - Implement `bit(x, y)`, `is_occupied(board, x, y)`, `set_bit`, `clear_bit`, `popcount(board)` (Brian Kernighan's loop `b &= b - 1`, safe for signed 64-bit including bit 63!).
   - Implement `get_full_lines(board)` returning `{rows: Array[int], cols: Array[int], clear_mask: int}`.
   - Implement `find_densest_3x3(board)` returning top-left `Vector2i(cx, cy)` (`0..5`) maximizing occupied count (tie-break deterministically).
3. Implement `scripts/core/cell-data.gd` with `Type` enum, factory helpers (`normal()`, `sword()`, `double_mult()`, `garbage()`, `empty()`), `clone()`, `to_dict()`, `from_dict()`.
4. Implement `scripts/core/block-piece.gd`:
   - Store normalized local coordinates (`min_x = 0, min_y = 0`), `width`, `height`, and per-cell `CellData`.
   - `can_fit_at(board, ox, oy)` and `to_board_mask(ox, oy)` returning `int` (`0` if out of bounds).
   - `has_any_placement(board)` early-exiting on first legal `(ox, oy)`.
   - `to_dict()` / `from_dict()` for auto-save.
5. Implement `scripts/core/block-templates.gd` with 12–15 distinct connected shapes (7–10 cells, fitting within `4x4` or `4x5`), plus `roll_random_piece(rng)`. Ensure cell type distribution keeps MVP fun (e.g. 1–2 `SWORD`, ~25–35% chance of 1 `DOUBLE`, rest `NORMAL`).
6. Implement `scripts/core/board-state.gd`:
   - `init_random(rng, fill_min=22, fill_max=29)` ensuring no full row or column after fill.
   - `can_place(piece, ox, oy)`, `place_piece(piece, ox, oy)` returning `{placed: bool, cleared_rows, cleared_cols, cleared_cells, clear_count}`.
   - `spawn_garbage(rng, count)` spawning up to available empty cells.
   - `clear_3x3(origin: Vector2i)` clearing both bitboard and `cells` array.
   - `to_dict()` / `from_dict()`.
7. Implement `tests/run-core-tests.gd` (`extends SceneTree`) covering:
   - Bit 63 (`(7, 7)`) set/test/clear/popcount/row-7/col-7 full-line detection.
   - `BoardState.init_random` occupancy range (22–29) and zero pre-filled lines.
   - `place_piece` simultaneous row+col clear (intersection cell counted once in `cleared_cells`!).
   - `clear_3x3` picks densest region accurately.
   - Serialization round-trip (`to_dict` → `from_dict`) matches bit-for-bit.
   - All `BlockTemplates` shapes are connected, 7–10 cells, `<= 4x5`.

## Todo List

- [x] Create `project.godot` configured for portrait `720x1280`
- [x] Implement `bitboard-64.gd` (signed 64-bit safe)
- [x] Implement `cell-data.gd` and `block-piece.gd`
- [x] Implement `block-templates.gd` (12–15 shapes, 7–10 cells)
- [x] Implement `board-state.gd` (safe init, clear, garbage, 3x3)
- [x] Write and run `tests/run-core-tests.gd` via Godot headless CLI

## Success Criteria

- `godot --headless --path . --script tests/run-core-tests.gd` exits `0` with all assertions passing.
- No file exceeds 200 lines.
- Bit 63 `(7, 7)` edge case explicitly verified.

## Risk Assessment

- **Signed 64-bit overflow/sign bugs:** Mitigated by avoiding `>>`, using `b &= b - 1` for `popcount`, and explicit bit-63 tests.
- **Double-counting intersection cell on row+col clear:** Mitigated by iterating `clear_mask` once to collect `cleared_cells`.

## Security Considerations

- N/A for Phase 1 (pure local game state). Keep `from_dict()` defensive with bounds checks for Phase 4 auto-save.

## Next Steps

Proceed to [phase-02-slash-engine-and-deadlock-solver.md](./phase-02-slash-engine-and-deadlock-solver.md).
