class_name CuttingBoardView
extends Control

## Cutting board area: thumb-slashing with seam snapping, constraints, live split preview, and discard mode.

signal cut_completed(piece_a: BlockPiece, piece_b: BlockPiece, slash_context: Dictionary)
signal piece_drag_started(slot_id: int, piece: BlockPiece, pointer_global: Vector2, origin_global: Vector2)
signal piece_discard_requested(slot_id: int)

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
var active_constraints: CutConstraints = null
var discard_mode: bool = false
var palette: Dictionary = ThemePalette.get_palette(0)
var endless_skin_id: String = ""
var _split_pop: float = 1.0
var _last_slash_global: Array[Vector2] = []
var _last_slash_local: Array[Vector2] = []
var _last_cut_normal := Vector2.RIGHT
var _slash_flash_alpha: float = 0.0
var _valid_paths: Array = []
var _contour_dots: Array[Vector2i] = []
var _cuttable_seams: Array = []
var _dots_fade: float = 0.0
var _dots_tween: Tween = null

var _slash_input := SlashInputController.new()
var _slash_last_pos := Vector2.ZERO
var _slash_travel_px: float = 0.0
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
	discard_mode = false; mode = Mode.WHOLE; _dots_fade = 0.0; _slash_input.reset(); _rebuild_dot_cache(); _compute_layout(); queue_redraw()

func mark_slot_placed(slot_id: int) -> void:
	if slot_id == 1: placed_a = true
	elif slot_id == 2: placed_b = true
	hidden_slot = -1; queue_redraw()

func set_hidden_slot(slot_id: int) -> void: hidden_slot = slot_id; queue_redraw()
func set_soft_stuck(active: bool) -> void: soft_stuck = active; queue_redraw()
func set_can_drag_whole(active: bool) -> void: can_drag_whole = active; queue_redraw()
func set_constraints(constraints: CutConstraints) -> void:
	active_constraints = constraints; _rebuild_dot_cache(); queue_redraw()
func set_discard_mode(active: bool) -> void: discard_mode = active; queue_redraw()
func apply_palette(pal: Dictionary) -> void: palette = pal; queue_redraw()
func set_endless_skin(skin_id: String) -> void:
	endless_skin_id = skin_id
	if not skin_id.is_empty():
		var sk: Dictionary = EndlessSkinConfig.get_skin(skin_id)
		palette = {
			"cut_bg": sk["cut_bg"], "cut_border": sk["cut_border"], "cut_slot_bg": sk["cut_slot_bg"],
			"cut_hint_color": sk["cut_hint_color"], "seam_border_dot": sk["seam_border_dot"], "seam_inner_dot": sk["seam_inner_dot"],
		}
	_rebuild_dot_cache()
	queue_redraw()
func _rebuild_dot_cache() -> void:
	if endless_skin_id.is_empty() or root_piece == null:
		_valid_paths.clear(); _contour_dots.clear(); _cuttable_seams.clear(); return
	_valid_paths = CutSeamDotsPainter.compute_valid_paths(root_piece, active_constraints)
	_contour_dots = CutSeamDotsPainter.compute_contour_dots(root_piece, active_constraints, _valid_paths)
	_cuttable_seams = CutSeamDotsPainter.compute_cuttable_seams(root_piece, active_constraints)
func _fade_dots(target: float, dur: float) -> void:
	if _dots_tween != null and _dots_tween.is_valid(): _dots_tween.kill()
	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		_dots_fade = target; queue_redraw(); return
	_dots_tween = create_tween()
	_dots_tween.tween_method(func(v: float) -> void: _dots_fade = v; queue_redraw(), _dots_fade, target, dur)
func get_last_slash_global() -> Array[Vector2]: return _last_slash_global

func get_whole_origin_global() -> Vector2:
	_compute_layout(); return global_position + _whole_origin

func get_whole_cell_px() -> float:
	_compute_layout(); return _whole_cell_px


func _gui_input(event: InputEvent) -> void:
	if mode == Mode.WHOLE: _handle_slash_input(event)
	elif mode == Mode.SPLIT: _handle_split_pick(event)


func _handle_slash_input(event: InputEvent) -> void:
	if root_piece == null or hidden_slot == 0: return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_compute_layout(); _slash_travel_px = 0.0
			if SlashInputController.is_point_in_piece(event.position, root_piece, _whole_origin, _whole_cell_px):
				if can_drag_whole: _start_whole_drag(event.position)
				accept_event(); return
			if _slash_input.begin_drag(event.position, root_piece, _whole_origin, _whole_cell_px, active_constraints):
				_slash_last_pos = event.position; _slash_travel_px = 0.0
				if not endless_skin_id.is_empty(): _fade_dots(1.0, 0.10)
				accept_event(); queue_redraw()
		elif _slash_input.active:
			var res: Dictionary = _slash_input.end_drag()
			var min_travel: float = _whole_cell_px * 0.75
			if bool(res.get("valid", false)) and _slash_travel_px >= min_travel:
				var p_list: Array[Vector2i] = _slash_input.get_path()
				if p_list.size() >= 2:
					var la := _whole_origin + Vector2(p_list[0]) * _whole_cell_px
					var lb := _whole_origin + Vector2(p_list[p_list.size() - 1]) * _whole_cell_px
					_last_slash_local = [la, lb]; _last_slash_global = [global_position + la, global_position + lb]
					var dir: Vector2 = (lb - la).normalized()
					_last_cut_normal = Vector2(-dir.y, dir.x) if dir.length_squared() > 0.01 else Vector2.RIGHT
				piece_a = res["piece_a"]; piece_b = res["piece_b"]; placed_a = false; placed_b = false
				mode = Mode.SPLIT; _compute_layout(); _animate_split_pop(); _flash_slash_cut()
				cut_completed.emit(piece_a, piece_b, res["slash_context"])
			elif int(res.get("components", 0)) >= 3 and _slash_travel_px >= min_travel:
				_flash_invalid()
			if not endless_skin_id.is_empty(): _fade_dots(0.0, 0.12)
			_slash_input.reset(); _slash_travel_px = 0.0; accept_event(); queue_redraw()
	elif event is InputEventMouseMotion and _slash_input.active:
		_slash_travel_px += event.position.distance_to(_slash_last_pos); _slash_last_pos = event.position
		if _slash_input.update_drag(event.position, _whole_origin, _whole_cell_px): queue_redraw()
		accept_event()


func _start_whole_drag(pos: Vector2) -> void:
	hidden_slot = 0; queue_redraw()
	piece_drag_started.emit(0, root_piece, global_position + pos, global_position + _whole_origin)


func _handle_split_pick(event: InputEvent) -> void:
	if not (event is InputEventMouseButton) or event.button_index != MOUSE_BUTTON_LEFT or not event.pressed: return
	_compute_layout(); var pos: Vector2 = event.position
	var picked_slot: int = 0
	if not placed_a and piece_a != null and _slot_a_rect.has_point(pos): picked_slot = 1
	elif not placed_b and piece_b != null and _slot_b_rect.has_point(pos): picked_slot = 2
	if picked_slot == 0: return
	accept_event()
	if discard_mode:
		discard_mode = false; queue_redraw(); piece_discard_requested.emit(picked_slot); return
	hidden_slot = picked_slot; queue_redraw()
	piece_drag_started.emit(picked_slot, piece_a if picked_slot == 1 else piece_b, global_position + pos, global_position + (_slot_a_origin if picked_slot == 1 else _slot_b_origin))


func _animate_split_pop() -> void:
	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		_split_pop = 1.0; _dots_fade = 0.0; return
	_split_pop = 0.0
	create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_method(func(v: float) -> void: _split_pop = v; queue_redraw(), 0.0, 1.0, 0.18)


func _flash_slash_cut() -> void:
	if DisplayServer.get_name() == "headless" or not is_inside_tree(): _slash_flash_alpha = 0.0; return
	_slash_flash_alpha = 0.95
	create_tween().tween_method(func(v: float) -> void: _slash_flash_alpha = v; queue_redraw(), 0.95, 0.0, 0.16)


func _flash_invalid() -> void:
	_invalid_flash_alpha = 0.75
	create_tween().tween_method(func(v: float) -> void: _invalid_flash_alpha = v; queue_redraw(), 0.75, 0.0, 0.25)


func _compute_layout() -> void:
	var pad_top: float = 52.0 if not endless_skin_id.is_empty() else 38.0
	var pad_bot: float = 28.0 if not endless_skin_id.is_empty() else 12.0
	var avail_h: float = maxf(80.0, size.y - pad_top - pad_bot)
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
	CuttingBoardPainter.draw_board(self)
