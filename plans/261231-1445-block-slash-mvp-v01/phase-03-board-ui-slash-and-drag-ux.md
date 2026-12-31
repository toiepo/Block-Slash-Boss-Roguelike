# Phase 03: Board UI, Slash & Drag UX

## Context Links

- Overview: [plan.md](./plan.md)
- Previous: [phase-02-slash-engine-and-deadlock-solver.md](./phase-02-slash-engine-and-deadlock-solver.md)
- GDD Spec: [../../plan.md](../../plan.md) (Sections 2, 3, 4.2, 8)

## Overview

- **Priority:** High
- **Status:** done
- **Description:** Build the portrait `720x1280` scene layout and custom-drawn `Control` views for the 8x8 board, the cutting board (Grid-Seam Snapping, Live Split Preview, Undo Cut highlight), and 1-thumb touch drag-and-drop with `1.5–2` cell Touch Offset, Ghost Preview, line-clear highlight, and predicted damage label.

## Key Insights

- Use custom `_draw()` on lightweight `Control` nodes for both the 8x8 board and the cutting board — crisp vector-like contrast at any DPI, zero sprite assets required for v0.1, super fast redraws.
- **1-thumb disambiguation on Cutting Board:**
  - When **whole block is un-cut**: dragging from a **border seam / near a seam** starts slashing; holding/dragging directly from inside the block (when 0-cut is toggled or dedicated drag-whole pill/hold) drags the whole block for the `x1.5` 0-cut bonus. Easiest clear UX for mobile v0.1: keep a small **"Drop Whole (x1.5)"** toggle/handle or allow dragging from the block center vs swiping across seams — pick the unambiguous UX: *swipe across block to slash, drag from the bottom "HOLD WHOLE x1.5" bar (or toggle mode button) to drag un-cut*. This avoids accidental slashes vs drags on small screens!
- **Thumb occlusion mitigation:** Generous seam-vertex hit slop (~0.45 cell radius) and extending the glowing cut line slightly past the pointer, plus live separating `piece_a` & `piece_b` by `5px` away from the cut normal when `valid == true`.
- **Touch Offset:** When dragging a piece toward the 8x8 board, shift the piece anchor upward by `1.75 * board_cell_size` above the finger position so the player always sees the exact cells under the Ghost Preview.

## Requirements

### Functional
- `scenes/main-game.tscn`: Vertical `VBoxContainer` / anchored Portrait layout (`720x1280`):
  - **Top (~20%, ~256px):** HUD container placeholder (populated fully in Phase 4).
  - **Middle (~48%, ~614px):** Centered square `BoardView` (8x8, ~640x640 max clamped cleanly to fit margin).
  - **Bottom (~32%, ~410px):** `CuttingBoardView` + `Undo Cut` button + `Drop Whole (x1.5)` toggle button + turn status label.
- `BoardView` (`scripts/ui/board-view.gd`):
  - Draws 8x8 grid with high-contrast minimalist cells (`NORMAL`, `SWORD` blade icon, `DOUBLE` `x2` badge, `GARBAGE` cracked gray block).
  - Renders **Ghost Preview** at hovered snapped `(ox, oy)` (green/bright valid, red/dim invalid).
  - Highlights rows/columns that *would* clear if dropped at hovered cell + floats **predicted DMG** (`+XX DMG`) directly on the board.
  - Supports temporary visual states (line-clear flash, `3x3` Boss-slam shake/highlight).
- `CuttingBoardView` (`scripts/ui/cutting-board-view.gd`):
  - Renders root block centered inside max `4x5` slot.
  - Grid-Seam Snapping tracks pointer → nearest seam vertex `(vx, vy)` with generous hit slop, updates `GridSeamSlasher` live, handles backtrack cleanly.
  - Valid cut (`components == 2`): bright cyan/white seam line + **Live Split Preview** (`5px` separation offset).
  - Invalid cut (`components != 2`): red seam line with subtle shake/hint.
  - Once released on a valid cut, transitions to **SPLIT** state showing `piece_a` and `piece_b` separated side-by-side in tap/drag zones; placed piece dims/disappears.
  - Highlights **Undo Cut** button (pulsing border) when `Soft-Stuck` is detected.
- `DragController` (`scripts/ui/drag-controller.gd`):
  - Handles single-pointer drag of `piece_a`, `piece_b`, or un-cut whole block (in whole-drag mode).
  - Renders floating dragged piece above `main-game` with `1.75 * board_cell_size` upward Touch Offset.
  - Maps offset piece center/top-left to nearest `BoardView` cell `(ox, oy)` and emits `hover_changed` / `piece_dropped` signals.
  - Snaps piece smoothly back to cutting board on invalid drop or release outside grid.

### Non-Functional
- Strictly zero timers on player turns.
- Responsive to window resize / Android aspect ratios (`9:16` to `9:20`).
- Each GDScript file `< 200` lines.

## Architecture

```
main-game.tscn
  ├── HUDView (Phase 4)
  ├── BoardView (draws 8x8, Ghost Preview, line-clear highlight, predicted DMG)
  ├── CuttingBoardView (slash input + seam snap + split preview + Undo/Whole controls)
  └── DragController (overlay layer drawing dragged piece with 1.75-cell Touch Offset)
```

## Related Code Files

- **Create:** `scenes/main-game.tscn`
- **Create:** `scripts/ui/board-view.gd`
- **Create:** `scripts/ui/cutting-board-view.gd`
- **Create:** `scripts/ui/drag-controller.gd`

## Implementation Steps

1. Build `scenes/main-game.tscn` with clean portrait anchors, dark matte background, high-contrast colors, safe-area-friendly top/bottom padding, and minimum touch target height `>= 64px` for buttons.
2. Implement `scripts/ui/board-view.gd`:
   - Compute `cell_size` and centered grid `Rect2` dynamically from `size`.
   - Implement `screen_to_cell(global_pos, piece)` accounting for piece dimensions so snapping feels centered.
   - Draw base grid, occupied cells by `CellData.Type` using distinct shapes/icons (thick outline readability on mobile).
   - Draw Ghost Preview, glowing gold/amber border on rows/cols where `Bitboard64.get_full_lines(board | mask)` triggers, and floating predicted DMG text via `DamageCalculator`.
3. Implement `scripts/ui/cutting-board-view.gd`:
   - Support modes: `MODE_SLASH`, `MODE_WHOLE_DRAG`, `MODE_SPLIT`.
   - In `MODE_SLASH`: snap pointer to nearest seam vertex on bounding box `(W+1)x(H+1)`; auto-start on border edge when crossing inward; draw thick glowing cut path; apply `5px` live separation vectors to cells of component A vs B.
   - In `MODE_SPLIT`: draw remaining piece(s) inside two comfortable touch hitboxes; `pointer_down` delegates directly to `DragController`.
   - Expose `set_soft_stuck_highlight(active: bool)` to pulse the `Undo Cut` button when cut is unplayable.
4. Implement `scripts/ui/drag-controller.gd`:
   - Single active `pointer_index` guard (ignores stray second finger).
   - Floating draw at `pointer_pos - Vector2(0, 1.75 * board_view.cell_size)`.
   - Continuously updates `BoardView` preview & predicted DMG during `_gui_input` / `InputEventScreenDrag` / `InputEventMouseMotion`.
   - Emits `piece_drop_requested(slot_id, ox, oy)` on release inside grid; smoothly animates return on cancel.
5. Wire temporary sandbox hook in `main-game.tscn` (replaced by `GameController` in Phase 4) to manually smoke-test cutting, Undo Cut, whole-block drag, Ghost Preview, and Touch Offset.

## Todo List

- [x] Create `scenes/game-screen.tscn` portrait layout (`720x1280`)
- [x] Implement `board-view.gd` (grid, icons, ghost, line-clear highlight, predicted DMG)
- [x] Implement `cutting-board-view.gd` (seam snap, axis lock, live split, Undo/Whole UI)
- [x] Implement `drag-drop-controller.gd` (1-finger guard, `1.75`-cell Touch Offset, snapping)
- [x] Verify cutting, caching, Undo Cut lock, Mid-turn Stuck & True Deadlock in `tests/run-phase3-tests.gd`

## Success Criteria

- Swiping straight and 90° L-cuts feels snappy; invalid cuts clearly show red; valid cuts visibly split `4–6px` in real time.
- Dragged piece clearly floats `1.5–2` cells above pointer/thumb with accurate Ghost Preview and live line-clear/DMG preview.
- Undo Cut cleanly restores un-cut block before placing Piece 1 and highlights when Soft-Stuck.
- No file exceeds 200 lines.

## Risk Assessment

- **Ambiguous drag vs slash:** Solved by explicit `MODE_WHOLE_DRAG` toggle (`Drop Whole x1.5`) when player wants 0-cut; default mode is slash.
- **Small screen aspect ratios (tall phones 20:9):** Use `canvas_items` + `expand` and compute board/cutting cell sizes dynamically from available container rect.

## Security Considerations

- N/A (local UI/input).

## Next Steps

Proceed to [phase-04-combat-boss-autosave-and-polish.md](./phase-04-combat-boss-autosave-and-polish.md).
