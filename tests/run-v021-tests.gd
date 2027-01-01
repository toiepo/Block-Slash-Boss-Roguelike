extends SceneTree

## Headless verification suite for Block Slash v0.2.1 (Visual Polish).

const TMP_SAVE := "user://test_v021_autosave.json"
const TMP_SETTINGS := "user://test_v021_settings.json"

var _passed: int = 0
var _failed: int = 0


func _init() -> void:
	_run_all.call_deferred()


func _run_all() -> void:
	_test_boss_svg_avatars()
	_test_theme_cutting_board_sync()
	await _test_hud_colored_bars_and_shield()
	await _test_main_menu_hierarchy_and_subtitle()
	_cleanup_temp_files()
	print("v0.2.1 tests finished: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _assert_true(cond: bool, msg: String) -> void:
	if cond: _passed += 1
	else: _failed += 1; printerr("FAIL: " + msg)


func _assert_eq(actual: Variant, expected: Variant, msg: String) -> void:
	if actual == expected: _passed += 1
	else: _failed += 1; printerr("FAIL: %s (expected=%s, actual=%s)" % [msg, str(expected), str(actual)])


func _test_boss_svg_avatars() -> void:
	for path in [
		"res://assets/boss-stone-golem.svg",
		"res://assets/boss-frost-warden.svg",
		"res://assets/boss-ironclad.svg",
	]:
		var tex: Resource = load(path)
		_assert_true(tex is Texture2D, "Boss SVG loads as Texture2D: " + path)


func _test_theme_cutting_board_sync() -> void:
	var cb := CuttingBoardView.new()
	root.add_child(cb)
	var bgs: Array[Color] = []
	for f in range(3):
		var pal: Dictionary = ThemePalette.get_palette(f)
		cb.apply_palette(pal)
		_assert_true(pal.has("cut_bg") and pal.has("seam_border_dot"), "Floor %d palette has cutting keys" % f)
		_assert_eq(cb.palette["cut_bg"], pal["cut_bg"], "CuttingBoardView synced floor %d cut_bg" % f)
		bgs.append(pal["cut_bg"])
	_assert_true(bgs[0] != bgs[1] and bgs[1] != bgs[2], "All 3 cutting board bg colors distinct")
	root.remove_child(cb)
	cb.free()


func _test_hud_colored_bars_and_shield() -> void:
	var packed: PackedScene = load("res://scenes/game-screen.tscn")
	var gs: GameScreen = packed.instantiate()
	gs.controller.save_manager = SaveManager.new(TMP_SAVE, TMP_SETTINGS)
	root.add_child(gs)
	await process_frame
	gs.controller.boss.boss_shield = 0
	gs.hud_view.update_state(gs.controller)
	var phud: Control = gs.find_child("PlayerHud", true, false) as Control
	var ml: Control = gs.find_child("MainLayout", true, false) as Control
	_assert_true(phud != null and ml != null and phud.get_parent() == ml and phud.get_index() > gs.cutting_board.get_index(), "PlayerHud positioned below CuttingBoardView")

	var boss_fill := gs.hud_view.boss_hp_bar.get_theme_stylebox("fill") as StyleBoxFlat
	var player_fill := gs.hud_view.player_hp_bar.get_theme_stylebox("fill") as StyleBoxFlat
	var shield_fill := gs.hud_view.shield_bar.get_theme_stylebox("fill") as StyleBoxFlat
	_assert_true(boss_fill != null and player_fill != null and shield_fill != null, "All HP/Shield StyleBoxFlat fills non-null")
	_assert_eq(boss_fill.bg_color, ThemePalette.COLOR_BOSS_HP, "Boss HP bar colored red-orange")
	_assert_eq(shield_fill.bg_color, ThemePalette.COLOR_SHIELD, "Shield bar colored sky blue")

	# Player HP color transitions: >50% green, <=50% amber, <=25% red
	gs.controller.player_hp = 80; gs.controller.player_shield = 0
	gs.hud_view.update_state(gs.controller)
	_assert_eq((gs.hud_view.player_hp_bar.get_theme_stylebox("fill") as StyleBoxFlat).bg_color, ThemePalette.COLOR_HP_HIGH, "HP 80% is green")
	_assert_true(not gs.hud_view.shield_bar.visible, "Shield bar hidden at 0 shield")

	gs.controller.player_hp = 45; gs.controller.player_shield = 12
	gs.hud_view.update_state(gs.controller)
	_assert_eq((gs.hud_view.player_hp_bar.get_theme_stylebox("fill") as StyleBoxFlat).bg_color, ThemePalette.COLOR_HP_MID, "HP 45% is amber")
	_assert_true(gs.hud_view.shield_bar.visible, "Shield bar visible when shield > 0")
	_assert_true(gs.hud_view.shield_badge_label.text.contains("+12"), "Shield badge displays +12")

	gs.controller.player_hp = 20
	gs.hud_view.update_state(gs.controller)
	_assert_eq((gs.hud_view.player_hp_bar.get_theme_stylebox("fill") as StyleBoxFlat).bg_color, ThemePalette.COLOR_HP_LOW, "HP 20% is red")

	gs.controller.save_manager.clear_save()
	root.remove_child(gs)
	gs.free()


func _test_main_menu_hierarchy_and_subtitle() -> void:
	var sm := SaveManager.new(TMP_SAVE, TMP_SETTINGS)
	sm.clear_save()
	var packed: PackedScene = load("res://scenes/main-menu.tscn")
	var mm: MainMenu = packed.instantiate()
	mm.save_manager = sm
	root.add_child(mm)
	await process_frame

	_assert_eq(mm.subtitle_label.text, "Chẻ khối • Xếp lưới • Hạ gục Boss", "Vietnamese subtitle applied")
	_assert_eq(mm.get_primary_button_name(), "new_run", "New Run is primary CTA without save")
	var new_sb := mm.new_run_button.get_theme_stylebox("normal") as StyleBoxFlat
	_assert_eq(new_sb.bg_color, MainMenu.COLOR_PRIMARY_BG, "New Run styled with amber primary fill")

	var gc := GameController.new(sm)
	gc.start_new_run(9)
	mm.refresh_ui()
	_assert_eq(mm.get_primary_button_name(), "continue", "Continue becomes primary CTA when save exists")
	var cont_sb := mm.continue_button.get_theme_stylebox("normal") as StyleBoxFlat
	var sec_sb := mm.new_run_button.get_theme_stylebox("normal") as StyleBoxFlat
	_assert_eq(cont_sb.bg_color, MainMenu.COLOR_PRIMARY_BG, "Continue styled with amber primary fill")
	_assert_eq(sec_sb.bg_color, MainMenu.COLOR_SECONDARY_BG, "New Run demoted to secondary fill")

	root.remove_child(mm)
	mm.free()


func _cleanup_temp_files() -> void:
	for p in [TMP_SAVE, TMP_SETTINGS]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
