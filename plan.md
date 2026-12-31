# Game Design Document & Technical Spec: Block Slash

* **Tên dự án (Working Title):** Block Slash
* **Tên gợi ý trên Store (ASO):** *Block Slash: Cut & Clear* hoặc *Block Slash: Boss Roguelike*

## 1. Tổng quan dự án (Project Overview)

* **Thể loại:** Polyomino Puzzle (Xếp khối 8x8) kết hợp Roguelike đánh Boss.
* **Nền tảng & Trải nghiệm:** Mobile màn hình dọc (Portrait), chơi bằng **1 ngón cái (One-hand)**, thời lượng 1 lượt chạy (run) ngắn **5–10 phút**, hỗ trợ chơi **Offline**.
* **Tech Stack & Engine:** **Godot 4 (GDScript)** — thiết kế màn hình dọc Mobile (`720x1280`, stretch `canvas_items`), export trực tiếp ra **Android / iOS / Web** từ 1 codebase duy nhất.
* **Định hướng đồ họa (Art Direction):** 2D tối giản, màu sắc tương phản cao, icon nét dày dễ đọc trên lưới 8x8; tập trung vào cảm giác tay (procedural juice: hit-stop, rung nhẹ, vệt sáng chém tách khối, âm thanh tăng cao độ) trước khi nâng cấp đồ họa ở các giai đoạn sau.
* **Điểm khác biệt cốt lõi (USP - Slice & Fit):** Thay vì chờ game chia sẵn các khối cố định (dễ gây cảm giác bị ép thua), người chơi nhận **1 khối lớn (7–10 ô)** và **tự chém cắt thành đúng 2 mảnh** để giải bài toán không gian trên bàn cờ 8x8 có sẵn gạch, đồng thời tối ưu sát thương đánh Boss.

## 2. Bố cục màn hình dọc (Portrait UI Layout)

Tỷ lệ phân bổ từ trên xuống dưới nhằm tối ưu tầm với của ngón cái:

1. **Khu vực Boss (~20% trên cùng):**
   * Hình ảnh Boss, Thanh máu (HP), **Bộ đếm lượt + Ý định chiêu tiếp theo (Public Intent)** hiển thị công khai.
   * Thanh máu (HP) & Khiên (Shield) của người chơi.
   * Hàng Cổ vật (Relics) đang sở hữu.
2. **Bàn cờ chính (~45–50% ở giữa):**
   * Lưới vuông **8x8** (64 ô).
   * Khởi tạo sẵn khoảng **35–45% số ô** là gạch ngẫu nhiên ngay từ đầu ván để tạo thế giải đố tức thì.
3. **Thớt cắt (~30–35% dưới cùng):**
   * Hiển thị duy nhất **1 khối gạch lớn** (nằm trong khung tối đa 4x4 hoặc 4x5).
   * Nút **Hủy cắt (Undo Cut)** và khu vực hiển thị trạng thái lượt.

## 3. Vòng lặp Gameplay cốt lõi (Core Loop)

1. **Khởi tạo trận đấu:** Sinh bàn cờ 8x8 với ~35–45% gạch có sẵn (có thể bao gồm gạch đặc biệt hoặc Điểm yếu của Boss).
2. **Nhận khối lớn:** Sinh 1 khối ngẫu nhiên kích thước **7–10 ô** trên Thớt cắt; mỗi ô mang thuộc tính/sát thương riêng.
3. **Chém cắt khối (Slash):** Người chơi vuốt chẻ khối lớn thành **đúng 2 mảnh** (hoặc giữ nguyên khối nếu muốn thả thẳng).
4. **Đặt mảnh (Fit):** Kéo thả **cả 2 mảnh** lên bàn cờ 8x8 trong cùng một lượt.
   * Khi kéo, mảnh hiển thị cao hơn đầu ngón tay **1.5–2 ô (Touch Offset)**.
   * Hiển thị bóng mờ (Ghost Preview), làm sáng hàng/cột sắp nổ và dự báo tổng sát thương.
5. **Xóa hàng & Tính sát thương:** Hàng/cột lấp đầy 8 ô sẽ nổ và gây sát thương vào Boss.
6. **Lượt của Boss:** Sau khi đặt xong lượt, bộ đếm của Boss giảm 1. Khi về 0, Boss thực hiện chiêu thức đã báo trước (gây sát thương lên HP người chơi, thả gạch rác, khóa ô, hoặc cản trở luật cắt).
7. **Tiến trình Roguelike:** Hạ gục Boss → Chọn **1 trong 3 nâng cấp** (Cổ vật, nâng cấp ô, hiệu ứng mới) → Sang tầng Boss tiếp theo.

## 4. Luật chi tiết cơ chế Chẻ Khối (Block Slash Rules)

### 4.1. Luật đường cắt hợp lệ

* Người chơi được dùng tối đa **1 đoạn cắt ngang + 1 đoạn cắt dọc** có chiều dài bất kỳ (hoặc chỉ 1 nét ngang/dọc duy nhất).
* **2 dạng nhát cắt hợp lệ:**
  1. **Cắt thẳng:** 1 đường ngang hoặc 1 đường dọc xuyên qua khối.
  2. **Cắt bẻ góc 90° (Chữ L):** 1 đoạn ngang nối đầu với 1 đoạn dọc đi từ một mép ngoài sang một mép ngoài khác.
* **Điều kiện bắt buộc:** Kết quả cắt phải tạo ra **đúng 2 thành phần liên thông (2 mảnh liền khối)**. Nếu tạo ra 1 mảnh (chưa cắt đứt) hoặc $\ge 3$ mảnh rời thì báo đỏ và không cho cắt.

### 4.2. Các luật khóa chiều sâu chiến thuật

* **Bắt buộc đặt cả 2 mảnh trong cùng 1 lượt:** Chặn chiến thuật lách luật cắt lẻ ô 1x1; khuyến khích chiến thuật *"Cắt để Mảnh 1 phá hàng, mở khoảng trống đặt Mảnh 2"*.
* **Không xoay mảnh sau khi cắt (No-Rotate):** Giữ nguyên hướng gốc của 2 mảnh sau khi tách để hướng bẻ góc chữ L mang ý nghĩa chiến thuật.
* **Tùy chọn "0 nhát cắt" (Thả nguyên khối):** Nếu bàn 8x8 đủ rộng để đặt thẳng khối gốc 7–10 ô mà không cắt, nhận thưởng sát thương Trọng Kích (dự kiến `x1.5` – `x2.0`).
* **Hủy cắt miễn phí (Undo Cut):** Cho phép ghép lại khối gốc để cắt đường khác miễn là chưa đặt mảnh nào lên bàn cờ chính.

## 5. Điều kiện Thua & Xử lý Kẹt Bàn (Hybrid Lose Condition)

Kết hợp giữa **Thanh máu người chơi (HP)** và **Cơ chế phạt khi kẹt bàn**:

* **Thua cuộc (Game Over):** Xảy ra khi HP của người chơi giảm về `0`.
* **Không có Undo Mảnh 1:** Một khi đã thả **Mảnh 1** lên bàn cờ 8x8 thì nước đi đó được khóa cứng (không hoàn tác đặt mảnh).
* **Vẫn giữ Undo Cut (Hủy cắt):** Miễn là chưa đặt mảnh nào lên bàn cờ 8x8, người chơi vẫn được hủy vết cắt miễn phí (bao gồm trường hợp Soft-Stuck do cắt sai hướng).
* **Kẹt do cắt sai (Soft-Stuck):** Hai mảnh vừa cắt không đặt vừa lên bàn 8x8, nhưng khối gốc vẫn còn cách cắt khác đặt được → **Không phạt**, chỉ làm nổi bật nút **Undo Cut** để người chơi cắt lại.
* **Kẹt giữa lượt (Mid-turn Stuck) & Kẹt toàn phần (True Deadlock):** Cả hai trường hợp — *đầu lượt khối gốc không còn cách đặt 0-cắt hay 2-mảnh nào* (`True Deadlock`) hoặc *sau khi đặt Mảnh 1 xong, Mảnh 2 không còn chỗ đặt hợp lệ* (`Mid-turn Stuck`) — đều kích hoạt **Boss đập bàn**:
  * Trừ **`20 HP`** người chơi và reset chuỗi Combo về `0`.
  * Phá sạch vùng **`3x3`** dày gạch nhất (`BoardState.clear_3x3`).
  * Hủy khối/mảnh thừa và sinh khối mới sang lượt tiếp theo.
* **Ngoại lệ ưu tiên thắng (Phase 4):** Nếu Mảnh 1 vừa đặt đã ăn hàng làm Boss hết máu (`HP <= 0`), xử lý thắng ngay và bỏ qua kiểm tra Mid-turn Stuck.

## 6. Hệ thống Sát thương, Thuộc tính & Roguelike

### 6.1. Công thức tính sát thương (Chỉ tính khi ăn hàng/cột)

Ô gạch chỉ gây sát thương khi hàng hoặc cột chứa nó được lấp đầy và phá hủy:

$$\text{Total DMG} = \big(\sum \text{Cleared Cell DMG} + \text{Line/Combo Bonus}\big) \times \text{Multiplier}$$

#### Chỉ số tạm MVP v0.1 (Placeholder Stats)

| Hạng mục | Chỉ số tạm v0.1 | Ghi chú |
|---|---|---|
| **HP Người chơi** | `100` | Chưa có Shield/Heal trong v0.1 |
| **Boss mẫu** | HP `300`, chu kỳ `3 lượt` | Hết 3 lượt: đánh `15 DMG` + thả `2 gạch rác` vào ô trống ngẫu nhiên (nếu còn `< 2` ô trống thì thả tối đa số ô còn lại; gạch rác phá bình thường khi đầy hàng/cột, gây `0 DMG`) |
| **Phạt Kẹt bàn** (True / Mid-turn Deadlock) | `20 DMG` | Ngắt combo + phá sạch vùng `3x3` dày gạch nhất + cấp khối mới |
| **Ô Thường (Normal)** | `5 DMG` | Sát thương khi hàng/cột chứa nó bị phá |
| **Ô Kiếm (Sword)** | `15 DMG` | Ưu tiên giữ nguyên/ăn hàng sớm |
| **Ô Nhân điểm (`x2`)** | `5 DMG` nền + `x2` | Nhân đôi tổng sát thương hàng/cột bị phá (nhiều ô `x2` trong cùng 1 lần đặt sẽ nhân dồn: `x2`, `x4`...) |
| **Thưởng xóa nhiều hàng/cột (Multi-line)** | `+10 DMG` / đường | Áp dụng cho mỗi hàng/cột từ đường thứ 2 trở đi trong cùng 1 lần đặt |
| **Thưởng Combo** | `+5 DMG × (combo - 1)` | Áp dụng khi ăn hàng/cột liên tiếp qua các lượt |
| **Thưởng 0 nhát cắt (Thả nguyên khối)** | `x1.5` tổng sát thương | Áp dụng khi thả nguyên khối và có xóa hàng/cột |

*(Bộ số liệu cân bằng chi tiết sẽ được tinh chỉnh sau giai đoạn prototype v0.1).*

### 6.2. Các loại ô (Cell Types)

* **Ô Thường (Normal):** Sát thương nền cơ bản.
* **Ô Vũ khí / Kiếm (Sword):** Sát thương cao, mục tiêu ưu tiên giữ nguyên vẹn khi cắt.
* **Ô Nhân điểm (`x2`):** Nhân đôi sát thương của hàng/cột hoặc mảnh chứa nó khi bị phá.
* **Ô Phòng thủ / Hồi phục (Shield / Heal):** Tạo Khiên chặn đòn Boss hoặc hồi HP. *(Giai đoạn sau)*
* **Ô Đặc biệt của Boss:** Gạch Giáp, Gạch Đá rác, hoặc Ô Thép (không thể cắt xuyên qua cạnh). *(Giai đoạn sau)*

### 6.3. Hướng mở rộng Cổ vật (Relics) gắn với hành động Cắt

* *Lưỡi Dao Bén:* Các ô có cạnh nằm sát vết cắt được cộng thêm sát thương.
* *Cân Bằng Hoàn Hảo:* Cắt khối thành 2 mảnh có số ô bằng nhau sẽ tăng mạnh sát thương lượt đó.
* *Nhát Chém Độc Nhất:* Chỉ dùng 1 nét cắt thẳng (không bẻ góc) sẽ nhận thêm Khiên.
* *Mảnh Vỡ Hi Sinh:* Cho phép vứt bỏ 1 trong 2 mảnh sau khi cắt (1 lần/trận Boss).

## 7. Kiến trúc kỹ thuật cốt lõi (Technical Architecture)

### 7.1. Biểu diễn bàn cờ 8x8 bằng Bitboard 64-bit

* Sử dụng 1 số nguyên 64-bit không dấu (`uint64` / `ulong`) để biểu diễn trạng thái chiếm ô của bàn cờ 8x8.
* **Lợi ích:** Phép kiểm tra va chạm (`(board & pieceMask) == 0`), đặt mảnh (`board | pieceMask`), kiểm tra xóa hàng/cột và chạy thuật toán kiểm tra **True Deadlock** trên mọi đường cắt có thể đều thực hiện bằng bitwise operations với tốc độ tức thời, không gây giật lag trên mobile.
* Lưu song song một mảng `CellData[64]` để lưu thông tin thuộc tính và sát thương của từng ô.
* **Lưu ý triển khai Godot 4 (GDScript):** Kiểu `int` trong GDScript là số nguyên 64-bit có dấu (`bit 63` là bit dấu). Các phép `&`, `|`, `^`, `~`, `<<` hoạt động chính xác cho đủ 64 ô; cần **tránh dùng dịch phải số học `>>`** trên giá trị có thể bật `bit 63` (thay bằng kiểm tra mặt nạ `(board & (1 << idx)) != 0`).

### 7.2. Thuật toán Cắt theo Lưới Rãnh (Grid-Seam Algorithm)

* Khối gốc nằm trên lưới nhỏ tối đa `4x4` (16 ô) hoặc `4x5` (20 ô).
* Quản lý đường cắt trên **lưới đỉnh rãnh (seam vertices)** kích thước `(W+1) x (H+1)`.
* **Khóa luật ngay từ Input:**
  * Đường cắt bắt đầu từ một đỉnh rãnh ở mép ngoài.
  * Dùng biến cờ `hasTurned` (boolean). Khi người chơi đổi trục (Ngang ↔ Dọc) lần đầu, đặt `hasTurned = true` và khóa hướng di chuyển theo trục mới cho đến khi chạm mép ngoài.
  * Hỗ trợ vuốt ngược (backtrack) để hủy đoạn vừa vẽ.
* **Kiểm tra hợp lệ:** Xem các cạnh rãnh đã đi qua là tường chắn, chạy **BFS / Flood Fill** trên lưới ô của khối gốc:
  * `connectedComponents == 2` → Hợp lệ, tách thành 2 mảnh riêng biệt và kích hoạt **Live Split Preview** (tách nhẹ 2 mảnh ra 4–6px theo thời gian thực).
  * `connectedComponents != 2` → Không hợp lệ, tô đỏ đường cắt.

## 8. Tiêu chuẩn UX bắt buộc (Anti-1-Star Standards)

* **Không dùng đồng hồ đếm ngược (No Timer):** Tuyệt đối không tạo áp lực thời gian giả tạo.
* **Grid-Seam Snapping & Live Split Preview:** Đường cắt tự hút mượt vào rãnh giữa các ô và tách nhẹ 2 mảnh ngay khi đang kéo ngón tay.
* **Touch Offset:** Đẩy khối đang kéo lên cao hơn đầu ngón cái 1.5–2 ô.
* **Mid-level Auto-save:** Tự động tuần tự hóa (serialize) và lưu trạng thái bàn cờ cục bộ sau mỗi bước cắt/đặt để người chơi thoát app nghe điện thoại mở lại không bị mất ván.
* **Chống bấm nhầm (Input Cooldown):** Thêm độ trễ `0.6–0.8s` cho các nút hành động trên popup Thua/Hồi sinh.
* **Tôn trọng chế độ im lặng:** Luôn tuân thủ nút gạt im lặng của hệ điều hành.

## 9. Phạm vi triển khai MVP v0.1 (Build Scope)

Mục tiêu của v0.1 là kiểm chứng cảm giác tay (Core Feel) của vòng lặp: *Chém cắt khối 7–10 ô thành 2 mảnh → Đặt lên 8x8 → Ăn hàng đánh Boss*.

### In-Scope (Làm ngay trong v0.1 — Đã hoàn thành)

* [x] Lưới 8x8 dùng Bitboard 64-bit + khởi tạo sẵn ~35–45% gạch ngẫu nhiên.
* [x] Thớt cắt chứa 10–15 mẫu khối lớn cố định (7–10 ô) để test.
* [x] Cơ chế vuốt cắt (0 cắt / 1 thẳng / 1 chữ L) + BFS kiểm tra đúng 2 mảnh + Grid-Seam Snapping + Live Split Preview + nút Undo Cut.
* [x] Kéo thả 2 mảnh lên lưới 8x8 với Touch Offset, Ghost Preview, highlight hàng/cột sắp nổ và số sát thương dự kiến.
* [x] 3 loại ô cơ bản: Thường, Kiếm, `x2` (chỉ số tạm).
* [x] 1 Boss mẫu (`Stone Golem`, `600 HP`, đếm ngược 3 lượt đánh `15 DMG` + thả `2` gạch rác).
* [x] Bộ kiểm tra Soft-Stuck (nháy Undo Cut), Mid-turn Stuck và True Deadlock (Boss đập trừ `20 HP` + dọn vùng `3x3`).
* [x] Local Auto-save sau mỗi bước quan trọng (`user://block_slash_autosave.json`).

### Lộ trình v0.2 (Đã hoàn thành — Xem `plans/261231-2242-block-slash-v02/plan.md`)

* **v0.2a — Core Roguelike Run (`done`):**
  * Ô `SHIELD` (`+8` giáp) & `HEAL` (`+6 HP`, HP giữ xuyên tầng), cờ `is_steel` & `cut_adjacent`.
  * `CutConstraints` (`locked_axis`, `steel_cells`) đồng bộ `GridSeamSlasher`, `DeadlockSolver` & Smart Block Spawner.
  * Chuỗi 3 tầng Boss: `Stone Golem` (`550 HP`) → `Frost Warden` (`850 HP`, khóa 1 trục cắt) → `Ironclad` (`1200 HP`, ô Thép).
  * Kho 14 Cổ vật + màn hình chọn 1 trong 3 Cổ vật (`0.5s` cooldown) + Auto-save v2 (lưu cả trạng thái Draft).
* **v0.2b — Mobile Feel & Visual Polish (`done`):**
  * `HapticsManager` (4 mức rung), `ThemePalette` động 3 tầng (*Stone Cavern* / *Frost Cavern* / *Iron Forge*), shader `slash-glow.gdshader`, `GPUParticles2D`, floating `+DMG`, Boss white hit-flash.
  * `MainMenu` (`Continue` khi có save v2, `New Run`, SFX/Haptics toggle), hướng dẫn tương tác 3 bước (`TutorialOverlay`), icon app riêng (`assets/app-icon.svg`) & export **`block-slash-v0.2.apk`**.