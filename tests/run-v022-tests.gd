extends SceneTree

## Headless verification suite for Block Slash v0.2.2 (Special Cells & Sustain).

const TMP_SAVE := "user://test_v022_autosave.json"
const TMP_SETTINGS := "user://test_v022_settings.json"

var _passed: int = 0
var _failed: int = 0


func _init() -> void: _run_all.call_deferred()
func _run_all() -> void:
	_test_bomb_3x3_garbage_and_no_duplicates()
	_test_bomb_chain_explosion_no_infinite_loop()
	_test_freeze_delay_cap_and_persistence()
	_test_sustain_initial_board_heal_and_floor_heal()
	_test_adaptive_heal_low_hp()
	_test_vampire_fang_relic()
	await _test_board_preview_badge_and_headless_fx()
	_cleanup_temp_files()
	print("v0.2.2 tests finished: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
func _assert_true(cond: bool, msg: String) -> void:
	if cond: _passed += 1
	else: _failed += 1; printerr("FAIL: " + msg)
func _assert_eq(actual: Variant, expected: Variant, msg: String) -> void:
	if actual == expected: _passed += 1
	else: _failed += 1; printerr("FAIL: %s (expected=%s, actual=%s)" % [msg, str(expected), str(actual)])
func _make_rect(w: int, h: int, fill_type: int = CellData.Type.NORMAL) -> BlockPiece:
	var raw: Array[Dictionary] = []
	for y in range(h):
		for x in range(w): raw.append({"x": x, "y": y, "data": CellData.create(fill_type)})
	return BlockPiece.from_cells(raw)
func _make_gc(seed_val: int = 300) -> GameController:
	var sm := SaveManager.new(TMP_SAVE, TMP_SETTINGS); sm.clear_save()
	var gc := GameController.new(sm); gc.start_new_run(seed_val); return gc


func _test_bomb_3x3_garbage_and_no_duplicates() -> void:
	var gc := _make_gc(301)
	gc.start_new_run(301, BossDatabase.get_boss_config("stone_golem"))
	gc.board_state.clear_all()
	for x in range(1, 8):
		gc.board_state.set_cell(x, 0, CellData.normal())
	# Put GARBAGE and SHIELD inside 3x3 blast around (0, 0) (not in row 0).
	gc.board_state.set_cell(1, 1, CellData.garbage())
	gc.board_state.set_cell(0, 1, CellData.shield())
	# Distant normal cell outside 3x3 should remain intact.
	gc.board_state.set_cell(7, 7, CellData.normal())

	var dmg_info := {"dmg": 0}
	gc.damage_dealt.connect(func(d: int, _bd: Dictionary, _r: Array[int], _c: Array[int]) -> void: dmg_info["dmg"] = d)
	gc.begin_turn(_make_rect(1, 1, CellData.Type.BOMB))
	gc.place_piece(0, 0, 0)

	_assert_true(gc.board_state.get_cell(1, 1).is_empty(), "BOMB 3x3 destroys GARBAGE")
	_assert_true(gc.board_state.get_cell(0, 1).is_empty(), "BOMB 3x3 clears SHIELD cell")
	_assert_true(not gc.board_state.get_cell(7, 7).is_empty(), "distant cell unaffected by BOMB")
	_assert_eq(gc.player_shield, 8, "SHIELD in blast triggered exactly once")
	# Row 0 (8 cells: 1 BOMB=10 + 7 NORMAL=35) + blast (GARBAGE=0, SHIELD=5) => 10 cells, base=50, line_bonus=10 => 60 * 1.5 uncut = 90
	_assert_eq(int(dmg_info["dmg"]), 90, "BOMB cleared cells counted exactly once for damage")


func _test_bomb_chain_explosion_no_infinite_loop() -> void:
	var bs := BoardState.new()
	bs.clear_all()
	for x in range(1, 8):
		bs.set_cell(x, 0, CellData.normal())
	# Chain: placed BOMB at (0,0) -> hits BOMB at (1,1) -> hits BOMB at (2,2) -> destroys GARBAGE at (3,3)
	bs.set_cell(1, 1, CellData.bomb())
	bs.set_cell(2, 2, CellData.bomb())
	bs.set_cell(3, 3, CellData.garbage())
	var res: Dictionary = bs.place_piece(_make_rect(1, 1, CellData.Type.BOMB), 0, 0)
	_assert_eq((res["bomb_origins"] as Array).size(), 3, "all 3 chained bombs exploded exactly once")
	_assert_true(bs.get_cell(3, 3).is_empty(), "chain blast destroys GARBAGE at (3,3)")
	_assert_eq((res["cleared_cells"] as Array).size(), 11, "8 row cells + 2 chain bombs + 1 garbage = 11 unique cells")


func _test_freeze_delay_cap_and_persistence() -> void:
	var gc := _make_gc(302)
	gc.start_new_run(302, BossDatabase.get_boss_config("stone_golem"))
	gc.board_state.clear_all()
	for x in range(3, 8):
		gc.board_state.set_cell(x, 0, CellData.normal())
	var start_turns: int = gc.boss.turns_left
	gc.begin_turn(_make_rect(3, 1, CellData.Type.FREEZE))
	gc.place_piece(0, 0, 0)
	# +2 cap applied before end-of-turn tick (-1) => start_turns + 2 - 1
	_assert_eq(gc.boss.turns_left, start_turns + 1, "3 FREEZE cells capped at +2 delay before tick")

	# BossController save/load preserves turns_left > attack_interval
	gc.boss.turns_left = 5
	var b_copy := BossController.new()
	b_copy.deserialize(gc.boss.serialize())
	_assert_eq(b_copy.turns_left, 5, "BossController deserialize preserves extended turns_left > attack_interval")


func _test_sustain_initial_board_heal_and_floor_heal() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	var bs := BoardState.new()
	bs.init_random(rng, 22, 29)
	var heals: int = 0; var shields: int = 0
	for c in bs.cells:
		if c.is_heal(): heals += 1
		elif c.is_shield(): shields += 1
	_assert_eq(heals, 1, "initial board has exactly 1 HEAL cell")
	_assert_eq(shields, 1, "initial board has exactly 1 SHIELD cell")

	var gc := _make_gc(303)
	gc.start_new_run(303, BossDatabase.get_boss_config("stone_golem"))
	gc.board_state.clear_all()
	for x in range(1, 8): gc.board_state.set_cell(x, 0, CellData.normal())
	gc.player_hp = 50
	gc.begin_turn(_make_rect(1, 1, CellData.Type.HEAL))
	gc.place_piece(0, 0, 0)
	_assert_eq(gc.player_hp, 58, "HEAL cell restores +8 HP")

	# Default +15 HP heal on defeating Floor 0 Boss (STANDARD scenario)
	gc.current_scenario = "STANDARD"
	gc.board_state.clear_all()
	for x in range(1, 8): gc.board_state.set_cell(x, 0, CellData.normal())
	gc.boss.boss_shield = 0; gc.boss.hp = 10; gc.player_hp = 60
	gc.begin_turn(_make_rect(1, 1))
	gc.place_piece(0, 0, 0)
	_assert_eq(gc.player_hp, 75, "defeating Floor 0 Boss restores default +15 HP")

	# Floor 1 clear also heals +15 HP and stacks with campfire Lv.1 (+20 HP = +35 HP)
	gc.tower_plan[1]["scenario"] = "STANDARD"
	gc.choose_intermission_door("loot")
	gc.select_draft_relic(gc.pending_draft_options[0])
	gc.relic_manager.relic_levels["campfire"] = 1
	if not gc.relic_manager.owned_ids.has("campfire"): gc.relic_manager.owned_ids.append("campfire")
	gc.board_state.clear_all()
	for x in range(1, 8): gc.board_state.set_cell(x, 0, CellData.normal())
	gc.boss.boss_shield = 0; gc.boss.hp = 10; gc.player_hp = 40
	gc.begin_turn(_make_rect(1, 1))
	gc.place_piece(0, 0, 0)
	_assert_eq(gc.player_hp, 75, "Floor 1 clear heals +15 base + +20 campfire = +35 HP")


func _test_adaptive_heal_low_hp() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 505
	var rolls: int = 400
	var heal_pieces: int = 0
	var support_pieces: int = 0
	for i in range(rolls):
		var p: BlockPiece = BlockTemplates.roll_random_piece(rng, {}, 0.45)
		var has_h := false; var has_s := false
		for e in p.cells:
			var t: int = (e["data"] as CellData).type
			if t == CellData.Type.HEAL: has_h = true; has_s = true
			elif t in [CellData.Type.SHIELD, CellData.Type.BOMB, CellData.Type.FREEZE]: has_s = true
		if has_h: heal_pieces += 1
		if has_s: support_pieces += 1
	_assert_eq(support_pieces, rolls, "100% of pieces at HP<=50% have >=1 support cell")
	_assert_true(heal_pieces >= 120, "adaptive HEAL rate boosted meaningfully at HP<=50%% (got %d/%d)" % [heal_pieces, rolls])


func _test_vampire_fang_relic() -> void:
	_assert_true(RelicDatabase.get_all_ids().size() >= 15 and RelicDatabase.is_valid_id("vampire_fang"), "RelicDatabase contains vampire_fang (15+ relics)")
	var rm := RelicManager.new()
	rm.add_relic("vampire_fang")
	_assert_eq(rm.get_vampire_heal([CellData.normal()], 100), 0, "vampire_fang gives 0 without SWORD")
	_assert_eq(rm.get_vampire_heal([CellData.sword()], 20), 4, "vampire_fang enforces min +4 HP")
	_assert_eq(rm.get_vampire_heal([CellData.sword()], 100), 10, "vampire_fang heals 10% (100 -> +10 HP)")
	_assert_eq(rm.get_vampire_heal([CellData.sword()], 300), 15, "vampire_fang enforces max +15 HP cap")


func _test_board_preview_badge_and_headless_fx() -> void:
	var bv := BoardView.new(); bv.size = Vector2(560, 560)
	var fx := FxController.new(); var sfx := ProceduralSfx.new()
	root.add_child(bv); root.add_child(fx); root.add_child(sfx); await process_frame
	var bs := BoardState.new(); bs.clear_all()
	for x in range(1, 8): bs.set_cell(x, 0, CellData.normal())
	bs.set_cell(0, 1, CellData.heal())
	bs.set_cell(1, 1, CellData.shield())
	bs.set_cell(1, 0, CellData.freeze())
	bv.set_board_state(bs)
	bv.update_hover_preview(_make_rect(1, 1, CellData.Type.BOMB), 0, 0, 0, GridSeamSlasher.make_uncut_context())
	var badge: String = bv.get_preview_badge()
	_assert_true(badge.contains("DMG"), "badge shows DMG (%s)" % badge)
	_assert_true(badge.contains("+8♥"), "badge includes HEAL from BOMB 3x3 blast (%s)" % badge)
	_assert_true(badge.contains("+8🛡"), "badge includes SHIELD from BOMB 3x3 blast (%s)" % badge)
	_assert_true(badge.contains("+1⏳"), "badge includes FREEZE delay (%s)" % badge)
	fx.spawn_bomb_blast(Vector2(100, 100)); fx.spawn_freeze_burst(Vector2(100, 100))
	sfx.play_bomb_blast(); sfx.play_freeze_chime()
	_assert_true(fx.is_headless_safe() and sfx.is_headless_safe(), "new FX and SFX are headless-safe")
	root.remove_child(bv); bv.free(); root.remove_child(fx); fx.free(); root.remove_child(sfx); sfx.free()


func _cleanup_temp_files() -> void:
	for p in [TMP_SAVE, TMP_SETTINGS]:
		if FileAccess.file_exists(p): DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
