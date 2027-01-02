class_name V05aJuiceTests
extends RefCounted

## Headless verification for v0.5a-juice: scoring FX, combo tiers/callouts, SFX pitch cap, bomb chain origins.


static func run(t: SceneTree) -> void:
	_test_sfx_pitch_and_headless_audio(t)
	_test_callout_and_combo_tiers(t)
	_test_bomb_chain_and_combo_reset_signals(t)
	await _test_all_juice_fx_across_skins(t)


static func _test_sfx_pitch_and_headless_audio(t: SceneTree) -> void:
	var prev: float = 0.0
	for combo in [1, 2, 5, 8, 12, 20]:
		var p: float = ProceduralSfx.compute_endless_clear_pitch(combo)
		t._ok(p >= prev, "SFX pitch monotonic at combo %d" % combo)
		t._ok(p <= 1.65 + 0.0001, "SFX pitch capped <= 1.65 at combo %d" % combo)
		prev = p
	t._eq(is_equal_approx(ProceduralSfx.compute_endless_clear_pitch(1), 1.0), true, "Combo 1 pitch is 1.0")
	t._eq(is_equal_approx(ProceduralSfx.compute_endless_clear_pitch(30), 1.65), true, "Combo 30 pitch capped at 1.65")
	var sfx := ProceduralSfx.new()
	t.root.add_child(sfx)
	t._ok(sfx.is_headless_safe(), "ProceduralSfx headless-safe")
	sfx.play_endless_line_clear(5)
	sfx.play_combo_reset()
	sfx.play_bomb_explosion(0)
	sfx.play_bomb_explosion(1)
	sfx.free()
	var hap := HapticsManager.new(true)
	hap.vibrate_bomb()
	t._ok(true, "HapticsManager.vibrate_bomb safe in headless")


static func _test_callout_and_combo_tiers(t: SceneTree) -> void:
	t._eq(EndlessFxHelper.get_callout_text(1, 1), "", "No callout for 1 line combo 1")
	t._eq(EndlessFxHelper.get_callout_text(2, 1), "GREAT!", "2 lines -> GREAT!")
	t._eq(EndlessFxHelper.get_callout_text(1, 3), "GREAT!", "combo 3 -> GREAT!")
	t._eq(EndlessFxHelper.get_callout_text(1, 5), "GREAT!", "combo 5 -> GREAT!")
	t._eq(EndlessFxHelper.get_callout_text(3, 1), "AWESOME!", "3 lines -> AWESOME!")
	t._eq(EndlessFxHelper.get_callout_text(1, 6), "AWESOME!", "combo 6 -> AWESOME!")
	t._eq(EndlessFxHelper.get_callout_text(1, 9), "AWESOME!", "combo 9 -> AWESOME!")
	t._eq(EndlessFxHelper.get_callout_text(4, 1), "UNSTOPPABLE!", "4 lines -> UNSTOPPABLE!")
	t._eq(EndlessFxHelper.get_callout_text(1, 10), "UNSTOPPABLE!", "combo 10 -> UNSTOPPABLE!")
	for sid in EndlessSkinConfig.SKIN_IDS:
		var t2: Dictionary = EndlessFxHelper.get_combo_tier_style(2, sid)
		var t5: Dictionary = EndlessFxHelper.get_combo_tier_style(5, sid)
		var t10: Dictionary = EndlessFxHelper.get_combo_tier_style(10, sid)
		t._ok(not bool(t2["pulse"]) and not bool(t2["sparks"]), "%s combo x2-4 no pulse/sparks" % sid)
		t._ok(bool(t5["pulse"]) and not bool(t5["sparks"]), "%s combo x5-9 pulses" % sid)
		t._ok(bool(t10["pulse"]) and bool(t10["sparks"]), "%s combo x10+ pulses + sparks" % sid)
		var bp: Dictionary = BombFxHelper.get_bomb_palette(sid)
		t._ok(bp.has("core") and bp.has("mid") and bp.has("outer") and bp.has("ring"), "Bomb palette complete for %s" % sid)


static func _test_bomb_chain_and_combo_reset_signals(t: SceneTree) -> void:
	var ec := EndlessController.new(t._sm())
	ec.start_new_run(42)
	ec.board_state.clear_all()
	# Fill row 0 except x=7; put Bomb #1 at (2,0) and Bomb #2 at (2,1) (adjacent 3x3 chain)
	for x in range(7):
		ec.board_state.set_cell(x, 0, CellData.bomb() if x == 2 else CellData.normal())
	ec.board_state.set_cell(2, 1, CellData.bomb())
	ec.board_state.set_cell(3, 1, CellData.normal())
	var captured: Dictionary = {"fired": false, "bd": {}, "rows": [], "cols": []}
	ec.points_scored.connect(func(_pts: int, bd: Dictionary, rows: Array[int], cols: Array[int]) -> void:
		captured["fired"] = true
		captured["bd"] = bd
		captured["rows"] = rows
		captured["cols"] = cols
	)
	ec.begin_turn(t._rect(1, 1))
	t._ok(ec.place_piece(0, 7, 0), "Placing 1x1 completes row 0 with 2-bomb chain")
	t._ok(bool(captured["fired"]), "points_scored emitted on bomb row clear")
	var bd: Dictionary = captured["bd"]
	var origins: Array = bd.get("bomb_origins", [])
	t._eq(origins.size(), 2, "Chain bomb_origins contains both bombs")
	if origins.size() == 2:
		t._eq(origins[0], Vector2i(2, 0), "First bomb in chain is (2,0)")
		t._eq(origins[1], Vector2i(2, 1), "Second bomb in chain is (2,1)")
	t._ok(int(bd.get("clear_mask", 0)) != 0, "bd includes non-zero clear_mask")
	t._ok((bd.get("cleared_cells", []) as Array).size() >= 10, "bd includes cleared_cells with blasted cells")
	t._ok(bool(bd.get("was_uncut", false)), "bd includes was_uncut=true for slot 0")
	t._eq(int(bd.get("combo_streak", 0)), 1, "bd includes combo_streak=1")

	# Verify combo_reset emits when combo drops from >= 4 to 0
	var reset_cap: Dictionary = {"prev": -1}
	ec.combo_reset.connect(func(prev_c: int) -> void: reset_cap["prev"] = prev_c)
	ec.board_state.clear_all()
	ec.combo_streak = 4
	ec.turn_had_clear = false
	ec.begin_turn(t._rect(1, 1))
	t._ok(ec.place_piece(0, 0, 0), "Placing non-clearing 1x1 ends turn")
	t._eq(ec.combo_streak, 0, "combo_streak resets to 0")
	t._eq(int(reset_cap["prev"]), 4, "combo_reset emits previous_combo=4")


static func _test_all_juice_fx_across_skins(t: SceneTree) -> void:
	var packed: PackedScene = load("res://scenes/game-screen.tscn")
	var gs: GameScreen = packed.instantiate()
	gs.controller.save_manager = t._sm()
	GameMode.current_mode = GameMode.Mode.ENDLESS
	GameMode.start_fresh_requested = true
	t.root.add_child(gs)
	await t.process_frame

	var fx: FxController = gs.fx_controller
	var bv: BoardView = gs.board_view
	var ehud: EndlessHudView = gs.endless_hud_view
	var sfx: ProceduralSfx = gs.sfx
	var hap: HapticsManager = gs.haptics
	var base_children: int = fx.get_child_count()
	var gr: Rect2 = bv.get_grid_rect()
	var grid_g := Rect2(bv.global_position + gr.position, gr.size)
	var rows: Array[int] = [2]
	var cols: Array[int] = [3]
	var cleared: Array[CellData] = [CellData.normal(), CellData.double_mult(), CellData.bomb()]
	var bd: Dictionary = {
		"clear_mask": (1 << 16) | (1 << 17) | (1 << 18),
		"cleared_cells": cleared,
		"is_all_clear": true,
		"was_uncut": true,
		"equal_sizes": false,
	}
	for sid in EndlessSkinConfig.SKIN_IDS:
		fx.play_endless_clear_fx(bv, ehud, 6400, bd, rows, cols, sid)
		t._eq(fx.play_combo_callout(grid_g, 2, 3, sid), "GREAT!", "Callout matches on %s" % sid)
		fx.play_all_clear_fx(grid_g, sid)
		fx.play_bomb_explosion(bv, [Vector2i(2, 2)], sid, sfx, hap)
		fx.play_bomb_explosion(bv, [Vector2i(2, 2), Vector2i(2, 3)], sid, sfx, hap)
		EndlessFxHelper.spawn_combo_sparks(fx, ehud.get_combo_center_global(), sid)
		bv.play_board_shake(8.5, 0.22)
		ehud.pop_score_label()
		# Combo tier progression across HUD
		var ec: EndlessController = gs._endless_bridge.controller
		for c_val in [0, 1, 2, 5, 10]:
			ec.combo_streak = c_val
			ehud.update_state(ec)
			t._eq(ehud._combo_pill.visible, c_val >= 2, "%s HUD combo visibility at %d" % [sid, c_val])
	t._eq(fx.get_child_count(), base_children, "No FX child nodes leaked in headless mode")
	gs.free()
