class_name BoardView
extends Control

## Custom-drawn 8x8 puzzle board with cached Ghost Preview, line highlights, and slam flashes.

var board_state: BoardState = null
var terrain_grid: TerrainGrid = null
var endless_mode: bool = false
var endless_skin_id: String = ""
var endless_combo: int = 0
var _bounce_mask: int = 0
var _place_scale := Vector2.ONE
var _anim_time: float = 0.0
var _grid_rect := Rect2()
var _cell_size: float = 64.0
var _preview_piece: BlockPiece = null; var _preview_gx: int = -99; var _preview_gy: int = -99
var _preview_valid: bool = false; var _preview_rows: Array[int] = []; var _preview_cols: Array[int] = []
var _preview_clear_mask: int = 0; var _preview_bomb_origins: Array[Vector2i] = []; var _preview_dmg: int = 0; var _preview_badge: String = ""
var _last_cache_key: String = ""; var _cache_eval_count: int = 0
var _flash_rows: Array[int] = []; var _flash_cols: Array[int] = []; var _flash_alpha: float = 0.0
var _slam_origin := Vector2i(-1, -1); var _slam_alpha: float = 0.0; var _palette: Dictionary = ThemePalette.get_palette(0)
var _shake_offset := Vector2.ZERO; var _shake_tween: Tween = null


func apply_palette(palette: Dictionary) -> void: _palette = palette; queue_redraw()
func set_endless_skin(skin_id: String) -> void: endless_skin_id = skin_id; queue_redraw()
func set_endless_combo(c: int) -> void: endless_combo = c; queue_redraw()
func play_board_shake(amplitude: float = 8.0, duration: float = 0.22) -> void:
	if DisplayServer.get_name() == "headless" or not is_inside_tree(): return
	if _shake_tween != null and _shake_tween.is_valid(): _shake_tween.kill()
	_shake_tween = create_tween()
	_shake_tween.tween_method(func(t: float) -> void:
		var mag: float = amplitude * (1.0 - t)
		_shake_offset = Vector2(randf_range(-mag, mag), randf_range(-mag, mag)); queue_redraw()
	, 0.0, 1.0, duration)
	_shake_tween.finished.connect(func() -> void: _shake_offset = Vector2.ZERO; queue_redraw())
func play_place_bounce(piece: BlockPiece, gx: int, gy: int, is_uncut: bool = false) -> void:
	if piece == null or DisplayServer.get_name() == "headless" or not is_inside_tree(): return
	_bounce_mask = piece.to_board_mask(gx, gy)
	var sq := Vector2(1.18, 0.84) if is_uncut else Vector2(1.14, 0.88)
	_place_scale = sq
	var tw := create_tween()
	tw.tween_method(func(v: Vector2) -> void: _place_scale = v; queue_redraw(), sq, Vector2(1.0, 1.0), 0.11).set_delay(0.05).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.finished.connect(func() -> void: _bounce_mask = 0; _place_scale = Vector2.ONE; queue_redraw())
func _ready() -> void:
	resized.connect(_recompute_layout); _recompute_layout()
	set_process(DisplayServer.get_name() != "headless")
func _process(delta: float) -> void:
	if endless_mode and not endless_skin_id.is_empty(): _anim_time += delta; queue_redraw()
func get_cell_center_global(cell: Vector2i) -> Vector2:
	_recompute_layout_if_needed(); return global_position + _grid_rect.position + (Vector2(cell) + Vector2(0.5, 0.5)) * _cell_size
func get_clear_center_global(rows: Array[int], cols: Array[int]) -> Vector2:
	_recompute_layout_if_needed()
	return global_position + _grid_rect.position + Vector2(float(cols[0]) + 0.5 if not cols.is_empty() else 4.0, float(rows[0]) + 0.5 if not rows.is_empty() else 4.0) * _cell_size
func set_board_state(state: BoardState) -> void: board_state = state; _last_cache_key = ""; queue_redraw()
func get_cell_size() -> float: _recompute_layout_if_needed(); return _cell_size
func get_grid_rect() -> Rect2: _recompute_layout_if_needed(); return _grid_rect
func screen_to_grid_origin(piece_center_global: Vector2, piece: BlockPiece) -> Vector2i:
	if piece == null: return Vector2i(-99, -99)
	_recompute_layout()
	var rel: Vector2 = ((piece_center_global - global_position) - _grid_rect.position) / _cell_size
	return Vector2i(int(round(rel.x - float(piece.width) * 0.5)), int(round(rel.y - float(piece.height) * 0.5)))


func update_hover_preview(piece: BlockPiece, gx: int, gy: int, combo_streak: int, slash_context: Dictionary, relic_manager: RelicManager = null) -> bool:
	if board_state == null or piece == null: clear_hover_preview(); return false
	var r_sig: String = ",".join(relic_manager.owned_ids) if relic_manager != null else ""
	var key: String = "%d:%d:%d:%d:%s:%s:%s:%s" % [piece.get_instance_id(), gx, gy, combo_streak, str(slash_context.get("was_uncut", false)), str(slash_context.get("equal_sizes", false)), str(endless_mode), r_sig]
	if key == _last_cache_key: return _preview_valid
	_last_cache_key = key; _cache_eval_count += 1; _preview_piece = piece; _preview_gx = gx; _preview_gy = gy
	_preview_valid = board_state.can_place(piece, gx, gy)
	_preview_rows.clear(); _preview_cols.clear(); _preview_clear_mask = 0; _preview_bomb_origins.clear(); _preview_dmg = 0; _preview_badge = ""
	if _preview_valid:
		var pv: Dictionary = board_state.preview_clear(piece, gx, gy)
		_preview_rows.assign(pv["rows"]); _preview_cols.assign(pv["cols"]); _preview_clear_mask = int(pv["clear_mask"])
		_preview_bomb_origins.assign(pv["bomb_origins"])
		var cc: int = int(pv["clear_count"])
		if cc > 0:
			if endless_mode:
				var all_clr: bool = ((board_state.board | piece.to_board_mask(gx, gy)) & ~_preview_clear_mask) == 0
				var e_pv: Dictionary = EndlessScoreCalculator.calculate_preview(piece.cells.size(), pv["cleared_cells"], cc, combo_streak + 1, slash_context, all_clr)
				_preview_dmg = int(e_pv["total_points"]); _preview_badge = str(e_pv["badge"])
			else:
				var mods: Dictionary = relic_manager.build_damage_modifiers(cc, slash_context) if relic_manager != null else {}
				var dmg_info: Dictionary = DamageCalculator.calculate(pv["cleared_cells"], cc, combo_streak + 1, slash_context, mods)
				_preview_dmg = int(dmg_info["final_dmg"]); _preview_badge = _build_preview_badge(pv["cleared_cells"], _preview_dmg, relic_manager)
	queue_redraw(); return _preview_valid
func _build_preview_badge(cleared: Array[CellData], dmg: int, rm: RelicManager) -> String:
	var shield_val: int = rm.get_shield_cell_value() if rm != null else 8
	var h_sum: int = 0; var s_sum: int = 0; var f_cnt: int = 0
	for c in cleared:
		if c.is_heal(): h_sum += GameController.HEAL_CELL_AMOUNT
		elif c.is_shield(): s_sum += shield_val
		elif c.is_freeze(): f_cnt += 1
	if rm != null: h_sum += rm.get_vampire_heal(cleared, dmg)
	var parts: Array[String] = ["+%d DMG" % dmg]
	if h_sum > 0: parts.append("+%d♥" % h_sum)
	if s_sum > 0: parts.append("+%d🛡" % s_sum)
	var f_del: int = mini(GameController.MAX_FREEZE_DELAY, f_cnt)
	if f_del > 0: parts.append("+%d⏳" % f_del)
	return "  ".join(parts)
func clear_hover_preview() -> void:
	if _preview_piece == null and _last_cache_key.is_empty(): return
	_preview_piece = null; _preview_gx = -99; _preview_gy = -99; _preview_valid = false
	_preview_rows.clear(); _preview_cols.clear(); _preview_clear_mask = 0; _preview_bomb_origins.clear(); _preview_dmg = 0; _preview_badge = ""; _last_cache_key = ""; queue_redraw()
func has_valid_preview() -> bool: return _preview_piece != null and _preview_valid
func get_preview_origin() -> Vector2i: return Vector2i(_preview_gx, _preview_gy)
func get_preview_dmg() -> int: return _preview_dmg
func get_preview_badge() -> String: return _preview_badge
func get_cache_eval_count() -> int: return _cache_eval_count
func flash_cleared_lines(rows: Array[int], cols: Array[int]) -> void:
	_flash_rows = rows.duplicate(); _flash_cols = cols.duplicate(); _flash_alpha = 0.9
	create_tween().tween_method(func(v: float) -> void: _flash_alpha = v; queue_redraw(), 0.9, 0.0, 0.28)
func flash_3x3_slam(origin: Vector2i) -> void:
	_slam_origin = origin; _slam_alpha = 0.95
	create_tween().tween_method(func(v: float) -> void: _slam_alpha = v; queue_redraw(), 0.95, 0.0, 0.45)
func _recompute_layout() -> void:
	var pad_x: float = 64.0 if (endless_mode and not endless_skin_id.is_empty()) else 16.0
	var side: float = maxf(64.0, minf(size.x - pad_x, size.y - 16.0))
	_cell_size = side / float(Bitboard64.BOARD_SIZE)
	_grid_rect = Rect2(Vector2((size.x - side) * 0.5, (size.y - side) * 0.5), Vector2(side, side)); queue_redraw()

func _draw() -> void:
	_recompute_layout_if_needed()
	if _shake_offset != Vector2.ZERO: draw_set_transform(_shake_offset)
	var use_skin: bool = endless_mode and not endless_skin_id.is_empty()
	if use_skin:
		BlockSkinPainter.draw_board_frame(self, _grid_rect, _cell_size, endless_skin_id)
	else:
		draw_rect(_grid_rect.grow(6.0), _palette["board_bg"], true)
		draw_rect(_grid_rect.grow(6.0), _palette["board_frame"], false, 2.5)
		for y in range(Bitboard64.BOARD_SIZE):
			for x in range(Bitboard64.BOARD_SIZE):
				var r := Rect2(_grid_rect.position + Vector2(x, y) * _cell_size, Vector2(_cell_size, _cell_size))
				draw_rect(r.grow(-1.5), _palette["tile_a"] if (x + y) % 2 == 0 else _palette["tile_b"], true)
	if terrain_grid != null: TerrainDrawHelper.draw_terrain(self, terrain_grid, _grid_rect, _cell_size)
	var sync_col := Color(0, 0, 0, 0)
	if use_skin and _preview_valid and _preview_piece != null and not _preview_piece.cells.is_empty() and (not _preview_rows.is_empty() or not _preview_cols.is_empty()):
		sync_col = BlockSkinPainter.resolve_color(_preview_piece.cells[0]["data"], endless_skin_id)
	for y in range(Bitboard64.BOARD_SIZE):
		for x in range(Bitboard64.BOARD_SIZE):
			if board_state != null:
				var cdata: CellData = board_state.get_cell(x, y)
				if not cdata.is_empty():
					var bit_idx: int = Bitboard64.bit_index(x, y)
					var r := Rect2(_grid_rect.position + Vector2(x, y) * _cell_size, Vector2(_cell_size, _cell_size))
					if (_bounce_mask & (1 << bit_idx)) != 0 and _place_scale != Vector2.ONE:
						var ds := Vector2(_cell_size * (_place_scale.x - 1.0), _cell_size * (_place_scale.y - 1.0))
						r = Rect2(r.position - ds * 0.5, r.size + ds)
					if use_skin and not _preview_bomb_origins.is_empty() and BoardFxPainter.is_in_bomb_zone(x, y, _preview_bomb_origins):
						r.position += Vector2(sin(_anim_time * 48.0 + float(x * 3 + y)) * 1.5, cos(_anim_time * 42.0 + float(x + y * 2)) * 1.5)
					var is_line: bool = _preview_rows.has(y) or _preview_cols.has(x)
					var is_glow: bool = is_line or (_preview_clear_mask & (1 << bit_idx)) != 0
					if use_skin: BlockSkinPainter.draw_cell(self, r, cdata, endless_skin_id, 1.0, is_glow, _anim_time, sync_col if (is_line and cdata.type == CellData.Type.NORMAL) else Color(0, 0, 0, 0))
					else: CellDrawHelper.draw_cell(self, r, cdata, 1.0, is_glow)
	if use_skin:
		BoardFxPainter.draw_color_sync_overlays(self, _grid_rect, _cell_size, _preview_rows, _preview_cols, sync_col if sync_col.a > 0.01 else EndlessSkinConfig.get_skin(endless_skin_id)["clear_glow"], _anim_time)
		BoardFxPainter.draw_bomb_preview_warnings(self, _grid_rect, _cell_size, _preview_bomb_origins, _anim_time)
		BoardFxPainter.draw_fever_border(self, _grid_rect, endless_combo, _anim_time, endless_skin_id)
	else:
		_draw_line_overlays(_preview_rows, _preview_cols, Color(0.98, 0.80, 0.08, 0.24), false)
	_draw_line_overlays(_flash_rows, _flash_cols, Color(1.0, 0.96, 0.72, _flash_alpha))
	_draw_ghost_preview()
	if _slam_alpha > 0.01 and _slam_origin.x >= 0:
		var sr := Rect2(_grid_rect.position + Vector2(_slam_origin) * _cell_size, Vector2(3, 3) * _cell_size)
		draw_rect(sr, Color(0.96, 0.25, 0.37, _slam_alpha * 0.45), true); draw_rect(sr, Color(1.0, 0.45, 0.45, _slam_alpha), false, 4.0)


func _draw_line_overlays(rows: Array[int], cols: Array[int], col: Color, with_edges: bool = false) -> void:
	if col.a <= 0.01: return
	var edge := Color(col.r, col.g, col.b, minf(0.92, col.a * 3.4))
	for ry in rows:
		var rr := Rect2(_grid_rect.position.x, _grid_rect.position.y + ry * _cell_size, _grid_rect.size.x, _cell_size)
		draw_rect(rr, col, true); if with_edges: draw_rect(rr, edge, false, 2.5)
	for cx in cols:
		var cr := Rect2(_grid_rect.position.x + cx * _cell_size, _grid_rect.position.y, _cell_size, _grid_rect.size.y)
		draw_rect(cr, col, true); if with_edges: draw_rect(cr, edge, false, 2.5)
func _draw_ghost_preview() -> void:
	if _preview_piece == null: return
	var origin_px := _grid_rect.position + Vector2(_preview_gx, _preview_gy) * _cell_size
	if _preview_valid:
		if endless_mode and not endless_skin_id.is_empty(): BlockSkinPainter.draw_piece(self, _preview_piece, origin_px, _cell_size, endless_skin_id, 0.56)
		else: CellDrawHelper.draw_piece(self, _preview_piece, origin_px, _cell_size, 0.52)
		if _preview_dmg > 0 and ThemeDB.fallback_font != null:
			var font: Font = ThemeDB.fallback_font; var txt: String = _preview_badge if not _preview_badge.is_empty() else "+%d DMG" % _preview_dmg
			var sz: Vector2 = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 21)
			var lx: float = clampf(origin_px.x + _preview_piece.width * _cell_size * 0.5 - sz.x * 0.5, _grid_rect.position.x + 4.0, maxf(_grid_rect.position.x + 4.0, _grid_rect.end.x - sz.x - 4.0))
			var lp := Vector2(lx, maxf(24.0, origin_px.y - 10.0))
			draw_string(font, lp + Vector2(1.5, 1.5), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Color(0, 0, 0, 0.88))
			draw_string(font, lp, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Color(1.0, 0.88, 0.25))
	else:
		for entry in _preview_piece.cells:
			var gx: int = _preview_gx + int(entry["x"]); var gy: int = _preview_gy + int(entry["y"])
			if Bitboard64.is_in_bounds(gx, gy): draw_rect(Rect2(_grid_rect.position + Vector2(gx, gy) * _cell_size, Vector2(_cell_size, _cell_size)).grow(-2.0), Color(0.96, 0.25, 0.37, 0.35), true)
func _recompute_layout_if_needed() -> void:
	if _grid_rect.size.x <= 0.0: _recompute_layout()
