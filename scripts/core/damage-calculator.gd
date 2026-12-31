class_name DamageCalculator
extends RefCounted

## Computes line-clear damage and structured preview breakdown with Relic modifier hooks.

const MAX_DOUBLE_MULT: float = 16.0
const PER_CELL_CLEAR_BONUS: int = 1
const MULTI_LINE_BONUS: int = 10
const UNCUT_MULT: float = 1.5
const COMBO_STEP: float = 0.2


static func calculate(
	cleared_cells: Array[CellData],
	clear_count: int,
	combo_streak: int,
	slash_context: Dictionary = {},
	relic_modifiers: Dictionary = {}
) -> Dictionary:
	if clear_count <= 0:
		return {
			"base_cell_dmg": 0,
			"line_bonus": 0,
			"double_count": 0,
			"double_mult": 1.0,
			"combo_mult": 1.0,
			"uncut_mult": 1.0,
			"final_dmg": 0,
		}

	var bonus_map: Dictionary = relic_modifiers.get("cell_dmg_bonus_map", {})
	var cut_adj_bonus: int = int(relic_modifiers.get("cut_adjacent_bonus", 0))
	var base_cell_dmg: int = 0
	var double_count: int = 0

	for cell in cleared_cells:
		if cell == null:
			continue
		base_cell_dmg += cell.get_base_dmg() + int(bonus_map.get(cell.type, 0))
		if cell.cut_adjacent and cut_adj_bonus > 0:
			base_cell_dmg += cut_adj_bonus
		if cell.is_double():
			double_count += 1

	var line_bonus: int = cleared_cells.size() * PER_CELL_CLEAR_BONUS + maxi(0, clear_count - 1) * MULTI_LINE_BONUS
	var max_double: float = float(relic_modifiers.get("max_double_mult_override", -1.0))
	if max_double <= 0.0:
		max_double = MAX_DOUBLE_MULT
	var double_mult: float = minf(pow(2.0, float(double_count)), max_double)

	var combo_step: float = float(relic_modifiers.get("combo_step_override", -1.0))
	if combo_step < 0.0:
		combo_step = COMBO_STEP
	var combo_mult: float = 1.0 + combo_step * float(maxi(0, combo_streak - 1))

	var base_uncut: float = float(relic_modifiers.get("uncut_mult_override", -1.0))
	if base_uncut <= 0.0:
		base_uncut = UNCUT_MULT
	var uncut_mult: float = base_uncut if bool(slash_context.get("was_uncut", false)) else 1.0

	var flat_bonus: int = int(relic_modifiers.get("flat_bonus", 0))
	var extra_mult: float = float(relic_modifiers.get("extra_mult", 1.0))
	var raw_total: float = float(base_cell_dmg + line_bonus + flat_bonus) * double_mult * combo_mult * uncut_mult * extra_mult

	return {
		"base_cell_dmg": base_cell_dmg,
		"line_bonus": line_bonus,
		"double_count": double_count,
		"double_mult": double_mult,
		"combo_mult": combo_mult,
		"uncut_mult": uncut_mult,
		"final_dmg": int(round(raw_total)),
	}
