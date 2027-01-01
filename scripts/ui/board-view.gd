class_name BoardView
extends Control

## Custom-drawn 8x8 puzzle board with cached Ghost Preview, line highlights, and slam flashes.

var board_state: BoardState = null
var terrain_grid: TerrainGrid = null
var endless_mode: bool = false
var endless_skin_id: String = ""
var _bounce_mask: int = 0
var _bounce_scale: float = 1.0
var _grid_rect := Rect2()
var _cell_size: float = 64.0

var _preview_piece: BlockPiece = null; var _preview_gx: int = -99; var _preview_gy: int = -99
var _preview_valid: bool = false; var _preview_rows: Array[int] = []; var _preview_cols: Array[int] = []
var _preview_clear_mask: int = 0; var _preview_dmg: int = 0; var _preview_badge: String = ""
var _last_cache_key: String = ""; var _cache_eval_count: int = 0
var _flash_rows: Array[int] = []; var _flash_cols: Array[int] = []; var _flash_alpha: float = 0.0
var _slam_origin := Vector2i(-1, -1); var _slam_alpha: float = 0.0; var _palette: Dictionary = ThemePalette.get_palette(0)


func apply_palette(palette: Dictionary) -> void: _palette = palette; queue_redraw()
func set_endless_skin(skin_id: String) -> void: endless_skin_id = skin_id; queue_redraw()
func play_place_bounce(piece: BlockPiece, gx: int, gy: int) -> void:
	if piece == null or DisplayServer.get_name() == "headless" or not is_inside_tree(): return
	_bounce_mask = piece.to_board_mask(gx, gy); _bounce_scale = 1.08
	var tw := create_tween()
	tw.tween_method(func(v: float) -> void: _bounce_scale = v; queue_redraw(), 1.08, 1.0, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.finished.connect(func() -> void: _bounce_mask = 0; queue_redraw())
func get_cell_center_global(cell: Vector2i) -> Vector2:
	_recompute_layout_if_needed(); return global_position + _grid_rect.position + (Vector2(cell) + Vector2(0.5, 0.5)) * _cell_size
func get_clear_center_global(rows: Array[int], cols: Array[int]) -> Vector2:
	_recompute_layout_if_needed()
	return global_position + _grid_rect.position + Vector2(float(cols[0]) + 0.5 if not cols.is_empty() else 4.0, float(rows[0]) + 0.5 if not rows.is_empty() else 4.0) * _cell_size
func _ready() -> void: resized.connect(_recompute_layout); _recompute_layout()
func set_board_state(state: BoardState) -> void: board_state = state; _last_cache_key = ""; queue_redraw()
func get_cell_size() -> float: _recompute_layout_if_needed(); return _cell_size
func get_grid_rect() -> Rect2: _recompute_layout_if_needed(); return _grid_rect
func screen_to_grid_origin(piece_center_global: Vector2, piece: BlockPiece) -> Vector2i:
	if piece == null: return Vector2i(-99, -99)
	_recompute_layout()
	var rel: Vector2 = ((piece_center_global - global_position) - _grid_rect.position) / _cell_size
	return Vector2i(int(round(rel.x - float(piece.width) * 0.5)), int(round(rel.y - float(piece.height) * 0.5)))


func update_hover_preview(piece: BlockPiece, gx: int, gy: int, combo_streak: int, slash_context: Dictionary, relic_manager: RelicManager = null) -> bool:
	if board_state == null or piece == null:
		clear_hover_preview()
		return false
	var r_sig: String = ",".join(relic_manager.owned_ids) if relic_manager != null else ""
	var key: String = "%d:%d:%d:%d:%s:%s:%s:%s" % [
		piece.get_instance_id(), gx, gy, combo_streak,
		str(slash_context.get("was_uncut", false)), str(slash_context.get("equal_sizes", false)), str(endless_mode), r_sig
	]
	if key == _last_cache_key:
		return _preview_valid

	_last_cache_key = key
	_cache_eval_count += 1
	_preview_piece = piece; _preview_gx = gx; _preview_gy = gy
	_preview_valid = board_state.can_place(piece, gx, gy)
	_preview_rows.clear(); _preview_cols.clear(); _preview_clear_mask = 0; _preview_dmg = 0; _preview_badge = ""

	if _preview_valid:
		var pv: Dictionary = board_state.preview_clear(piece, gx, gy)
		_preview_rows.assign(pv["rows"]); _preview_cols.assign(pv["cols"]); _preview_clear_mask = int(pv["clear_mask"])
		var cc: int = int(pv["clear_count"])
		if cc > 0:
			if endless_mode:
				var all_clr: bool = ((board_state.board | piece.to_board_mask(gx, gy)) & ~_preview_clear_mask) == 0
				var e_pv: Dictionary = EndlessScoreCalculator.calculate_preview(piece.cells.size(), pv["cleared_cells"], cc, combo_streak + 1, slash_context, all_clr)
				_preview_dmg = int(e_pv["total_points"]); _preview_badge = str(e_pv["badge"])
			else:
				var mods: Dictionary = relic_manager.build_damage_modifiers(cc, slash_context) if relic_manager != null else {}
				var dmg_info: Dictionary = DamageCalculator.calculate(pv["cleared_cells"], cc, combo_streak + 1, slash_context, mods)
				_preview_dmg = int(dmg_info["final_dmg"])
				_preview_badge = _build_preview_badge(pv["cleared_cells"], _preview_dmg, relic_manager)
	queue_redraw()
	return _preview_valid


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
	_preview_rows.clear(); _preview_cols.clear(); _preview_clear_mask = 0; _preview_dmg = 0; _preview_badge = ""; _last_cache_key = ""; queue_redraw()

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
	for y in range(Bitboard64.BOARD_SIZE):
		for x in range(Bitboard64.BOARD_SIZE):
			if board_state != null:
				var cdata: CellData = board_state.get_cell(x, y)
				if not cdata.is_empty():
					var bit_idx: int = Bitboard64.bit_index(x, y)
					var r := Rect2(_grid_rect.position + Vector2(x, y) * _cell_size, Vector2(_cell_size, _cell_size))
					if (_bounce_mask & (1 << bit_idx)) != 0 and _bounce_scale > 1.001:
						r = r.grow(_cell_size * (_bounce_scale - 1.0) * 0.5)
					var is_glow: bool = _preview_rows.has(y) or _preview_cols.has(x) or (_preview_clear_mask & (1 << bit_idx)) != 0
					if use_skin: BlockSkinPainter.draw_cell(self, r, cdata, endless_skin_id, 1.0, is_glow)
					else: CellDrawHelper.draw_cell(self, r, cdata, 1.0, is_glow)
	var ov_col: Color = EndlessSkinConfig.get_skin(endless_skin_id)["clear_glow"] if use_skin else Color(0.98, 0.80, 0.08)
	ov_col.a = 0.24
	_draw_line_overlays(_preview_rows, _preview_cols, ov_col, use_skin)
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
		draw_rect(rr, col, true)
		if with_edges: draw_rect(rr, edge, false, 2.5)
	for cx in cols:
		var cr := Rect2(_grid_rect.position.x + cx * _cell_size, _grid_rect.position.y, _cell_size, _grid_rect.size.y)
		draw_rect(cr, col, true)
		if with_edges: draw_rect(cr, edge, false, 2.5)


func _draw_ghost_preview() -> void:
	if _preview_piece == null: return
	var origin_px := _grid_rect.position + Vector2(_preview_gx, _preview_gy) * _cell_size
	if _preview_valid:
		if endless_mode and not endless_skin_id.is_empty(): BlockSkinPainter.draw_piece(self, _preview_piece, origin_px, _cell_size, endless_skin_id, 0.56)
		else: CellDrawHelper.draw_piece(self, _preview_piece, origin_px, _cell_size, 0.52)
		if _preview_dmg > 0 and ThemeDB.fallback_font != null:
			var font: Font = ThemeDB.fallback_font
			var txt: String = _preview_badge if not _preview_badge.is_empty() else "+%d DMG" % _preview_dmg
			var sz: Vector2 = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 21)
			var lx: float = clampf(origin_px.x + _preview_piece.width * _cell_size * 0.5 - sz.x * 0.5, _grid_rect.position.x + 4.0, maxf(_grid_rect.position.x + 4.0, _grid_rect.end.x - sz.x - 4.0))
			var lp := Vector2(lx, maxf(24.0, origin_px.y - 10.0))
			draw_string(font, lp + Vector2(1.5, 1.5), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Color(0, 0, 0, 0.88))
			draw_string(font, lp, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Color(1.0, 0.88, 0.25))
	else:
		for entry in _preview_piece.cells:
			var gx: int = _preview_gx + int(entry["x"])
			var gy: int = _preview_gy + int(entry["y"])
			if Bitboard64.is_in_bounds(gx, gy):
				draw_rect(Rect2(_grid_rect.position + Vector2(gx, gy) * _cell_size, Vector2(_cell_size, _cell_size)).grow(-2.0), Color(0.96, 0.25, 0.37, 0.35), true)


func _recompute_layout_if_needed() -> void:
	if _grid_rect.size.x <= 0.0: _recompute_layout()
