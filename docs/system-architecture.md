# Block Slash — Kiến trúc Hệ thống & Thuật toán

Tài liệu tổng hợp toàn bộ cấu trúc project, phân tầng module và các thuật toán cốt lõi của **Block Slash (v0.4.0 — 6 Vùng Đất, 22 Boss, 33 Cổ Vật, 6 Đạo Cụ & Dual-Mode Endless)**.

---

## 1. Tổng quan & Tech Stack

* **Engine / Ngôn ngữ:** Godot 4.8 (GDScript thuần, không cần C# / plugin ngoài).
* **Viewport & Hiển thị:** Màn hình dọc Portrait `720x1280`, stretch `canvas_items` / `expand`, renderer `gl_compatibility`, `textures/vram_compression/import_etc2_astc=true` (tương thích Android).
* **Đóng gói Mobile:** Android Debug APK (`arm64-v8a` + `armeabi-v7a`, `immersive_mode=true`, package `com.toiepo.blockslash`), `builds/block-slash-v0.1.apk` (~53 MB).
* **Nguyên tắc thiết kế:**
  * Tách sạch lõi game (`scripts/core/`, kế thừa `RefCounted`, 0 phụ thuộc `Node`/UI) để chạy unit test headless tức thời.
  * Quy ước tên file `kebab-case.gd`; mỗi file `.gd` đều giữ `< 200` dòng.
  * Zero external assets ở v0.1 (đồ họa vẽ thủ tục bằng `_draw()`, âm thanh tổng hợp bằng `AudioStreamGenerator`).

---

## 2. Cấu trúc thư mục & Bản đồ Module

```text
Block_Slash_Boss_Roguelike/
├── project.godot                     # Cấu hình Godot 4.8 (720x1280, GL Compatibility, ETC2/ASTC)
├── export_presets.cfg                # Preset export Android (gitignored)
├── plan.md                           # GDD & Technical Spec tổng thể
├── README.md                         # Giới thiệu & liên kết nhanh
├── docs/
│   └── system-architecture.md        # Tài liệu này
├── plans/
│   └── 261231-1445-block-slash-mvp-v01/
│       ├── plan.md                   # Tổng quan 4 phase MVP v0.1 (status: done)
│       ├── phase-01-project-setup-and-core-data.md
│       ├── phase-02-slash-engine-and-deadlock-solver.md
│       ├── phase-03-board-ui-slash-and-drag-ux.md
│       └── phase-04-combat-boss-autosave-and-polish.md
├── scenes/
│   └── game-screen.tscn              # Scene chính dọc 720x1280 (TopHud 20% / Board 48% / Cut 32%)
├── scripts/
│   ├── core/                         # Lõi logic thuần (RefCounted, headless-testable)
│   │   ├── bitboard-64.gd            # Phép toán Bitboard 64-bit an toàn cho int có dấu
│   │   ├── cell-data.gd              # Enum loại ô (EMPTY, NORMAL, SWORD, DOUBLE, GARBAGE)
│   │   ├── block-piece.gd            # Polyomino chuẩn hóa gốc (0,0), parent_offset, bitmask
│   │   ├── block-templates.gd        # 14 mẫu khối liên thông (7–10 ô, khung ≤ 4x5)
│   │   ├── board-state.gd            # Trạng thái bàn 8x8, init an toàn, clear, spawn garbage, 3x3
│   │   ├── slash-bfs-helper.gd       # Dựng tường rãnh, BFS tách mảnh, dedup key, hình học chữ L
│   │   ├── grid-seam-slasher.gd      # State cắt tương tác (has_turned, backtrack) & liệt kê split
│   │   ├── deadlock-solver.gd        # Phân loại playable / Soft / Mid-turn / True Deadlock + spawn quality
│   │   ├── damage-calculator.gd      # Công thức sát thương & breakdown cho preview/combat
│   │   ├── boss-controller.gd        # Boss data-driven (Stone Golem: 600 HP, 3 lượt, 15 DMG + 2 Đá)
│   │   ├── save-manager.gd           # Auto-save JSON (save_version = 1) + settings Mute
│   │   └── game-controller.gd        # State machine điều phối lượt, combo, Boss slam, Smart Spawner
│   ├── ui/                           # Tầng hiển thị & điều khiển cảm ứng
│   │   ├── cell-draw-helper.gd       # Vẽ vector tương phản cao cho từng loại ô & mảnh
│   │   ├── board-view.gd             # Lưới 8x8, Ghost Preview có cache, highlight nổ hàng, flash 3x3
│   │   ├── slash-input-controller.gd # Bắt đỉnh rãnh (hit slop), nội suy vuốt nhanh, fallback trục xiên
│   │   ├── cutting-board-view.gd     # Thớt cắt, Live Split Preview 10px, kéo nguyên khối vs vuốt cắt
│   │   ├── drag-drop-controller.gd   # Overlay kéo 1 ngón, Touch Offset 1.75 ô, tween đàn hồi
│   │   ├── hud-view.gd               # Top HUD: Boss HP tween, Intent, Player HP rung/nháy, Mute/Restart
│   │   ├── result-popup.gd           # Popup Victory/Defeat + khóa nút Chơi lại 0.7s
│   │   └── game-screen.gd            # Lớp kết nối mỏng giữa GameController và các View/SFX
│   └── audio/
│       └── procedural-sfx.gd         # Tổng hợp SFX bằng AudioStreamGenerator (tự tắt khi headless)
├── tests/                            # 5 bộ unit test headless (loại trừ khỏi APK)
    ├── run-core-tests.gd             # Phase 1: 117 assertions
    ├── run-phase2-tests.gd           # Phase 2: 242 assertions + benchmark
    ├── run-phase3-tests.gd           # Phase 3: 28 assertions
    ├── run-phase4-tests.gd           # Phase 4: 35 assertions
    ├── run-v02a-tests.gd             # v0.2a: 54 assertions (3-floor run, Shield/Heal, constraints, save v2)
    └── test-v02a-relics.gd           # Kiểm thử toàn bộ 14 Cổ vật
```

### Bổ sung mới trong v0.2a
* **Core (`scripts/core/`):**
  * `cut-constraints.gd` (95 dòng) — ràng buộc `locked_axis` (`NONE`/`HORIZONTAL`/`VERTICAL`) và `steel_cells` đồng bộ vào `GridSeamSlasher`, `DeadlockSolver` và `RunSpawner`.
  * `boss-database.gd` (41 dòng) — chuỗi 3 tầng Boss: `Stone Golem` (`550 HP`, +2 Đá), `Frost Warden` (`850 HP`, khóa cắt luân phiên), `Ironclad` (`1200 HP`, `1–2` ô Thép/khối).
  * `relic-database.gd` (39 dòng) + `relic-manager.gd` (129 dòng) — kho 14 Cổ vật gắn cơ chế cắt, tính `relic_modifiers`, bốc 1-trong-3 không trùng, cờ `sacrifice_shard` 1 lần/tầng.
  * `run-serializer.gd` (84 dòng) + `run-spawner.gd` (49 dòng) — tách trách nhiệm Save v2 (lưu cả `pending_draft_options`) và Smart Spawner nhận `CutConstraints` khỏi `game-controller.gd` (184 dòng).
* **UI (`scripts/ui/`):**
  * `cutting-board-painter.gd` (78 dòng) — tách phần vẽ `_draw()` (`steel_cells`, live split, lock banner) khỏi `cutting-board-view.gd` (139 dòng).
  * `relic-bar-view.gd` (63 dòng) — dãy icon Cổ vật trên Top HUD kèm tooltip 1 dòng khi chạm.
  * `relic-draft-popup.gd` (104 dòng) — màn hình chọn 1 trong 3 Cổ vật (`0.5s` anti-misclick cooldown).
  * Cập nhật `cell-draw-helper.gd` (`SHIELD`, `HEAL`, `is_steel`, `cut_adjacent`), `hud-view.gd` (`T1/3`, `🛡`, Menu button, Boss hit-flash), `result-popup.gd` (`RUN VICTORY!` + danh sách Cổ vật).

### Bổ sung mới trong v0.2b
* **Audio & Haptics (`scripts/audio/`):**
  * `haptics-manager.gd` (49 dòng) — rung `Input.vibrate_handheld` 4 mức (`25/15/35–55/80 ms`), lưu `haptics_enabled` trong `settings.json`, tự no-op khi headless/desktop.
* **Mỹ thuật, Shader & FX (`scripts/ui/`, `shaders/`, `assets/`):**
  * `theme-palette.gd` (56 dòng) — bảng màu động 3 tầng (*Stone Cavern*, *Frost Cavern*, *Iron Forge*).
  * `shaders/slash-glow.gdshader` + `fx-controller.gd` (115 dòng) — vệt sáng chẻ khối, `GPUParticles2D` one-shot nhẹ (tương thích `gl_compatibility`), số `+DMG` bay lên thanh máu Boss, tự tắt an toàn trong `--headless`.
  * `assets/app-icon.svg` — icon ứng dụng tối giản (khối vuông bị vệt chém chữ L).
* **Menu chính & Tutorial (`scenes/`, `scripts/ui/`):**
  * `scenes/main-menu.tscn` + `main-menu.gd` (64 dòng) — `run/main_scene` mới, hiện nút `Tiếp tục` kèm tầng & tên Boss khi có save v2 hợp lệ, toggle SFX/Rung.
  * `tutorial-overlay.gd` (130 dòng) — hướng dẫn tương tác 3 bước không chặn thao tác (kèm nút `Bỏ qua`, lưu `tutorial_completed`).
* **Tối ưu hiệu năng trước v0.2b:**
  * Loại bỏ `.clone()` dư trong BFS `slash-bfs-helper.gd`, thêm fast-path trong `grid-seam-slasher.gd` bỏ qua check `CutConstraints` khi rỗng và bỏ qua L-cut/trục bị khóa khi `locked_axis != NONE` (benchmark Phase 2 giảm từ `12.968 ms` → **`5.080 ms`**; `RunSpawner` tầng 3 Ironclad trung bình **`2.870 ms`** / lượt).

### Bổ sung mới trong v0.2.1 – v0.2.2
* **v0.2.1 Visual Polish:** 3 SVG Avatar Boss (`boss-stone-golem.svg`, `boss-frost-warden.svg`, `boss-ironclad.svg`), thanh HP/Shield tách màu bằng `StyleBoxFlat`, font tiếng Việt `assets/ui-theme.tres`, đồng bộ màu Thớt cắt qua 3 tầng, phân cấp nút Menu chính.
* **v0.2.2 Special Cells & Sustain:** thêm `Type.BOMB` (`10 DMG`, `bomb-blast-helper.gd` BFS nổ chuỗi 3x3 an toàn phá cả `GARBAGE`), `Type.FREEZE` (`5 DMG`, delay lượt Boss tối đa `+2`/lần đặt), bàn khởi đầu cài sẵn `1 HEAL + 1 SHIELD`, `HEAL +8 HP`, hồi mặc định `+15 HP` khi hạ Boss tầng 1/2 (cộng dồn với *Lửa Trại*), Adaptive Heal (`HP <= 50%` → `38% HEAL` & `>= 1` ô hỗ trợ), Cổ vật thứ 15 `vampire_fang` (**Nanh Huyết**), Shape Language và Ghost Preview đa thông số.

### Bổ sung mới trong v0.3 (Dual-Mode: Endless + Boss Challenge)
* **Core (`scripts/core/`):**
  * `game-mode.gd` — định tuyến `BOSS_CHALLENGE | ENDLESS` và cờ `start_fresh_requested`.
  * `endless-score-calculator.gd` — tính điểm kiểu *Block Blast* (`+10/ô`, đa tuyến `200/600/1400/2800`, Combo `1.0 + 0.5*(c-1)`, trần `DOUBLE x8`, uncut `x1.5`, equal_sizes `x1.2`, `ALL CLEAR +5,000 * combo_mult`, định dạng dấu phẩy hàng nghìn).
  * `endless-spawner.gd` — 3 bậc độ khó theo số lượt (`1–12` khối gọn 7–8 ô, `13–28` đủ 14 mẫu, `29+` tỷ lệ `22%` gắn 1 ô Thép hợp lệ); chỉ sinh `NORMAL` (6 màu `color_variant`), `DOUBLE`, `BOMB` hiếm.
  * `endless-serializer.gd` & `endless-controller.gd` — vòng lặp Endless bàn trống, giữ chuỗi Combo kiểu *Block Blast*, Game Over ngay khi True Deadlock/Mid-turn Stuck (không `clear_3x3`), thả `1 GARBAGE` sau 5 lượt liền không ăn hàng ở lượt `29+`.
  * `save-manager.gd` — tách 2 khe lưu độc lập (`block_slash_autosave_boss.json` có fallback đọc từ file cũ + `block_slash_autosave_endless.json`) và file thống kê `block_slash_stats.json` (`endless_best_score`, `endless_best_combo`, `boss_clears_count`).
* **UI (`scripts/ui/`):**
  * `endless-hud-view.gd` — Top HUD 20% riêng (rolling counter `0.35s`, `BEST` trực tiếp + huy hiệu `★ KỶ LỤC MỚI`, `COMBO xN`, 3 nút icon gọn).
  * `endless-screen-bridge.gd` — kết nối `EndlessController` với `BoardView`, `CuttingBoardView`, `DragDropController`, `FxController`, `ResultPopup`, `ProceduralSfx`, `HapticsManager`.
  * `main-menu.tscn` / `main-menu.gd` — Menu 2 thẻ chế độ (**Chơi Vô Tận** & **Thử Thách Boss**) có khe `Tiếp tục` và `Chơi mới` riêng.
  * `fx-controller.gd` — số điểm bay 3 cấp (`< 1,000` trắng, `1,000–4,999` vàng, `>= 5,000` / `ALL CLEAR` cam-đỏ + nhãn khen) & burst Kỷ lục mới.
  * `result-popup.gd` — thêm `show_endless_result()` giữ cooldown `0.7s`.
  * `cell-draw-helper.gd` — 6 bảng màu tươi sáng cho gạch `NORMAL` theo `color_variant` (variant `0` giữ nguyên Teal cho Boss Challenge).

### Bổ sung mới trong v0.4.0 (Boss Tower Expansion)
* **12 Boss & 9 SVG mới (`assets/boss-*.svg`):** `stone_golem`, `ember_stalker` (nhịp 2 lượt), `rift_crawler` (rác tâm 4x4), `crystal_golem` (Giáp Boss), `frost_warden` (khóa trục), `void_weaver` (`forbid_straight`), `plague_maw` (hồi máu khi trượt), `mirror_phantom` (gương 50%/125%), `ironclad` (ô Thép), `magma_core` (+3 DMG/Đá), `obsidian_overlord` (2 Pha), `abyssal_architect` (2 Pha + cấm 0-cắt).
* **Core (`scripts/core/`):**
  * `tower-generator.gd` — sinh tháp T1–T10 không trùng Boss trong Chương + Overdrive T11+ (`1.3x` HP/tầng, 2 Biến số).
  * `boss-mechanics-helper.gd` — toàn bộ hook cơ chế 12 Boss & 4 Biến số (`iron_plating`, `ruined_board`, `blood_frenzy`, `frost_wall`).
  * `tower-flow-helper.gd` — luồng Trùm Chương, Chọn 2 Cửa (Chiến Lợi Phẩm / Trạm Nghỉ & Lò Rèn), xem trước Boss kế tiếp, Overdrive.
  * `relic-manager.gd` — nâng cấp Cổ vật `Lv.1 → Lv.3` + cộng cường hóa Lò Rèn (`forge_sword`/`forge_shield`/`forge_rates`).
  * `cut-constraints.gd` / `grid-seam-slasher.gd` / `deadlock-solver.gd` — bổ sung `forbid_straight` & `forbid_uncut` có fast-path (`Void Weaver` benchmark: `3.641 ms`/spawn).
  * `save-manager.gd` — tách `BOSS_SAVE_VERSION = 3` (lưu `tower_plan`, `relic_levels`, `forge_bonuses`, `pending_intermission`) và giữ nguyên `ENDLESS_SAVE_VERSION = 2`. Thêm `boss_best_floor`.
* **UI (`scripts/ui/`):**
  * `intermission-popup.gd` — modal 2 cửa sau tầng thường kèm xem trước Boss tiếp theo & cooldown `0.5s`.
  * `hud-view.gd` / `relic-bar-view.gd` / `relic-draft-popup.gd` / `result-popup.gd` / `theme-palette.gd` — Giáp Boss, `[PHA 2]`, badge cấp Cổ vật `2/3`, tag `[NÂNG CẤP Lv.2/3]`, theme Chương 4 (*Obsidian Sanctum*), nút **Leo tiếp Vô Hạn (Tầng 11+)**.

### Nâng cấp Data-Driven v0.4a (6 Vùng Đất, 22 Boss, TerrainGrid & 3-Layer Visuals)
* **Dữ liệu thuần (`res://data/`):** `biomes.json` (6 Vùng đất + `obsidian_spire`), `bosses.json` (**22 Boss** kèm `intro_quote` & ID SVG riêng).
* **Core (`scripts/core/`):**
  * `run-director.gd` — sinh Run theo `run_seed`: bốc **3/6 Vùng đất** + **1/4 Trùm Cuối**, không trùng Boss/Vùng đất, Kịch bản Tầng (`STANDARD`/`BLITZ`/`BOUNTY`/`CURSED`), Overdrive `T11+`.
  * `terrain-grid.gd` — lớp địa hình 8x8 tách biệt khỏi `Bitboard64`: `CRACKED_STONE`, `FROST_TILE`, `FORGE_TILE`, `SPORE_TILE`, `QUICKSAND`, `VOID_PORTAL`, `GOLD_CHEST` (`BOUNTY`).
  * `boss-mechanics-helper.gd` — toàn bộ hook cho 22 Boss (thêm *Quake Titan*, *Glacier Hag* `is_frostbitten`, *Spore Hydra*, *Blight Leech*, *Sand Wraith*, *Dune Colossus*, *Mirage Sphinx*, *Null Sentinel*, *Chrono Lich*, *Apex Amalgam*).
  * Giáp Boss có trần & nạp xen kẽ mỗi 2 đòn; gỡ bỏ hoàn toàn Undo Cut (cắt kẹt cả 2 mảnh kích hoạt `bad_cut`).
* **UI (`scripts/ui/`):**
  * `ambient-backdrop.gd` — nền biến đổi 3 lớp (7 theme hình học + độ sâu 3 tầng/vignette/Pha 2 nổi giận + viền Kịch bản Tầng + `GPUParticles2D` headless-safe).
  * `terrain-draw-helper.gd` — vẽ 7 loại ô địa hình nền bên dưới gạch; giữ nguyên 100% bảng màu 6 ô chức năng.

### Hoàn thiện v0.4b (3 Tầng Vật Phẩm, 4 Trạm Ngã Ba & APK `v0.4.0`)
* **Dữ liệu thuần (`res://data/items-and-relics.json`):** 6 Đạo cụ chiến thuật theo Vùng đất, 12 Cổ vật Bản địa (2/vùng), 6 Di Vật Độc quyền Boss (tổng **33 Cổ vật** + **6 Đạo cụ**).
* **Core (`scripts/core/`):**
  * `consumable-manager.gd` — tối đa **2 slot** đạo cụ 1 lần dùng (`siege_hammer`, `thaw_flame`, `steel_cutters`, `antidote_flask`, `hourglass`, `phase_cube`).
  * `relic-effects-v04b.gd` — toàn bộ hook 12 Cổ vật Bản địa + 6 Di Vật Boss (scale `Lv.1/2/3`, độc tố Boss `poison_stacks`).
  * `tower-flow-helper.gd` — 4 dạng Trạm Ngã Ba (`rest`, `forge`, `black_market`, `shrine`), thưởng kép `BOUNTY` (2 lượt Draft), thưởng đạo cụ `BLITZ`.
* **UI:** 2 slot đạo cụ góc trên trái Thớt cắt (`ConsumableSlot0/1`), viền vàng Di Vật Boss (`relic-bar-view.gd`, `relic-draft-popup.gd`), modal 4 Trạm Ngã Ba (`intermission-popup.gd`), `ResultPopup` T10 **CHINH PHỤC THÁP 10 TẦNG!**, Menu hiển thị `Tầng X/10 • Vùng đất • Tên Boss`.

### Nâng cấp v0.5a (Endless Visual Overhaul & 3-Style Skin Selector)
* **Cách ly phạm vi:** Chỉ áp dụng cho chế độ **Endless** và **SettingsPopup**; chế độ **Boss Challenge** giữ nguyên 100% hệ 6 Vùng đất để nâng cấp riêng ở `v0.5b`.
* **Lưu cài đặt:** `save-manager.gd` thêm `endless_skin` (`"chunky_toy"` mặc định, `"cyber_neon"`, `"dark_fantasy"`) với fallback an toàn cho `settings.json` cũ/lỗi.
* **Module mới (`scripts/ui/`):**
  * `endless-skin-config.gd` — cấu hình màu sắc, `block_colors`, `StyleBoxFlat` (HUD/Button/Undo) cho cả 3 skin.
  * `block-skin-painter.gd` — vẽ 3 chất liệu gạch (`chunky_toy` 3D bo tròn bóng, `cyber_neon` kính tối viền sáng 2 lớp, `dark_fantasy` đá quý vát 4 cạnh + rune), khung bàn cờ 8x8 và khay cắt riêng cho từng skin.
  * `endless-backdrop.gd` — nền gradient động nhẹ theo skin (`bubbles`, `circuit`, `slate`), tự tắt trong `--headless`.
  * `settings-popup.gd` — modal Cài đặt bật/tắt SFX/Haptics + 3 thẻ chọn skin có khung mini-preview 2×2 vẽ trực tiếp bằng `BlockSkinPainter`, hỗ trợ **Live Hot-Swap** ngay giữa ván Endless mà không mất trạng thái.
* **Slash & Board Juice:** `shaders/slash-glow.gdshader` (`render_mode blend_add`, vệt sáng thuôn nhọn), vệt rãnh 3 lớp, hit-stop `32 ms` + spring split pop (`cutting-board-view.gd`), bounce `1.08 → 1.0` khi đặt mảnh (`board-view.gd`), viền sáng hàng/cột sắp nổ và hạt vỡ đúng màu skin (`fx-controller.gd`).

| Tầng | File tiêu biểu | Dòng | Vai trò |
|---|---|---:|---|
| Core | `board-state.gd` | 195 | Bàn cờ 8x8 (`board: int` + `cells: Array[CellData]`) |
| Core | `game-controller.gd` | 198 | Điều phối trọn vòng lặp trận, auto-save, Smart Spawner |
| Core | `slash-bfs-helper.gd` | 166 | Wall-edge map, BFS tách mảnh, chuẩn hóa cặp mảnh |
| Core | `grid-seam-slasher.gd` | 170 | Luật cắt thẳng / chữ L 90°, backtrack, border-slide |
| Core | `deadlock-solver.gd` | 110 | Mô phỏng bitwise `A→clear→B` / `B→clear→A`, chấm điểm khối |
| UI | `board-view.gd` | 199 | Render bàn 8x8 + cache `preview_clear` & `+DMG` |
| UI | `cutting-board-view.gd` | 194 | Phân tách kéo nguyên khối vs vuốt cắt + Live Split Preview |
| UI | `slash-input-controller.gd` | 157 | Seam snapping, nội suy nét nhanh, diagonal fallback |
| UI | `game-screen.gd` | 152 | Binder kết nối signal từ `GameController` tới toàn bộ UI |
| Audio | `procedural-sfx.gd` | 84 | PCM synth, tăng pitch theo combo, headless-safe |

---

## 3. Kiến trúc phân tầng

```mermaid
flowchart TD
    GS["GameScreen (UI Binder)"] --> GC["GameController (RefCounted)"]
    GS --> HV["HudView"]
    GS --> BV["BoardView"]
    GS --> CBV["CuttingBoardView"]
    GS --> DDC["DragDropController"]
    GS --> RP["ResultPopup"]
    GS --> SFX["ProceduralSfx"]

    CBV --> SIC["SlashInputController"]
    SIC --> GSS["GridSeamSlasher"]
    BV --> CDH["CellDrawHelper"]
    CBV --> CDH
    DDC --> CDH

    GC --> BS["BoardState"]
    GC --> BC["BossController"]
    GC --> SM["SaveManager (JSON)"]
    GC --> DS["DeadlockSolver"]
    GC --> DC["DamageCalculator"]
    GC --> BT["BlockTemplates"]

    DS --> GSS
    DS --> BB["Bitboard64"]
    GSS --> SBH["SlashBfsHelper"]
    BS --> BB
    BS --> CD["CellData"]
    BS --> BP["BlockPiece"]
```

---

## 4. Chi tiết các thuật toán cốt lõi

### 4.1. Bitboard 64-bit (`Bitboard64`)
Biểu diễn bàn cờ 8x8 trong 1 số nguyên `int` 64-bit duy nhất (`idx = y * 8 + x`, `0..63`), song song với mảng `CellData[64]` lưu loại ô.

* **An toàn cho `int` 64-bit có dấu trong GDScript:** `bit 63` (ô `(7,7)`) là bit dấu (`1 << 63 = -9223372036854775808`). Toàn bộ module **tránh dùng dịch phải số học `>>`**, chỉ dùng `&`, `|`, `^`, `~`, `<<` và kiểm tra `(board & (1 << idx)) != 0`.
* **Mặt nạ hàng / cột:** `ROW_BASE = 0xFF`, `COL_BASE = 0x0101010101010101`.
  * Kiểm tra hàng/cột đầy: `(board & rm) == rm` hoặc `(board & cm) == cm`.
  * Xóa đồng thời nhiều hàng/cột: `board & ~clear_mask`.
* **Đếm bit (`popcount`):** Vòng lặp **Brian Kernighan** (`while b != 0: b = b & (b - 1); count += 1`), chạy O(số bit 1) và đúng ngay cả với `-1` (`64` bit) và `1 << 63` (`1` bit).
* **Tìm vùng `3x3` dày gạch nhất (`find_densest_3x3`):** Quét 36 vị trí gốc `(0..5, 0..5)`, lấy `popcount(board & make_3x3_mask(ox, oy))` lớn nhất để Boss đập bàn giải tỏa không gian.

### 4.2. Khởi tạo bàn cờ & Thả gạch rác (`BoardState`)
* **Khởi tạo an toàn (`init_random`):** Xáo trộn Fisher-Yates 64 chỉ số ô; lần lượt đặt `22–29` ô `NORMAL` và bỏ qua mọi ô làm phát sinh hàng/cột đầy sẵn.
* **Thả gạch rác 2 lượt (`spawn_garbage`):**
  * **Pass 1:** chỉ chọn các ô trống không vô tình hoàn thành hàng/cột đầy.
  * **Pass 2 (fallback):** chỉ dùng khi số ô an toàn còn lại `< count` (bàn gần kín).
* **Xóa giao điểm không trùng lặp (`preview_clear` / `place_piece`):** Duyệt từng bit bật trong `clear_mask` đúng **1 lần**, nên ô nằm ở giao điểm hàng + cột bị xóa đồng thời chỉ được thu thập và tính sát thương **1 lần**.

### 4.3. Thuật toán Cắt khối theo Lưới Rãnh (Grid-Seam + BFS)
Các khối gốc có kích thước tối đa `4x5` ô (7–10 ô), được cắt trên lưới đỉnh rãnh `(width + 1) x (height + 1)`.

* **Luật nét cắt (`GridSeamSlasher`):**
  * Bắt đầu và kết thúc trên viền ngoài của bounding box (`vx == 0 || vx == w || vy == 0 || vy == h`).
  * Hỗ trợ **cắt thẳng** (1 trục) và **cắt chữ L 90°** (tối đa 1 lần đổi trục, khóa bằng cờ `has_turned`).
  * **Backtrack thông minh:** kéo lùi về đỉnh trước đó sẽ pop đỉnh và tính lại `has_turned`, cho phép rẽ hướng mới mà không cần nhấc tay.
  * **Chống kẹt biên khi vuốt (`_all_on_same_border`):** trượt dọc theo cùng 1 cạnh biên xuất phát không bị khóa cứng trước khi đi vào bên trong khối.
* **Tương tác cảm ứng (`SlashInputController`):**
  * Bắt đỉnh rãnh nới rộng (`BORDER_START_MARGIN = 0.90`, `SNAP_RADIUS_FACTOR = 0.48`).
  * Nội suy các bước vuốt nhanh thành từng bước Manhattan `1` ô.
  * **Diagonal fallback:** khi kéo xiên sau lúc đã bẻ góc (`has_turned = true`), nếu trục ưu tiên bị khóa sẽ tự thử trục vuông góc còn lại để nét chữ L mượt trên màn hình cảm ứng.
* **Kiểm tra & Tách mảnh (`SlashBfsHelper`):**
  * Ánh xạ mỗi đoạn rãnh đi qua thành tường chặn giữa 2 ô kề nhau (`edge_key` dạng `"x0,y0|x1,y1"`).
  * Chạy **BFS / Flood Fill** trên các ô của khối gốc, bỏ qua cạnh có tường.
  * Chỉ hợp lệ khi **`connected_components == 2`** (chặn trường hợp cắt khối chữ U/Arch ra 3 mảnh rời).
  * Giữ nguyên `CellData`, chuẩn hóa mỗi mảnh con về `(0, 0)` nhưng giữ `parent_offset` để **Live Split Preview** tách 2 mảnh theo vector nối 2 trọng tâm (`10 px`).
  * Trả `slash_context`: `was_uncut`, `was_straight_cut`, `equal_sizes`, `cut_adjacent_count` (sẵn sàng cho Cổ vật v0.2).
* **Loại trùng (`enumerate_valid_splits`):** Duyệt toàn bộ cắt thẳng + tối đa `4` hướng L-cut tại mỗi đỉnh nội bộ (tối đa ~55 nhát cắt trên `4x5`), chuẩn hóa theo khóa **`min(ma, mb):max(ma, mb)`** với `ma = piece_a.to_board_mask(0, 0)` để không duyệt lặp `(A, B)` và `(B, A)`.

### 4.4. Deadlock Solver & Smart Block Spawner (`DeadlockSolver`, `GameController`)
* **Kiểm tra cặp mảnh (`can_place_pair`):**
  * Chạy mô phỏng bitwise thuần cả **2 thứ tự**: `A → clear_lines → B` và `B → clear_lines → A` (bỏ qua lượt 2 nếu 2 mảnh cùng hình dáng).
  * Thoát sớm (`early return true`) ngay khi tìm thấy 1 cách đặt hợp lệ.
  * Worst-case benchmark (duyệt cạn `2x5` + `3x3` trên bàn cờ vua 32 ô): **`~5–10 ms`** trên GDScript headless.
* **Chấm điểm độ chơi được (`evaluate_spawn_quality`):**
  * Đếm `playable_count` (tính cả 0-cắt) và `straight_count`; thoát sớm khi `straight_count >= 1 || playable_count >= 3` (`comfortable = true`).
* **Smart Block Spawner (`GameController._pick_piece`):**
  * Lượt thường: lấy ngẫu nhiên tối đa `5` mẫu khác nhau từ `BlockTemplates` (ưu tiên mẫu `comfortable`, nếu không có thì chọn mẫu `playable` có nhiều cách đặt nhất).
  * Lượt 1, ngay sau Boss slam, và **ngay sau Boss đánh thường thả 2 đá rác** (`guarantee_playable = true`): quét toàn bộ 14 mẫu theo offset ngẫu nhiên; nếu cực đoan cả 14 mẫu đều kẹt thì tự dọn vùng `3x3` dày gạch nhất **không trừ thêm máu** rồi chọn lại khối chơi được (chặn chồng đòn `-15 - 20 = -35 HP` trong 1 lượt).

**Hiệu quả đo trên 100 ván giả lập mỗi mức đầy bàn:**

| Mức đầy bàn | True Deadlock (Trước → Sau) | Ít cách cắt `≤ 2` (Trước → Sau) |
|---|---:|---:|
| 26/64 (~40%) | `0%` → **`0%`** | `6%` → **`0%`** |
| 34/64 (~53%) | `11%` → **`2%`** | `19%` → **`1%`** |
| 40/64 (~62%) | `20%` → **`4%`** | `24%` → **`4%`** |

### 4.5. Công thức Sát thương (`DamageCalculator`)
Chỉ kích hoạt khi hàng/cột bị xóa (`clear_count > 0`):

$$\text{Final DMG} = \text{round}\Big((\text{base\_cell\_dmg} + \text{line\_bonus} + \text{flat\_bonus}) \times \text{double\_mult} \times \text{combo\_mult} \times \text{uncut\_mult} \times \text{extra\_mult}\Big)$$

* **Sát thương nền (`CellData`):** `NORMAL = 5`, `SWORD = 15`, `DOUBLE = 5`, `GARBAGE = 0`.
* **`line_bonus`:** `cleared_cells.size() * 1 + max(0, clear_count - 1) * 10`.
* **`double_mult`:** `min(2^double_count, 16.0)` (cap **`x16`**).
* **`combo_mult`:** `1.0 + 0.2 * max(0, combo_streak - 1)`.
* **`uncut_mult`:** **`1.5`** nếu thả nguyên khối (`was_uncut == true`), ngược lại `1.0`.
* **`relic_modifiers`:** tham số tùy chọn (`flat_bonus`, `extra_mult`) để mở rộng Cổ vật ở v0.2 mà không đổi chữ ký hàm.

### 4.6. Vòng lặp Trận đấu & Auto-save (`GameController`, `BossController`, `SaveManager`)

```mermaid
stateDiagram-v2
    [*] --> READY: start_new_run()
    READY --> SLASHED: apply_cut() [Soft-Stuck check]
    SLASHED --> READY: undo_cut()
    READY --> READY: place whole (0-cut), turn ends
    SLASHED --> PIECE_1_PLACED: place Piece 1 (locked)
    PIECE_1_PLACED --> READY: place Piece 2, turn ends
    PIECE_1_PLACED --> READY: Mid-turn Stuck -> Boss Slam (-20 HP, 3x3)
    READY --> READY: True Deadlock -> Boss Slam (-20 HP, 3x3)
    READY --> VICTORY: Boss HP <= 0
    SLASHED --> VICTORY: Boss HP <= 0 (skip Mid-turn Stuck)
    PIECE_1_PLACED --> VICTORY: Boss HP <= 0
    READY --> DEFEAT: Player HP <= 0
    PIECE_1_PLACED --> DEFEAT: Player HP <= 0
```

* **Thứ tự ưu tiên thắng:** Ngay khi bất kỳ mảnh nào (kể cả Mảnh 1) đưa `boss.hp <= 0`, game kết thúc **VICTORY ngay lập tức** — bỏ qua kiểm tra Mid-turn Stuck và bỏ qua lượt Boss.
* **Không có Undo Mảnh 1:** Một khi đặt Mảnh 1 lên bàn 8x8, icon `↩` ẩn và nước đi bị khóa cứng.
* **Auto-save (`SaveManager`):** Lưu JSON (`save_version = 1`) vào `user://block_slash_autosave.json` sau mỗi bước quan trọng (vào lượt mới, cắt khối, hủy cắt, đặt Mảnh 1, sau khi Boss đánh/đập). Đọc bằng `JSON.new().parse()` để xử lý file hỏng/lệch version an toàn không crash và không spam log lỗi. Tự xóa file save khi `VICTORY`/`DEFEAT` hoặc Restart.

### 4.7. UX Mobile & Âm thanh thủ tục
* **Bố cục Thớt cắt tối giản (`CuttingBoardView`):** Bỏ thanh nút dưới đáy để dành trọn `32%` chiều cao cho vuốt ngón cái. Icon **`↩` (Undo Cut)** đặt ở góc phải trên bên trong khung Thớt cắt (chỉ hiện ở pha `SLASHED`). Khi khối gốc đặt vừa nguyên vẹn (`can_drag_whole == true`), **nhấn giữa ô khối gốc và kéo thẳng lên** (hoặc kéo vượt mép trên khi chưa cắt hợp lệ) sẽ nhấc nguyên khối (`x1.5`).
* **Cached Hover Preview (`BoardView`):** Khóa cache theo `(piece_instance_id, gx, gy, combo_streak, was_uncut)` — chỉ chạy `preview_clear` và `DamageCalculator` khi tọa độ snap đổi.
* **Touch Offset (`DragDropController`):** Nâng khối đang kéo cao hơn đầu ngón tay **`1.75` ô** để không che Ghost Preview; thả hụt sẽ tween đàn hồi (`0.16s`, `TRANS_BACK`) về Thớt cắt.
* **Anti-Misclick (`ResultPopup`):** Khóa nút **Chơi lại** trong **`0.7s`** đầu sau khi hiện popup Thắng/Thua.
* **Procedural SFX (`ProceduralSfx`):** `AudioStreamGenerator` (`22050 Hz`) tổng hợp sóng sin + nhiễu ngắn có fade-in/fade-out (`slash_snap`, `place_piece`, `line_clear` tăng pitch theo combo, `boss_hit`, `victory`, `defeat`). Lưu cấu hình Mute vào `user://block_slash_settings.json` và tự tắt khi `DisplayServer.get_name() == "headless"`.

---

## 5. Kiểm thử Headless & Export APK

### Chạy toàn bộ 6 bộ test (tổng **505 assertions, 0 failed**)
```powershell
$godot = (Get-Command Godot_v4.8-stable_win64_console.exe).Source
& $godot --headless --path . --script tests/run-core-tests.gd    # 117 passed
& $godot --headless --path . --script tests/run-phase2-tests.gd  # 242 passed + benchmark (8.386 ms)
& $godot --headless --path . --script tests/run-phase3-tests.gd  # 28 passed
& $godot --headless --path . --script tests/run-phase4-tests.gd  # 35 passed
& $godot --headless --path . --script tests/run-v02a-tests.gd    # 54 passed
& $godot --headless --path . --script tests/run-v02b-tests.gd    # 29 passed + Ironclad benchmark (6.257 ms)
```

### Chạy game & Export Android APK
```powershell
# Mở chạy thử trực tiếp
Godot_v4.8-stable_win64.exe --path .

# Export Debug APK (arm64-v8a + armeabi-v7a)
Godot_v4.8-stable_win64_console.exe --headless --path . --export-debug "Android" "builds/block-slash-v0.1.apk"

# Cài đè lên điện thoại qua USB
& "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe" install -r ".\builds\block-slash-v0.1.apk"
```
