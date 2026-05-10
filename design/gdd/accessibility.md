# Accessibility

**Last Updated**: 2026-04-05 (Approved)
**Status**: TIER 4 #6 | ✅ Approved

---

## Decisions Locked

| Gap | Quyết định |
|-----|-----------|
| G1 | 3 colorblind modes: Deuteranopia (đỏ-xanh lá) + Protanopia (đỏ) + Tritanopia (xanh-vàng) |
| G2 | Text size: 3 preset — Nhỏ (80%) / Vừa (100%) / Lớn (130%) |
| G3 | Không screen reader |
| G4 | Fixed controls — không input remapping |
| G5 | Không high contrast mode riêng — colorblind modes đủ |

---

## 1. Overview

Hệ thống Accessibility đảm bảo StrategyQuest có thể chơi được bởi học sinh có nhu cầu đặc biệt về thị giác trong môi trường lớp học. Gồm 2 tính năng chính: **Colorblind Mode** (3 chế độ: Deuteranopia, Protanopia, Tritanopia) điều chỉnh palette màu của toàn bộ game để phân biệt 3 team và các trạng thái UI không phụ thuộc vào màu sắc đơn thuần; và **Text Size Preset** (Nhỏ/Vừa/Lớn) cho phép học sinh hoặc giáo viên điều chỉnh cỡ chữ phù hợp với khoảng cách nhìn màn hình. Cả hai tùy chọn được cấu hình tại **Settings Screen** (trước khi vào lobby) và áp dụng toàn bộ UI ngay lập tức. Accessibility settings được lưu per-device (không sync qua mạng) — mỗi học sinh tự cấu hình thiết bị của mình.

---

## 2. Player Fantasy

Học sinh bị mù màu đỏ-xanh lá (Deuteranopia) vào Settings, chọn "Deuteranopia Mode" — ngay lập tức Team Đỏ chuyển sang **cam/vàng**, Team Xanh chuyển sang **xanh dương**, Team Vàng giữ nguyên. Badge lâu đài, team panel, unit icon — tất cả đều dùng palette mới. Học sinh đó có thể phân biệt 3 team rõ ràng như bao người khác, **không cảm thấy bị thiệt thòi**.

Giáo viên có lớp học chiếu màn hình lên bảng to — chọn text size "Lớn" trên máy host, toàn bộ chữ trong game to hơn 30%, học sinh ngồi cuối lớp vẫn đọc được tên team, tên lâu đài, con số tài nguyên. **Không ai bị bỏ lại phía sau vì không nhìn thấy màn hình.**

---

## 3. Detailed Rules

**Rule 1: Colorblind Modes — Color Palettes**

| Mode | Team Đỏ (TEAM_A) | Team Xanh (TEAM_B) | Team Vàng (TEAM_C) |
|------|------------------|---------------------|---------------------|
| Normal | #E53935 (đỏ) | #1E88E5 (xanh lá) | #FDD835 (vàng) |
| Deuteranopia | #E69F00 (cam) | #0072B2 (xanh dương) | #F0E442 (vàng nhạt) |
| Protanopia | #E69F00 (cam) | #56B4E9 (xanh trời) | #F0E442 (vàng nhạt) |
| Tritanopia | #D55E00 (đỏ nâu) | #009E73 (xanh ngọc) | #CC79A7 (hồng tím) |

*Palette dựa trên Wong (2011) colorblind-safe palette.*

**Rule 2: Colorblind Mode Scope**
Áp dụng cho tất cả elements sử dụng team color:
- Unit icon màu team
- Castle ownership badge
- Team panel background/border
- Veto countdown bar (team color indicator)
- Event log text (tên team có màu)
- RESULTS screen team ranking

**Rule 3: Text Size Presets**

| Preset | Scale | Font size base | Dùng khi |
|--------|-------|----------------|---------|
| Nhỏ | 80% | ~12px | Màn hình lớn, ngồi gần |
| Vừa | 100% | ~15px | Default — phù hợp hầu hết |
| Lớn | 130% | ~19px | Chiếu bảng, nhìn từ xa |

**Rule 4: Settings Persistence**
- Settings lưu vào `user://settings.cfg` per device
- Load tự động khi app khởi động
- Áp dụng ngay lập tức khi thay đổi trong Settings Screen — không cần restart
- Không sync qua network — mỗi device có settings riêng

**Rule 5: Settings Screen Access**
- Có thể truy cập từ: Startup Screen và Lobby Screen
- Không thể mở Settings khi đang PLAYING (tránh distraction)
- Host view và Student view đều có thể đổi settings độc lập

---

## 4. Formulas

**Formula 1: Team Color Lookup**
```
COLOR_PALETTE = {
  NORMAL:       { TEAM_A: "#E53935", TEAM_B: "#1E88E5", TEAM_C: "#FDD835" },
  DEUTERANOPIA: { TEAM_A: "#E69F00", TEAM_B: "#0072B2", TEAM_C: "#F0E442" },
  PROTANOPIA:   { TEAM_A: "#E69F00", TEAM_B: "#56B4E9", TEAM_C: "#F0E442" },
  TRITANOPIA:   { TEAM_A: "#D55E00", TEAM_B: "#009E73", TEAM_C: "#CC79A7" }
}

get_team_color(team_id) -> Color:
  RETURN COLOR_PALETTE[current_colorblind_mode][team_id]
```
**Dùng bởi:** tất cả UI elements render team color (badge, panel, unit icon, event log)

---

**Formula 2: Text Scale Apply**
```
TEXT_SCALE = { SMALL: 0.8, MEDIUM: 1.0, LARGE: 1.3 }

get_font_size(base_size: int) -> int:
  RETURN round(base_size × TEXT_SCALE[current_text_preset])

// Áp dụng cho toàn bộ UI khi preset thay đổi:
ON text_preset_changed(new_preset):
  FOR each text_node IN all_ui_text_nodes:
    text_node.font_size = get_font_size(text_node.base_font_size)
```

---

**Formula 3: Settings Save/Load**
```
// Save
config = ConfigFile.new()
config.set_value("accessibility", "colorblind_mode", current_colorblind_mode)
config.set_value("accessibility", "text_preset", current_text_preset)
config.save("user://settings.cfg")

// Load on startup
config.load("user://settings.cfg")
current_colorblind_mode = config.get_value("accessibility", "colorblind_mode", "NORMAL")
current_text_preset = config.get_value("accessibility", "text_preset", "MEDIUM")
```
**Default fallback:** NORMAL colorblind mode, MEDIUM text size nếu file không tồn tại.

---

## 5. Edge Cases

**EC1: Đổi colorblind mode giữa lobby**
- **Tình huống**: Học sinh đổi từ Normal → Deuteranopia khi đang trong Lobby
- **Xử lý**: Áp dụng ngay lập tức — tất cả team color trong Lobby (team panel, player badges) refresh với palette mới
- **Kết quả**: Không cần reload — hot-swap palette

**EC2: Đổi text size khi match đang PLAYING**
- **Tình huống**: Học sinh cố mở Settings trong PLAYING state
- **Xử lý**: Rule 5 — Settings Screen không mở được khi PLAYING. Nút Settings bị disabled
- **Kết quả**: Text size không thể thay đổi giữa trận — nhất quán UI

**EC3: settings.cfg bị corrupt hoặc không tồn tại**
- **Tình huống**: Lần đầu chạy app, hoặc file bị xóa
- **Xử lý**: Formula 3 fallback: `get_value(..., "NORMAL")` và `get_value(..., "MEDIUM")`
- **Kết quả**: App chạy với default settings — không crash

**EC4: Text size LARGE làm vỡ layout**
- **Tình huống**: Text 130% quá dài, bị tràn ra ngoài panel (ví dụ tên lâu đài "Kinh Thành Huế" quá dài)
- **Xử lý**: UI elements dùng `clip_content = true` + `text_overrun = TRIM_ELLIPSIS` — text bị cắt với "..." thay vì tràn
- **Kết quả**: Layout không vỡ ở bất kỳ preset nào

**EC5: 2 học sinh cùng thiết bị, khác nhu cầu**
- **Tình huống**: Trường hợp chia sẻ thiết bị — học sinh A cần Deuteranopia, học sinh B không cần
- **Xử lý**: Settings per-device — học sinh B tự đổi về Normal trong Settings Screen trước khi chơi
- **Kết quả**: Mỗi session có thể tự cấu hình; không lock theo account

---

## 6. Dependencies

**Upstream (hệ thống này phụ thuộc vào):**

1. **Match State Machine** (design/gdd/match-state-machine.md)
   - Cung cấp: `match_state` hiện tại để enforce Rule 5 — Settings Screen chỉ mở được khi `match_state ∈ {LOBBY}` (không phải PLAYING)
   - Lắng nghe: không có event subscription — chỉ read-on-demand khi user cố mở Settings

2. **Godot FileSystem** (`user://settings.cfg`)
   - Cơ chế lưu trữ per-device của Godot — không phải hệ thống game khác
   - Đọc khi app khởi động, ghi khi settings thay đổi

**Downstream (hệ thống được phụ thuộc bởi):**

1. **UI/HUD System** (design/gdd/ui-hud-system.md)
   - Đọc `current_colorblind_mode` để render team color trên: team panel, castle badge, event log, RESULTS screen
   - Đọc `current_text_preset` để scale font size toàn bộ UI
   - Lắng nghe: `on_colorblind_mode_changed` + `on_text_preset_changed` → hot-reload

2. **Animation & Feedback** (design/gdd/animation-feedback.md)
   - Đọc `current_colorblind_mode` để render unit icon màu đúng team
   - Quiz feedback flash color (xanh lá/đỏ) không dùng team color → không bị ảnh hưởng bởi colorblind mode

---

## 7. Tuning Knobs

| Thông Số | Default | Safe Range | Gameplay Impact |
|----------|---------|-----------|-----------------|
| **COLORBLIND_MODE** | `NORMAL` | NORMAL / DEUTERANOPIA / PROTANOPIA / TRITANOPIA | Palette màu áp dụng toàn bộ game. Thay đổi ngay lập tức. |
| **TEXT_PRESET** | `MEDIUM` | SMALL / MEDIUM / LARGE | Scale font (80% / 100% / 130%). Thay đổi ngay lập tức. |
| **TEXT_SCALE_SMALL** | `0.8` | 0.5 - 0.9 | Scale factor cho preset Nhỏ. |
| **TEXT_SCALE_MEDIUM** | `1.0` | — (baseline) | Scale factor cho preset Vừa — không nên đổi. |
| **TEXT_SCALE_LARGE** | `1.3` | 1.1 - 1.8 | Scale factor cho preset Lớn. Quá cao (>1.5) có thể cần kiểm tra thêm layout. |
| **SETTINGS_SAVE_PATH** | `user://settings.cfg` | Đường dẫn hợp lệ | File lưu accessibility settings per device. |

---

## 8. Acceptance Criteria

**Colorblind Mode:**
- [ ] Settings Screen hiển thị 4 lựa chọn: Normal / Deuteranopia / Protanopia / Tritanopia
- [ ] Chọn mode → tất cả team color trong UI cập nhật ngay lập tức (hot-swap, không restart)
- [ ] Màu đúng theo bảng Wong palette cho từng mode và từng team
- [ ] Áp dụng cho: unit icon, castle badge, team panel, veto countdown bar, event log, RESULTS screen

**Text Size Preset:**
- [ ] Settings Screen hiển thị 3 lựa chọn: Nhỏ / Vừa / Lớn
- [ ] Chọn preset → font size toàn UI thay đổi ngay (scale 80% / 100% / 130%)
- [ ] Preset Lớn (130%) không làm vỡ layout — text overflow dùng `TRIM_ELLIPSIS`

**Persistence:**
- [ ] Settings lưu vào `SETTINGS_SAVE_PATH` khi thay đổi
- [ ] App khởi động → load settings từ file, áp dụng trước khi render UI
- [ ] File không tồn tại (lần đầu) → fallback NORMAL + MEDIUM, không crash

**Settings Screen Access:**
- [ ] Settings mở được từ Startup Screen và Lobby Screen
- [ ] Settings không mở được khi `match_state == PLAYING` — nút bị disabled
- [ ] Host và Student đều đổi settings độc lập (không sync qua network)

**Edge Cases:**
- [ ] [EC1] Đổi colorblind mode trong Lobby → hot-swap ngay, không reload
- [ ] [EC2] Cố mở Settings khi PLAYING → nút disabled, không có popup
- [ ] [EC3] `settings.cfg` corrupt/thiếu → default settings, không crash
- [ ] [EC4] Text Lớn (130%) → tên lâu đài dài bị cắt với "...", layout không vỡ
- [ ] [EC5] Học sinh B tự đổi về Normal sau khi học sinh A để Deuteranopia — hoạt động bình thường

---
