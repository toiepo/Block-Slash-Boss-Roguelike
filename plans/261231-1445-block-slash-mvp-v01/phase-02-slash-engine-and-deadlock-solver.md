# Phase 02: Slash Engine & Deadlock Solver

## Context Links

- Overview: [plan.md](./plan.md)
- Previous: [phase-01-project-setup-and-core-data.md](./phase-01-project-setup-and-core-data.md)
- GDD Spec: [../../plan.md](../../plan.md) (Sections 4, 5, 6.1, 7.2)

## Overview

- **Priority:** High
- **Status:** pending
- **Description:** Implement the pure GDScript grid-seam slasher (straight + 90° L-cut with BFS 2-component validation), the exact Deadlock Solver (0-cut / straight / L-cut, deduplicated pairs, both placement orders with early exit, Soft-Stuck vs True Deadlock vs Mid-turn Deadlock), and the MVP v0.1 Damage Calculator.

## Key Insights

- Define "outer edge" on the **bounding-box seam lattice** `(W+1) x (H+1)` so concave pieces (U/C/Z) allow starting/ending sweeps from outside the shape cleanly.
- Input constraint: track `has_turned: bool` and `active_axis` (`HORIZONTAL` / `VERTICAL`). Once the player turns 90° the first time, lock movement to the new axis until reaching an outer boundary; allow backtracking along the path to undo segments.
- Deadlock enumeration can generate many cuts yielding identical piece pairs. **Deduplicate `(mask_a, mask_b)` unordered pairs** (using canonicalized `min, max` key) before simulating placements — reduces solver work by 3–10x.
- Run `has_any_valid_play(board, piece)` once when a new block spawns and cache it to classify `SOFT_STUCK` vs `TRUE_DEADLOCK` instantaneously.

## Requirements

### Functional
- `GridSeamSlasher`:
  - Validates path: starts & ends on bounding-box border, orthogonal unit steps, no self-intersection, at most 1 axis turn (`straight` or `L-cut`).
  - Treats path segments as walls between adjacent cells; runs BFS flood fill on occupied cells.
  - Returns `{valid: bool, reason: String, is_straight: bool, piece_a: BlockPiece, piece_b: BlockPiece, components: int}`.
  - Strictly enforces `connected_components == 2` and preserves piece orientations (No-Rotate).
  - Normalizes each resulting piece to its own local origin while keeping `offset_in_parent: Vector2i` for live split rendering.
- `DeadlockSolver`:
  - Enumerates all valid cuts: 0-cut (whole piece), all straight horizontal/vertical cuts, and all L-cuts (1 interior vertex `(vx, vy)` paired with 2 perpendicular rays to outer border).
  - Deduplicates cut outputs by canonical unordered `(local_mask_a, local_mask_b)` key.
  - For each pair, checks `A -> clear -> B` AND `B -> clear -> A` using pure bitwise operations (`Bitboard64`), exiting immediately on the first valid solution.
  - Exposes:
    - `can_pair_fit(board, piece_a, piece_b) -> bool`
    - `has_any_valid_play(board, root_piece) -> bool`
    - `classify_cut_state(board, root_piece, piece_a, piece_b, root_has_play) -> CutStatus` (`PLAYABLE`, `SOFT_STUCK`, `TRUE_DEADLOCK`)
    - `is_mid_turn_deadlocked(board, remaining_piece) -> bool`
- `DamageCalculator`:
  - Implements exact MVP v0.1 placeholder formula:
    - `base_sum` = sum of `base_dmg` of uniquely cleared cells (`NORMAL=5`, `SWORD=15`, `DOUBLE=5`, `GARBAGE=0`).
    - `line_bonus` = `max(0, clear_count - 1) * 10`.
    - `combo_bonus` = `max(0, next_combo - 1) * 5` (when `clear_count > 0`).
    - `x2_mult` = `pow(2, double_cell_count)` across cleared cells.
    - `zero_cut_mult` = `1.5` if `is_zero_cut` and `clear_count > 0`, else `1.0`.
    - `total_dmg` = `int(round((base_sum + line_bonus + combo_bonus) * x2_mult * zero_cut_mult))` (0 if `clear_count == 0`).

### Non-Functional
- `DeadlockSolver.has_any_valid_play` should execute in `< 15 ms` worst-case in GDScript on a `4x5` piece.
- Each file `< 200` lines; pure GDScript, zero UI dependencies.

## Architecture

```
GridSeamSlasher ──produces──▶ (piece_a, piece_b, valid)
       ▲
DeadlockSolver ──enumerates & deduplicates──▶ Bitboard64 simulation (A→clear→B / B→clear→A)
DamageCalculator ──computes preview & final DMG from cleared cells + flags
```

## Related Code Files

- **Create:** `scripts/core/grid-seam-slasher.gd`
- **Create:** `scripts/core/deadlock-solver.gd`
- **Create:** `scripts/core/damage-calculator.gd`
- **Modify:** `tests/run-core-tests.gd` (add slash, deadlock, and damage test suites)

## Implementation Steps

1. Implement `scripts/core/grid-seam-slasher.gd`:
   - Represent seam vertices as `Vector2i(vx, vy)` with `0 <= vx <= w`, `0 <= vy <= h`.
   - Helper `is_border_vertex(v, w, h)` and `step_toward(path, next_v, state)` handling backtrack and `has_turned` axis lock.
   - Store blocked cell-edges in a packed key (or `Dictionary` of `edge_key -> true`) for horizontal/vertical adjacency tests during BFS.
   - Run BFS over occupied cells in `root_piece`, building `component_ids`. If `components == 2`, split into normalized `piece_a` & `piece_b` retaining `parent_offset` (`Vector2i`).
   - Also expose fast `evaluate_cut_masks(root_piece, path)` returning canonical pair keys for `DeadlockSolver` (avoiding allocating `BlockPiece` objects unnecessarily inside tight loops if slow).
2. Implement `scripts/core/deadlock-solver.gd`:
   - Straight cuts: `vx` in `1..w-1` (vertical) and `vy` in `1..h-1` (horizontal).
   - L-cuts: for each interior vertex `(vx, vy)` (`1..w-1`, `1..h-1`), combine 1 of `{LEFT, RIGHT}` with 1 of `{UP, DOWN}` (4 orientations per vertex). Max `(3*4*4) = 48` L-cuts + `7` straight cuts = `55` candidate cuts on a `4x5` block!
   - Precompute shifted `(ox, oy)` valid placements for `mask_a` against `board` and test clearing lines before checking `mask_b`.
   - Add `classify_cut_state(...)` and `is_mid_turn_deadlocked(board, remaining_piece)`.
3. Implement `scripts/core/damage-calculator.gd` with `calculate(cleared_cells, clear_count, current_combo, is_zero_cut) -> Dictionary` returning breakdown (`base_sum`, `line_bonus`, `combo_bonus`, `x2_mult`, `zero_cut_mult`, `total_dmg`, `next_combo`) for HUD/preview popups.
4. Extend `tests/run-core-tests.gd` with comprehensive tests:
   - Straight cut valid (2 components), cut missing piece (1 component -> invalid), U-shape cut yielding 3 components -> invalid.
   - L-cut valid (2 components), 2-turn zigzag path rejected by axis lock.
   - Backtrack cleanly resets `has_turned` when returning before the corner.
   - Deadlock test where `A` alone leaves no room for `B`, **but** `A` clears a line opening space for `B` → solver MUST return `true` (playable).
   - Soft-Stuck vs True Deadlock distinction verified.
   - Mid-turn Deadlock detected when Piece 2 has 0 placements.
   - Damage calculator: single line, multi-line, combo, single `x2`, stacked `x2` (`x4`), `x1.5` 0-cut, garbage `0 DMG`, no-clear `0 DMG`.
   - Benchmark print of worst-case `has_any_valid_play` elapsed `usec`.

## Todo List

- [ ] Implement `grid-seam-slasher.gd` (path rules, backtrack, BFS split)
- [ ] Implement `deadlock-solver.gd` (enumeration, dedup, A→B / B→A, states)
- [ ] Implement `damage-calculator.gd` (exact MVP v0.1 formula)
- [ ] Add Phase 2 tests and benchmark in `tests/run-core-tests.gd`

## Success Criteria

- All Phase 1 + Phase 2 assertions pass via `godot --headless --path . --script tests/run-core-tests.gd`.
- Worst-case `has_any_valid_play` executes in `< 15 ms` (report actual ms in test log).
- No file exceeds 200 lines.

## Risk Assessment

- **Slower BFS inside deadlock solver:** Because a `4x5` block has only ~55 candidate cuts max, even pure GDScript BFS is tiny; if profiling shows `> 15 ms`, use a flat `PackedInt32Array` mask check or reuse a pre-allocated queue array.
- **Edge-case L-cut running along outer border:** Handled naturally because starting/ending border edges yield 1 connected component and fail `components == 2`.

## Security Considerations

- N/A (pure local algorithms).

## Next Steps

Proceed to [phase-03-board-ui-slash-and-drag-ux.md](./phase-03-board-ui-slash-and-drag-ux.md).
