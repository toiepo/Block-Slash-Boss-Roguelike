class_name CutConstraints
extends RefCounted

## Boss-driven cut rules: optional locked axis (disables L-cuts too) and steel cell edge locks.

enum AxisLock {
	NONE = 0,
	HORIZONTAL = 1,
	VERTICAL = 2,
}

var locked_axis: int = AxisLock.NONE
var steel_cells: Array[Vector2i] = []
var forbid_straight: bool = false
var forbid_uncut: bool = false


func _init(
	p_locked_axis: int = AxisLock.NONE,
	p_steel_cells: Array[Vector2i] = [],
	p_forbid_straight: bool = false,
	p_forbid_uncut: bool = false
) -> void:
	locked_axis = p_locked_axis if p_locked_axis >= AxisLock.NONE and p_locked_axis <= AxisLock.VERTICAL else AxisLock.NONE
	steel_cells = p_steel_cells.duplicate()
	forbid_straight = p_forbid_straight
	forbid_uncut = p_forbid_uncut


static func none() -> CutConstraints:
	return CutConstraints.new()


func is_empty() -> bool:
	return locked_axis == AxisLock.NONE and steel_cells.is_empty() and not forbid_straight and not forbid_uncut


func clone() -> CutConstraints:
	return CutConstraints.new(locked_axis, steel_cells, forbid_straight, forbid_uncut)


func has_steel_at(cell_pos: Vector2i) -> bool:
	return steel_cells.has(cell_pos)


func is_segment_allowed(v0: Vector2i, v1: Vector2i, w: int, h: int) -> bool:
	var is_horiz: bool = (v0.y == v1.y)
	var is_vert: bool = (v0.x == v1.x)
	if locked_axis == AxisLock.HORIZONTAL and is_horiz:
		return false
	if locked_axis == AxisLock.VERTICAL and is_vert:
		return false
	if steel_cells.is_empty():
		return true
	if is_horiz:
		var vy: int = v0.y
		if vy > 0 and vy < h:
			var min_vx: int = mini(v0.x, v1.x)
			if steel_cells.has(Vector2i(min_vx, vy - 1)) or steel_cells.has(Vector2i(min_vx, vy)):
				return false
	elif is_vert:
		var vx: int = v0.x
		if vx > 0 and vx < w:
			var min_vy: int = mini(v0.y, v1.y)
			if steel_cells.has(Vector2i(vx - 1, min_vy)) or steel_cells.has(Vector2i(vx, min_vy)):
				return false
	return true


func is_path_allowed(cut_path: Array[Vector2i], w: int, h: int) -> bool:
	if is_empty():
		return true
	for i in range(cut_path.size() - 1):
		if not is_segment_allowed(cut_path[i], cut_path[i + 1], w, h):
			return false
	return true


func get_lock_label() -> String:
	var tags: Array[String] = []
	if locked_axis == AxisLock.VERTICAL:
		tags.append("KHÓA CẮT DỌC")
	elif locked_axis == AxisLock.HORIZONTAL:
		tags.append("KHÓA CẮT NGANG")
	if forbid_straight:
		tags.append("CẤM CẮT THẲNG (Chỉ L / nguyên)")
	if forbid_uncut:
		tags.append("CẤM NGUYÊN KHỐI")
	return " • ".join(tags)


func to_dict() -> Dictionary:
	var sc: Array[Dictionary] = []
	for pt in steel_cells:
		sc.append({"x": pt.x, "y": pt.y})
	return {
		"locked_axis": locked_axis,
		"steel_cells": sc,
		"forbid_straight": forbid_straight,
		"forbid_uncut": forbid_uncut,
	}


static func from_dict(d: Dictionary) -> CutConstraints:
	if d.is_empty():
		return CutConstraints.none()
	var axis: int = int(d.get("locked_axis", AxisLock.NONE))
	var sc: Array[Vector2i] = []
	var arr: Variant = d.get("steel_cells", [])
	if arr is Array:
		for item in arr:
			if item is Dictionary:
				sc.append(Vector2i(int(item.get("x", 0)), int(item.get("y", 0))))
	return CutConstraints.new(axis, sc, bool(d.get("forbid_straight", false)), bool(d.get("forbid_uncut", false)))
