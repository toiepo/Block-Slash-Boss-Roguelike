class_name ConsumableManager
extends RefCounted

## Manages up to 2 tactical 1-use consumables tied to the 6 Biomes.

const MAX_SLOTS: int = 2

var slots: Array[String] = []
var combo_shield_active: bool = false


func reset_all() -> void:
	slots.clear()
	combo_shield_active = false


func reset_turn_flags() -> void:
	combo_shield_active = false


func has_room() -> bool:
	return slots.size() < MAX_SLOTS


func add_consumable(item_id: String) -> bool:
	if slots.size() >= MAX_SLOTS or RelicDatabase.get_consumable(item_id).is_empty():
		return false
	slots.append(item_id)
	return true


func get_slot_item(idx: int) -> String:
	return slots[idx] if idx >= 0 and idx < slots.size() else ""


func has_item(item_id: String) -> bool:
	return slots.has(item_id)


func use_slot(idx: int, gc: GameController) -> Dictionary:
	if idx < 0 or idx >= slots.size():
		return {"used": false, "item_id": "", "msg": ""}
	var item_id: String = slots[idx]
	var info: Dictionary = RelicDatabase.get_consumable(item_id)
	var picked_cube: BlockPiece = null
	if item_id == "phase_cube":
		if gc.phase not in [GameController.Phase.READY, GameController.Phase.SLASHED]:
			return {"used": false, "item_id": item_id, "msg": "Không dùng được sau khi đặt Mảnh 1!"}
		picked_cube = _find_playable_double_piece(gc.board_state, gc.rng)
		if picked_cube == null:
			return {"used": false, "item_id": item_id, "msg": "Bàn quá chật — không có khối 0-cắt nào vừa!"}
	slots.remove_at(idx)

	match item_id:
		"siege_hammer":
			var origin: Vector2i = Bitboard64.find_densest_3x3(gc.board_state.board)
			gc.board_state.clear_3x3(origin)
			if gc.phase == GameController.Phase.SLASHED and gc.piece_a != null and gc.piece_b != null:
				gc.soft_stuck = not DeadlockSolver.is_split_playable(gc.board_state, gc.piece_a, gc.piece_b)
				gc.bad_cut_pending = not DeadlockSolver.can_place_single(gc.board_state.board, gc.piece_a) and not DeadlockSolver.can_place_single(gc.board_state.board, gc.piece_b)
		"thaw_flame":
			gc.active_constraints = CutConstraints.none()
			gc.axis_lock_turns = 0; gc.forbid_straight_turns = 0
			gc.player_shield += 10
		"steel_cutters":
			gc.active_constraints.steel_cells.clear()
			if gc.root_piece != null and not gc.root_piece.cells.is_empty():
				for e in gc.root_piece.cells:
					(e["data"] as CellData).is_steel = false
				(gc.root_piece.cells[0]["data"] as CellData).type = CellData.Type.SWORD
		"antidote_flask":
			gc.player_hp = mini(gc.max_player_hp, gc.player_hp + 18)
			combo_shield_active = true
		"hourglass":
			gc.boss.delay_turn(2)
		"phase_cube":
			gc.root_piece = picked_cube
			gc.phase = GameController.Phase.READY
			gc.piece_a = null; gc.piece_b = null; gc.placed_a = false; gc.placed_b = false
			gc.soft_stuck = false; gc.bad_cut_pending = false
			gc.active_constraints = CutConstraints.none()

	gc._save(); gc.state_changed.emit()
	return {"used": true, "item_id": item_id, "msg": "Dùng %s!" % str(info.get("name", item_id))}


func _find_playable_double_piece(board_state: BoardState, rng: RandomNumberGenerator) -> BlockPiece:
	var n: int = BlockTemplates.get_template_count()
	var off: int = rng.randi_range(0, n - 1)
	for i in range(n):
		var p: BlockPiece = BlockTemplates.build_piece((off + i) % n, rng, {"double_chance": 1.0})
		if DeadlockSolver.can_place_single(board_state.board, p):
			var has_d := false
			for e in p.cells:
				if (e["data"] as CellData).is_double(): has_d = true; break
			if not has_d and not p.cells.is_empty():
				(p.cells[0]["data"] as CellData).type = CellData.Type.DOUBLE
			return p
	return null


func serialize() -> Dictionary:
	return {"slots": slots.duplicate(), "combo_shield_active": combo_shield_active}


func deserialize(d: Dictionary) -> void:
	reset_all()
	var arr: Variant = d.get("slots", [])
	if arr is Array:
		for item in arr:
			if slots.size() < MAX_SLOTS and not RelicDatabase.get_consumable(str(item)).is_empty():
				slots.append(str(item))
	combo_shield_active = bool(d.get("combo_shield_active", false))
