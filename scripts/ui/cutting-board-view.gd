class_name CuttingBoardView
extends Control

## Cutting board area: thumb-slashing with seam snapping & live split preview, plus split drag slots.

signal cut_completed(piece_a: BlockPiece, piece_b: BlockPiece, slash_context: Dictionary)
signal piece_drag_started(slot_id: int, piece: BlockPiece, pointer_global: Vector2, origin_global: Vector2)

enum Mode { WHOLE = 0, SPLIT = 1 }

var mode: int = Mode.WHOLE
var root_piece: BlockPiece = null
var piece_a: BlockPiece = null
var piece_b: BlockPiece = null
var placed_a: bool = false
var placed_b: bool = false
var hidden_slot: int = -1
var soft_stuck: bool = false
var can_drag_whole: bool = false

var _slash_input := SlashInputController.new()
var _can_promote_whole: bool = false
var _whole_origin := Vector2.ZERO
var _whole_cell_px: float = 52.0
var _slot_a_rect := Rect2()
var _slot_b_rect := Rect2()
var _slot_a_origin := Vector2.ZERO
var _slot_b_origin := Vector2.ZERO
var _slot_cell_px: float = 42.0
var _invalid_flash_alpha: float = 0.0


func set_root_piece(piece: BlockPiece) -> void:
	root_piece = piece; piece_a = null; piece_b = null
	placed_a = false; placed_b = false; hidden_slot = -1; soft_stuck = false
	mode = Mode.WHOLE; _slash_input.reset(); _compute_layout(); queue_redraw()


func undo_to_whole() -> void:
	if mode != Mode.SPLIT or placed_a or placed_b:
		return
	mode = Mode.WHOLE; piece_a = null; piece_b = null; soft_stuck = false; hidden_slot = -1
	_slash_input.reset(); _compute_layout(); queue_redraw()


func mark_slot_placed(slot_id: int) -> void:
	if slot_id == 1: placed_a = true
	elif slot_id == 2: placed_b = true
	hidden_slot = -1; queue_redraw()


func set_hidden_slot(slot_id: int) -> void:
	hidden_slot = slot_id; queue_redraw()


func set_soft_stuck(active: bool) -> void:
	soft_stuck = active; queue_redraw()


func set_can_drag_whole(active: bool) -> void:
	can_drag_whole = active; queue_redraw()


func get_whole_origin_global() -> Vector2:
	_compute_layout(); return global_position + _whole_origin


func get_whole_cell_px() -> float:
	_compute_layout(); return _whole_cell_px


func _gui_input(event: InputEvent) -> void:
	if mode == Mode.WHOLE:
		_handle_slash_input(event)
	elif mode == Mode.SPLIT:
		_handle_split_pick(event)


func _handle_slash_input(event: InputEvent) -> void:
	if root_piece == null or hidden_slot == 0:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_compute_layout(); _can_promote_whole = false
			var in_cell: bool = SlashInputController.is_point_in_piece(event.position, root_piece, _whole_origin, _whole_cell_px)
			var border_d: float = SlashInputController.dist_to_border_vertex(event.position, root_piece, _whole_origin, _whole_cell_px)
			if can_drag_whole and in_cell and border_d > _whole_cell_px * 0.30:
				_start_whole_drag(event.position); accept_event(); return
			if _slash_input.begin_drag(event.position, root_piece, _whole_origin, _whole_cell_px):
				_can_promote_whole = can_drag_whole and in_cell
				accept_event(); queue_redraw()
		elif _slash_input.active:
			var res: Dictionary = _slash_input.end_drag()
			if bool(res.get("valid", false)):
				piece_a = res["piece_a"]; piece_b = res["piece_b"]; placed_a = false; placed_b = false
				mode = Mode.SPLIT; _compute_layout()
				cut_completed.emit(piece_a, piece_b, res["slash_context"])
			elif int(res.get("components", 0)) >= 3:
				_flash_invalid()
			_slash_input.reset(); _can_promote_whole = false; accept_event(); queue_redraw()
	elif event is InputEventMouseMotion and _slash_input.active:
		if _can_promote_whole and not _slash_input.is_current_valid() and event.position.y < _whole_origin.y - _whole_cell_px * 0.35:
			_slash_input.reset(); _can_promote_whole = false
			_start_whole_drag(event.position); accept_event(); return
		if _slash_input.update_drag(event.position, _whole_origin, _whole_cell_px): queue_redraw()
		accept_event()


func _start_whole_drag(pos: Vector2) -> void:
	hidden_slot = 0; queue_redraw()
	piece_drag_started.emit(0, root_piece, global_position + pos, global_position + _whole_origin)


func _handle_split_pick(event: InputEvent) -> void:
	if not (event is InputEventMouseButton) or event.button_index != MOUSE_BUTTON_LEFT or not event.pressed: return
	_compute_layout(); var pos: Vector2 = event.position
	if not placed_a and piece_a != null and _slot_a_rect.has_point(pos):
		hidden_slot = 1; queue_redraw(); accept_event()
		piece_drag_started.emit(1, piece_a, global_position + pos, global_position + _slot_a_origin)
	elif not placed_b and piece_b != null and _slot_b_rect.has_point(pos):
		hidden_slot = 2; queue_redraw(); accept_event()
		piece_drag_started.emit(2, piece_b, global_position + pos, global_position + _slot_b_origin)


func _flash_invalid() -> void:
	_invalid_flash_alpha = 0.75
	create_tween().tween_method(func(v: float) -> void: _invalid_flash_alpha = v; queue_redraw(), 0.75, 0.0, 0.25)


func _compute_layout() -> void:
	var pad_top: float = 38.0
	var avail_h: float = maxf(80.0, size.y - pad_top - 12.0)
	var avail_w: float = maxf(120.0, size.x - 32.0)
	if root_piece != null:
		_whole_cell_px = clampf(minf(avail_w / float(maxi(4, root_piece.width + 1)), avail_h / float(maxi(4, root_piece.height + 1))), 30.0, 68.0)
		_whole_origin = Vector2((size.x - float(root_piece.width) * _whole_cell_px) * 0.5, pad_top + (avail_h - float(root_piece.height) * _whole_cell_px) * 0.5)
	var half_w: float = (size.x - 36.0) * 0.5
	_slot_a_rect = Rect2(12.0, pad_top, half_w, avail_h); _slot_b_rect = Rect2(24.0 + half_w, pad_top, half_w, avail_h)
	var max_dim: int = 1
	for p in [piece_a, piece_b]:
		if p != null: max_dim = maxi(max_dim, maxi(p.width, p.height))
	_slot_cell_px = clampf(minf((half_w - 20.0) / float(max_dim), (avail_h - 20.0) / float(max_dim)), 24.0, 56.0)
	if piece_a != null: _slot_a_origin = _slot_a_rect.position + (_slot_a_rect.size - Vector2(piece_a.width, piece_a.height) * _slot_cell_px) * 0.5
	if piece_b != null: _slot_b_origin = _slot_b_rect.position + (_slot_b_rect.size - Vector2(piece_b.width, piece_b.height) * _slot_cell_px) * 0.5


func _draw() -> void:
	_compute_layout()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.08, 0.11, 0.18), true)
	draw_rect(Rect2(Vector2.ZERO, size).grow(-1.0), Color(0.22, 0.30, 0.42), false, 2.0)
	var font: Font = ThemeDB.fallback_font
	if mode == Mode.WHOLE and root_piece != null:
		if hidden_slot != 0:
			_draw_whole_mode()
		if font != null:
			var hint := "VUỐT TỪ MÉP ĐỂ CẮT • KÉO KHỐI LÊN (x1.5)" if can_drag_whole else "VUỐT TỪ MÉP ĐỂ CẮT (THẲNG / CHỮ L)"
			draw_string(font, Vector2(18.0, 24.0), hint, HORIZONTAL_ALIGNMENT_LEFT, size.x - 84.0, 16, Color(0.62, 0.72, 0.85))
	elif mode == Mode.SPLIT:
		_draw_split_mode(font)
	if _invalid_flash_alpha > 0.01:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.96, 0.25, 0.37, _invalid_flash_alpha * 0.3), true)


func _draw_whole_mode() -> void:
	var valid_cut: bool = _slash_input.active and _slash_input.is_current_valid()
	if valid_cut:
		var pa: BlockPiece = _slash_input.last_eval["piece_a"]
		var pb: BlockPiece = _slash_input.last_eval["piece_b"]
		var offs: Array[Vector2] = SlashInputController.compute_split_offsets(pa, pb, 10.0)
		CellDrawHelper.draw_piece(self, pa, _whole_origin + Vector2(pa.parent_offset) * _whole_cell_px + offs[0], _whole_cell_px)
		CellDrawHelper.draw_piece(self, pb, _whole_origin + Vector2(pb.parent_offset) * _whole_cell_px + offs[1], _whole_cell_px)
	else:
		CellDrawHelper.draw_piece(self, root_piece, _whole_origin, _whole_cell_px)
	for vy in range(root_piece.height + 1):
		for vx in range(root_piece.width + 1):
			draw_circle(_whole_origin + Vector2(vx, vy) * _whole_cell_px, 3.0, Color(0.9, 0.95, 1.0, 0.32))
	var pts: Array[Vector2i] = _slash_input.get_path()
	if pts.size() >= 2:
		var line_col := Color(0.98, 0.85, 0.25) if valid_cut else (Color(0.96, 0.25, 0.37) if int(_slash_input.last_eval.get("components", 0)) >= 3 else Color(0.35, 0.88, 1.0))
		for i in range(pts.size() - 1):
			draw_line(_whole_origin + Vector2(pts[i]) * _whole_cell_px, _whole_origin + Vector2(pts[i + 1]) * _whole_cell_px, line_col, 6.0, true)


func _draw_split_mode(font: Font) -> void:
	draw_rect(_slot_a_rect, Color(0.11, 0.16, 0.25, 0.7), true)
	draw_rect(_slot_b_rect, Color(0.11, 0.16, 0.25, 0.7), true)
	if not placed_a and hidden_slot != 1 and piece_a != null:
		CellDrawHelper.draw_piece(self, piece_a, _slot_a_origin, _slot_cell_px)
	if not placed_b and hidden_slot != 2 and piece_b != null:
		CellDrawHelper.draw_piece(self, piece_b, _slot_b_origin, _slot_cell_px)
	if font != null:
		var msg := "Cắt kiểu này không đặt đủ 2 mảnh — Bấm ↩" if soft_stuck else "KÉO TỪNG MẢNH LÊN BÀN CỜ 8x8"
		var col := Color(1.0, 0.76, 0.22) if soft_stuck else Color(0.62, 0.72, 0.85)
		draw_string(font, Vector2(18.0, 24.0), msg, HORIZONTAL_ALIGNMENT_LEFT, size.x - 84.0, 16, col)
