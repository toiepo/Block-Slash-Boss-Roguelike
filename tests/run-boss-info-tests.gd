extends SceneTree

## Headless verification for BossInfoPopup (floor-entry briefing, HUD tap/button trigger, map restrictions).

const TMP_BOSS := "user://test_binfo_boss.json"
const TMP_ENDLESS := "user://test_binfo_endless.json"
const TMP_SETTINGS := "user://test_binfo_settings.json"
const TMP_STATS := "user://test_binfo_stats.json"

var _passed: int = 0
var _failed: int = 0


func _init() -> void: _run_all.call_deferred()


func _run_all() -> void:
	var packed: PackedScene = load("res://scenes/game-screen.tscn")
	_ok(packed != null, "game-screen.tscn loads cleanly")
	var gs: GameScreen = packed.instantiate()
	var sm := SaveManager.new(TMP_BOSS, TMP_SETTINGS, TMP_ENDLESS, TMP_STATS)
	sm.save_tutorial_completed(true)
	gs.controller.save_manager = sm
	GameMode.current_mode = GameMode.Mode.BOSS_CHALLENGE
	GameMode.start_fresh_requested = true
	root.add_child(gs)
	await process_frame

	var popup: BossInfoPopup = gs.find_child("BossInfoPopup", true, false) as BossInfoPopup
	var info_btn: Button = gs.find_child("BossInfoButton", true, false) as Button
	_ok(popup != null, "BossInfoPopup exists in scene")
	_ok(info_btn != null, "BossInfoButton exists in scene")

	# Auto-opens on floor entry with intro CTA and Boss details
	_ok(popup.visible, "BossInfoPopup auto-opens on floor 1 entry")
	_eq(popup.get_close_button_text(), "⚔  Fight!", "Floor entry shows start button text")
	var intro_txt: String = popup.get_summary_text()
	_ok(intro_txt.contains(gs.controller.boss.boss_name), "Popup contains Boss name")
	_ok(intro_txt.contains(gs.controller.boss.desc), "Popup contains Boss skill desc")
	popup.hide_popup()
	_ok(not popup.visible, "hide_popup dismisses modal")

	# Trigger via BossInfoButton displays active restrictions, affixes, and biome terrain
	gs.controller.boss.affixes = ["blood_frenzy"]
	gs.controller.boss.biome_id = "iron_forge"
	gs.controller.current_scenario = "BLITZ"
	gs.controller.active_constraints = CutConstraints.new(CutConstraints.AxisLock.VERTICAL, [Vector2i(1, 1)], true, true)
	gs.controller.null_double_turns = 1
	info_btn.pressed.emit()
	_ok(popup.visible, "BossInfoButton opens BossInfoPopup")
	_eq(popup.get_close_button_text(), "Close", "Manual inspect shows close text")
	var detail_txt: String = popup.get_summary_text()
	_ok(detail_txt.contains("Forge Tile"), "Shows biome terrain description")
	_ok(detail_txt.contains("Blitz"), "Shows floor scenario description")
	_ok(detail_txt.contains("Bloodlust"), "Shows active floor affix")
	_ok(detail_txt.contains("Vertical cut locked"), "Shows locked axis restriction")
	_ok(detail_txt.contains("Straight cuts banned"), "Shows forbid_straight restriction")
	_ok(detail_txt.contains("Full Drop (0-cut) is banned"), "Shows forbid_uncut restriction")
	_ok(detail_txt.contains("1 Steel tile"), "Shows steel cell count")
	_ok(detail_txt.contains("DOUBLE"), "Shows null_double restriction")

	# Trigger via clicking Boss avatar frame
	popup.hide_popup()
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT; ev.pressed = true
	gs.hud_view.boss_avatar_frame.gui_input.emit(ev)
	_ok(popup.visible, "Tapping Boss avatar opens BossInfoPopup")

	gs.free()
	for p in [TMP_BOSS, TMP_ENDLESS, TMP_SETTINGS, TMP_STATS]:
		if FileAccess.file_exists(p): DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	print("BossInfo tests finished: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _ok(c: bool, msg: String) -> void:
	if c: _passed += 1
	else: _failed += 1; printerr("FAIL: " + msg)
func _eq(a: Variant, b: Variant, msg: String) -> void:
	if a == b: _passed += 1
	else: _failed += 1; printerr("FAIL: %s (expected=%s, actual=%s)" % [msg, str(b), str(a)])
