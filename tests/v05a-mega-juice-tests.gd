class_name V05aMegaJuiceTests
extends RefCounted

## Headless verification for v0.5a-mega-juice: PlacementFx, ComboStageOverlay, TileBurstFx, Fever Border, Color-Sync.


static func run(t: SceneTree) -> void:
	_test_score_label_combo_avoidance(t)
	_test_bomb_zone_and_place_sfx(t)
	_test_option1_gesture_separation(t)
	await _test_mega_juice_across_skins(t)


static func _test_score_label_combo_avoidance(t: SceneTree) -> void:
	var c := Vector2(360, 560)
	var same_pt: Vector2 = EndlessFxHelper.compute_score_label_pos(Vector2(360, 550), c, true)
	t._ok(absf(same_pt.y - c.y) >= 95.0, "Score +PTS pushed away >=95px above active COMBO center")
	var below_pt: Vector2 = EndlessFxHelper.compute_score_label_pos(Vector2(360, 590), c, true)
	t._ok(absf(below_pt.y - c.y) >= 95.0, "Score +PTS pushed away >=95px below active COMBO center")
	var far_pt: Vector2 = EndlessFxHelper.compute_score_label_pos(Vector2(360, 720), c, true)
	t._eq(far_pt, Vector2(360, 720), "Score +PTS unchanged when already >=95px from COMBO")
	var idle_pt: Vector2 = EndlessFxHelper.compute_score_label_pos(Vector2(360, 550), c, false)
	t._eq(idle_pt, Vector2(360, 550), "Score +PTS unchanged when COMBO inactive")


static func _test_bomb_zone_and_place_sfx(t: SceneTree) -> void:
	var origins: Array[Vector2i] = [Vector2i(3, 3)]
	t._ok(BoardFxPainter.is_in_bomb_zone(2, 2, origins), "Top-left corner is inside 3x3 bomb zone")
	t._ok(BoardFxPainter.is_in_bomb_zone(4, 4, origins), "Bottom-right corner is inside 3x3 bomb zone")
	t._ok(not BoardFxPainter.is_in_bomb_zone(1, 3, origins), "Distance 2 cell is outside 3x3 bomb zone")
	var sfx := ProceduralSfx.new()
	t.root.add_child(sfx)
	sfx.play_place_piece(false)
	sfx.play_place_piece(true)
	sfx.free()
	t._ok(true, "ProceduralSfx.play_place_piece(false/true) safe in headless")


static func _test_option1_gesture_separation(t: SceneTree) -> void:
	var cb := CuttingBoardView.new()
	cb.size = Vector2(720, 360); cb.set_root_piece(t._rect(3, 3)); cb.set_can_drag_whole(true)
	t.root.add_child(cb)
	var orig: Vector2 = cb._whole_origin; var cpx: float = cb._whole_cell_px
	var dragged := {"slot": -1}
	cb.piece_drag_started.connect(func(sid: int, _p: BlockPiece, _pg: Vector2, _og: Vector2) -> void: dragged["slot"] = sid)
	# 1. Press 2px inside outer cell edge -> must drag whole (slot 0), never activate slash
	var p_in := InputEventMouseButton.new()
	p_in.button_index = MOUSE_BUTTON_LEFT; p_in.pressed = true; p_in.position = orig + Vector2(2.0, cpx * 1.5)
	cb._gui_input(p_in)
	t._eq(int(dragged["slot"]), 0, "Option 1: press 2px inside cell drags whole (slot 0)")
	t._ok(not cb._slash_input.active, "Option 1: press inside cell does not start slash")
	cb.set_hidden_slot(-1)
	# 2. Press outside edge and release with short slip (< 0.75 * cell_px) -> cancelled, stays WHOLE
	var p_out := InputEventMouseButton.new()
	p_out.button_index = MOUSE_BUTTON_LEFT; p_out.pressed = true; p_out.position = orig + Vector2(cpx, -18.0)
	cb._gui_input(p_out)
	t._ok(cb._slash_input.active, "Option 1: press outside edge starts slash")
	var rel_short := InputEventMouseButton.new()
	rel_short.button_index = MOUSE_BUTTON_LEFT; rel_short.pressed = false; rel_short.position = orig + Vector2(cpx, -10.0)
	cb._gui_input(rel_short)
	t._eq(cb.mode, CuttingBoardView.Mode.WHOLE, "Option 1: short outside tap cancels without cutting")
	# 3. Press outside top edge and swipe cleanly through to bottom edge -> splits into Mode.SPLIT
	cb._gui_input(p_out)
	for step_y in [0.0, 1.0, 2.0, 3.0]:
		var mv := InputEventMouseMotion.new(); mv.position = orig + Vector2(cpx, step_y * cpx)
		cb._gui_input(mv)
	var rel_full := InputEventMouseButton.new()
	rel_full.button_index = MOUSE_BUTTON_LEFT; rel_full.pressed = false; rel_full.position = orig + Vector2(cpx, 3.0 * cpx)
	cb._gui_input(rel_full)
	t._eq(cb.mode, CuttingBoardView.Mode.SPLIT, "Option 1: outside-to-outside swipe splits piece")
	cb.free()


static func _test_mega_juice_across_skins(t: SceneTree) -> void:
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
	var gr: Rect2 = bv.get_grid_rect()
	var grid_g := Rect2(bv.global_position + gr.position, gr.size)
	var stage: ComboStageOverlay = fx.get_combo_stage()
	var base_children: int = fx.get_child_count()

	# Rapid ComboStageOverlay escalation: x2 -> x3 -> x10 (alternating tilt, clean interrupt)
	var r1: Dictionary = fx.show_combo_stage(grid_g, 1, 1, "chunky_toy")
	t._ok(not bool(r1["active"]), "ComboStage stays inactive for x1 single clear")
	var r2: Dictionary = fx.show_combo_stage(grid_g, 2, 1, "chunky_toy")
	var r3: Dictionary = fx.show_combo_stage(grid_g, 3, 2, "cyber_neon")
	var r10: Dictionary = fx.show_combo_stage(grid_g, 10, 4, "dark_fantasy")
	t._ok(bool(r2["active"]) and bool(r3["active"]) and bool(r10["active"]), "ComboStage activates at x2, x3, x10")
	t._ok(is_equal_approx(float(r2["tilt_deg"]), -float(r3["tilt_deg"])), "ComboStage alternates tilt sign (-6 / +6)")
	t._ok(is_equal_approx(float(r3["tilt_deg"]), -float(r10["tilt_deg"])), "ComboStage alternates tilt sign on x10")
	t._eq(str(r10["praise"]), "UNSTOPPABLE!", "x10 praise tier matches")
	t._eq(ComboStageOverlay.resolve_praise(7, 1), "AWESOME!", "x7 praise tier is AWESOME!")
	t._eq(ComboStageOverlay.resolve_praise(3, 1), "GREAT!", "x3 praise tier is GREAT!")
	t._eq(ComboStageOverlay.resolve_praise(2, 1), "GREAT!", "x2 praise tier is GREAT!")
	t._ok(stage.is_stage_active(), "ComboStage active flag true after x10")

	# Placement FX, TileBurstFx, Fever Border, Color-Sync Preview + Bomb 3x3 warning across all 3 skins
	var piece: BlockPiece = t._rect(2, 2)
	var cleared: Array[CellData] = [CellData.normal(), CellData.double_mult(), CellData.bomb()]
	var rows: Array[int] = [3]
	var cols: Array[int] = [3]
	bv.board_state.clear_all()
	for x in range(7):
		bv.board_state.set_cell(x, 3, CellData.bomb() if x == 2 else CellData.normal())
	bv.board_state.set_cell(2, 4, CellData.bomb())

	for sid in EndlessSkinConfig.SKIN_IDS:
		bv.set_endless_skin(sid)
		fx.play_placement_fx(bv, piece, 1, 1, false, true, sid)
		fx.play_placement_fx(bv, piece, 1, 1, true, false, sid)
		bv.play_place_bounce(piece, 1, 1, false)
		bv.play_place_bounce(piece, 1, 1, true)
		TileBurstFx.play_wave_clear(fx, bv, Vector2i(3, 3), (1 << 24) | (1 << 25) | (1 << 26), cleared, rows, cols, sid)
		TileBurstFx.play_all_clear_fireworks(fx, grid_g, sid)
		fx.play_bomb_explosion(bv, [Vector2i(2, 3), Vector2i(2, 4)], sid, gs.sfx, gs.haptics)
		ehud.pop_score_label(1.24)
		for combo_v in [0, 3, 5, 8]:
			bv.set_endless_combo(combo_v)
		t._ok(bv.update_hover_preview(t._rect(1, 1), 7, 3, 3, {"was_uncut": true}), "%s color-sync preview valid" % sid)
		t._eq(bv._preview_bomb_origins.size(), 2, "%s preview captures chained bomb warnings" % sid)

	t._eq(fx.get_child_count(), base_children, "No mega-juice FX nodes leaked in headless mode")
	gs.free()
