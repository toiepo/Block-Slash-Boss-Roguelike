class_name ThemePalette
extends RefCounted

## Data-driven 7-Theme palettes (6 Biomes + Obsidian Spire) with 3-depth adjustments and Endless theme.

const COLOR_BAR_BG := Color(0.06, 0.07, 0.10, 0.95)
const COLOR_BOSS_HP := Color(0.90, 0.28, 0.30)      # #E5484D
const COLOR_BOSS_SHIELD := Color(0.68, 0.84, 0.98)  # Silver-Ice Boss Shield
const COLOR_HP_HIGH := Color(0.18, 0.80, 0.44)      # #2ECC71
const COLOR_HP_MID := Color(0.96, 0.62, 0.04)       # #F59E0B
const COLOR_HP_LOW := Color(0.94, 0.27, 0.27)       # #EF4444
const COLOR_SHIELD := Color(0.22, 0.74, 0.97)       # #38BDF8

const LEGACY_BIOMES: Array[String] = ["stone_cavern", "frost_cavern", "iron_forge", "obsidian_spire"]
const LEGACY_NAMES: Array[String] = ["Stone Cavern", "Frost Cavern", "Iron Forge", "Obsidian Sanctum"]


static func get_biome_palette(biome_id: String, depth: int = 0) -> Dictionary:
	var b: Dictionary = BossDatabase.get_biome(biome_id)
	var raw: Dictionary = b.get("palette", {})
	var d: int = clampi(depth, 0, 2)
	var bg_top := Color.html(str(raw.get("bg_top", "#1A1511")))
	var bg_bot := Color.html(str(raw.get("bg_bot", "#0F0C0A")))
	var border := Color.html(str(raw.get("panel_border", "#DC9A38D9")))
	var frame := Color.html(str(raw.get("board_frame", "#765C3D")))
	if d == 0:
		bg_top = bg_top.lightened(0.06)
	elif d == 1:
		bg_top = bg_top.darkened(0.04); bg_bot = bg_bot.darkened(0.06)
	else:
		border = border.lightened(0.12); frame = frame.lightened(0.16)
	return {
		"name": str(b.get("name", "Stone Cavern")),
		"biome_id": str(b.get("id", biome_id)),
		"pattern": str(b.get("pattern", "bricks")),
		"depth": d,
		"bg": bg_bot,
		"bg_top": bg_top,
		"bg_bot": bg_bot,
		"panel_bg": Color.html(str(raw.get("panel_bg", "#241E19F5"))),
		"panel_border": border,
		"board_frame": frame,
		"board_bg": Color.html(str(raw.get("board_bg", "#171411"))),
		"tile_a": Color.html(str(raw.get("tile_a", "#26211C"))),
		"tile_b": Color.html(str(raw.get("tile_b", "#1F1A17"))),
		"cut_bg": Color.html(str(raw.get("cut_bg", "#1E1915"))),
		"cut_border": Color.html(str(raw.get("cut_border", "#9E763D"))),
		"cut_slot_bg": Color.html(str(raw.get("cut_slot_bg", "#2B241CD1"))),
		"cut_hint_color": Color.html(str(raw.get("cut_hint_color", "#EAD19E"))),
		"seam_border_dot": Color.html(str(raw.get("seam_border_dot", "#FFE58FEB"))),
		"seam_inner_dot": Color.html(str(raw.get("seam_inner_dot", "#F2E0BF38"))),
		"accent": Color.html(str(raw.get("accent", "#FAB838"))),
		"spark": Color.html(str(raw.get("spark", "#FFD152"))),
		"normal_cell": Color.html(str(raw.get("normal_cell", "#2DD4BF"))),
	}


static func get_palette(floor_index: int) -> Dictionary:
	var idx: int = clampi(floor_index, 0, LEGACY_BIOMES.size() - 1)
	var pal: Dictionary = get_biome_palette(LEGACY_BIOMES[idx], 0)
	pal["name"] = LEGACY_NAMES[idx]
	return pal


static func get_chapter_palette(chapter: int) -> Dictionary:
	return get_palette(clampi(chapter - 1, 0, LEGACY_BIOMES.size() - 1))


static func get_endless_palette() -> Dictionary:
	return {
		"name": "Classic Arcade",
		"biome_id": "endless",
		"pattern": "lattice",
		"depth": 0,
		"bg": Color(0.055, 0.075, 0.145),
		"bg_top": Color(0.075, 0.105, 0.195),
		"bg_bot": Color(0.045, 0.06, 0.12),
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
		"normal_cell": Color(0.18, 0.83, 0.75),
	}


static func make_panel_style(bg: Color, border: Color, radius: int = 12, border_w: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg; sb.border_color = border
	sb.set_border_width_all(border_w); sb.set_corner_radius_all(radius)
	return sb


static func make_bar_bg_style(radius: int = 6) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = COLOR_BAR_BG; sb.border_color = Color(0.28, 0.32, 0.40, 0.65)
	sb.set_border_width_all(1); sb.set_corner_radius_all(radius)
	return sb


static func make_bar_fill_style(fill_col: Color, radius: int = 6) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new(); sb.bg_color = fill_col; sb.set_corner_radius_all(radius); return sb


static func player_hp_color(ratio: float) -> Color:
	if ratio <= 0.25: return COLOR_HP_LOW
	if ratio <= 0.50: return COLOR_HP_MID
	return COLOR_HP_HIGH


static func apply_button_theme(btn: Button, bg: Color, border: Color, text_col: Color, radius: int = 10, border_w: int = 2) -> void:
	btn.add_theme_stylebox_override("normal", make_panel_style(bg, border, radius, border_w))
	btn.add_theme_stylebox_override("hover", make_panel_style(bg.lightened(0.08), border.lightened(0.12), radius, border_w))
	btn.add_theme_stylebox_override("pressed", make_panel_style(bg.darkened(0.12), border, radius, border_w))
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", text_col)
	btn.add_theme_color_override("font_pressed_color", text_col)
