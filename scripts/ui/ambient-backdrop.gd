class_name AmbientBackdrop
extends Control

## 3-Layer dynamic backdrop: Biome pattern, Depth vignette/Phase 2 rage, and Scenario trim.

var _palette: Dictionary = ThemePalette.get_palette(0)
var _depth: int = 0
var _scenario: String = "STANDARD"
var _phase2_rage: bool = false
var _particles: GPUParticles2D = null
var _is_headless: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_is_headless = (DisplayServer.get_name() == "headless")
	resized.connect(queue_redraw)
	_setup_particles()


func apply_state(palette: Dictionary, depth: int, scenario: String = "STANDARD", phase2_rage: bool = false) -> void:
	_palette = palette
	_depth = clampi(depth, 0, 2)
	_scenario = scenario
	_phase2_rage = phase2_rage
	if _particles != null and _particles.process_material is ParticleProcessMaterial:
		var mat := _particles.process_material as ParticleProcessMaterial
		var sc: Color = Color(1.0, 0.25, 0.22, 0.6) if phase2_rage else palette.get("spark", Color.GOLD)
		sc.a = 0.25 + float(_depth) * 0.12
		mat.color = sc
		_particles.amount = 6 + _depth * 4
	queue_redraw()


func is_headless_safe() -> bool:
	return _is_headless


func _setup_particles() -> void:
	if _is_headless: return
	_particles = GPUParticles2D.new()
	_particles.amount = 8
	_particles.lifetime = 4.5
	_particles.position = Vector2(360.0, 640.0)
	var mat := ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mat.emission_box_extents = Vector3(360.0, 640.0, 0.0)
	mat.direction = Vector3(0, -1, 0)
	mat.spread = 35.0
	mat.initial_velocity_min = 12.0
	mat.initial_velocity_max = 32.0
	mat.gravity = Vector3.ZERO
	mat.scale_min = 2.0
	mat.scale_max = 4.5
	mat.color = Color(1.0, 0.85, 0.4, 0.25)
	_particles.process_material = mat
	add_child(_particles)


func _draw() -> void:
	if size.x <= 1.0 or size.y <= 1.0: return
	var top_col: Color = _palette.get("bg_top", _palette["bg"])
	var bot_col: Color = _palette.get("bg_bot", _palette["bg"])
	if _phase2_rage:
		top_col = top_col.lerp(Color(0.32, 0.05, 0.08), 0.45)
	# Layer 1: Vertical gradient bands
	var bands: int = 8
	var bh: float = size.y / float(bands)
	for i in range(bands):
		var c: Color = top_col.lerp(bot_col, float(i) / float(bands - 1))
		draw_rect(Rect2(0.0, float(i) * bh, size.x, bh + 1.0), c, true)

	# Biome-specific geometric pattern
	var pat_col: Color = _palette.get("accent", Color.WHITE)
	pat_col.a = 0.045 + float(_depth) * 0.02
	_draw_pattern(str(_palette.get("pattern", "bricks")), pat_col)

	# Layer 2: Depth 2 (Boss floor / T10) vignette
	if _depth >= 2 or _phase2_rage:
		var vig_col: Color = Color(0.88, 0.14, 0.18, 0.16) if _phase2_rage else Color(0.0, 0.0, 0.0, 0.28)
		draw_rect(Rect2(0.0, 0.0, size.x, 48.0), vig_col, true)
		draw_rect(Rect2(0.0, size.y - 48.0, size.x, 48.0), vig_col, true)
		draw_rect(Rect2(0.0, 0.0, 32.0, size.y), vig_col, true)
		draw_rect(Rect2(size.x - 32.0, 0.0, 32.0, size.y), vig_col, true)

	# Layer 3: Scenario trim border
	if _scenario == "BLITZ":
		draw_rect(Rect2(Vector2.ZERO, size).grow(-4.0), Color(0.98, 0.56, 0.14, 0.72), false, 6.0)
	elif _scenario == "CURSED":
		draw_rect(Rect2(Vector2.ZERO, size).grow(-4.0), Color(0.92, 0.22, 0.42, 0.72), false, 6.0)
	elif _scenario == "BOUNTY":
		draw_rect(Rect2(Vector2.ZERO, size).grow(-4.0), Color(0.98, 0.84, 0.22, 0.65), false, 5.0)


func _draw_pattern(pat: String, col: Color) -> void:
	var step: float = 96.0
	match pat:
		"bricks":
			for y in range(0, int(size.y), int(step * 0.5)):
				draw_line(Vector2(0, y), Vector2(size.x, y), col, 1.5)
		"hexagons", "spores":
			for y in range(48, int(size.y), int(step)):
				for x in range(48, int(size.x), int(step)):
					draw_arc(Vector2(x, y), 24.0, 0.0, TAU, 6 if pat == "hexagons" else 16, col, 1.6)
		"grate", "lattice":
			for i in range(-int(size.y), int(size.x + size.y), int(step)):
				draw_line(Vector2(i, 0), Vector2(i - size.y * 0.5, size.y), col, 1.4)
		"triangles":
			for y in range(0, int(size.y), int(step)):
				for x in range(0, int(size.x), int(step)):
					draw_line(Vector2(x, y + step), Vector2(x + step * 0.5, y), col, 1.4)
					draw_line(Vector2(x + step * 0.5, y), Vector2(x + step, y + step), col, 1.4)
		_:
			var c := size * 0.5
			for r in [140.0, 260.0, 380.0]:
				draw_arc(c, r, 0.0, TAU, 32, col, 2.0)
