extends SceneTree

## Headless verification suite for Block Slash v0.4a (6 Biomes, 22 Bosses, TerrainGrid, 3-Layer UI).

var _passed: int = 0
var _failed: int = 0


func _init() -> void: _run_all.call_deferred()


func _run_all() -> void:
	_test_run_director_20_seeded_runs()
	_test_all_6_terrain_tiles_and_bounty()
	_test_all_22_boss_svgs_and_new_mechanics()
	await _test_7_themes_x_3_depths_backdrop_headless()
	_benchmark_forbid_straight_and_2_steel()
	print("v0.4a tests finished: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _ok(cond: bool, msg: String) -> void:
	if cond: _passed += 1
	else: _failed += 1; printerr("FAIL: " + msg)
func _eq(a: Variant, b: Variant, msg: String) -> void:
	if a == b: _passed += 1
	else: _failed += 1; printerr("FAIL: %s (expected=%s, actual=%s)" % [msg, str(b), str(a)])
func _rect(w: int, h: int, t: int = CellData.Type.NORMAL) -> BlockPiece:
	var raw: Array[Dictionary] = []
	for y in range(h):
		for x in range(w): raw.append({"x": x, "y": y, "data": CellData.create(t)})
	return BlockPiece.from_cells(raw)


func _test_run_director_20_seeded_runs() -> void:
	var seen_scenarios: Dictionary = {}
	var seen_finals: Dictionary = {}
	for s in range(1, 21):
		var gen: Dictionary = RunDirector.generate_run(s * 137)
		var biomes: Array = gen["selected_biomes"]
		var plan: Array = gen["tower_plan"]
		_eq(biomes.size(), 3, "seed %d picks 3 Biomes" % s)
		_eq(plan.size(), 10, "seed %d builds 10 floors" % s)
		var b_set := {}; var boss_set := {}
		for b in biomes: b_set[str(b)] = true
		_eq(b_set.size(), 3, "seed %d has 3 unique Biomes" % s)
		for entry in plan:
			boss_set[str(entry["boss_id"])] = true
			seen_scenarios[str(entry["scenario"])] = true
		_eq(boss_set.size(), 10, "seed %d has 10 unique Bosses" % s)
		seen_finals[str(plan[9]["boss_id"])] = true
	_ok(seen_scenarios.size() >= 3, "multiple Floor Scenarios appear across 20 runs")
	_ok(seen_finals.size() >= 2, "multiple Final Bosses appear across 20 runs")
	var rng := RandomNumberGenerator.new(); rng.seed = 99
	var od11: Dictionary = RunDirector.generate_overdrive_floor(10, rng, "obsidian_overlord")
	_ok(int(od11["hp_override"]) > BossDatabase.FLOOR_HP[9], "T11 Overdrive scales HP above T10")
	_eq((od11["affixes"] as Array).size(), 2, "T11 Overdrive attaches 2 Affixes")


func _test_all_6_terrain_tiles_and_bounty() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 55
	var bs := BoardState.new(); var tg := TerrainGrid.new()

	# 1. CRACKED_STONE breaks 1 random GARBAGE
	bs.clear_all(); tg.clear(); tg.set_tile(0, 0, TerrainGrid.Tile.CRACKED_STONE); bs.set_cell(5, 5, CellData.garbage())
	var r1: Dictionary = tg.on_lines_cleared(bs, 1 << 0, rng)
	_eq(int(r1["garbage_broken"]), 1, "CRACKED_STONE breaks 1 GARBAGE")
	_ok(bs.get_cell(5, 5).is_empty(), "GARBAGE cell actually cleared")

	# 2. FROST_TILE gives +4 Shield on place and -10% DMG on clear
	tg.clear(); tg.set_tile(0, 0, TerrainGrid.Tile.FROST_TILE)
	_eq(int(tg.on_piece_placed(_rect(1, 1), 0, 0)["shield_gain"]), 4, "FROST_TILE grants +4 Shield on place")
	_ok(absf(float(tg.on_lines_cleared(bs, 1 << 0, rng)["dmg_mult"]) - 0.90) < 0.001, "FROST_TILE applies 0.90x DMG")

	# 3. FORGE_TILE adds +25 DMG
	tg.clear(); tg.set_tile(1, 0, TerrainGrid.Tile.FORGE_TILE)
	_eq(int(tg.on_lines_cleared(bs, 1 << 1, rng)["flat_dmg"]), 25, "FORGE_TILE grants +25 flat DMG")

	# 4. SPORE_TILE grants +15 DMG on clear and sprouts after 2 empty turns
	bs.clear_all(); tg.clear(); tg.set_tile(2, 0, TerrainGrid.Tile.SPORE_TILE)
	_eq(int(tg.on_lines_cleared(bs, 1 << 2, rng)["flat_dmg"]), 15, "SPORE_TILE grants +15 flat DMG")
	tg.on_turn_end(bs, false, rng); _ok(bs.get_cell(2, 0).is_empty(), "SPORE_TILE age 1 not sprouted yet")
	tg.on_turn_end(bs, false, rng); _ok(not bs.get_cell(2, 0).is_empty(), "SPORE_TILE sprouts NORMAL after 2 turns")

	# 5. QUICKSAND slides row 6 cell into empty row 7 on non-clear turn
	bs.clear_all(); tg.clear(); tg.set_tile(3, 7, TerrainGrid.Tile.QUICKSAND); bs.set_cell(3, 6, CellData.sword())
	tg.on_turn_end(bs, false, rng)
	_ok(bs.get_cell(3, 6).is_empty() and bs.get_cell(3, 7).type == CellData.Type.SWORD, "QUICKSAND slides cell down")

	# 6. VOID_PORTAL expands clear mask to partner portal
	bs.clear_all(); tg.clear(); var ia: int = Bitboard64.bit_index(0, 0); var ib: int = Bitboard64.bit_index(7, 7)
	tg.portal_pair = [ia, ib]; tg.tiles[ia] = TerrainGrid.Tile.VOID_PORTAL; tg.tiles[ib] = TerrainGrid.Tile.VOID_PORTAL
	bs.set_cell(0, 0, CellData.normal()); bs.set_cell(7, 7, CellData.normal())
	_ok((tg.expand_clear_mask(bs, 1 << ia) & (1 << ib)) != 0, "VOID_PORTAL expands to linked portal")

	# 7. GOLD_CHEST (BOUNTY)
	tg.setup_for_floor("stone_cavern", "BOUNTY", bs, rng)
	_eq(tg.chests_remaining, 2, "BOUNTY spawns 2 GOLD_CHEST tiles")
	var chest_mask: int = 0
	for i in range(64):
		if tg.tiles[i] == TerrainGrid.Tile.GOLD_CHEST: chest_mask |= (1 << i)
	_ok(bool(tg.on_lines_cleared(bs, chest_mask, rng)["bounty_completed"]), "clearing both chests completes BOUNTY")


func _test_all_22_boss_svgs_and_new_mechanics() -> void:
	var ids: Array[String] = BossDatabase.get_all_boss_ids()
	_eq(ids.size(), 22, "Bosses JSON contains exactly 22 Bosses")
	for bid in ids:
		var cfg: Dictionary = BossDatabase.get_boss_config(bid)
		_ok(load(str(cfg["svg_path"])) is Texture2D, "SVG loads: " + str(cfg["svg_path"]))

	var rng := RandomNumberGenerator.new(); rng.seed = 77; var bs := BoardState.new()
	# Quake Titan converts 2 NORMAL to GARBAGE
	bs.set_cell(0, 0, CellData.normal()); bs.set_cell(1, 0, CellData.normal()); bs.set_cell(2, 0, CellData.normal())
	var b_qt := BossController.new(BossDatabase.get_boss_config("quake_titan"))
	_eq(BossMechanicsHelper.on_boss_attack_board(b_qt, bs, rng), 2, "Quake Titan converts 2 NORMAL -> GARBAGE")
	# Glacier Hag frostbites 1 cell to 0 DMG
	var p_gh := _rect(2, 2); var b_gh := BossController.new(BossDatabase.get_boss_config("glacier_hag"))
	BossMechanicsHelper.apply_spawn_debuff(b_gh, p_gh, rng)
	var fb_cnt: int = 0
	for e in p_gh.cells:
		if (e["data"] as CellData).is_frostbitten: fb_cnt += 1; _eq((e["data"] as CellData).get_base_dmg(), 0, "frostbitten cell deals 0 DMG")
	_eq(fb_cnt, 1, "Glacier Hag frostbites 1 cell")
	# Spore Hydra spawns 1 garbage if turn_dmg < 80
	var b_sh := BossController.new(BossDatabase.get_boss_config("spore_hydra"))
	_eq(BossMechanicsHelper.on_turn_end_damage_check(b_sh, bs, 50, rng).size(), 1, "Spore Hydra retaliates on <80 DMG")
	_eq(BossMechanicsHelper.on_turn_end_damage_check(b_sh, bs, 100, rng).size(), 0, "Spore Hydra skips on >=80 DMG")
	# Blight Leech drains 50% player shield
	var b_bl := BossController.new(BossDatabase.get_boss_config("blight_leech"))
	_eq(BossMechanicsHelper.on_before_boss_attack_player(b_bl, 20), 10, "Blight Leech drains 50% shield")
	# Sand Wraith hides intent on first turn of cycle
	var b_sw := BossController.new(BossDatabase.get_boss_config("sand_wraith"))
	_ok(b_sw.get_intent_text().contains("???"), "Sand Wraith hides DMG on turn 1 of cycle")
	# Dune Colossus 50% DMG while Sand Armor active
	var b_dc := BossController.new(BossDatabase.get_boss_config("dune_colossus"))
	_eq(BossMechanicsHelper.modify_player_damage(b_dc, 1, 100), 50, "Dune Colossus halves DMG while shielded")
	# Mirage Sphinx x1.5 on matching cut shape
	var b_ms := BossController.new(BossDatabase.get_boss_config("mirage_sphinx"))
	_eq(BossMechanicsHelper.modify_player_damage(b_ms, 1, 100, {"was_uncut": false, "was_straight_cut": false}), 150, "Mirage Sphinx rewards L-cut x1.5")
	# Null Sentinel sets null_double flag
	var b_ns := BossController.new(BossDatabase.get_boss_config("null_sentinel")); b_ns.turns_left = 1
	_ok(bool(b_ns.tick_turn()["null_double"]), "Null Sentinel emits null_double")
	# Chrono Lich P2 heals on miss
	var b_cl := BossController.new(BossDatabase.get_boss_config("chrono_lich")); b_cl.hp = 1000; b_cl.boss_phase = 2
	_eq(BossMechanicsHelper.on_turn_end_no_clear(b_cl, 9), 80, "Chrono Lich P2 heals +80 HP on miss")
	# Apex Amalgam copies mechanic from visited biomes
	var b_aa := BossController.new(BossDatabase.get_boss_config("apex_amalgam"))
	b_aa.visited_biomes = ["frost_cavern"]; b_aa.turns_left = 1; b_aa.tick_turn(bs, rng)
	_eq(b_aa.copied_mechanic, "lock_axis", "Apex Amalgam copies Frost Cavern lock_axis mechanic")


func _test_7_themes_x_3_depths_backdrop_headless() -> void:
	var amb := AmbientBackdrop.new(); amb.size = Vector2(720, 1280)
	root.add_child(amb); await process_frame
	var all_biomes: Array[String] = BossDatabase.get_all_biome_ids(false)
	_eq(all_biomes.size(), 7, "7 theme palettes loaded (6 Biomes + Obsidian Spire)")
	for bid in all_biomes:
		for d in range(3):
			var pal: Dictionary = ThemePalette.get_biome_palette(bid, d)
			amb.apply_state(pal, d, "BLITZ" if d == 0 else "STANDARD", d == 2 and bid == "obsidian_spire")
	_ok(amb.is_headless_safe(), "AmbientBackdrop runs headless-safe across 7x3 states")
	root.remove_child(amb); amb.free()


func _benchmark_forbid_straight_and_2_steel() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 808
	var bs := BoardState.new(); bs.init_random(rng, 28, 32)
	var b := BossController.new(BossDatabase.get_boss_config("void_weaver")); b.affixes.append("iron_plating")
	var rm := RelicManager.new(); var t0: int = Time.get_ticks_usec()
	for _i in range(10):
		var out: Dictionary = RunSpawner.pick_piece_with_constraints(bs, b, rm, rng, true, 0, 1.0, true)
		_ok(bool((out["constraints"] as CutConstraints).forbid_straight), "forbid_straight active")
	print("Benchmark v0.4a (forbid_straight + steel, avg/spawn): %.3f ms" % (float(Time.get_ticks_usec() - t0) / 10000.0))
