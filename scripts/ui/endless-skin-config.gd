class_name EndlessSkinConfig
extends RefCounted

## Data-driven visual configuration for the 3 Endless skins (chunky_toy, cyber_neon, dark_fantasy).

const DEFAULT_SKIN: String = "chunky_toy"
const SKIN_IDS: Array[String] = ["chunky_toy", "cyber_neon", "dark_fantasy"]

const SKINS: Dictionary = {
	"chunky_toy": {
		"id": "chunky_toy",
		"name": "Sắc Màu Cổ Điển",
		"subtitle": "Gạch bo tròn bóng • Khay gỗ ấm",
		"bg_pattern": "bubbles",
		"bg_top": Color("#1E63C6"),
		"bg_bot": Color("#0F3F8F"),
		"hud_bg": Color("#1F4478"),
		"hud_border": Color("#F5C85B"),
		"hud_accent": Color("#FF9F1C"),
		"hud_score_color": Color("#FFFDF4"),
		"hud_score_outline": Color("#9A6510"),
		"hud_btn_bg": Color("#F6E9CE"),
		"hud_btn_border": Color("#9C7036"),
		"hud_btn_text": Color("#2E2012"),
		"combo_color": Color("#FFB703"),
		"best_color": Color("#FFE082"),
		"board_bg": Color("#102A54"),
		"board_frame": Color("#4B80C9"),
		"board_frame_accent": Color("#9CC5FF"),
		"tile_a": Color("#183666"),
		"tile_b": Color("#15315E"),
		"clear_glow": Color("#FFE066"),
		"cut_bg": Color("#0D2F6E"),
		"cut_bg_bot": Color("#081F4D"),
		"cut_border": Color("#5AA7FF"),
		"cut_slot_bg": Color("#0B2659B0"),
		"cut_hint_color": Color("#FFF6E0"),
		"seam_border_dot": Color("#FFF3A6F2"),
		"seam_inner_dot": Color("#FFF5DC4D"),
		"undo_bg": Color("#F7C948"),
		"undo_border": Color("#5B3A14"),
		"undo_text": Color("#2A1B0A"),
		"slash_color": Color("#FFE566"),
		"spark_color": Color("#FFF1A8"),
		"block_colors": [
			Color("#2DD4CF"), # Cyan/Teal
			Color("#FF5C67"), # Coral Red
			Color("#FFC933"), # Sunny Yellow
			Color("#6EE042"), # Lime Green
			Color("#A85CF9"), # Vivid Purple
		],
	},
	"cyber_neon": {
		"id": "cyber_neon",
		"name": "Kính Neon",
		"subtitle": "Kính vát góc • Lưới sáng công nghệ",
		"bg_pattern": "circuit",
		"bg_top": Color("#070B19"),
		"bg_bot": Color("#0E1630"),
		"hud_bg": Color("#0B1426E8"),
		"hud_border": Color("#22D3EE"),
		"hud_accent": Color("#EC4899"),
		"hud_score_color": Color("#ECFEFF"),
		"hud_score_outline": Color("#06B6D4"),
		"hud_btn_bg": Color("#0D1C33"),
		"hud_btn_border": Color("#22D3EE"),
		"hud_btn_text": Color("#CFFAFE"),
		"combo_color": Color("#FACC15"),
		"best_color": Color("#67E8F9"),
		"board_bg": Color("#070E1F"),
		"board_frame": Color("#22D3EE"),
		"board_frame_accent": Color("#EC4899"),
		"tile_a": Color("#0C172B"),
		"tile_b": Color("#0A1324"),
		"clear_glow": Color("#22D3EE"),
		"cut_bg": Color("#0A1324E6"),
		"cut_bg_bot": Color("#060C18F0"),
		"cut_border": Color("#22D3EE"),
		"cut_slot_bg": Color("#11213DC2"),
		"cut_hint_color": Color("#A5F3FC"),
		"seam_border_dot": Color("#67E8F9F2"),
		"seam_inner_dot": Color("#38BDF840"),
		"undo_bg": Color("#0E223A"),
		"undo_border": Color("#22D3EE"),
		"undo_text": Color("#E0F2FE"),
		"slash_color": Color("#22D3EE"),
		"spark_color": Color("#67E8F9"),
		"block_colors": [
			Color("#22D3EE"), # Cyan
			Color("#EC4899"), # Magenta
			Color("#2EE6A6"), # Electric Mint
			Color("#4ADE80"), # Neon Green
			Color("#818CF8"), # Electric Indigo
		],
	},
	"dark_fantasy": {
		"id": "dark_fantasy",
		"name": "Cổ Tự Đá Quý",
		"subtitle": "Đá phiến khắc rune • Ngọc vát 4 cạnh",
		"bg_pattern": "slate",
		"bg_top": Color("#111820"),
		"bg_bot": Color("#1B232C"),
		"hud_bg": Color("#181E26"),
		"hud_border": Color("#C8A25A"),
		"hud_accent": Color("#F59E0B"),
		"hud_score_color": Color("#FFE184"),
		"hud_score_outline": Color("#241506"),
		"hud_btn_bg": Color("#232A34"),
		"hud_btn_border": Color("#C8A25A"),
		"hud_btn_text": Color("#F3DFA8"),
		"combo_color": Color("#F59E0B"),
		"best_color": Color("#E6C57A"),
		"board_bg": Color("#151B22"),
		"board_frame": Color("#8A6D3B"),
		"board_frame_accent": Color("#C8A25A"),
		"tile_a": Color("#1F262E"),
		"tile_b": Color("#1A2128"),
		"clear_glow": Color("#F5B841"),
		"cut_bg": Color("#222830"),
		"cut_bg_bot": Color("#161B21"),
		"cut_border": Color("#C8A25A"),
		"cut_slot_bg": Color("#14191FBF"),
		"cut_hint_color": Color("#EBD39D"),
		"seam_border_dot": Color("#FFD97DF2"),
		"seam_inner_dot": Color("#E6C57A40"),
		"undo_bg": Color("#2B2316"),
		"undo_border": Color("#D4AA56"),
		"undo_text": Color("#FFE6A6"),
		"slash_color": Color("#FBBF24"),
		"spark_color": Color("#FDE68A"),
		"block_colors": [
			Color("#22B58A"), # Emerald
			Color("#D14949"), # Ruby
			Color("#D4A843"), # Antique Gold
			Color("#3B82C4"), # Sapphire
			Color("#9D5BD2"), # Amethyst
		],
	},
}


static func is_valid_skin(skin_id: String) -> bool:
	return SKIN_IDS.has(skin_id)


static func get_skin(skin_id: String) -> Dictionary:
	return SKINS[skin_id] if SKINS.has(skin_id) else SKINS[DEFAULT_SKIN]


static func make_hud_style(skin_id: String) -> StyleBoxFlat:
	var sk: Dictionary = get_skin(skin_id)
	var sb := StyleBoxFlat.new()
	sb.bg_color = sk["hud_bg"]
	sb.border_color = sk["hud_border"]
	if skin_id == "chunky_toy":
		sb.set_corner_radius_all(20); sb.set_border_width_all(4)
		sb.shadow_color = Color(0.03, 0.08, 0.22, 0.55); sb.shadow_size = 6; sb.shadow_offset = Vector2(0, 4)
	elif skin_id == "cyber_neon":
		sb.set_corner_radius_all(4); sb.set_border_width_all(2)
		sb.shadow_color = Color(0.13, 0.83, 0.93, 0.28); sb.shadow_size = 6
	else:
		sb.set_corner_radius_all(8); sb.set_border_width_all(3)
		sb.shadow_color = Color(0.0, 0.0, 0.0, 0.55); sb.shadow_size = 5
	return sb


static func make_btn_style(skin_id: String) -> StyleBoxFlat:
	var sk: Dictionary = get_skin(skin_id); var sb := StyleBoxFlat.new()
	sb.bg_color = sk["hud_btn_bg"]; sb.border_color = sk["hud_btn_border"]
	sb.set_corner_radius_all(10 if skin_id == "chunky_toy" else (4 if skin_id == "cyber_neon" else 6))
	sb.set_border_width_all(2); return sb

static func make_undo_style(skin_id: String) -> StyleBoxFlat:
	var sk: Dictionary = get_skin(skin_id); var sb := StyleBoxFlat.new()
	sb.bg_color = sk["undo_bg"]; sb.border_color = sk["undo_border"]
	sb.set_corner_radius_all(12 if skin_id == "chunky_toy" else (4 if skin_id == "cyber_neon" else 8))
	sb.set_border_width_all(3 if skin_id == "chunky_toy" else 2); return sb

static func make_undo_disabled_style(skin_id: String) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	if skin_id == "cyber_neon":
		sb.bg_color = Color("#0A1629"); sb.border_color = Color("#22D3EE4D"); sb.set_corner_radius_all(4); sb.set_border_width_all(2)
	elif skin_id == "dark_fantasy":
		sb.bg_color = Color("#1D232B"); sb.border_color = Color("#C8A25A55"); sb.set_corner_radius_all(8); sb.set_border_width_all(2)
	else:
		sb.bg_color = Color("#13367A"); sb.border_color = Color("#5AA7FF66"); sb.set_corner_radius_all(12); sb.set_border_width_all(2)
	return sb

static func get_undo_disabled_text_color(skin_id: String) -> Color:
	return Color("#7AA8C4") if skin_id == "cyber_neon" else (Color("#9E9889") if skin_id == "dark_fantasy" else Color("#9EB9E0"))
