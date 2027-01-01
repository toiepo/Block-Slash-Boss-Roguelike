class_name ThemePalette
extends RefCounted

## Dynamic per-floor color palettes and StyleBoxFlat builders for Stone Cavern, Frost Cavern, and Iron Forge.

const COLOR_BAR_BG := Color(0.06, 0.07, 0.10, 0.95)
const COLOR_BOSS_HP := Color(0.90, 0.28, 0.30)      # #E5484D
const COLOR_HP_HIGH := Color(0.18, 0.80, 0.44)      # #2ECC71
const COLOR_HP_MID := Color(0.96, 0.62, 0.04)       # #F59E0B
const COLOR_HP_LOW := Color(0.94, 0.27, 0.27)       # #EF4444
const COLOR_SHIELD := Color(0.22, 0.74, 0.97)       # #38BDF8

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
		"cut_bg": Color(0.12, 0.10, 0.085),
		"cut_border": Color(0.62, 0.46, 0.24),
		"cut_slot_bg": Color(0.17, 0.14, 0.11, 0.82),
		"cut_hint_color": Color(0.92, 0.82, 0.62),
		"seam_border_dot": Color(1.0, 0.90, 0.56, 0.92),
		"seam_inner_dot": Color(0.95, 0.88, 0.75, 0.22),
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
		"cut_bg": Color(0.06, 0.105, 0.20),
		"cut_border": Color(0.28, 0.66, 0.88),
		"cut_slot_bg": Color(0.10, 0.17, 0.30, 0.82),
		"cut_hint_color": Color(0.74, 0.92, 1.0),
		"seam_border_dot": Color(0.76, 0.95, 1.0, 0.94),
		"seam_inner_dot": Color(0.75, 0.90, 1.0, 0.22),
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
		"cut_bg": Color(0.115, 0.068, 0.078),
		"cut_border": Color(0.82, 0.34, 0.22),
		"cut_slot_bg": Color(0.17, 0.10, 0.115, 0.84),
		"cut_hint_color": Color(1.0, 0.80, 0.68),
		"seam_border_dot": Color(1.0, 0.72, 0.42, 0.94),
		"seam_inner_dot": Color(1.0, 0.80, 0.70, 0.22),
		"accent": Color(1.0, 0.44, 0.22),
		"spark": Color(1.0, 0.58, 0.26),
	},
]


static func get_palette(floor_index: int) -> Dictionary:
	return PALETTES[clampi(floor_index, 0, PALETTES.size() - 1)]


static func get_endless_palette() -> Dictionary:
	return {
		"name": "Endless Arcade",
		"bg": Color(0.055, 0.075, 0.145),
		"panel_bg": Color(0.085, 0.125, 0.23, 0.96),
		"panel_border": Color(0.98, 0.78, 0.24, 0.88),
		"board_frame": Color(0.28, 0.44, 0.72),
		"board_bg": Color(0.055, 0.082, 0.16),
		"tile_a": Color(0.10, 0.145, 0.255),
		"tile_b": Color(0.08, 0.12, 0.22),
		"cut_bg": Color(0.07, 0.10, 0.195),
		"cut_border": Color(0.32, 0.56, 0.86),
		"cut_slot_bg": Color(0.11, 0.16, 0.28, 0.84),
		"cut_hint_color": Color(0.80, 0.90, 1.0),
		"seam_border_dot": Color(1.0, 0.90, 0.48, 0.95),
		"seam_inner_dot": Color(0.75, 0.88, 1.0, 0.22),
		"accent": Color(0.98, 0.80, 0.22),
		"spark": Color(1.0, 0.88, 0.34),
	}


static func make_panel_style(bg: Color, border: Color, radius: int = 12, border_w: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	return sb


static func make_bar_bg_style(radius: int = 6) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = COLOR_BAR_BG
	sb.border_color = Color(0.28, 0.32, 0.40, 0.65)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	return sb


static func make_bar_fill_style(fill_col: Color, radius: int = 6) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill_col
	sb.set_corner_radius_all(radius)
	return sb


static func player_hp_color(ratio: float) -> Color:
	if ratio <= 0.25:
		return COLOR_HP_LOW
	if ratio <= 0.50:
		return COLOR_HP_MID
	return COLOR_HP_HIGH


static func apply_button_theme(btn: Button, bg: Color, border: Color, text_col: Color, radius: int = 10, border_w: int = 2) -> void:
	btn.add_theme_stylebox_override("normal", make_panel_style(bg, border, radius, border_w))
	btn.add_theme_stylebox_override("hover", make_panel_style(bg.lightened(0.08), border.lightened(0.12), radius, border_w))
	btn.add_theme_stylebox_override("pressed", make_panel_style(bg.darkened(0.12), border, radius, border_w))
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", text_col)
	btn.add_theme_color_override("font_pressed_color", text_col)
