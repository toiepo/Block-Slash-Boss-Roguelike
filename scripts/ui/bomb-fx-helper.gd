class_name BombFxHelper
extends RefCounted

## 3-layer BOMB 3x3 detonation, dual shockwaves, long-tailed sparks, screen flash, and chain stagger.

const CHAIN_STAGGER_SEC: float = 0.09
const CHARGE_SEC: float = 0.06
const CORE_SEC: float = 0.08
const BLAST_SEC: float = 0.30

static var _glow_tex_cache: Dictionary = {}
static var _add_mat: CanvasItemMaterial = null


static func get_bomb_palette(skin_id: String) -> Dictionary:
	if skin_id == "cyber_neon":
		return {"core": Color("#FFE4F2"), "mid": Color("#EC4899"), "outer": Color("#FF6B2B"), "ring": Color("#FF7AD9")}
	if skin_id == "dark_fantasy":
		return {"core": Color("#FFF1B8"), "mid": Color("#F59E0B"), "outer": Color("#DC2626"), "ring": Color("#EA580C")}
	return {"core": Color("#FFF8CC"), "mid": Color("#FFE066"), "outer": Color("#FF5A1F"), "ring": Color("#FF9F1C")}


static func _get_add_mat() -> CanvasItemMaterial:
	if _add_mat == null:
		_add_mat = CanvasItemMaterial.new()
		_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return _add_mat


static func _get_fire_tex(skin_id: String) -> GradientTexture2D:
	if _glow_tex_cache.has(skin_id): return _glow_tex_cache[skin_id]
	var pal: Dictionary = get_bomb_palette(skin_id)
	var grad := Gradient.new()
	var c0: Color = pal["core"]; c0.a = 0.94
	var c1: Color = pal["mid"]; c1.a = 0.62
	var c2: Color = pal["outer"]; c2.a = 0.28
	var c3: Color = pal["outer"]; c3.a = 0.0
	grad.offsets = PackedFloat32Array([0.0, 0.32, 0.66, 1.0])
	grad.colors = PackedColorArray([c0, c1, c2, c3])
	var tex := GradientTexture2D.new()
	tex.gradient = grad; tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5); tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 128; tex.height = 128
	_glow_tex_cache[skin_id] = tex
	return tex


static func play_bomb_explosion(fx_layer: Control, board_view: BoardView, bomb_origins: Array, skin_id: String, sfx: ProceduralSfx = null, haptics: HapticsManager = null) -> void:
	if bomb_origins.is_empty(): return
	var is_live: bool = fx_layer != null and fx_layer.is_inside_tree() and DisplayServer.get_name() != "headless"
	for i in range(bomb_origins.size()):
		var b_pos: Vector2i = bomb_origins[i]
		if not is_live or board_view == null:
			if sfx != null: sfx.play_bomb_explosion(i)
			if haptics != null: haptics.vibrate_bomb()
			continue
		var delay: float = float(i) * CHAIN_STAGGER_SEC
		if delay <= 0.001:
			_trigger_single_bomb(fx_layer, board_view, b_pos, i, skin_id, sfx, haptics)
		else:
			fx_layer.get_tree().create_timer(delay).timeout.connect(func() -> void:
				if is_instance_valid(fx_layer) and is_instance_valid(board_view):
					_trigger_single_bomb(fx_layer, board_view, b_pos, i, skin_id, sfx, haptics)
			)


static func _trigger_single_bomb(fx_layer: Control, board_view: BoardView, b_pos: Vector2i, chain_idx: int, skin_id: String, sfx: ProceduralSfx, haptics: HapticsManager) -> void:
	var ov := _BombBlastOverlay.new()
	ov.setup(fx_layer.global_position, board_view.get_cell_center_global(b_pos), board_view.get_cell_size(), skin_id)
	fx_layer.add_child(ov)
	_spawn_screen_flash(fx_layer, get_bomb_palette(skin_id)["core"])
	board_view.play_board_shake(minf(13.5, 11.0 + float(chain_idx) * 1.5), 0.26)
	if haptics != null: haptics.vibrate_bomb()
	if sfx != null: sfx.play_bomb_explosion(chain_idx)


static func _spawn_screen_flash(fx_layer: Control, col: Color) -> void:
	var r := ColorRect.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.material = _get_add_mat()
	var fc := col; fc.a = 0.16; r.color = fc
	fx_layer.add_child(r)
	var tw := r.create_tween()
	tw.tween_property(r, "modulate:a", 0.0, 0.12).set_ease(Tween.EASE_OUT)
	tw.finished.connect(r.queue_free)


class _BombBlastOverlay extends Control:
	var _center := Vector2.ZERO
	var _cell_px: float = 64.0
	var _pal: Dictionary = {}
	var _glow_rect: TextureRect = null
	var _sparks: Array[Dictionary] = []
	var _t: float = 0.0
	var _total_dur: float = CHARGE_SEC + BLAST_SEC

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)

	func setup(layer_g: Vector2, center_g: Vector2, cell_px: float, skin_id: String) -> void:
		_center = center_g - layer_g; _cell_px = cell_px; _pal = BombFxHelper.get_bomb_palette(skin_id)
		_glow_rect = TextureRect.new()
		_glow_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_glow_rect.texture = BombFxHelper._get_fire_tex(skin_id)
		_glow_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_glow_rect.material = BombFxHelper._get_add_mat()
		var side: float = cell_px * 4.0
		_glow_rect.size = Vector2(side, side); _glow_rect.position = _center - Vector2(side, side) * 0.5
		_glow_rect.pivot_offset = Vector2(side, side) * 0.5; _glow_rect.scale = Vector2(0.3, 0.3); _glow_rect.modulate.a = 0.0
		add_child(_glow_rect)
		for _k in range(28):
			var ang: float = randf_range(0.0, TAU); var spd: float = randf_range(220.0, 520.0)
			_sparks.append({
				"pos": _center, "vel": Vector2(cos(ang), sin(ang)) * spd,
				"col": _pal["core"] if randi() % 3 == 0 else (_pal["mid"] if randi() % 2 == 0 else _pal["outer"]),
				"w": randf_range(3.0, 6.0),
			})

	func _process(delta: float) -> void:
		_t += delta
		if _t >= CHARGE_SEC:
			var bt: float = clampf((_t - CHARGE_SEC) / BLAST_SEC, 0.0, 1.0)
			if _glow_rect != null:
				_glow_rect.scale = Vector2.ONE * lerpf(0.50, 1.25, 1.0 - pow(1.0 - bt, 2.0))
				_glow_rect.modulate.a = clampf(1.0 - bt * 1.05, 0.0, 1.0)
			for s in _sparks:
				s["vel"] = (s["vel"] as Vector2) * pow(0.06, delta) + Vector2(0, 340.0 * delta)
				s["pos"] += (s["vel"] as Vector2) * delta
		queue_redraw()
		if _t >= _total_dur: set_process(false); queue_free()

	func _draw() -> void:
		if _t < CHARGE_SEC:
			draw_circle(_center, _cell_px * lerpf(0.30, 0.68, _t / CHARGE_SEC), Color(1, 1, 1, 0.95))
			return
		var el: float = _t - CHARGE_SEC
		if el < CORE_SEC:
			var ca: float = 1.0 - el / CORE_SEC
			draw_circle(_center, _cell_px * 1.35, Color(1.0, 0.97, 0.78, 0.80 * ca))
		var bt: float = clampf(el / BLAST_SEC, 0.0, 1.0)
		var ease_b: float = 1.0 - pow(1.0 - bt, 2.0)
		var r1: float = lerpf(_cell_px * 0.45, _cell_px * 2.15, ease_b)
		var rc1: Color = _pal["ring"]; rc1.a = 1.0 - bt
		draw_arc(_center, r1, 0.0, TAU, 44, rc1, maxf(1.8, 12.0 * (1.0 - bt)))
		var bt2: float = clampf((el - 0.04) / (BLAST_SEC * 0.9), 0.0, 1.0)
		if bt2 > 0.0:
			var rc2: Color = _pal["core"]; rc2.a = (1.0 - bt2) * 0.85
			draw_arc(_center, lerpf(_cell_px * 0.35, _cell_px * 1.75, 1.0 - pow(1.0 - bt2, 2.0)), 0.0, TAU, 36, rc2, maxf(1.2, 6.0 * (1.0 - bt2)))
		var sa: float = clampf(1.0 - bt, 0.0, 1.0)
		for s in _sparks:
			var c: Color = s["col"]; c.a = sa
			var p: Vector2 = s["pos"]; var v: Vector2 = s["vel"]
			var tail: Vector2 = p - v * 0.045
			draw_line(tail, p, c, float(s["w"]) * (0.4 + 0.6 * sa))
