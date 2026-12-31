class_name CellData
extends RefCounted

## Data model for a single cell on the 8x8 board or inside a block piece.

enum Type {
	EMPTY = 0,
	NORMAL = 1,
	SWORD = 2,
	DOUBLE = 3,
	GARBAGE = 4,
}

var type: int = Type.EMPTY


func _init(cell_type: int = Type.EMPTY) -> void:
	type = cell_type if _is_valid_type(cell_type) else Type.EMPTY


static func _is_valid_type(cell_type: int) -> bool:
	return cell_type >= Type.EMPTY and cell_type <= Type.GARBAGE


static func base_dmg_for(cell_type: int) -> int:
	match cell_type:
		Type.NORMAL:
			return 5
		Type.SWORD:
			return 15
		Type.DOUBLE:
			return 5
		Type.GARBAGE:
			return 0
		_:
			return 0


func get_base_dmg() -> int:
	return base_dmg_for(type)


func is_empty() -> bool:
	return type == Type.EMPTY


func is_double() -> bool:
	return type == Type.DOUBLE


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


static func create(cell_type: int) -> CellData:
	return CellData.new(cell_type)


func clone() -> CellData:
	return CellData.new(type)


func to_dict() -> Dictionary:
	return {"type": type}


static func from_dict(d: Dictionary) -> CellData:
	if d.is_empty():
		return CellData.empty()
	var raw_type: Variant = d.get("type", Type.EMPTY)
	if typeof(raw_type) != TYPE_INT and typeof(raw_type) != TYPE_FLOAT:
		return CellData.empty()
	var parsed: int = int(raw_type)
	return CellData.new(parsed if _is_valid_type(parsed) else Type.EMPTY)
