class_name TerrainGrid
extends RefCounted

## Decoupled 8x8 floor terrain layer (6 Biome tiles + Bounty Gold Chests) — zero cost to DeadlockSolver.

enum Tile { NONE = 0, CRACKED_STONE = 1, FROST_TILE = 2, FORGE_TILE = 3, SPORE_TILE = 4, QUICKSAND = 5, VOID_PORTAL = 6, GOLD_CHEST = 7, OBSIDIAN_TILE = 8 }

var tiles: Array[int] = []
var spore_age: Array[int] = []
var portal_pair: Array[int] = []
var chests_remaining: int = 0


func _init() -> void:
	clear()


func clear() -> void:
	tiles.resize(Bitboard64.CELL_COUNT); tiles.fill(Tile.NONE)
	spore_age.resize(Bitboard64.CELL_COUNT); spore_age.fill(0)
	portal_pair.clear(); chests_remaining = 0


func get_tile(x: int, y: int) -> int:
	if not Bitboard64.is_in_bounds(x, y): return Tile.NONE
	return tiles[Bitboard64.bit_index(x, y)]


func set_tile(x: int, y: int, t: int) -> void:
	if not Bitboard64.is_in_bounds(x, y): return
	var idx: int = Bitboard64.bit_index(x, y)
	tiles[idx] = t; spore_age[idx] = 0


func setup_for_floor(biome_id: String, scenario: String, board_state: BoardState, rng: RandomNumberGenerator) -> void:
	clear()
	board_state.init_random(rng, 22, 29)
	match biome_id:
		"stone_cavern": _stamp_random(Tile.CRACKED_STONE, 3, rng)
		"frost_cavern": _stamp_random(Tile.FROST_TILE, 3, rng)
		"iron_forge": _stamp_random(Tile.FORGE_TILE, rng.randi_range(2, 3), rng)
		"venom_marsh": _stamp_random(Tile.SPORE_TILE, 3, rng)
		"sunken_ruins":
			for x in range(Bitboard64.BOARD_SIZE): set_tile(x, 7, Tile.QUICKSAND)
		"void_citadel":
			var idxs: Array[int] = _shuffled_indices(rng)
			portal_pair = [idxs[0], idxs[1]]
			tiles[idxs[0]] = Tile.VOID_PORTAL; tiles[idxs[1]] = Tile.VOID_PORTAL
		"obsidian_spire":
			_stamp_random(Tile.OBSIDIAN_TILE, 2, rng)
	if scenario == "BOUNTY":
		var placed: int = 0
		for idx in _shuffled_indices(rng):
			if placed >= 2: break
			if tiles[idx] == Tile.NONE:
				tiles[idx] = Tile.GOLD_CHEST; placed += 1
		chests_remaining = placed


func on_piece_placed(piece: BlockPiece, ox: int, oy: int) -> Dictionary:
	var shield_gain: int = 0
	for entry in piece.cells:
		if get_tile(ox + int(entry["x"]), oy + int(entry["y"])) == Tile.FROST_TILE:
			shield_gain += 4
	return {"shield_gain": shield_gain}


func expand_clear_mask(board_state: BoardState, clear_mask: int) -> int:
	if portal_pair.size() != 2 or clear_mask == 0: return clear_mask
	var a: int = portal_pair[0]; var b: int = portal_pair[1]
	var hit_a: bool = (clear_mask & (1 << a)) != 0
	var hit_b: bool = (clear_mask & (1 << b)) != 0
	if hit_a and not hit_b and (board_state.board & (1 << b)) != 0: clear_mask |= (1 << b)
	elif hit_b and not hit_a and (board_state.board & (1 << a)) != 0: clear_mask |= (1 << a)
	return clear_mask


func on_lines_cleared(board_state: BoardState, clear_mask: int, rng: RandomNumberGenerator) -> Dictionary:
	var flat_dmg: int = 0; var dmg_mult: float = 1.0; var garbage_broken: int = 0; var bounty_done: bool = false
	for idx in range(Bitboard64.CELL_COUNT):
		if (clear_mask & (1 << idx)) == 0: continue
		var t: int = tiles[idx]
		if t == Tile.CRACKED_STONE: garbage_broken += _break_random_garbage(board_state, rng)
		elif t == Tile.FROST_TILE: dmg_mult *= 0.90
		elif t == Tile.FORGE_TILE: flat_dmg += 25
		elif t == Tile.SPORE_TILE: flat_dmg += 15; spore_age[idx] = 0
		elif t == Tile.OBSIDIAN_TILE: flat_dmg += 15
		elif t == Tile.GOLD_CHEST:
			tiles[idx] = Tile.NONE; chests_remaining = maxi(0, chests_remaining - 1)
			if chests_remaining == 0: bounty_done = true
	return {"flat_dmg": flat_dmg, "dmg_mult": dmg_mult, "garbage_broken": garbage_broken, "bounty_completed": bounty_done}


func on_turn_end(board_state: BoardState, turn_had_clear: bool, rng: RandomNumberGenerator) -> Dictionary:
	var sprouted: int = 0; var slid: int = 0
	for idx in range(Bitboard64.CELL_COUNT):
		if tiles[idx] != Tile.SPORE_TILE: continue
		if (board_state.board & (1 << idx)) != 0: spore_age[idx] = 0; continue
		spore_age[idx] += 1
		if spore_age[idx] >= 2:
			spore_age[idx] = 0
			if Bitboard64.get_full_lines(board_state.board | (1 << idx))["clear_count"] == 0:
				var x: int = idx % 8; var y: int = int(idx / 8)
				board_state.set_cell(x, y, CellData.normal()); sprouted += 1
	if not turn_had_clear:
		for x in range(Bitboard64.BOARD_SIZE):
			if tiles[Bitboard64.bit_index(x, 7)] == Tile.QUICKSAND and not board_state.get_cell(x, 6).is_empty() and board_state.get_cell(x, 7).is_empty():
				var dest_bit: int = 1 << Bitboard64.bit_index(x, 7)
				if Bitboard64.get_full_lines(board_state.board | dest_bit)["clear_count"] == 0:
					board_state.set_cell(x, 7, board_state.get_cell(x, 6))
					board_state.set_cell(x, 6, CellData.empty()); slid += 1
	return {"spores_sprouted": sprouted, "quicksand_slid": slid}


func to_dict() -> Dictionary:
	return {"tiles": tiles.duplicate(), "spore_age": spore_age.duplicate(), "portal_pair": portal_pair.duplicate(), "chests_remaining": chests_remaining}


static func from_dict(d: Dictionary) -> TerrainGrid:
	var tg := TerrainGrid.new()
	var tv: Variant = d.get("tiles", []); var sv: Variant = d.get("spore_age", []); var pv: Variant = d.get("portal_pair", [])
	if tv is Array and (tv as Array).size() == Bitboard64.CELL_COUNT:
		for i in range(Bitboard64.CELL_COUNT): tg.tiles[i] = int(tv[i])
	if sv is Array and (sv as Array).size() == Bitboard64.CELL_COUNT:
		for i in range(Bitboard64.CELL_COUNT): tg.spore_age[i] = int(sv[i])
	if pv is Array:
		for item in pv: tg.portal_pair.append(int(item))
	tg.chests_remaining = maxi(0, int(d.get("chests_remaining", 0)))
	return tg


func _stamp_random(tile_type: int, count: int, rng: RandomNumberGenerator) -> void:
	var idxs: Array[int] = _shuffled_indices(rng)
	for i in range(mini(count, idxs.size())): tiles[idxs[i]] = tile_type


func _break_random_garbage(board_state: BoardState, rng: RandomNumberGenerator) -> int:
	var garbs: Array[Vector2i] = []
	for y in range(8):
		for x in range(8):
			if board_state.get_cell(x, y).type == CellData.Type.GARBAGE: garbs.append(Vector2i(x, y))
	if garbs.is_empty(): return 0
	var pt: Vector2i = garbs[rng.randi_range(0, garbs.size() - 1)]
	board_state.set_cell(pt.x, pt.y, CellData.empty()); return 1


func _shuffled_indices(rng: RandomNumberGenerator) -> Array[int]:
	var arr: Array[int] = []
	for i in range(Bitboard64.CELL_COUNT): arr.append(i)
	for i in range(arr.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i); var tmp: int = arr[i]; arr[i] = arr[j]; arr[j] = tmp
	return arr
