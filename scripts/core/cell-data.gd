class_name CellData
extends RefCounted

## Data model for a single cell on the 8x8 board or inside a block piece.

enum Type {
	EMPTY = 0,
	NORMAL = 1,
	SWORD = 2,
	DOUBLE = 3,
	GARBAGE = 4,
	SHIELD = 5,
	HEAL = 6,
	BOMB = 7,
	FREEZE = 8,
}

var type: int = Type.EMPTY
var is_steel: bool = false
var cut_adjacent: bool = false
var color_variant: int = 0
var is_frostbitten: bool = false


func _init(cell_type: int = Type.EMPTY, steel: bool = false, cut_adj: bool = false, variant: int = 0, frostbitten: bool = false) -> void:
	type = cell_type if _is_valid_type(cell_type) else Type.EMPTY
	is_steel = steel
	cut_adjacent = cut_adj
	color_variant = maxi(0, variant)
	is_frostbitten = frostbitten


static func _is_valid_type(cell_type: int) -> bool:
	return cell_type >= Type.EMPTY and cell_type <= Type.FREEZE


static func base_dmg_for(cell_type: int) -> int:
	match cell_type:
		Type.NORMAL, Type.DOUBLE, Type.SHIELD, Type.HEAL, Type.FREEZE:
			return 5
		Type.BOMB:
			return 10
		Type.SWORD:
			return 15
		Type.GARBAGE:
			return 0
		_:
			return 0


func get_base_dmg() -> int:
	return 0 if is_frostbitten else base_dmg_for(type)


func is_empty() -> bool:
	return type == Type.EMPTY


func is_double() -> bool:
	return type == Type.DOUBLE


func is_shield() -> bool:
	return type == Type.SHIELD


func is_heal() -> bool:
	return type == Type.HEAL


func is_bomb() -> bool:
	return type == Type.BOMB


func is_freeze() -> bool:
	return type == Type.FREEZE


static func empty() -> CellData:
	return CellData.new(Type.EMPTY)


static func normal() -> CellData:
	return CellData.new(Type.NORMAL)


static func sword() -> CellData:
	return CellData.new(Type.SWORD)


static func double_mult() -> CellData:
	return CellData.new(Type.DOUBLE)


static func garbage() -> CellData:
	return CellData.new(Type.GARBAGE)


static func shield() -> CellData:
	return CellData.new(Type.SHIELD)


static func heal() -> CellData:
	return CellData.new(Type.HEAL)


static func bomb() -> CellData:
	return CellData.new(Type.BOMB)


static func freeze() -> CellData:
	return CellData.new(Type.FREEZE)


static func create(cell_type: int) -> CellData:
	return CellData.new(cell_type)


func clone() -> CellData:
	return CellData.new(type, is_steel, cut_adjacent, color_variant, is_frostbitten)


func to_dict() -> Dictionary:
	return {"type": type, "is_steel": is_steel, "cut_adjacent": cut_adjacent, "color_variant": color_variant, "is_frostbitten": is_frostbitten}


static func from_dict(d: Dictionary) -> CellData:
	if d.is_empty():
		return CellData.empty()
	var raw_type: Variant = d.get("type", Type.EMPTY)
	if typeof(raw_type) != TYPE_INT and typeof(raw_type) != TYPE_FLOAT:
		return CellData.empty()
	var parsed: int = int(raw_type)
	return CellData.new(
		parsed if _is_valid_type(parsed) else Type.EMPTY,
		bool(d.get("is_steel", false)),
		bool(d.get("cut_adjacent", false)),
		maxi(0, int(d.get("color_variant", 0))),
		bool(d.get("is_frostbitten", false))
	)
