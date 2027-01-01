class_name GameScreen
extends Control

## Thin portrait UI binder connecting GameController, Themes, Haptics, FX, Tutorial, and Popups.

const MENU_SCENE_PATH: String = "res://scenes/main-menu.tscn"

@onready var bg_rect: ColorRect = $Background; @onready var ambient_backdrop: AmbientBackdrop = %AmbientBackdrop
@onready var endless_backdrop: EndlessBackdrop = %EndlessBackdrop; @onready var settings_popup: SettingsPopup = %SettingsPopup
@onready var hud_view: HudView = %TopHud; @onready var endless_hud_view: EndlessHudView = %EndlessTopHud
@onready var board_view: BoardView = %BoardView; @onready var cutting_board: CuttingBoardView = %CuttingBoardView
@onready var consumable_slot_0: Button = %ConsumableSlot0; @onready var consumable_slot_1: Button = %ConsumableSlot1
@onready var sacrifice_button: Button = %SacrificeButton; @onready var undo_cut_button: Button = %UndoCutButton
@onready var forfeit_cut_button: Button = %ForfeitCutButton; @onready var drag_controller: DragDropController = %DragDropController
@onready var fx_controller: FxController = %FxController; @onready var tutorial_overlay: TutorialOverlay = %TutorialOverlay
@onready var relic_draft_popup: RelicDraftPopup = %RelicDraftPopup; @onready var intermission_popup: IntermissionPopup = %IntermissionPopup
@onready var result_popup: ResultPopup = %ResultPopup; @onready var boss_info_popup: BossInfoPopup = %BossInfoPopup; @onready var sfx: ProceduralSfx = %ProceduralSfx

var controller := GameController.new()
var _endless_bridge: EndlessScreenBridge = null
var _is_endless: bool = false
var haptics := HapticsManager.new(true)
var _last_floor_themed: int = -1; var _last_floor_intro_shown: int = -1
var _last_turn_seen: int = 1


func _ready() -> void:
	_is_endless = (GameMode.current_mode == GameMode.Mode.ENDLESS)
	var fresh: bool = GameMode.start_fresh_requested
	GameMode.start_fresh_requested = false
	drag_controller.board_view = board_view
	var settings: Dictionary = controller.save_manager.load_settings()
	sfx.set_muted(bool(settings["muted"])); haptics.set_enabled(bool(settings["haptics_enabled"]))
	hud_view.set_muted(sfx.is_muted()); endless_hud_view.set_muted(sfx.is_muted())
	result_popup.play_again_requested.connect(_on_restart_requested); result_popup.overdrive_requested.connect(_on_overdrive_requested)
	tutorial_overlay.tutorial_finished.connect(_on_tutorial_finished)

	if _is_endless:
		var ml: Control = $MainLayout; ml.offset_left = 0.0; ml.offset_top = 8.0; ml.offset_right = 0.0; ml.offset_bottom = 0.0
		undo_cut_button.offset_left = -98.0; undo_cut_button.offset_right = -20.0; undo_cut_button.offset_top = 34.0; undo_cut_button.offset_bottom = 80.0
		hud_view.visible = false; hud_view.set_player_hud_visible(false); endless_hud_view.visible = true; sacrifice_button.visible = false
		endless_hud_view.size_flags_vertical = Control.SIZE_FILL; endless_hud_view.custom_minimum_size = Vector2(0, 198)
		board_view.size_flags_stretch_ratio = 0.64; cutting_board.size_flags_stretch_ratio = 0.36
		ambient_backdrop.visible = false; endless_backdrop.visible = true
		endless_hud_view.mute_toggled.connect(_on_mute_toggled); endless_hud_view.restart_requested.connect(_on_restart_requested)
		endless_hud_view.menu_requested.connect(_on_menu_requested); endless_hud_view.settings_requested.connect(func() -> void: settings_popup.open_settings(controller.save_manager, true))
		settings_popup.sfx_toggled.connect(_on_mute_toggled); settings_popup.haptics_toggled.connect(func(on: bool) -> void: haptics.set_enabled(on))
		settings_popup.endless_skin_changed.connect(func(sid: String) -> void: _endless_bridge.apply_skin(sid)); settings_popup.restart_requested.connect(_on_restart_requested)
		_endless_bridge = EndlessScreenBridge.new()
		_endless_bridge.bind(endless_hud_view, board_view, cutting_board, drag_controller, fx_controller, result_popup, sfx, haptics, controller.save_manager, undo_cut_button, forfeit_cut_button, endless_backdrop)
		_endless_bridge.start(fresh); return
	endless_backdrop.visible = false; ambient_backdrop.visible = true
	drag_controller.relic_manager = controller.relic_manager
	hud_view.mute_toggled.connect(_on_mute_toggled); hud_view.restart_requested.connect(_on_restart_requested); hud_view.menu_requested.connect(_on_menu_requested); hud_view.boss_info_requested.connect(_on_boss_info_requested)
	relic_draft_popup.relic_selected.connect(_on_relic_selected); intermission_popup.choice_selected.connect(_on_intermission_choice)
	cutting_board.cut_completed.connect(_on_cut_completed); cutting_board.piece_drag_started.connect(_on_piece_drag_started); cutting_board.piece_discard_requested.connect(_on_piece_discard_requested)
	drag_controller.piece_dropped.connect(_on_piece_dropped); drag_controller.drag_cancelled.connect(_on_drag_cancelled)
	sacrifice_button.pressed.connect(_on_sacrifice_button_pressed); undo_cut_button.pressed.connect(_on_undo_cut_pressed); forfeit_cut_button.pressed.connect(_on_forfeit_cut_pressed)
	consumable_slot_0.pressed.connect(func() -> void: _on_consumable_pressed(0)); consumable_slot_1.pressed.connect(func() -> void: _on_consumable_pressed(1))
	controller.state_changed.connect(_sync_all_views); controller.damage_dealt.connect(_on_damage_dealt)
	controller.boss_attacked.connect(_on_boss_attacked); controller.boss_slammed.connect(_on_boss_slammed)
	controller.relic_draft_ready.connect(_on_relic_draft_ready); controller.intermission_ready.connect(_on_intermission_ready)
	controller.piece_discarded.connect(_on_piece_discarded); controller.match_ended.connect(_on_match_ended)
	if fresh or not controller.try_resume_run(): controller.start_new_run()
	elif controller.phase == GameController.Phase.RELIC_DRAFT:
		relic_draft_popup.show_draft(controller.pending_draft_options, controller.floor_index + 1, RelicDraftPopup.DRAFT_COOLDOWN_SEC, controller.relic_manager.relic_levels, controller.get_next_floor_preview())
	elif controller.phase == GameController.Phase.INTERMISSION:
		intermission_popup.show_intermission(controller.floor_index + 1, controller.get_next_floor_preview(), controller.pending_forge_option, IntermissionPopup.COOLDOWN_SEC, controller.pending_intermission_type, controller.bounty_completed, controller.player_hp)
	_last_turn_seen = controller.turn_count; tutorial_overlay.start_if_needed(bool(settings["tutorial_completed"]))


func _sync_all_views() -> void:
	drag_controller.relic_manager = controller.relic_manager
	board_view.set_board_state(controller.board_state)
	board_view.terrain_grid = controller.terrain_grid
	hud_view.update_state(controller)
	_apply_floor_theme(controller.floor_index)
	_sync_cutting_board()
	_update_action_buttons()
	if controller.turn_count > _last_turn_seen:
		_last_turn_seen = controller.turn_count
		tutorial_overlay.on_turn_done()
	if not _is_endless and controller.phase == GameController.Phase.READY and controller.floor_turns_elapsed == 0 and controller.floor_index != _last_floor_intro_shown:
		_last_floor_intro_shown = controller.floor_index
		if not tutorial_overlay.visible: boss_info_popup.show_boss_info(controller, true)


func _apply_floor_theme(f_idx: int) -> void:
	var entry: Dictionary = TowerFlowHelper.get_current_floor_entry(controller)
	var depth: int = int(entry.get("depth", 0))
	var pal: Dictionary = ThemePalette.get_biome_palette(controller.boss.biome_id, depth)
	ambient_backdrop.apply_state(pal, depth, controller.current_scenario, controller.boss.boss_phase >= 2 and f_idx >= 9)
	if f_idx == _last_floor_themed: return
	_last_floor_themed = f_idx
	if bg_rect != null: create_tween().tween_property(bg_rect, "color", pal["bg"], 0.35)
	hud_view.apply_palette(pal); board_view.apply_palette(pal); cutting_board.apply_palette(pal)


func _sync_cutting_board() -> void:
	cutting_board.set_constraints(controller.active_constraints)
	if controller.phase == GameController.Phase.READY:
		cutting_board.set_discard_mode(false)
		if cutting_board.mode != CuttingBoardView.Mode.WHOLE or cutting_board.root_piece != controller.root_piece:
			cutting_board.set_root_piece(controller.root_piece)
	elif controller.phase in [GameController.Phase.SLASHED, GameController.Phase.PIECE_1_PLACED]:
		cutting_board.root_piece = controller.root_piece
		cutting_board.piece_a = controller.piece_a; cutting_board.piece_b = controller.piece_b
		cutting_board.placed_a = controller.placed_a; cutting_board.placed_b = controller.placed_b
		cutting_board.mode = CuttingBoardView.Mode.SPLIT
		cutting_board.set_soft_stuck(controller.soft_stuck); cutting_board.queue_redraw()


func _update_action_buttons() -> void:
	var btns: Array[Button] = [consumable_slot_0, consumable_slot_1]
	for i in range(2):
		var cid: String = controller.consumables.get_slot_item(i) if not _is_endless else ""
		btns[i].visible = not cid.is_empty()
		if not cid.is_empty():
			var info: Dictionary = RelicDatabase.get_consumable(cid)
			btns[i].text = str(info.get("icon", "?")); btns[i].tooltip_text = "%s: %s" % [str(info.get("name", "")), str(info.get("desc", ""))]
	var can_sac: bool = controller.relic_manager.can_use_sacrifice() and controller.phase in [GameController.Phase.SLASHED, GameController.Phase.PIECE_1_PLACED]
	sacrifice_button.visible = can_sac; sacrifice_button.disabled = not can_sac
	var can_undo: bool = controller.can_undo_cut()
	undo_cut_button.visible = can_undo; undo_cut_button.text = "↩ %d" % controller.undo_charges
	undo_cut_button.modulate = Color(1.0, 0.85, 0.30) if (controller.soft_stuck or controller.bad_cut_pending) else Color.WHITE
	forfeit_cut_button.visible = controller.phase == GameController.Phase.SLASHED and controller.bad_cut_pending
	forfeit_cut_button.text = "Chịu phạt"
	cutting_board.set_can_drag_whole(controller.phase == GameController.Phase.READY and not controller.active_constraints.forbid_uncut)


func _on_cut_completed(pa: BlockPiece, pb: BlockPiece, ctx: Dictionary) -> void:
	sfx.play_slash_snap(); haptics.vibrate_slash()
	var c := cutting_board.global_position + cutting_board.size * 0.5
	fx_controller.spawn_slash_glow(c - Vector2(120, 0), c + Vector2(120, 0), ThemePalette.get_palette(controller.floor_index)["spark"])
	controller.apply_cut(pa, pb, ctx); tutorial_overlay.on_cut_done()
	if controller.phase == GameController.Phase.SLASHED:
		hud_view.set_status("Kẹt cả 2 mảnh! Dùng Undo / đồ cứu hoặc Chịu phạt." if controller.bad_cut_pending else ("Cảnh báo: Không đặt đủ 2 mảnh!" if controller.soft_stuck else "Thả cả 2 mảnh lên bàn 8x8"))
func _on_undo_cut_pressed() -> void:
	if controller.undo_cut(): sfx.play_slash_snap(); hud_view.set_status("Đã hủy cắt (còn %d lượt Undo)" % controller.undo_charges)
func _on_forfeit_cut_pressed() -> void: controller.forfeit_bad_cut()
func _on_sacrifice_button_pressed() -> void:
	if controller.relic_manager.can_use_sacrifice(): cutting_board.set_discard_mode(not cutting_board.discard_mode)
func _on_piece_discard_requested(slot_id: int) -> void:
	if controller.discard_piece(slot_id): sfx.play_slash_snap(); haptics.vibrate_slash()
func _on_piece_discarded(_slot_id: int) -> void:
	cutting_board.set_discard_mode(false); hud_view.set_status("Đã hi sinh 1 mảnh (1 lần/tầng)")
func _on_piece_drag_started(slot_id: int, piece: BlockPiece, ptr_global: Vector2, origin_global: Vector2) -> void:
	if drag_controller.is_busy(): cutting_board.set_hidden_slot(-1); return
	if slot_id == 0:
		if controller.phase != GameController.Phase.READY: cutting_board.set_hidden_slot(-1); return
		drag_controller.start_drag(0, piece, ptr_global, origin_global, GridSeamSlasher.make_uncut_context(), controller.combo_streak); return
	if controller.phase not in [GameController.Phase.SLASHED, GameController.Phase.PIECE_1_PLACED]: cutting_board.set_hidden_slot(-1); return
	drag_controller.start_drag(slot_id, piece, ptr_global, origin_global, controller.slash_context, controller.combo_streak)
func _on_drag_cancelled(_slot_id: int) -> void: cutting_board.set_hidden_slot(-1)
func _on_piece_dropped(slot_id: int, _piece: BlockPiece, gx: int, gy: int) -> void:
	if controller.place_piece(slot_id, gx, gy): sfx.play_place_piece(); haptics.vibrate_place()
	cutting_board.set_hidden_slot(-1)

func _on_damage_dealt(dmg: int, bd: Dictionary, rows: Array[int], cols: Array[int]) -> void:
	sfx.play_line_clear(controller.combo_streak); haptics.vibrate_line_clear(rows.size() + cols.size(), controller.combo_streak)
	board_view.flash_cleared_lines(rows, cols); hud_view.play_boss_hit_feedback()
	var pal: Dictionary = ThemePalette.get_palette(controller.floor_index)
	var fp: Vector2 = board_view.get_clear_center_global(rows, cols); var tp: Vector2 = hud_view.get_boss_bar_center_global()
	fx_controller.spawn_line_clear_burst(fp, pal["spark"]); fx_controller.spawn_boss_hit_sparks(tp, pal["accent"]); fx_controller.spawn_floating_damage(fp, tp, dmg, pal["spark"])
	for b_pos in bd.get("bomb_origins", []): sfx.play_bomb_blast(); fx_controller.spawn_bomb_blast(board_view.get_cell_center_global(b_pos))
	if int(bd.get("freeze_delay", 0)) > 0: sfx.play_freeze_chime(); fx_controller.spawn_freeze_burst(tp)
	hud_view.set_status("+%d DMG!" % dmg)
func _on_boss_attacked(dmg: int, garbage_cells: Array[Vector2i], locked_axis: int) -> void:
	sfx.play_boss_hit(); haptics.vibrate_boss_hit(); hud_view.play_player_hit_feedback()
	hud_view.set_status("Boss -%d HP & khóa cắt %s!" % [dmg, "dọc" if locked_axis == CutConstraints.AxisLock.VERTICAL else "ngang"] if locked_axis != CutConstraints.AxisLock.NONE else "Boss -%d HP (+%d đá rác)!" % [dmg, garbage_cells.size()])
func _on_boss_slammed(dmg: int, slam_origin: Vector2i, reason: String) -> void:
	sfx.play_boss_hit(); haptics.vibrate_boss_hit(); hud_view.play_player_hit_feedback()
	board_view.flash_3x3_slam(slam_origin); fx_controller.spawn_slam_dust(board_view.get_cell_center_global(slam_origin + Vector2i(1, 1)))
	var tag := "CẮT KẸT CẢ 2 MẢNH" if reason == "bad_cut" else ("KẸT MẢNH 2" if reason == "mid_turn" else "TRUE DEADLOCK")
	hud_view.set_status("%s! Boss đập bàn -%d HP" % [tag, dmg])
func _on_relic_draft_ready(options: Array[String], floor_cleared: int) -> void:
	sfx.play_victory(); relic_draft_popup.show_draft(options, floor_cleared, RelicDraftPopup.DRAFT_COOLDOWN_SEC, controller.relic_manager.relic_levels, controller.get_next_floor_preview())
func _on_intermission_ready(floor_cleared: int, next_preview: Dictionary, forge_option: String) -> void:
	sfx.play_victory(); intermission_popup.show_intermission(floor_cleared, next_preview, forge_option, IntermissionPopup.COOLDOWN_SEC, controller.pending_intermission_type, controller.bounty_completed, controller.player_hp)
func _on_consumable_pressed(slot_idx: int) -> void:
	var res: Dictionary = controller.use_consumable(slot_idx)
	if bool(res["used"]): sfx.play_slash_snap(); haptics.vibrate_slash()
	if not str(res["msg"]).is_empty(): hud_view.set_status(str(res["msg"]))
func _on_intermission_choice(choice: String) -> void: controller.choose_intermission_door(choice)
func _on_overdrive_requested() -> void: controller.enter_overdrive()
func _on_relic_selected(relic_id: String) -> void:
	if controller.select_draft_relic(relic_id): hud_view.set_status("Tầng %d/%d — %s" % [controller.floor_index + 1, BossDatabase.FLOOR_COUNT, controller.boss.boss_name])
func _on_match_ended(victory: bool, stats: Dictionary) -> void:
	if victory: sfx.play_victory()
	else: sfx.play_defeat()
	result_popup.show_result(victory, stats, ResultPopup.DEFAULT_COOLDOWN_SEC)
func _on_tutorial_finished() -> void: controller.save_manager.save_tutorial_completed(true)
func _on_mute_toggled(muted: bool) -> void: sfx.set_muted(muted); controller.save_manager.save_muted(muted)
func _on_menu_requested() -> void: if is_inside_tree(): get_tree().change_scene_to_file(MENU_SCENE_PATH)
func _on_boss_info_requested() -> void: boss_info_popup.show_boss_info(controller, false)
func _on_restart_requested() -> void:
	if _is_endless and _endless_bridge != null: _endless_bridge.restart(); return
	boss_info_popup.hide_popup(); relic_draft_popup.hide_popup(); intermission_popup.hide_popup(); result_popup.hide_popup()
	_last_floor_themed = -1; _last_floor_intro_shown = -1; _last_turn_seen = 1; controller.start_new_run(); hud_view.set_status("Vuốt cắt khối thành 2 mảnh")
