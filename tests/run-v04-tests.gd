extends SceneTree

## Headless verification suite for Block Slash v0.4.0 (10-floor Tower, 12 Bosses, Affixes, Lv.1-3, Save v3).

const TMP_BOSS := "user://test_v04_boss.json"
const TMP_ENDLESS := "user://test_v04_endless.json"
const TMP_SETTINGS := "user://test_v04_settings.json"
const TMP_STATS := "user://test_v04_stats.json"

var _passed: int = 0
var _failed: int = 0


func _init() -> void: _run_all.call_deferred()


func _run_all() -> void:
	_test_all_12_boss_svgs_and_mechanics()
	_test_tower_generator_and_overdrive()
	_test_relic_stacking_and_intermission_doors()
	_test_save_v3_and_endless_isolation()
	await _test_intermission_popup_and_hud_headless()
	_benchmark_forbid_straight_with_steel()
	_cleanup()
	print("v0.4.0 tests finished: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _ok(cond: bool, msg: String) -> void:
	if cond: _passed += 1
	else: _failed += 1; printerr("FAIL: " + msg)
func _eq(actual: Variant, expected: Variant, msg: String) -> void:
	if actual == expected: _passed += 1
	else: _failed += 1; printerr("FAIL: %s (expected=%s, actual=%s)" % [msg, str(expected), str(actual)])
func _rect(w: int, h: int, t: int = CellData.Type.NORMAL) -> BlockPiece:
	var raw: Array[Dictionary] = []
	for y in range(h):
		for x in range(w): raw.append({"x": x, "y": y, "data": CellData.create(t)})
	return BlockPiece.from_cells(raw)
func _sm() -> SaveManager:
	var sm := SaveManager.new(TMP_BOSS, TMP_SETTINGS, TMP_ENDLESS, TMP_STATS)
	sm.clear_save(); sm.clear_endless_save()
	if FileAccess.file_exists(TMP_STATS): DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP_STATS))
	return sm


func _test_all_12_boss_svgs_and_mechanics() -> void:
	var ids: Array[String] = BossDatabase.get_all_boss_ids()
	_eq(ids.size(), 22, "BossDatabase has 22 distinct Bosses")
	for bid in ids:
		var cfg: Dictionary = BossDatabase.get_boss_config(bid)
		_ok(load(str(cfg["svg_path"])) is Texture2D, "Boss SVG loads: " + str(cfg["svg_path"]))

	var b_emb := BossController.new(BossDatabase.get_boss_config("ember_stalker")); _eq(b_emb.attack_interval, 2, "Ember Stalker interval == 2")
	var bs := BoardState.new(); var rng := RandomNumberGenerator.new(); rng.seed = 42
	for p in bs.spawn_garbage(rng, 2, true): _ok(p.x >= 2 and p.x <= 5 and p.y >= 2 and p.y <= 5, "Rift Crawler spawns garbage in center 4x4")
	var b_cry := BossController.new(BossDatabase.get_boss_config("crystal_golem"))
	_ok(b_cry.boss_shield > 0, "Crystal Golem starts with Boss Shield")
	var sh0: int = b_cry.boss_shield; var hp0: int = b_cry.hp
	b_cry.apply_damage(sh0 - 10); _eq(b_cry.hp, hp0, "Boss Shield absorbs damage before HP"); _eq(b_cry.boss_shield, 10, "Boss Shield reduced cleanly")

	# Void Weaver: forbid_straight blocks straight cuts, allows L-cuts
	var sq := _rect(3, 3)
	var fs_cons := CutConstraints.new(CutConstraints.AxisLock.NONE, [], true, false)
	var s_cut := GridSeamSlasher.evaluate_path(sq, [Vector2i(1, 0), Vector2i(1, 1), Vector2i(1, 2), Vector2i(1, 3)], fs_cons)
	var l_cut := GridSeamSlasher.evaluate_path(sq, [Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, 2), Vector2i(1, 3)], fs_cons)
	_ok(not bool(s_cut["valid"]) and bool(l_cut["valid"]), "forbid_straight blocks straight, allows L-cut")

	# Plague Maw: heals 5% Max HP on no-clear turn
	var b_pm := BossController.new(BossDatabase.get_boss_config("plague_maw")); b_pm.hp = 800
	_eq(BossMechanicsHelper.on_turn_end_no_clear(b_pm, 3), 58, "Plague Maw heals 5% Max HP (58) on miss")

	# Mirror Phantom: 1 line = 50%, 2+ lines = 125%
	var b_mp := BossController.new(BossDatabase.get_boss_config("mirror_phantom"))
	_eq(BossMechanicsHelper.modify_player_damage(b_mp, 1, 100), 50, "Mirror Phantom 1-line = 50%")
	_eq(BossMechanicsHelper.modify_player_damage(b_mp, 2, 100), 125, "Mirror Phantom 2-line = 125%")

	# Magma Core: +3 DMG per GARBAGE on board
	var b_mc := BossController.new(BossDatabase.get_boss_config("magma_core"))
	bs.clear_all(); bs.set_cell(0, 0, CellData.garbage()); bs.set_cell(1, 0, CellData.garbage())
	_eq(BossMechanicsHelper.get_effective_attack_dmg(b_mc, bs), b_mc.attack_dmg + 6, "Magma Core +3 DMG per GARBAGE")

	# Two-phase Final Bosses
	var b_oo := BossController.new(BossDatabase.get_boss_config("obsidian_overlord"))
	b_oo.apply_damage(int(b_oo.max_hp / 2) + 10)
	_eq(b_oo.boss_phase, 2, "Obsidian Overlord enters Phase 2 at <=50% HP")
	var b_aa := BossController.new(BossDatabase.get_boss_config("abyssal_architect"))
	_eq(BossMechanicsHelper.modify_player_damage(b_aa, 1, 100), 75, "Abyssal Architect P1 softens 1-line DMG to 75%")
	var aa_cap: int = BossMechanicsHelper.get_max_boss_shield(b_aa); var aa_sh0: int = b_aa.boss_shield
	b_aa.turns_left = 1; b_aa.tick_turn(); _eq(b_aa.boss_shield, aa_sh0, "Abyssal Architect skips recharge on 1st atk")
	b_aa.turns_left = 1; b_aa.tick_turn(); _eq(b_aa.boss_shield, aa_cap, "Abyssal Architect shield capped on 2nd atk")
	b_aa.turns_left = 1; b_aa.tick_turn(); b_aa.turns_left = 1; b_aa.tick_turn()
	_eq(b_aa.boss_shield, aa_cap, "Abyssal Architect shield never stacks past cap")
	b_aa.apply_damage(b_aa.boss_shield + int(b_aa.max_hp / 2) + 10)
	_eq(b_aa.boss_phase, 2, "Abyssal Architect enters Phase 2"); _eq(b_aa.attack_interval, 2, "P2 interval == 2")
	_eq(BossMechanicsHelper.get_recharge_shield(b_aa), 0, "Abyssal Architect P2 stops recharging shield")
	_ok(BossMechanicsHelper.build_turn_constraints(b_aa, 0, false, []).forbid_uncut, "Abyssal Architect P2 sets forbid_uncut")
	var b_cg_cap := BossController.new(BossDatabase.get_boss_config("crystal_golem"))
	var cg_cap: int = BossMechanicsHelper.get_max_boss_shield(b_cg_cap); var cg_sh0: int = b_cg_cap.boss_shield
	b_cg_cap.turns_left = 1; b_cg_cap.tick_turn(); _eq(b_cg_cap.boss_shield, cg_sh0, "Crystal Golem skips recharge on 1st atk")
	b_cg_cap.turns_left = 1; b_cg_cap.tick_turn(); _ok(b_cg_cap.boss_shield <= cg_cap, "Crystal Golem shield <= cap")


func _test_tower_generator_and_overdrive() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 707
	var plan: Array[Dictionary] = TowerGenerator.generate_tower(rng)
	_eq(plan.size(), 10, "TowerGenerator creates 10 floors")
	var ch1_ids: Dictionary = {}; var ch2_ids: Dictionary = {}
	for i in range(3): ch1_ids[str(plan[i]["boss_id"])] = true
	for i in range(3, 6): ch2_ids[str(plan[i]["boss_id"])] = true
	_eq(ch1_ids.size(), 3, "Chapter 1 has 3 unique Bosses")
	_eq(ch2_ids.size(), 3, "Chapter 2 has 3 unique Bosses")
	_eq((plan[5]["affixes"] as Array).size(), 1, "T6 Boss has 1 Affix")
	_eq((plan[8]["affixes"] as Array).size(), 1, "T9 Boss has 1 Affix")
	var od: Dictionary = TowerGenerator.generate_overdrive_floor(10, rng, str(plan[9]["boss_id"]))
	_eq((od["affixes"] as Array).size(), 2, "T11 Overdrive has 2 distinct Affixes")
	_ok(int(od["hp_override"]) > BossDatabase.FLOOR_HP[9], "T11 HP scales above T10")


func _test_relic_stacking_and_intermission_doors() -> void:
	var rm := RelicManager.new()
	rm.add_relic("sharp_blade"); rm.add_relic("sharp_blade"); rm.add_relic("sharp_blade")
	_eq(rm.get_level("sharp_blade"), 3, "Relic upgrades to Lv.3")
	_ok(not rm.add_relic("sharp_blade"), "Relic capped at Lv.3")
	_eq(int(rm.build_damage_modifiers(1, {})["cut_adjacent_bonus"]), 15, "sharp_blade Lv.3 = +15 DMG")
	rm.apply_forge_upgrade("forge_sword")
	_eq(int(rm.build_damage_modifiers(1, {})["cell_dmg_bonus_map"][CellData.Type.SWORD]), 8, "Forge sword adds +8 SWORD DMG")

	var gc := GameController.new(_sm()); gc.start_new_run(12)
	gc.player_hp = 40; gc.boss.hp = 10; gc.board_state.clear_all()
	for x in range(1, 8): gc.board_state.set_cell(x, 0, CellData.normal())
	gc.begin_turn(_rect(1, 1)); gc.place_piece(0, 0, 0)
	_eq(gc.phase, GameController.Phase.INTERMISSION, "T1 clear opens INTERMISSION")
	_ok(gc.choose_intermission_door("temper"), "Door B Temper advances floor")
	_eq(gc.max_player_hp, 115, "Temper grants +15 Max HP")
	_eq(gc.player_hp, 60, "40 + 5 (floor) + 15 (temper) = 60 HP")


func _test_save_v3_and_endless_isolation() -> void:
	var sm := _sm()
	var ec := EndlessController.new(sm); ec.start_new_run(3); ec.score = 3200; ec._save()
	var gc := GameController.new(sm); gc.start_new_run(14)
	gc.boss.hp = 10; gc.board_state.clear_all()
	for x in range(1, 8): gc.board_state.set_cell(x, 0, CellData.normal())
	gc.begin_turn(_rect(1, 1)); gc.place_piece(0, 0, 0) # saved in INTERMISSION (v3)
	var resumed := GameController.new(sm)
	_ok(resumed.try_resume_run(), "resumes Boss Save v3 mid-INTERMISSION")
	_eq(resumed.phase, GameController.Phase.INTERMISSION, "phase is INTERMISSION")
	# Write old v2 Boss save -> Boss ignores safely, Endless v2 still loads!
	var f := FileAccess.open(TMP_BOSS, FileAccess.WRITE); f.store_string(JSON.stringify({"save_version": 2})); f.flush()
	_ok(not resumed.try_resume_run(), "old v2 Boss save safely ignored")
	var ec2 := EndlessController.new(sm)
	_ok(ec2.try_resume_run() and ec2.score == 3200, "Endless v2 save completely unaffected")

	# Verify Endless bad_cut (both pieces unplaceable) triggers immediate GAME_OVER without Undo
	var bad_r := {"r": ""}
	ec2.game_over_triggered.connect(func(r: String, _s: Dictionary) -> void: bad_r["r"] = r)
	ec2.board_state.clear_all()
	for y in range(8):
		for x in range(8):
			if (x + y) % 2 == 0: ec2.board_state.set_cell(x, y, CellData.normal())
	ec2.phase = EndlessController.Phase.READY
	ec2.undo_charges = 0
	ec2.apply_cut(_rect(2, 2), _rect(2, 2), {"was_uncut": false})
	_eq(str(bad_r["r"]), "bad_cut", "Endless bad_cut triggers instant GAME_OVER")
	_eq(ec2.phase, EndlessController.Phase.GAME_OVER, "Endless phase is GAME_OVER on bad_cut")


func _test_intermission_popup_and_hud_headless() -> void:
	var ip := IntermissionPopup.new(); root.add_child(ip); await process_frame
	ip.show_intermission(1, {"floor_num": 2, "boss_name": "Ember Stalker", "desc": "Attacks every 2 turns", "affix_names": []}, "forge_shield", 0.5)
	_ok(ip.is_locked(), "IntermissionPopup locked during cooldown")
	await create_timer(0.56).timeout
	_ok(not ip.is_locked(), "IntermissionPopup unlocked after cooldown")
	root.remove_child(ip); ip.free()


func _benchmark_forbid_straight_with_steel() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 909
	var bs := BoardState.new(); bs.init_random(rng, 28, 32)
	var boss := BossController.new(BossDatabase.get_boss_config("void_weaver"))
	boss.affixes.append("iron_plating")
	var rm := RelicManager.new()
	var t0: int = Time.get_ticks_usec()
	for _i in range(10):
		var out: Dictionary = RunSpawner.pick_piece_with_constraints(bs, boss, rm, rng, true, 0, 1.0, true)
		_ok(bool((out["constraints"] as CutConstraints).forbid_straight), "forbid_straight preserved on spawn")
	var avg_ms: float = float(Time.get_ticks_usec() - t0) / 10000.0
	print("Benchmark Void Weaver + forbid_straight + steel (avg/spawn): %.3f ms" % avg_ms)


func _cleanup() -> void:
	for p in [TMP_BOSS, TMP_ENDLESS, TMP_SETTINGS, TMP_STATS]:
		if FileAccess.file_exists(p): DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
