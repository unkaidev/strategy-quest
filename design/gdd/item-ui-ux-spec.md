# UX Spec: Item Display System — StrategyQuest

**Phiên bản**: 1.0
**Ngày**: 2026-05-17
**Tác giả**: UX Designer
**Phạm vi**: Shop UI, Personal Resource HUD, Purchase Veto UI, Castle Equipment UI, Inventory Display
**Liên quan**: `assets/art/ui/visual-design-spec-items.md`, `design/gdd/weapon-defense.md`

---

## 1. User Flow

### 1.1 Flow Tổng Quan (Từ HUD Đến Kết Quả Mua)

```
[GAME HUD — Team IDLE]
        |
        | Player nhấn nút "Cửa hàng"
        v
[Kiểm tra điều kiện]
   |              |
   | IDLE         | Không IDLE (1+ người đang quiz)
   v              v
[SHOP UI]       [Nút grayed out + tooltip "Team chưa IDLE"]
   |
   | Người dùng browse items
   | (Scroll, hover để xem chi tiết)
   |
   | Player là Highest Contributor?
   |    |                  |
   |    | Có               | Không
   |    v                  v
   | [Item clickable]   [Item locked — tooltip: "Chỉ [Tên] mới có thể mua"]
   |    |
   |    | Click item → kiểm tra tài nguyên
   |    |    |                    |
   |    |    | Đủ tài nguyên      | Không đủ
   |    |    v                    v
   |    | [Confirm dialog]     [Item mờ + tooltip thiếu tài nguyên]
   |    |    |
   |    |    | Confirm
   |    |    v
   |    | [PURCHASE VETO POPUP — 10 giây]
   |    |    |                        |
   |    |    | Có Veto                | Hết giờ / Đồng ý
   |    |    v                        v
   |    | [Hủy + thông báo]      [Trừ tài nguyên + thêm inventory]
   |                                  |
   |                             [Broadcast toast: "Team X: +Ballista"]
   v
[Quay về GAME HUD — HUD cập nhật]
```

### 1.2 Sub-Flow: Castle Equipment

```
[GAME HUD]
   |
   | Player tại vị trí lâu đài (hoặc chọn lâu đài trên bản đồ)
   | → Nhấn "Trang bị Phòng Thủ"
   v
[CASTLE EQUIPMENT UI — hiển thị lâu đài đang chọn]
   |
   | Browse 4 loại phòng thủ
   | Xem: DEF value, chi phí, so sánh với phòng thủ hiện tại
   |
   | Click defense item
   v
[PURCHASE VETO POPUP — tương tự Shop flow]
   |
   v
[Castle defense badge cập nhật trên bản đồ]
```

### 1.3 Sub-Flow: Xem Inventory

```
[GAME HUD]
   |
   | Hover vào weapon label → Tooltip inventory nhanh
   | Hoặc click "Kho vũ khí" → Inventory Panel slide-in từ phải
   v
[INVENTORY PANEL — read-only]
   Hiển thị: weapon slots × 3, defense slots × 3 castles
   Trạng thái: IN_INVENTORY / ATTACKING / DESTROYED
```

---

## 2. Wireframes ASCII

### 2.1 Item Card trong Shop UI (200×240 px)

```
┌─────────────────────────┐
│  ┌─────────────────┐    │
│  │                 │    │  ← Icon 2D: 64×64px (animated)
│  │   [ICON 64px]   │    │
│  │                 │    │
│  └─────────────────┘    │
│                         │
│  NỎ THẦN (Ballista)     │  ← Tên item, font 14px bold
│  ─────────────────────  │
│  ATK: 1,000             │  ← Stat chính, màu vàng #F2D94D
│                         │
│  Chi phí:               │
│  🪵 150  🪨 —  ⚙️ 20   │  ← Icon tài nguyên inline + số
│                         │
│  [Tài nguyên team]      │
│  🪵 200✅  ⚙️ 35✅      │  ← Xanh nếu đủ, đỏ nếu thiếu
│                         │
│  ┌─────────────────────┐│
│  │     MUA (150W+20I)  ││  ← Nút CTA
│  └─────────────────────┘│
└─────────────────────────┘
```

**4 trạng thái card:**

```
[Có thể mua]              border: #4CAF50, checkmark ✅ mỗi resource đủ, nút active
[Thiếu tài nguyên]        border: #888, ❌ resource thiếu màu đỏ, nút grayed out
[Đã sở hữu]               icon có badge "ĐÃ MUA" góc trên, nút "ĐÃ SỞ HỮU" disabled
[Bị khóa — không phải Initiator]   icon có lock overlay, "🔒 Chỉ [Tên] có thể mua"
```

---

### 2.2 Shop UI — Layout Toàn Màn Hình (860×600 px, căn giữa)

```
┌────────────────────────────────────────────────────────────────┐
│  CỬA HÀNG VŨ KHÍ & PHÒNG THỦ          🪵 200  🪨 80  ⚙️ 35  │
│  ──────────────────────────────────────────────────────────── │
│  [Tab: VŨ KHÍ ▼]  [Tab: PHÒNG THỦ]                           │
│                                                                 │
│  ┌──────────┐  ┌──────────┐  ┌──────────┐                     │
│  │ [ICON]   │  │ [ICON]   │  │ [ICON]   │                     │
│  │ NỎ THẦN  │  │MÁY BẮN ĐÁ│  │ ĐẠI BÁC  │                     │
│  │ ATK 1,000│  │ ATK 3,000│  │ ATK 8,000│                     │
│  │🪵150 ⚙️20│  │🪵250🪨30⚙️50│ │🪵400🪨50⚙️80│                  │
│  │  [MUA]   │  │ [MUA]    │  │ [MUA]    │                     │
│  └──────────┘  └──────────┘  └──────────┘                     │
│                                                                 │
│  ┌─────────────────────────────────────────────────────────┐   │
│  │  Khả năng mua: Minh (đóng góp cao nhất: 235 tài nguyên) │   │
│  └─────────────────────────────────────────────────────────┘   │
│                                           [ĐÓNG CỬA HÀNG]     │
└────────────────────────────────────────────────────────────────┘
```

Tab PHÒNG THỦ (4 items — 2×2 grid):
```
│  ┌──────────┐  ┌──────────┐  ┌──────────┐  ┌──────────┐      │
│  │ HÀNG RÀO │  │ TƯỜNG GỖ │  │ TƯỜNG ĐÁ │  │TƯỜNG THẦN│      │
│  │ DEF  200 │  │ DEF 1,000│  │ DEF 3,000│  │ DEF 8,000│      │
│  └──────────┘  └──────────┘  └──────────┘  └──────────┘      │
```

---

### 2.3 Personal Resource HUD (360×56 px, bottom-center)

```
┌──────────────────────────────────────────────────────────────┐
│  TEAM ĐỎ                                                     │
│  ⚡ 8/10  ████████░░                                         │
│  💰 45   🪵 200   🪨 80   ⚙️ 35                              │
│  VK: Nỏ Thần   Lâu đài: [Cổ Loa: Tường Đá] [Thăng Long: —] │
└──────────────────────────────────────────────────────────────┘
```

Resource icon inline: TextureRect 14×14 px + Label, theo pattern `_build_team_slot()` hiện tại.

---

### 2.4 Purchase Veto Popup (480×320 px, căn giữa, overlay opacity 0.85)

```
┌─────────────────────────────────────────────────────────┐
│  ⏱️ ĐANG CHỜ XÁC NHẬN                        [8.2s]     │
│  ████████████████████████░░░░░░  ← countdown bar        │
│  (xanh lá → vàng → đỏ theo thời gian còn lại)          │
│                                                          │
│  "Minh" muốn mua:                                       │
│  ┌──────────────────────────────────────────────────┐   │
│  │  ┌──────┐   NỎ THẦN (Ballista)                   │   │
│  │  │ICON  │   ATK: 1,000                           │   │
│  │  │32px  │   Chi phí: 🪵 150 + ⚙️ 20              │   │
│  │  └──────┘   Kho: 🪵 200 ✅  ⚙️ 35 ✅             │   │
│  └──────────────────────────────────────────────────┘   │
│                                                          │
│  Trạng thái vote:                                        │
│  • Minh (đề xuất)    ─── đã đề xuất                    │
│  • An                ─── đang chờ...                    │
│  • Hùng              ─── đang chờ...                    │
│                                                          │
│  ┌────────────────┐      ┌──────────────────────────┐   │
│  │  ✅ ĐỒNG Ý     │      │  ❌ VETO (Giữ 0.5s)      │   │
│  └────────────────┘      └──────────────────────────┘   │
│  Không vote = tự động Đồng ý khi hết giờ                │
└─────────────────────────────────────────────────────────┘
```

Nút VETO yêu cầu hold 0.5s để tránh nhấn nhầm — hiển thị thanh tiến độ nhỏ trong nút.

---

### 2.5 Castle Equipment UI (560×400 px)

```
┌─────────────────────────────────────────────────────────┐
│  TRANG BỊ PHÒNG THỦ — Thành Cổ Loa                     │
│                                                          │
│  Phòng thủ hiện tại:                                    │
│  ┌────────────────────────────────────────────────────┐ │
│  │  [ICON 48px]  Tường Gỗ (Wood Wall)  DEF: 1,000    │ │
│  └────────────────────────────────────────────────────┘ │
│                                                          │
│  Nâng cấp / Thay thế:                                   │
│  ┌──────────┐  ┌──────────┐  ┌──────────┐  ┌──────────┐│
│  │ HÀNG RÀO │  │ TƯỜNG GỖ │  │ TƯỜNG ĐÁ │  │TƯỜNG THẦN││
│  │(yếu hơn) │  │[ĐANG CÓ] │  │  [CHỌN]  │  │ [CHỌN]   ││
│  └──────────┘  └──────────┘  └──────────┘  └──────────┘│
│                                                          │
│  ⚠️  Lưu ý: Tường Gỗ hiện tại sẽ bị xóa nếu thay thế  │
│                                          [HỦY]          │
└─────────────────────────────────────────────────────────┘
```

---

### 2.6 Inventory Slot — 3 Trạng Thái

```
IN_INVENTORY:   [ICON 32px]  Nỏ Thần  ATK: 1,000  ● Sẵn sàng    (chấm xanh)
ATTACKING:      [ICON pulse] Nỏ Thần  ATK: 1,000  ⚔️ Đang tấn công (màu vàng)
DESTROYED:      [ICON dim]   ──────── (trống)     ✕ Đã phá hủy  (màu đỏ mờ)
```

---

## 3. Kích Thước Icon 2D

| Context | Kích thước | Ghi chú |
|---|---|---|
| Shop card | 64×64 px | 4-frame idle animation, 8fps |
| HUD resource | 14×14 px | Static, silhouette rõ ràng |
| Veto popup / Inventory | 32×32 px | Static frame từ shop sprite sheet |
| Castle Equipment | 48×48 px | Scale từ shop sprite sheet |
| Map sprite | 24×24 px | Slight isometric tilt (10-15°) |
| Toast notification | 20×20 px | Static |

---

## 4. Interaction Patterns

### Mouse/Keyboard

```
MOUSE:
  Hover card        → Tooltip chi tiết (stats + lore ngắn)
  Click card        → Focus card + highlight
  Click [MUA]       → Confirm dialog (nếu đủ điều kiện)
  Scroll wheel      → Chuyển tab nếu focus ngoài grid

KEYBOARD:
  Tab / Shift+Tab   → Di chuyển focus giữa các card
  Arrow keys        → Di chuyển focus trong grid
  Enter / Space     → Kích hoạt nút đang focus
  E                 → Mở/đóng shop
  Escape            → Đóng shop
  Q / W             → Chuyển tab Vũ khí / Phòng thủ
```

### Gamepad

```
Left Stick / D-Pad   → Di chuyển focus
A (confirm)          → Kích hoạt nút
B (cancel)           → Đóng shop
LB / RB              → Chuyển tab
Y                    → Mở Inventory
Start                → Đóng shop
```

**Focus trap**: Khi Shop UI mở, focus bị giữ trong Shop. Pattern: `character_modal.gd:_setup_focus_trap()`

**Veto Popup Gamepad**: Hold B (0.5s) để Veto — hiển thị "Giữ B để Veto" + thanh tiến độ trong nút.

---

## 5. Accessibility Requirements

| Yêu cầu | Cách thực hiện |
|---|---|
| Keyboard-only | Tab + Arrow + Enter + Escape đầy đủ |
| Gamepad-only | D-Pad + A/B/LB/RB + focus indicator rõ ràng |
| Font tối thiểu | Shop card tên: 14px, stat: 12px, HUD: 12px (dùng `SettingsManager.get_font_size()`) |
| Colorblind | Icon resource phân biệt bằng hình dạng, không chỉ màu |
| Không flash | Countdown dùng linear fill |

**State không phụ thuộc màu đơn thuần:**
- Đủ tài nguyên: xanh lá + ✅ icon
- Thiếu tài nguyên: đỏ + ❌ icon + underline đứt
- Đã sở hữu: xanh lam + badge "ĐÃ MUA" + border dày
- Bị khóa: xám + 🔒 icon
- VETO đang giữ: đỏ + thanh tiến độ trong nút

**Colorblind mode**: Subscribe `SettingsManager.colorblind_mode_changed` theo pattern `personal_resource_hud.gd:_on_colorblind_mode_changed`.

---

## 6. Data Game State Cần Đọc

### Shop UI

```
WeaponDefenseSystem:
  - WEAPON_DATA, DEFENSE_DATA         → catalog giá, tên, stats
  - team_weapons[team_id]             → item nào đã owned
  - get_highest_contributor(team_id)  → xác định Initiator

ResourceManager:
  - get_resources(team_id) → {wood, stone, iron}

GameState:
  - my_session_id, players[id]["team_id"]
  - match_state                        → chỉ mở khi PLAYING
  - gold[team_id]

QuizSystem (cần thêm API):
  - QuizSystem.is_team_idle(team_id) → bool   ← enable/disable nút Cửa hàng
```

### Purchase Veto Popup

```
WeaponDefenseSystem (qua signal):
  - purchase_proposed(team_id, initiator_id, item_type_key, is_weapon, timer)
  - purchase_result(team_id, approved, item_type_key, is_weapon, reason)
  - (cần thêm) purchase_vote_cast(team_id, voter_id, is_veto)   ← real-time vote display

Const:
  - VETO_WINDOW_SECONDS = 10.0   ← countdown từ thời điểm nhận purchase_proposed
```

### Castle Equipment UI

```
WeaponDefenseSystem:
  - get_castle_defense_type(castle_id)
  - get_castle_defense_value(castle_id)

MapManager:
  - get_castle_owner(castle_id)
  - all_locations()["castle_id"]["display_name"]
```

### Inventory Display

```
WeaponDefenseSystem:
  - team_weapons[team_id]             → Dict { WeaponType: ItemState }
  - castle_defenses                   → Dict { castle_id: DefenseType }

Signals realtime:
  - inventory_updated(team_id)
  - castle_defense_updated(castle_id, defense_type)
```

---

## 7. Ghi Chú Bàn Giao

### Cho Art Director
- Xem: `assets/art/ui/visual-design-spec-items.md`
- Cần 35 file PNG: 7 item icons × 3 states (32px) + 4 resource icons (14px) + sprite sheet (64px) + map sprites (24px) + lock overlays

### Cho UI Programmer
- File mới cần tạo: `src/ui/game/shop_ui.gd`, `src/ui/game/castle_equipment_ui.gd`
- Pattern tham chiếu focus trap: `character_modal.gd:_setup_focus_trap()`
- Nút VETO: implement bằng `button_down/button_up` timing, KHÔNG dùng `pressed` signal
- Tất cả font size qua `SettingsManager.get_font_size(base)` — không hardcode
- Disabled state dùng `modulate = Color(0.55, 0.55, 0.55, 0.70)` runtime
- Purchase Veto popup: cần signal `purchase_vote_cast` mới trong `weapon_defense.gd`
