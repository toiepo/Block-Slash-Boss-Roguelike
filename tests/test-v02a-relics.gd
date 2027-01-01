class_name TestV02aRelics
extends RefCounted

## Verification suite covering all 14 Relics for Block Slash v0.2a.


static func run_all(assert_true: Callable, assert_eq: Callable, make_gc: Callable, make_rect: Callable) -> void:
	# 1. sharp_blade: cut_adjacent cell adds +6 DMG
	var rm := RelicManager.new()
	rm.add_relic("sharp_blade")
	var adj_cell := CellData.normal(); adj_cell.cut_adjacent = true
	var d_sharp: Dictionary = DamageCalculator.calculate([adj_cell], 1, 1, {}, rm.build_damage_modifiers(1, {}))
	assert_eq.call(int(d_sharp["base_cell_dmg"]), 11, "sharp_blade adds +6 DMG to cut_adjacent cell")

	# 2. perfect_balance: equal_sizes -> +35% DMG
	rm.reset_all(); rm.add_relic("perfect_balance")
	var d_bal: Dictionary = DamageCalculator.calculate([CellData.normal()], 1, 1, {"was_uncut": false, "equal_sizes": true}, rm.build_damage_modifiers(1, {"was_uncut": false, "equal_sizes": true}))
	assert_eq.call(int(d_bal["final_dmg"]), 8, "perfect_balance +35% DMG (6*1.35=8.1 -> 8)")

	# 3. single_slash: straight cut grants +6 Shield at end of turn
	var gc_s: GameController = make_gc.call(101)
	gc_s.board_state.clear_all(); gc_s.relic_manager.add_relic("single_slash")
	gc_s.apply_cut(make_rect.call(1, 1), make_rect.call(1, 1), {"was_uncut": false, "was_straight_cut": true})
	gc_s.place_piece(1, 0, 0); gc_s.place_piece(2, 2, 0)
	assert_eq.call(gc_s.player_shield, 6, "single_slash grants +6 Shield on straight cut")

	# 4. lethal_angle: L-cut -> +25% DMG
	rm.reset_all(); rm.add_relic("lethal_angle")
	var l_ctx := {"was_uncut": false, "was_straight_cut": false}
	var d_l: Dictionary = DamageCalculator.calculate([CellData.normal(), CellData.normal()], 1, 1, l_ctx, rm.build_damage_modifiers(1, l_ctx))
	assert_eq.call(int(d_l["final_dmg"]), 15, "lethal_angle +25% DMG (12*1.25=15)")

	# 5. heavy_strike: uncut multiplier x1.5 -> x2.0
	rm.reset_all(); rm.add_relic("heavy_strike")
	var u_ctx := {"was_uncut": true}
	var d_h: Dictionary = DamageCalculator.calculate([CellData.normal()], 1, 1, u_ctx, rm.build_damage_modifiers(1, u_ctx))
	assert_eq.call(float(d_h["uncut_mult"]), 2.0, "heavy_strike boosts uncut_mult to x2.0")

	# 6. flame_chain: combo step 0.2 -> 0.35
	rm.reset_all(); rm.add_relic("flame_chain")
	var d_f: Dictionary = DamageCalculator.calculate([CellData.normal()], 1, 3, {}, rm.build_damage_modifiers(1, {}))
	assert_true.call(absf(float(d_f["combo_mult"]) - 1.7) < 0.001, "flame_chain combo 3 -> x1.70")

	# 7. armory: SWORD +10 DMG and higher spawn override
	rm.reset_all(); rm.add_relic("armory")
	var d_a: Dictionary = DamageCalculator.calculate([CellData.sword()], 1, 1, {}, rm.build_damage_modifiers(1, {}))
	assert_eq.call(int(d_a["base_cell_dmg"]), 25, "armory boosts SWORD base DMG 15 -> 25")
	assert_true.call(float(rm.get_spawn_rate_overrides()["extra_sword_chance"]) > 0.0, "armory boosts sword spawn rate")

	# 8. stone_breaker: GARBAGE deals 20 DMG
	rm.reset_all(); rm.add_relic("stone_breaker")
	var d_st: Dictionary = DamageCalculator.calculate([CellData.garbage()], 1, 1, {}, rm.build_damage_modifiers(1, {}))
	assert_eq.call(int(d_st["base_cell_dmg"]), 20, "stone_breaker makes GARBAGE deal 20 DMG")

	# 9. multi_line: >=2 lines adds +40 flat DMG
	rm.reset_all(); rm.add_relic("multi_line")
	var d_ml: Dictionary = DamageCalculator.calculate([CellData.normal()], 2, 1, {}, rm.build_damage_modifiers(2, {}))
	assert_eq.call(int(d_ml["final_dmg"]), 6 + 10 + 40, "multi_line adds +40 flat bonus on 2-line clear")

	# 10. thick_armor: +15 floor start shield and SHIELD cell +4 (8 -> 12)
	rm.reset_all(); rm.add_relic("thick_armor")
	assert_eq.call(rm.get_floor_start_shield(), 15, "thick_armor gives +15 start shield")
	assert_eq.call(rm.get_shield_cell_value(), 12, "thick_armor boosts SHIELD cell to +12")

	# 11. campfire: +20 HP on Boss kill (stacks with +15 floor clear heal, capped at 100)
	var gc_c: GameController = make_gc.call(102)
	gc_c.relic_manager.add_relic("campfire"); gc_c.player_hp = 60; gc_c.boss.hp = 10
	gc_c.board_state.clear_all()
	for x in range(1, 8): gc_c.board_state.set_cell(x, 0, CellData.normal())
	gc_c.begin_turn(make_rect.call(1, 1)); gc_c.place_piece(0, 0, 0)
	assert_eq.call(gc_c.player_hp, 95, "campfire heals +20 HP stacked with +15 floor clear heal")

	# 12. slam_resist: 50% slam DMG and keeps floor(combo / 2)
	var gc_sr: GameController = make_gc.call(103)
	gc_sr.boss.slam_dmg = 20
	gc_sr.relic_manager.add_relic("slam_resist"); gc_sr.player_hp = 100; gc_sr.combo_streak = 5
	gc_sr.board_state.clear_all()
	for y in range(8):
		for x in range(8):
			if (x + y) % 2 == 0: gc_sr.board_state.set_cell(x, y, CellData.normal())
	gc_sr.begin_turn(make_rect.call(4, 2))
	assert_eq.call(gc_sr.player_hp, 90, "slam_resist halves 20 DMG slam to 10 DMG")
	assert_eq.call(gc_sr.combo_streak, 2, "slam_resist keeps floor(5/2) == 2 combo")

	# 13. break_cap: MAX_DOUBLE_MULT 16 -> 32 and higher DOUBLE rate
	rm.reset_all(); rm.add_relic("break_cap")
	var five_d: Array[CellData] = [CellData.double_mult(), CellData.double_mult(), CellData.double_mult(), CellData.double_mult(), CellData.double_mult()]
	var d_bc: Dictionary = DamageCalculator.calculate(five_d, 1, 1, {}, rm.build_damage_modifiers(1, {}))
	assert_eq.call(float(d_bc["double_mult"]), 32.0, "break_cap lifts cap from x16 to x32")
	assert_true.call(float(rm.get_spawn_rate_overrides()["double_chance"]) > 0.30, "break_cap increases DOUBLE drop rate")

	# 14. sacrifice_shard: discard 1 piece once per floor
	var gc_sc: GameController = make_gc.call(104)
	gc_sc.relic_manager.add_relic("sacrifice_shard"); gc_sc.board_state.clear_all()
	gc_sc.apply_cut(make_rect.call(1, 1), make_rect.call(1, 1), {"was_uncut": false})
	assert_true.call(gc_sc.discard_piece(1), "sacrifice_shard discards piece 1")
	assert_true.call(gc_sc.placed_a and not gc_sc.placed_b, "piece 1 marked discarded")
	assert_true.call(not gc_sc.discard_piece(2), "sacrifice_shard locked after 1 use on floor")
	gc_sc.relic_manager.reset_floor_flags()
	assert_true.call(gc_sc.relic_manager.can_use_sacrifice(), "sacrifice_shard resets on next floor")
