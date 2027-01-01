class_name EndlessBackdrop
extends Control

## Lightweight animated background for the 3 Endless skins (disabled in headless mode).

var skin_id: String = EndlessSkinConfig.DEFAULT_SKIN
var _phase: float = 0.0
var _is_headless: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_is_headless = (DisplayServer.get_name() == "headless")
	set_process(not _is_headless and visible)


func apply_skin(new_skin_id: String) -> void:
	skin_id = new_skin_id if EndlessSkinConfig.is_valid_skin(new_skin_id) else EndlessSkinConfig.DEFAULT_SKIN
	set_process(not _is_headless and visible)
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		set_process(not _is_headless and visible)


func _process(delta: float) -> void:
	_phase += delta
	if _phase > 1000.0: _phase = 0.0
	queue_redraw()


func _draw() -> void:
	var sk: Dictionary = EndlessSkinConfig.get_skin(skin_id)
	var top_col: Color = sk["bg_top"]
	var bot_col: Color = sk["bg_bot"]
	var bands: int = 12
	var bh: float = size.y / float(bands) + 1.0
	for i in range(bands):
		var t: float = float(i) / float(bands - 1)
		draw_rect(Rect2(0.0, float(i) * (size.y / float(bands)), size.x, bh), top_col.lerp(bot_col, t), true)

	match skin_id:
		"cyber_neon": _draw_circuit_motif()
		"dark_fantasy": _draw_slate_motif()
		_: _draw_bubbles_motif()


func _draw_bubbles_motif() -> void:
	for i in range(10):
		var bx: float = fmod(float(i * 97 + 40), maxf(100.0, size.x))
		var by: float = fmod(float(i * 151) - _phase * (10.0 + float(i % 3) * 5.0) + 1600.0, maxf(100.0, size.y))
		var rad: float = 10.0 + float(i % 4) * 7.0
		draw_arc(Vector2(bx, by), rad, 0.0, TAU, 18, Color(0.75, 0.90, 1.0, 0.14), 1.8)
		draw_circle(Vector2(bx - rad * 0.35, by - rad * 0.35), rad * 0.22, Color(1, 1, 1, 0.16))
	for j in range(6):
		var sx: float = fmod(float(j * 131 + 60), maxf(100.0, size.x))
		var sy: float = fmod(float(j * 199 + 90), maxf(100.0, size.y))
		var pulse: float = 6.0 + sin(_phase * 1.8 + float(j)) * 2.5
		_draw_star(Vector2(sx, sy), pulse, Color(0.95, 0.98, 1.0, 0.20))


func _draw_circuit_motif() -> void:
	var step: float = 52.0
	var gcol := Color(0.13, 0.83, 0.93, 0.07)
	var x: float = 0.0
	while x < size.x:
		draw_line(Vector2(x, 0), Vector2(x, size.y), gcol, 1.0)
		x += step
	var y: float = 0.0
	while y < size.y:
		draw_line(Vector2(0, y), Vector2(size.x, y), gcol, 1.0)
		y += step
	var tc := Color(0.13, 0.83, 0.93, 0.16 + sin(_phase * 1.5) * 0.05)
	draw_line(Vector2(40, 120), Vector2(180, 120), tc, 2.0)
	draw_line(Vector2(180, 120), Vector2(220, 160), tc, 2.0)
	draw_circle(Vector2(220, 160), 3.5, tc)
	var mc := Color(0.93, 0.28, 0.60, 0.14)
	draw_line(Vector2(size.x - 40, size.y - 180), Vector2(size.x - 160, size.y - 180), mc, 2.0)
	draw_circle(Vector2(size.x - 160, size.y - 180), 3.5, mc)


func _draw_slate_motif() -> void:
	var line_c := Color(0.78, 0.64, 0.35, 0.05)
	for i in range(6):
		var y: float = float(i) * size.y / 5.5
		draw_line(Vector2(0, y), Vector2(size.x, y + 18.0), line_c, 2.0)
	for j in range(8):
		var ex: float = fmod(float(j * 113 + 30), maxf(100.0, size.x))
		var ey: float = fmod(float(j * 173) - _phase * (8.0 + float(j % 3) * 4.0) + 1600.0, maxf(100.0, size.y))
		draw_circle(Vector2(ex, ey), 2.5, Color(0.96, 0.72, 0.24, 0.18 + sin(_phase * 2.0 + float(j)) * 0.08))


func _draw_star(c: Vector2, r: float, col: Color) -> void:
	var w: float = r * 0.28
	var pts := PackedVector2Array([
		c + Vector2(0, -r), c + Vector2(w, -w), c + Vector2(r, 0), c + Vector2(w, w),
		c + Vector2(0, r), c + Vector2(-w, w), c + Vector2(-r, 0), c + Vector2(-w, -w),
	])
	draw_colored_polygon(pts, col)
