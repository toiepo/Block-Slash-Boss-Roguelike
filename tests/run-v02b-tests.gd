extends SceneTree

## Headless verification suite for Block Slash v0.2b: MainMenu, Tutorial, Themes, FX, Haptics, and Ironclad benchmark.

const TMP_SAVE := "user://test_v02b_autosave.json"
const TMP_SETTINGS := "user://test_v02b_settings.json"

var _passed: int = 0
var _failed: int = 0


func _init() -> void:
	_run_all.call_deferred()


func _run_all() -> void:
	await _test_main_menu_and_settings()
	await _test_tutorial_overlay()
	_test_theme_palettes()
	await _test_fx_and_haptics_headless()
	_benchmark_ironclad_spawner()
	_cleanup_temp_files()
	print("v0.2b tests finished: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _assert_true(cond: bool, msg: String) -> void:
	if cond: _passed += 1
	else: _failed += 1; printerr("FAIL: " + msg)


func _assert_eq(actual: Variant, expected: Variant, msg: String) -> void:
	if actual == expected: _passed += 1
	else: _failed += 1; printerr("FAIL: %s (expected=%s, actual=%s)" % [msg, str(expected), str(actual)])


func _test_main_menu_and_settings() -> void:
	var sm := SaveManager.new(TMP_SAVE, TMP_SETTINGS)
	sm.clear_save()
	var packed: PackedScene = load("res://scenes/main-menu.tscn")
	_assert_true(packed != null, "main-menu.tscn loads cleanly")
	var mm: MainMenu = packed.instantiate()
	mm.save_manager = sm
	root.add_child(mm)
	await process_frame

	_assert_true(not mm.continue_button.visible, "Continue hidden when no save exists")
	mm._on_sfx_toggle_pressed()
	_assert_true(sm.load_muted(), "SFX toggle persists muted=true")
	mm._on_haptics_toggle_pressed()
	_assert_true(not sm.load_haptics_enabled(), "Haptics toggle persists enabled=false")

	# Create valid v2 save on Floor 2 (Frost Warden) and refresh menu.
	var gc := GameController.new(sm)
	gc.start_new_run(7)
	gc.floor_index = 1
	gc.boss.setup(BossDatabase.get_floor_config(1))
	gc._save()
	mm.refresh_ui()
	_assert_true(mm.continue_button.visible, "Continue visible when valid v2 save exists")
	_assert_true(mm.continue_button.text.contains("Frost Warden"), "Continue shows saved Boss name")
	_assert_true(mm.continue_button.text.contains("2/10"), "Continue shows saved Floor 2/10")

	root.remove_child(mm)
	mm.free()


func _test_tutorial_overlay() -> void:
	var tut := TutorialOverlay.new()
	root.add_child(tut)
	await process_frame
	var finished_flag := {"done": false}
	tut.tutorial_finished.connect(func() -> void: finished_flag["done"] = true)

	tut.start_if_needed(true)
	_assert_true(not tut.is_active(), "Tutorial stays hidden when already completed")

	tut.start_if_needed(false)
	_assert_eq(tut.current_step, TutorialOverlay.Step.SLASH, "Tutorial starts on Step 1 (SLASH)")
	tut.on_cut_done()
	_assert_eq(tut.current_step, TutorialOverlay.Step.PLACE, "Cut advances to Step 2 (PLACE)")
	tut.on_turn_done()
	_assert_eq(tut.current_step, TutorialOverlay.Step.INTENT, "Turn done advances to Step 3 (INTENT)")
	tut.skip()
	_assert_true(bool(finished_flag["done"]) and not tut.is_active(), "Skip completes tutorial and hides")

	var sm := SaveManager.new(TMP_SAVE, TMP_SETTINGS)
	sm.save_tutorial_completed(true)
	_assert_true(sm.load_tutorial_completed(), "tutorial_completed persists in settings")

	root.remove_child(tut)
	tut.free()


func _test_theme_palettes() -> void:
	var p0: Dictionary = ThemePalette.get_palette(0)
	var p1: Dictionary = ThemePalette.get_palette(1)
	var p2: Dictionary = ThemePalette.get_palette(2)
	_assert_eq(str(p0["name"]), "Stone Cavern", "Floor 0 palette Stone Cavern")
	_assert_eq(str(p1["name"]), "Frost Cavern", "Floor 1 palette Frost Cavern")
	_assert_eq(str(p2["name"]), "Iron Forge", "Floor 2 palette Iron Forge")
	_assert_true(p0["bg"] != p1["bg"] and p1["bg"] != p2["bg"], "All 3 floor backgrounds are distinct")


func _test_fx_and_haptics_headless() -> void:
	var fx := FxController.new()
	root.add_child(fx)
	await process_frame
	_assert_true(fx.is_headless_safe(), "FxController detects headless mode safely")
	fx.spawn_line_clear_burst(Vector2(200, 400), Color.GOLD)
	fx.spawn_boss_hit_sparks(Vector2(200, 120), Color.ORANGE)
	fx.spawn_slam_dust(Vector2(200, 400))
	fx.spawn_slash_glow(Vector2(100, 900), Vector2(400, 900), Color.YELLOW)
	fx.spawn_floating_damage(Vector2(200, 400), Vector2(200, 120), 180)
	root.remove_child(fx)
	fx.free()

	var hap := HapticsManager.new(true)
	hap.vibrate_slash()
	hap.vibrate_place()
	hap.vibrate_line_clear(1, 1)
	hap.vibrate_line_clear(2, 3)
	hap.vibrate_boss_hit()
	hap.set_enabled(false)
	_assert_true(not hap.is_enabled(), "Haptics toggle updates state")


func _benchmark_ironclad_spawner() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 303
	var bs := BoardState.new()
	bs.init_random(rng, 32, 36)
	var boss := BossController.new(BossDatabase.get_floor_config(2))
	var rm := RelicManager.new()
	var t0: int = Time.get_ticks_usec()
	for _i in range(10):
		var out: Dictionary = RunSpawner.pick_piece_with_constraints(bs, boss, rm, rng, true, CutConstraints.AxisLock.NONE)
		_assert_true(out.has("piece") and out.has("constraints"), "Ironclad spawner returns piece + constraints")
	var avg_ms: float = float(Time.get_ticks_usec() - t0) / 10000.0
	print("Benchmark Ironclad RunSpawner (avg per spawn on 34-cell board): %.3f ms" % avg_ms)


func _cleanup_temp_files() -> void:
	for p in [TMP_SAVE, TMP_SETTINGS]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
