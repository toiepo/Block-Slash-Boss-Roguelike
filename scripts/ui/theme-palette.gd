class_name ThemePalette
extends RefCounted

## Dynamic per-floor color palettes for Stone Cavern, Frost Cavern, and Iron Forge.

const PALETTES: Array[Dictionary] = [
	{
		"name": "Stone Cavern",
		"bg": Color(0.085, 0.072, 0.062),
		"panel_bg": Color(0.14, 0.12, 0.10, 0.96),
		"panel_border": Color(0.86, 0.60, 0.22, 0.85),
		"board_frame": Color(0.46, 0.36, 0.24),
		"board_bg": Color(0.09, 0.08, 0.07),
		"tile_a": Color(0.15, 0.13, 0.11),
		"tile_b": Color(0.12, 0.10, 0.09),
		"accent": Color(0.98, 0.72, 0.22),
		"spark": Color(1.0, 0.82, 0.32),
	},
	{
		"name": "Frost Cavern",
		"bg": Color(0.045, 0.075, 0.145),
		"panel_bg": Color(0.08, 0.13, 0.24, 0.96),
		"panel_border": Color(0.32, 0.78, 0.98, 0.85),
		"board_frame": Color(0.24, 0.50, 0.72),
		"board_bg": Color(0.05, 0.09, 0.17),
		"tile_a": Color(0.09, 0.15, 0.26),
		"tile_b": Color(0.07, 0.12, 0.22),
		"accent": Color(0.38, 0.86, 1.0),
		"spark": Color(0.62, 0.94, 1.0),
	},
	{
		"name": "Iron Forge",
		"bg": Color(0.075, 0.048, 0.055),
		"panel_bg": Color(0.14, 0.085, 0.095, 0.96),
		"panel_border": Color(0.96, 0.36, 0.22, 0.88),
		"board_frame": Color(0.56, 0.24, 0.20),
		"board_bg": Color(0.08, 0.05, 0.06),
		"tile_a": Color(0.15, 0.10, 0.11),
		"tile_b": Color(0.12, 0.08, 0.09),
		"accent": Color(1.0, 0.44, 0.22),
		"spark": Color(1.0, 0.58, 0.26),
	},
]


static func get_palette(floor_index: int) -> Dictionary:
	return PALETTES[clampi(floor_index, 0, PALETTES.size() - 1)]


static func make_panel_style(bg: Color, border: Color, radius: int = 12, border_w: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	return sb
