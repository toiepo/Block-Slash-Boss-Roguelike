class_name CuttingBoardPainter
extends RefCounted

## Static CanvasItem drawing helpers for CuttingBoardView (whole/split modes, seams, steel locks).


static func draw_board(view: CuttingBoardView) -> void:
	view.draw_rect(Rect2(Vector2.ZERO, view.size), Color(0.08, 0.11, 0.18), true)
	view.draw_rect(Rect2(Vector2.ZERO, view.size).grow(-1.0), Color(0.22, 0.30, 0.42), false, 2.0)
	var font: Font = ThemeDB.fallback_font
	if view.mode == CuttingBoardView.Mode.WHOLE and view.root_piece != null:
		if view.hidden_slot != 0:
			draw_whole_mode(view)
		if font != null:
			var lock_txt: String = view.active_constraints.get_lock_label() if view.active_constraints != null else ""
			var hint := lock_txt if not lock_txt.is_empty() else ("VUỐT TỪ MÉP ĐỂ CẮT • KÉO KHỐI LÊN (x1.5)" if view.can_drag_whole else "VUỐT TỪ MÉP ĐỂ CẮT (THẲNG / CHỮ L)")
			var hcol := Color(1.0, 0.45, 0.35) if not lock_txt.is_empty() else Color(0.62, 0.72, 0.85)
			view.draw_string(font, Vector2(18.0, 24.0), hint, HORIZONTAL_ALIGNMENT_LEFT, view.size.x - 128.0, 16, hcol)
	elif view.mode == CuttingBoardView.Mode.SPLIT:
		draw_split_mode(view, font)
	if view._invalid_flash_alpha > 0.01:
		view.draw_rect(Rect2(Vector2.ZERO, view.size), Color(0.96, 0.25, 0.37, view._invalid_flash_alpha * 0.3), true)


static func draw_whole_mode(view: CuttingBoardView) -> void:
	var origin: Vector2 = view._whole_origin
	var cell_px: float = view._whole_cell_px
	var valid_cut: bool = view._slash_input.active and view._slash_input.is_current_valid()
	if valid_cut:
		var pa: BlockPiece = view._slash_input.last_eval["piece_a"]
		var pb: BlockPiece = view._slash_input.last_eval["piece_b"]
		var offs: Array[Vector2] = SlashInputController.compute_split_offsets(pa, pb, 10.0)
		CellDrawHelper.draw_piece(view, pa, origin + Vector2(pa.parent_offset) * cell_px + offs[0], cell_px)
		CellDrawHelper.draw_piece(view, pb, origin + Vector2(pb.parent_offset) * cell_px + offs[1], cell_px)
	else:
		CellDrawHelper.draw_piece(view, view.root_piece, origin, cell_px)

	for vy in range(view.root_piece.height + 1):
		for vx in range(view.root_piece.width + 1):
			view.draw_circle(origin + Vector2(vx, vy) * cell_px, 3.0, Color(0.9, 0.95, 1.0, 0.32))
	if view.active_constraints != null and not view.active_constraints.steel_cells.is_empty():
		draw_steel_locks(view, origin, cell_px)

	var pts: Array[Vector2i] = view._slash_input.get_path()
	if pts.size() >= 2:
		var bad: bool = int(view._slash_input.last_eval.get("components", 0)) >= 3
		var line_col := Color(0.98, 0.85, 0.25) if valid_cut else (Color(0.96, 0.25, 0.37) if bad else Color(0.35, 0.88, 1.0))
		for i in range(pts.size() - 1):
			view.draw_line(origin + Vector2(pts[i]) * cell_px, origin + Vector2(pts[i + 1]) * cell_px, line_col, 6.0, true)


static func draw_split_mode(view: CuttingBoardView, font: Font) -> void:
	var slot_col := Color(0.32, 0.14, 0.16, 0.75) if view.discard_mode else Color(0.11, 0.16, 0.25, 0.7)
	view.draw_rect(view._slot_a_rect, slot_col, true)
	view.draw_rect(view._slot_b_rect, slot_col, true)
	if not view.placed_a and view.hidden_slot != 1 and view.piece_a != null:
		CellDrawHelper.draw_piece(view, view.piece_a, view._slot_a_origin, view._slot_cell_px)
	if not view.placed_b and view.hidden_slot != 2 and view.piece_b != null:
		CellDrawHelper.draw_piece(view, view.piece_b, view._slot_b_origin, view._slot_cell_px)
	if font != null:
		var msg := "CHỌN MẢNH ĐỂ VỨT BỎ (1 LẦN/TẦNG)" if view.discard_mode else ("Cắt kiểu này không đặt đủ 2 mảnh — Bấm ↩" if view.soft_stuck else "KÉO TỪNG MẢNH LÊN BÀN CỜ 8x8")
		var col := Color(1.0, 0.42, 0.36) if view.discard_mode else (Color(1.0, 0.76, 0.22) if view.soft_stuck else Color(0.62, 0.72, 0.85))
		view.draw_string(font, Vector2(18.0, 24.0), msg, HORIZONTAL_ALIGNMENT_LEFT, view.size.x - 134.0, 16, col)


static func draw_steel_locks(view: CuttingBoardView, origin: Vector2, cell_px: float) -> void:
	var lock_col := Color(0.96, 0.25, 0.37, 0.88)
	var w: int = view.root_piece.width
	var h: int = view.root_piece.height
	for sp in view.active_constraints.steel_cells:
		if sp.y > 0:
			view.draw_line(origin + Vector2(sp.x, sp.y) * cell_px, origin + Vector2(sp.x + 1, sp.y) * cell_px, lock_col, 4.5)
		if sp.y + 1 < h:
			view.draw_line(origin + Vector2(sp.x, sp.y + 1) * cell_px, origin + Vector2(sp.x + 1, sp.y + 1) * cell_px, lock_col, 4.5)
		if sp.x > 0:
			view.draw_line(origin + Vector2(sp.x, sp.y) * cell_px, origin + Vector2(sp.x, sp.y + 1) * cell_px, lock_col, 4.5)
		if sp.x + 1 < w:
			view.draw_line(origin + Vector2(sp.x + 1, sp.y) * cell_px, origin + Vector2(sp.x + 1, sp.y + 1) * cell_px, lock_col, 4.5)
