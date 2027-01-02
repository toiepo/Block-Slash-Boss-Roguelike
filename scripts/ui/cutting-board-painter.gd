class_name CuttingBoardPainter
extends RefCounted

## Static CanvasItem drawing helpers for CuttingBoardView (floor-synced palette, border seam emphasis, steel locks).


static func draw_board(view: CuttingBoardView) -> void:
	var pal: Dictionary = view.palette
	var skin: String = view.endless_skin_id
	if not skin.is_empty():
		BottomSheetPainter.draw_sheet(view, view.size, skin)
	else:
		view.draw_rect(Rect2(Vector2.ZERO, view.size), pal["cut_bg"], true)
		view.draw_rect(Rect2(Vector2.ZERO, view.size).grow(-1.0), pal["cut_border"], false, 2.2)
	var font: Font = ThemeDB.fallback_font
	if view.mode == CuttingBoardView.Mode.WHOLE and view.root_piece != null:
		if view.hidden_slot != 0:
			draw_whole_mode(view)
		if font != null:
			var lock_txt: String = view.active_constraints.get_lock_label() if view.active_constraints != null else ""
			var base_hint := "SWIPE TO SLASH" if not skin.is_empty() else ("SWIPE EDGE TO SLASH • DRAG TO DROP (x1.5)" if view.can_drag_whole else "SWIPE EDGE TO SLASH (STRAIGHT / L)")
			var hint := lock_txt if not lock_txt.is_empty() else base_hint
			var hcol: Color = Color(1.0, 0.45, 0.35) if not lock_txt.is_empty() else pal["cut_hint_color"]
			if not skin.is_empty(): BottomSheetPainter.draw_crest_pill(view, view.size, hint, skin, hcol)
			else: view.draw_string(font, Vector2(18.0, 24.0), hint, HORIZONTAL_ALIGNMENT_LEFT, view.size.x - 128.0, 16, hcol)
	elif view.mode == CuttingBoardView.Mode.SPLIT:
		draw_split_mode(view, font)
	if view._invalid_flash_alpha > 0.01:
		view.draw_rect(Rect2(Vector2.ZERO, view.size), Color(0.96, 0.25, 0.37, view._invalid_flash_alpha * 0.3), true)


static func draw_whole_mode(view: CuttingBoardView) -> void:
	var origin: Vector2 = view._whole_origin
	var cell_px: float = view._whole_cell_px
	var pal: Dictionary = view.palette
	var skin: String = view.endless_skin_id
	var valid_cut: bool = view._slash_input.active and view._slash_input.is_current_valid()
	if not skin.is_empty():
		var gc := origin + Vector2(view.root_piece.width, view.root_piece.height) * (cell_px * 0.5)
		BottomSheetPainter.draw_radial_glow(view, gc, maxf(view.root_piece.width, view.root_piece.height) * cell_px * 0.85, skin)
	if valid_cut:
		var pa: BlockPiece = view._slash_input.last_eval["piece_a"]
		var pb: BlockPiece = view._slash_input.last_eval["piece_b"]
		var offs: Array[Vector2] = SlashInputController.compute_split_offsets(pa, pb, 10.0)
		_draw_p(view, pa, origin + Vector2(pa.parent_offset) * cell_px + offs[0], cell_px, skin)
		_draw_p(view, pb, origin + Vector2(pb.parent_offset) * cell_px + offs[1], cell_px, skin)
	else:
		_draw_p(view, view.root_piece, origin, cell_px, skin)

	if not skin.is_empty():
		CutSeamDotsPainter.draw_idle_seams(view, view._cuttable_seams, origin, cell_px, skin)
		if view._dots_fade > 0.01:
			CutSeamDotsPainter.draw_dots(view, view._contour_dots, view._valid_paths, view._slash_input.get_path(), view._slash_input.active, origin, cell_px, skin, view._dots_fade, view.root_piece)
	else:
		var w: int = view.root_piece.width
		var h: int = view.root_piece.height
		var border_dot: Color = pal["seam_border_dot"]
		var inner_dot: Color = pal["seam_inner_dot"]
		for vy in range(h + 1):
			for vx in range(w + 1):
				var pt := origin + Vector2(vx, vy) * cell_px
				if GridSeamSlasher.is_border_vertex(Vector2i(vx, vy), w, h):
					view.draw_circle(pt, 6.2, Color(border_dot.r, border_dot.g, border_dot.b, 0.22))
					view.draw_circle(pt, 4.0, border_dot)
				else:
					view.draw_circle(pt, 2.2, inner_dot)

	if view.active_constraints != null and not view.active_constraints.steel_cells.is_empty():
		draw_steel_locks(view, origin, cell_px)

	var pts: Array[Vector2i] = view._slash_input.get_path()
	if pts.size() >= 2:
		var bad: bool = int(view._slash_input.last_eval.get("components", 0)) >= 3
		var skin_slash: Color = EndlessSkinConfig.get_skin(skin)["slash_color"] if not skin.is_empty() else Color(0.98, 0.85, 0.25)
		var line_col: Color = skin_slash if valid_cut else (Color(0.96, 0.25, 0.37) if bad else Color(0.35, 0.88, 1.0))
		var glow_col := Color(line_col.r, line_col.g, line_col.b, 0.38)
		for i in range(pts.size() - 1):
			var a := origin + Vector2(pts[i]) * cell_px
			var b := origin + Vector2(pts[i + 1]) * cell_px
			view.draw_line(a, b, glow_col, 13.0, true)
			view.draw_line(a, b, line_col, 6.2, true)
			view.draw_line(a, b, Color(1, 1, 1, 0.92), 2.4, true)
		var tip := origin + Vector2(pts[pts.size() - 1]) * cell_px
		view.draw_circle(tip, 6.5, glow_col)
		view.draw_circle(tip, 3.0, Color.WHITE)


static func draw_split_mode(view: CuttingBoardView, font: Font) -> void:
	var pal: Dictionary = view.palette
	var skin: String = view.endless_skin_id
	var pop_vec: Vector2 = view._last_cut_normal * ((1.0 - view._split_pop) * 18.0)
	var slot_col: Color = Color(0.32, 0.14, 0.16, 0.78) if view.discard_mode else pal["cut_slot_bg"]
	view.draw_rect(view._slot_a_rect, slot_col, true)
	view.draw_rect(view._slot_b_rect, slot_col, true)
	if not view.placed_a and view.hidden_slot != 1 and view.piece_a != null:
		_draw_p(view, view.piece_a, view._slot_a_origin + pop_vec, view._slot_cell_px, skin)
	if not view.placed_b and view.hidden_slot != 2 and view.piece_b != null:
		_draw_p(view, view.piece_b, view._slot_b_origin - pop_vec, view._slot_cell_px, skin)
	if view._slash_flash_alpha > 0.01 and view._last_slash_local.size() >= 2:
		var a: Vector2 = view._last_slash_local[0]; var b: Vector2 = view._last_slash_local[1]
		var col: Color = EndlessSkinConfig.get_skin(skin)["slash_color"] if not skin.is_empty() else Color(1, 0.9, 0.35)
		col.a = view._slash_flash_alpha * 0.75
		view.draw_line(a, b, col, 14.0, true)
		view.draw_line(a, b, Color(1, 1, 1, view._slash_flash_alpha), 5.0, true)
	if not skin.is_empty() and view._dots_fade > 0.01 and view.root_piece != null:
		CutSeamDotsPainter.draw_dots(view, view._contour_dots, view._valid_paths, [], false, view._whole_origin, view._whole_cell_px, skin, view._dots_fade, view.root_piece)
	if font != null:
		var msg := "PICK PIECE TO DISCARD (1/FLOOR)" if view.discard_mode else ("WARNING: SPLIT WON'T FIT!" if view.soft_stuck else "DRAG BOTH PIECES TO THE BOARD")
		var col: Color = Color(1.0, 0.42, 0.36) if view.discard_mode else (Color(1.0, 0.76, 0.22) if view.soft_stuck else pal["cut_hint_color"])
		if not skin.is_empty(): BottomSheetPainter.draw_crest_pill(view, view.size, msg, skin, col)
		else: view.draw_string(font, Vector2(18.0, 24.0), msg, HORIZONTAL_ALIGNMENT_LEFT, view.size.x - 134.0, 16, col)


static func _draw_p(view: CanvasItem, piece: BlockPiece, origin: Vector2, cell_px: float, skin: String) -> void:
	if not skin.is_empty(): BlockSkinPainter.draw_piece(view, piece, origin, cell_px, skin)
	else: CellDrawHelper.draw_piece(view, piece, origin, cell_px)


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
