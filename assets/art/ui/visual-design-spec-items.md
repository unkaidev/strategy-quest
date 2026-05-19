# Visual Design Spec — Item Icons (StrategyQuest)

**Phiên bản**: 1.0
**Ngày**: 2026-05-17
**Tác giả**: Art Director
**Trạng thái**: Sẵn sàng bàn giao cho pixel artist

---

## 1. Phong Cách Tổng Thể (Art Style Guide cho Items)

### 1.1 Định nghĩa Pixel Art Style

**Số màu tối đa:**
- Icon vũ khí và phòng thủ: tối đa 8 màu mỗi icon (bao gồm cả transparent)
- Icon tài nguyên: tối đa 6 màu mỗi icon (bao gồm cả transparent)

**Outline (đường viền):**
- Dùng outline 1px đơn màu tối (dark outline)
- Màu outline KHÔNG phải đen tuyệt đối (#000000) mà là phiên bản tối hơn của màu chủ đạo của từng item
  - Nỏ Thần: outline nâu đậm `#3D1F00`
  - Tường Đá: outline xám đậm `#1A1A1A`
- KHÔNG dùng outline trên viền trong (inner outline) — chỉ outline ngoài cùng

**Shading Approach:**
- 3 lớp sáng: highlight (màu sáng nhất), base (màu chính), shadow (màu tối nhất)
- Tỷ lệ: 1px highlight — 3-4px base — 1-2px shadow
- Nguồn sáng: trên-trái (top-left light source) — nhất quán cho tất cả icon
- Highlight: +30% luminance của màu base
- Shadow: -25% luminance, +10% saturation của màu base
- Kỹ thuật dithering (2×2 checkerboard) cho vùng chuyển tiếp gradient — chỉ ở Legend Wall và Cannon

**Góc nhìn:**
- Tất cả icon item trong UI: **2D flat, front-facing** (không isometric)
- Ngoại lệ: Map sprite (24×24 px) có thể có slight isometric tilt (10-15°) để hòa với bản đồ

**Anti-aliasing:** KHÔNG dùng — pixel art thuần. Godot import `filter: nearest`.

---

### 1.2 Personality của Từng Nhóm

**Nhóm Vũ Khí (Weapons) — Tinh tế, Lịch sử, Không bạo lực:**
- Cảm giác: Cổ vật quý giá được trưng bày, không phải công cụ chiến tranh
- Góc nhìn: Nhìn nghiêng 3/4 để thấy cấu trúc
- Màu sắc: Nâu gỗ ấm + vàng đồng + nâu da. Tránh đỏ hoặc màu máu
- Chi tiết: Nỏ Thần có cánh uốn cong gợi hình rồng nhỏ, Đại Bác có hoa văn khắc tinh tế
- Silhouette phải nhận ra ngay cả khi grayscale

**Nhóm Phòng Thủ (Defenses) — Cấu Trúc Kiến Trúc:**
- Cảm giác: Mô hình kiến trúc thu nhỏ
- Góc nhìn: Nhìn từ trước, hơi từ trên xuống (slight top-down angle)
- Tiến triển rõ ràng: Mỗi cấp phải TRÔNG cao hơn/dày hơn/phức tạp hơn cấp trước
- Tường Thần: phát sáng nhẹ, có biểu tượng hoa văn dân tộc ở giữa

**Nhóm Tài Nguyên (Resources) — Biểu Tượng Rõ Ràng, Đọc Được ở 14×14 px:**
- Mỗi icon PHẢI có silhouette khác nhau hoàn toàn (yêu cầu colorblind safety)
- Màu sắc khớp chính xác với màu trong `personal_resource_hud.gd`

---

## 2. Color Palette Cho Từng Item

### Quy đổi màu Godot Color sang Hex (từ `personal_resource_hud.gd`)

| Tài nguyên | Godot Color | Hex |
|---|---|---|
| Gỗ | `Color(0.60, 0.85, 0.45)` | `#99D973` |
| Đá | `Color(0.75, 0.75, 0.80)` | `#BFBFCC` |
| Sắt | `Color(0.50, 0.70, 0.95)` | `#80B3F2` |
| Vàng | `Color(0.95, 0.85, 0.30)` | `#F2D94D` |

---

### 2.1 Vũ Khí

**Nỏ Thần (Ballista)**

| Vai trò | Màu | Hex |
|---|---|---|
| Outline | Nâu đen | `#2E1200` |
| Shadow | Nâu đậm | `#5C2E00` |
| Base (gỗ) | Nâu vàng | `#8B5E1A` |
| Highlight (gỗ) | Vàng nhạt | `#C49A3C` |
| Base (dây cung) | Kem nâu | `#D4A96A` |
| Accent (đầu tên) | Vàng đồng | `#B8860B` |

**Máy Bắn Đá (Catapult)**

| Vai trò | Màu | Hex |
|---|---|---|
| Outline | Nâu đen | `#1A0D00` |
| Shadow | Nâu đậm | `#4A2800` |
| Base (gỗ thô) | Nâu đậm | `#6B3D1E` |
| Highlight (gỗ) | Nâu sáng | `#A0622D` |
| Base (đá đạn) | Xám xanh | `#7A7D8C` |
| Accent (dây/cơ) | Nâu kem | `#C4986A` |
| Metal (chốt) | Xám sáng | `#A8A8A8` |

**Đại Bác (Cannon)**

| Vai trò | Màu | Hex |
|---|---|---|
| Outline | Đen xanh | `#0D0D1A` |
| Shadow | Xanh đen | `#1F1F3D` |
| Base (kim loại) | Xanh xám | `#4A4A6B` |
| Mid-tone | Xanh nhạt | `#6B6B99` |
| Highlight | Xám bạc | `#ADADC4` |
| Base (bánh xe) | Nâu đậm | `#5C3A1A` |
| Accent (vành) | Nâu sáng | `#8B5E2A` |
| Highlight (vành) | Vàng nhạt | `#C49A3C` |

---

### 2.2 Phòng Thủ

**Hàng Rào (Fence)**

| Vai trò | Màu | Hex |
|---|---|---|
| Outline | Nâu đậm | `#3D1F00` |
| Shadow | Nâu tối | `#5C3A14` |
| Base (gỗ) | Vàng gỗ nhạt | `#C4893C` |
| Highlight | Kem vàng | `#E8C06A` |

Đơn giản có chủ đích — thể hiện sự yếu đuối của cấp phòng thủ thấp nhất.

**Tường Gỗ (Wood Wall)**

| Vai trò | Màu | Hex |
|---|---|---|
| Outline | Nâu đen | `#2E1200` |
| Shadow | Nâu tối | `#4A2800` |
| Base (gỗ) | Nâu đậm | `#7A4820` |
| Highlight | Nâu sáng | `#B06A30` |
| Accent (đinh) | Xám | `#8A8A8A` |

**Tường Đá (Stone Wall)**

| Vai trò | Màu | Hex |
|---|---|---|
| Outline | Xám đen | `#1A1A1A` |
| Shadow | Xám đậm | `#3D3D3D` |
| Base (đá) | Xám trung | `#787878` |
| Highlight | Xám sáng | `#B4B4B4` |
| Accent (vữa) | Xám nhạt | `#9A9A9A` |

**Tường Thần (Legend Wall)**

| Vai trò | Màu | Hex |
|---|---|---|
| Outline | Tím đen | `#1A0D2E` |
| Shadow | Tím đậm | `#3D1A5C` |
| Base (đá huyền bí) | Xám tím | `#6B5C8C` |
| Highlight (đá) | Tím xám nhạt | `#A899C4` |
| Glow inner | Vàng xanh | `#7DFFD4` |
| Glow outer | Xanh lam nhạt | `#4DC4FF` |
| Accent (hoa văn) | Vàng cổ | `#F2D94D` |

---

### 2.3 Tài Nguyên

**Gỗ (Wood)**

| Vai trò | Màu | Hex |
|---|---|---|
| Outline | Nâu đậm | `#3D2800` |
| Shadow | Nâu tối | `#5C3D14` |
| Base | Xanh lá nhạt | `#99D973` |
| Highlight | Xanh lá sáng | `#C4F299` |
| Vân gỗ | Nâu ấm | `#8B5E1A` |

**Đá (Stone)**

| Vai trò | Màu | Hex |
|---|---|---|
| Outline | Xám đen | `#2E2E2E` |
| Shadow | Xám đậm | `#4A4A52` |
| Base | Xanh xám nhạt | `#BFBFCC` |
| Highlight | Xanh xám sáng | `#DCDCE8` |
| Vân đá | Xám tối | `#8C8C99` |

**Sắt (Iron)**

| Vai trò | Màu | Hex |
|---|---|---|
| Outline | Xanh đậm | `#1A2E52` |
| Shadow | Xanh tối | `#2E4A7A` |
| Base | Xanh dương nhạt | `#80B3F2` |
| Highlight | Xanh dương sáng | `#B3D4FF` |
| Lỗ bánh răng | Xanh tím đậm | `#3D4A8C` |

**Vàng (Gold)**

| Vai trò | Màu | Hex |
|---|---|---|
| Outline | Vàng đậm | `#7A5C00` |
| Shadow | Cam đậm | `#B87800` |
| Base | Vàng sáng | `#F2D94D` |
| Highlight | Vàng trắng | `#FFF0A0` |
| Họa tiết | Cam vàng | `#CC9900` |

---

## 3. ASCII Pixel Art Preview (16×16 Grid)

**Ký hiệu:** `.` = transparent, `O` = highlight, `X` = base, `#` = shadow, `@` = outline, `=` = accent

### 3.1 Nỏ Thần (Ballista) — Nhìn nghiêng 3/4

```
. . . . . . . O @ . . . . . . .
. . . . . . O X @ . . . . . . .
. . . . . O X X @ . . . . . . .
. . . @ @ X X X @ @ . . . . . .
. . @ X X X X X X X @ . . . . .
. @ X X # # X X X X X @ . . . .
@ X X # # . X X X X X X @ . . .
@ X # . . . . # X X X = @ . . .
@ X X # # . X X X X X X @ . . .
. @ X X # # X X X X X @ . . . .
. . @ X X X X X X X @ . . . . .
. . . @ @ X X X @ @ . . . . . .
. . . . . O X X @ . . . . . . .
. . . . . . O X @ . . . . . . .
. . . . . . . @ . . . . . . . .
. . . . . . . . . . . . . . . .
```

### 3.2 Tường Đá (Stone Wall) — Nhìn từ trước

```
. . @ @ @ @ @ @ @ @ @ @ @ @ . .
. @ X O X O X O X O X O X O @ .
. @ X # X # X # X # X # X # @ .
. @ @ @ @ @ @ @ @ @ @ @ @ @ @ .
. @ # # # # # # # # # # # # @ .
. @ O X O X O X O X O X O X @ .
. @ X # X # X # X # X # X # @ .
. @ @ @ @ @ @ @ @ @ @ @ @ @ @ .
. @ # # # # # # # # # # # # @ .
. @ O X O X O X O X O X O X @ .
. @ X # X # X # X # X # X # @ .
. @ @ @ @ @ @ @ @ @ @ @ @ @ @ .
. @ # # # # # # # # # # # # @ .
. @ X X X X X X X X X X X X @ .
. . @ @ @ @ @ @ @ @ @ @ @ @ . .
. . . . . . . . . . . . . . . .
```

### 3.3 Icon Gỗ (Wood) — Thanh gỗ nằm ngang

```
. . . . . . . . . . . . . . . .
. . . . . . . . . . . . . . . .
. . @ @ @ @ @ @ @ @ @ @ @ . . .
. @ O O O O O O O O O O O @ . .
. @ X X X X X X X X X X X @ . .
. @ X = . = . = . = . = X @ . .
. @ X # X # X # X # X # X @ . .
. @ # # # # # # # # # # # @ . .
. . @ @ @ @ @ @ @ @ @ @ @ . . .
. . . . . . . . . . . . . . . .
. . . . . . . . . . . . . . . .
. . . . . . . . . . . . . . . .
. . . . . . . . . . . . . . . .
. . . . . . . . . . . . . . . .
. . . . . . . . . . . . . . . .
. . . . . . . . . . . . . . . .
```

### 3.4 Icon Vàng (Gold) — Đồng xu tròn

```
. . . . . @ @ @ @ @ @ . . . . .
. . . @ @ X O O O X @ @ . . . .
. . @ X X O O O O O X X @ . . .
. @ X O O O = = O O O O X @ . .
. @ X O O = # # = O O O X @ . .
@ X O O = # . # = O O O O X @ .
@ X O O = # . # = O O O O X @ .
@ X O O = # # = O O O O O X @ .
@ X O O O = = O O O O O O X @ .
. @ X O O O O O O O O O X @ . .
. @ X X O O O O O O O X X @ . .
. . @ X X O O O O O X X @ . . .
. . . @ @ X O O O X @ @ . . . .
. . . . . @ @ @ @ @ @ . . . . .
. . . . . . . . . . . . . . . .
. . . . . . . . . . . . . . . .
```

---

## 4. Animation Spec Cho 64×64 Shop Icons

**FPS**: 8 FPS | **Số frame**: 4 | **Duration**: 0.5s/chu kỳ | **Loop**: vô hạn

### Vũ Khí — Animation "Rung nhẹ"

| Frame | Thời gian | Mô tả |
|---|---|---|
| Frame 1 | 0ms | Vị trí gốc |
| Frame 2 | 125ms | Dịch lên 1px, highlight chớp +1 shade |
| Frame 3 | 250ms | Trở về vị trí gốc |
| Frame 4 | 375ms | Dịch xuống 1px, shadow +1 shade |

- **Nỏ Thần**: Dây cung rung trái-phải 1px ở Frame 2 và 4
- **Đại Bác**: Frame 2 thêm 2-3px smoke puff (`#C8C8C8`, opacity 60%) tại miệng nòng

### Phòng Thủ — Animation "Pulse nhẹ"

| Frame | Thời gian | Mô tả |
|---|---|---|
| Frame 1 | 0ms | Vị trí gốc, màu chuẩn |
| Frame 2 | 125ms | Highlight cạnh trên +1 shade, scale 101% |
| Frame 3 | 250ms | Trở về gốc |
| Frame 4 | 375ms | Highlight -1 shade, scale 99% |

- **Tường Thần**: Glow pulse `#7DFFD4` ↔ `#4DC4FF`. Opacity viền ngoài: F1=50%, F2=100%, F3=50%, F4=20%

### Tài Nguyên — Animation "Bob nảy"

| Frame | Thời gian | Mô tả |
|---|---|---|
| Frame 1 | 0ms | Vị trí gốc |
| Frame 2 | 125ms | Dịch lên 2px, bóng đổ `#00000040` (3×1px) xuất hiện bên dưới |
| Frame 3 | 250ms | Trở về gốc, bóng biến mất |
| Frame 4 | 375ms | Dịch xuống 1px (squish) |

- **Vàng**: Frame 2 thêm 2px "shine spark" `#FFFFFF` góc trên-trái
- **Sắt**: Thay bob bằng rotation: F1=0°, F2=8°, F3=16°, F4=8°

---

## 5. Asset Pipeline Requirements

### 5.1 Sprite Sheet Layout (64px Shop Icons)

```
Tên file: ui_items_shop_spritesheet_64.png
Kích thước tổng: 256×1024 px (pad lên power-of-2)
Layout: 11 rows × 4 frames, mỗi cell 66×66 px (64px content + 1px padding mỗi bên)

     Frame1   Frame2   Frame3   Frame4
Row0 [weapon_ballista_64px × 4 frames]
Row1 [weapon_catapult_64px × 4 frames]
Row2 [weapon_cannon_64px × 4 frames]
Row3 [defense_fence_64px × 4 frames]
Row4 [defense_woodwall_64px × 4 frames]
Row5 [defense_stonewall_64px × 4 frames]
Row6 [defense_legendwall_64px × 4 frames]
Row7 [res_wood_64px × 4 frames]
Row8 [res_stone_64px × 4 frames]
Row9 [res_iron_64px × 4 frames]
RowA [res_gold_64px × 4 frames]
```

### 5.2 Naming Convention

```
assets/art/ui/items/
  item_{name}_normal_32.png
  item_{name}_disabled_32.png
  item_{name}_locked_32.png

  res_{name}_normal_14.png

  ui_lock_overlay_16.png
  ui_lock_overlay_8.png

assets/art/ui/shop/
  ui_items_shop_spritesheet_64.png

assets/art/map/items/
  map_weapon_{name}_normal_24.png
  map_defense_{name}_normal_24.png
```

Tên hợp lệ: `ballista`, `catapult`, `cannon`, `fence`, `woodwall`, `stonewall`, `legendwall`, `wood`, `stone`, `iron`, `gold`

### 5.3 Godot Import Settings

```
compress/mode: Lossless
flags/filter: false          ← QUAN TRỌNG: nearest-neighbor
flags/mipmaps: false
flags/repeat: false
format: RGBA8
process/fix_alpha_border: true
detect_3d: false
```

---

## 6. State Variations

### Normal
Render đầy đủ palette như định nghĩa ở Mục 2.

### Disabled (Thiếu tài nguyên)
Godot runtime: `modulate = Color(0.55, 0.55, 0.55, 0.70)` trên TextureRect.
File static 32px: Giảm saturation 20%, luminance 60%, opacity 70%.

### Locked (Không phải Initiator)
Bước 1 — Tối hóa: Grayscale hoàn toàn + luminance 35% + opacity 50%.
Bước 2 — Lock Overlay: Thêm `ui_lock_overlay_16.png` (cho icon 32px) hoặc `ui_lock_overlay_8.png` (cho icon 14px) căn giữa, lệch xuống 2px.

**Lock Icon 8×8 ASCII:**
```
. @ @ @ @ @ . .
. @ X X X @ . .
. @ X . X @ . .
@ @ # # # @ @ .
@ # # # # # @ .
@ # @ . @ # @ .
@ # @ . @ # @ .
. @ # # # @ . .
```

---

## 7. Checklist Bàn Giao Cho Pixel Artist

### Nhóm A — Shop Sprite Sheet (Ưu tiên 1)
- [ ] `ui_items_shop_spritesheet_64.png` — 256×1024 px, 11 items × 4 frames

### Nhóm B — Static Icons 32px (Ưu tiên 2)
Mỗi item cần 3 file (normal / disabled / locked):
- [ ] `item_ballista_normal_32.png` + disabled + locked
- [ ] `item_catapult_normal_32.png` + disabled + locked
- [ ] `item_cannon_normal_32.png` + disabled + locked
- [ ] `item_fence_normal_32.png` + disabled + locked
- [ ] `item_woodwall_normal_32.png` + disabled + locked
- [ ] `item_stonewall_normal_32.png` + disabled + locked
- [ ] `item_legendwall_normal_32.png` + disabled + locked *(có glow)*

Tổng: 21 file PNG

### Nhóm C — HUD Resource Icons 14px (Ưu tiên 3)
- [ ] `res_wood_normal_14.png` — hình chữ nhật nằm ngang
- [ ] `res_stone_normal_14.png` — hình tảng đá không đều
- [ ] `res_iron_normal_14.png` — hình bánh răng (tối thiểu 4 răng)
- [ ] `res_gold_normal_14.png` — hình tròn với dấu khía ở viền

**QA Colorblind Check**: Submit bản grayscale preview — 4 icon phải phân biệt nhau chỉ qua silhouette.

### Nhóm D — Map Sprites 24px (Ưu tiên 4)
- [ ] `map_weapon_ballista_normal_24.png`
- [ ] `map_weapon_catapult_normal_24.png`
- [ ] `map_weapon_cannon_normal_24.png`
- [ ] `map_defense_fence_normal_24.png`
- [ ] `map_defense_woodwall_normal_24.png`
- [ ] `map_defense_stonewall_normal_24.png`
- [ ] `map_defense_legendwall_normal_24.png`

### Nhóm E — Lock Overlay (Dùng chung)
- [ ] `ui_lock_overlay_16.png` — đè lên icon 32px
- [ ] `ui_lock_overlay_8.png` — đè lên icon 14px

### TỔNG: 35 file PNG

---

### Quy tắc quan trọng nhất cho Pixel Artist

1. Nguồn sáng luôn từ trên-trái cho tất cả icon
2. Không dùng anti-aliasing
3. Outline 1px ngoài, KHÔNG inner outline
4. Tường Thần là icon duy nhất được phép dùng màu neon/glow
5. Không sáng tạo màu mới ngoài palette đã định nghĩa trong Mục 2
6. Downsample 24px map sprites thủ công — không dùng auto-scale
7. Tool đề xuất: Aseprite (lưu .aseprite gốc, xuất PNG)

**Thứ tự làm việc đề xuất:**
1. 4 resource icons 14px → kiểm tra colorblind ngay
2. Scale lên 32px, thêm detail
3. 7 item icons 32px normal state
4. Tạo disabled và locked variation
5. Scale lên 64px, thêm animation → ghép sprite sheet
6. Scale xuống 24px cho map sprites

---

*Phối hợp với:*
- `design/gdd/item-ui-ux-spec.md` — UX flows và wireframes
- `design/gdd/weapon-defense.md` — business rules đầy đủ
- `src/ui/game/personal_resource_hud.gd` — màu sắc tài nguyên hiện tại
