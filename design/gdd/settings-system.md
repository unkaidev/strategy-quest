# Settings System

**Last Updated**: 2026-04-06 (Approved)
**Status**: Additional | ✅ Approved

---

## Decisions Locked

| Gap | Quyết định |
|-----|-----------|
| G1 | Accessibility + Audio (music/SFX volume) + Network port (SERVER_PORT cho host) |
| G2 | Tab: Accessibility / Audio / Network |
| G3 | Có nút Reset to Default |
| G4 | Host thấy thêm Network tab — Student không thấy |

---

## 1. Overview

Hệ thống Settings quản lý toàn bộ cấu hình per-device của StrategyQuest thông qua **Settings Screen** với 3 tab: **Accessibility** (colorblind mode + text size, delegate sang Accessibility System), **Audio** (music volume + SFX volume), và **Network** (SERVER_PORT + MAX_CLIENTS — chỉ hiển thị cho host). Tất cả settings lưu vào `user://settings.cfg` (cùng file với Accessibility), load tự động khi app khởi động, áp dụng ngay lập tức khi thay đổi. Settings Screen mở được từ **Startup Screen** và **Lobby Screen** — bị disabled khi đang PLAYING. Student chỉ thấy tab Accessibility và Audio; Host thấy thêm tab Network. Nút **Reset to Default** trên mỗi tab khôi phục giá trị mặc định của tab đó.

---

## 2. Player Fantasy

Học sinh mù màu mở Settings lần đầu — thấy ngay tab Accessibility nổi bật với 4 lựa chọn colorblind mode. Chọn "Deuteranopia" → màu trên màn hình đổi ngay trước mắt, không cần restart. **Một thao tác, có hiệu lực ngay.**

Giáo viên chuẩn bị host trận đấu — vào tab Network, đổi SERVER_PORT từ 7777 sang 8888 vì trường chặn port mặc định. Lưu, khởi động lại host. **Không cần chỉnh file config tay, không cần biết Godot.**

Phòng máy tính ồn ào — học sinh mở tab Audio, kéo SFX xuống 30% để không làm phiền bạn bên cạnh. Nhạc nền vẫn chạy nhẹ. Settings tự lưu, lần sau mở game vẫn giữ nguyên. **Mỗi thiết bị có trải nghiệm riêng.**

---

## 3. Detailed Rules

**Rule 1: Tab Structure & Visibility**

| Tab | Student | Host | Nội dung |
|-----|---------|------|---------|
| Accessibility | ✅ | ✅ | Colorblind mode + Text size preset |
| Audio | ✅ | ✅ | Music volume + SFX volume |
| Network | ❌ | ✅ | SERVER_PORT + MAX_CLIENTS |

Host identity xác định bởi `multiplayer.is_server()` — tab Network chỉ render khi TRUE.

**Rule 2: Accessibility Tab**
- Colorblind mode: 4 radio buttons — Normal / Deuteranopia / Protanopia / Tritanopia
- Text size: 3 radio buttons — Nhỏ / Vừa / Lớn
- Thay đổi áp dụng ngay lập tức (hot-swap) — delegate sang Accessibility System

**Rule 3: Audio Tab**
- Music volume: slider 0–100, default 70
- SFX volume: slider 0–100, default 80
- Thay đổi áp dụng ngay lập tức — delegate sang Audio System

**Rule 4: Network Tab (Host only)**
- SERVER_PORT: số nguyên input, default 7777, range 1024–65535
- MAX_CLIENTS: số nguyên input, default 10, range 2–20
- Thay đổi có hiệu lực lần host tiếp theo (không restart server đang chạy)
- Validation: SERVER_PORT ngoài range → hiển thị lỗi inline, không lưu

**Rule 5: Reset to Default**
- Mỗi tab có nút "Reset to Default" riêng — chỉ reset settings của tab đó
- Áp dụng ngay lập tức (như chọn tay từng giá trị mặc định)
- Lưu vào file ngay sau reset

**Rule 6: Settings Screen Access**
- Mở được từ: Startup Screen, Lobby Screen
- Không mở được khi `match_state == PLAYING` — nút Settings bị disabled (nhất quán với Accessibility Rule 5)
- Đóng Settings → trở về màn hình trước đó

**Rule 7: Persistence**
- Tất cả settings lưu vào `user://settings.cfg` (cùng file với Accessibility)
- Section riêng trong file: `[accessibility]`, `[audio]`, `[network]`
- Load tự động khi app khởi động, trước khi render UI đầu tiên

---

## 4. Formulas

**Formula 1: Settings Save/Load (Full)**
```
// Save tất cả sections
config = ConfigFile.new()

// Accessibility (delegate từ Accessibility System)
config.set_value("accessibility", "colorblind_mode", current_colorblind_mode)
config.set_value("accessibility", "text_preset", current_text_preset)

// Audio
config.set_value("audio", "music_volume", current_music_volume)
config.set_value("audio", "sfx_volume", current_sfx_volume)

// Network (lưu luôn, chỉ apply khi là host)
config.set_value("network", "server_port", current_server_port)
config.set_value("network", "max_clients", current_max_clients)

config.save("user://settings.cfg")

// Load on startup
config.load("user://settings.cfg")
current_colorblind_mode = config.get_value("accessibility", "colorblind_mode", "NORMAL")
current_text_preset     = config.get_value("accessibility", "text_preset", "MEDIUM")
current_music_volume    = config.get_value("audio", "music_volume", 70)
current_sfx_volume      = config.get_value("audio", "sfx_volume", 80)
current_server_port     = config.get_value("network", "server_port", 7777)
current_max_clients     = config.get_value("network", "max_clients", 10)
```

---

**Formula 2: Reset to Default Per Tab**
```
reset_tab(tab_name):
  MATCH tab_name:
    "accessibility":
      current_colorblind_mode = "NORMAL"
      current_text_preset = "MEDIUM"
    "audio":
      current_music_volume = 70
      current_sfx_volume = 80
    "network":
      current_server_port = 7777
      current_max_clients = 10
  apply_settings(tab_name)
  save_settings()
```

---

**Formula 3: Network Settings Validation**
```
validate_server_port(value: int) -> bool:
  IF value < 1024 OR value > 65535:
    show_inline_error("Port phải từ 1024 đến 65535")
    RETURN false
  current_server_port = value
  save_settings()
  RETURN true

validate_max_clients(value: int) -> bool:
  IF value < 2 OR value > 20:
    show_inline_error("Số client phải từ 2 đến 20")
    RETURN false
  current_max_clients = value
  save_settings()
  RETURN true
```

---

## 5. Edge Cases

**EC1: Mở Settings từ Startup Screen (chưa biết host/student)**
- **Tình huống**: User chưa chọn Host hay Join — chưa có `multiplayer.is_server()`
- **Xử lý**: Tab Network ẩn mặc định khi chưa có role. Chỉ hiện khi đã vào Lobby với role Host
- **Kết quả**: Student không bao giờ thấy Network tab dù mở Settings từ Startup

**EC2: Student cố truy cập Network settings trực tiếp**
- **Tình huống**: Student dùng debug console gọi trực tiếp network settings
- **Xử lý**: Network settings được load bình thường từ file (vì cùng `settings.cfg`) — nhưng chỉ apply khi `is_server() == TRUE`. Student lưu port tùy ý vào file không gây hại
- **Kết quả**: Network tab ẩn trên UI, nhưng settings file không cần bảo vệ đặc biệt

**EC3: SERVER_PORT nhập chữ hoặc để trống**
- **Tình huống**: Host gõ "abc" hoặc xóa trắng ô PORT
- **Xử lý**: Input field chỉ chấp nhận số nguyên (numeric input). Để trống → không lưu, giữ giá trị cũ. Gõ chữ → UI reject ký tự ngay lúc nhập
- **Kết quả**: Formula 3 validation chỉ cần kiểm tra range, không cần kiểm tra type

**EC4: Đổi SERVER_PORT khi server đang chạy (đã có client kết nối)**
- **Tình huống**: Host đổi port trong Lobby khi đã có học sinh join
- **Xử lý**: Rule 4 — Network settings có hiệu lực lần host tiếp theo. Hiển thị warning: "Thay đổi port sẽ áp dụng khi host lại trận mới". Server hiện tại không bị ảnh hưởng
- **Kết quả**: Trận đang chạy không bị gián đoạn

**EC5: settings.cfg bị corrupt (toàn bộ file)**
- **Tình huống**: File bị hỏng, `config.load()` thất bại
- **Xử lý**: Tất cả `get_value(..., default)` trả về default. App chạy bình thường với toàn bộ default settings
- **Kết quả**: Không crash — nhất quán với EC3 của Accessibility System

---

## 6. Dependencies

**Upstream (hệ thống này phụ thuộc vào):**

1. **Match State Machine** (design/gdd/match-state-machine.md)
   - Cung cấp: `match_state` để enforce Rule 6 — Settings Screen disabled khi PLAYING

2. **Accessibility System** (design/gdd/accessibility.md)
   - Settings System là host của Accessibility tab — delegate render và apply sang Accessibility System
   - Dùng chung `user://settings.cfg`, section `[accessibility]`

3. **Audio System** (audio-system.md — chưa thiết kế)
   - Settings System định nghĩa audio volume UI; Audio System nhận `current_music_volume` và `current_sfx_volume` để apply vào AudioServer
   - Dependency một chiều: Settings ghi giá trị, Audio System đọc và apply

4. **Networking Layer** (design/gdd/networking-layer.md)
   - Đọc `current_server_port` và `current_max_clients` từ Settings khi host khởi động server
   - Network tab chỉ hiện khi `multiplayer.is_server() == TRUE`

**Downstream (hệ thống được phụ thuộc bởi):**

1. **Tất cả systems khởi động** (gián tiếp)
   - Đọc settings từ `user://settings.cfg` qua Settings System để khởi tạo đúng giá trị

---

## 7. Tuning Knobs

| Thông Số | Default | Safe Range | Gameplay Impact |
|----------|---------|-----------|-----------------|
| **MUSIC_VOLUME_DEFAULT** | `70` | 0 - 100 | Volume nhạc nền mặc định khi lần đầu chạy. |
| **SFX_VOLUME_DEFAULT** | `80` | 0 - 100 | Volume hiệu ứng âm thanh mặc định. |
| **SERVER_PORT_DEFAULT** | `7777` | 1024 - 65535 | Port ENet mặc định. Đổi nếu trường chặn port này. |
| **MAX_CLIENTS_DEFAULT** | `9` | 2 - 20 | Số client tối đa mặc định (3 đội × 3 học sinh). Host không chiếm slot client. |
| **SETTINGS_SAVE_PATH** | `user://settings.cfg` | Đường dẫn hợp lệ | File lưu toàn bộ settings per device. Dùng chung với Accessibility System. |

---

## 8. Acceptance Criteria

**Tab Structure:**
- [ ] Student thấy 2 tab: Accessibility + Audio
- [ ] Host thấy 3 tab: Accessibility + Audio + Network
- [ ] Tab Network không render khi `multiplayer.is_server() == FALSE`

**Accessibility Tab:**
- [ ] Hiển thị đúng controls từ Accessibility System (colorblind + text size)
- [ ] Thay đổi apply ngay lập tức

**Audio Tab:**
- [ ] Music volume slider 0–100, default 70
- [ ] SFX volume slider 0–100, default 80
- [ ] Thay đổi apply ngay lập tức vào AudioServer

**Network Tab (Host only):**
- [ ] SERVER_PORT input field, default 7777, chỉ nhận số nguyên
- [ ] MAX_CLIENTS input field, default 10, chỉ nhận số nguyên
- [ ] Port ngoài range 1024–65535 → inline error, không lưu
- [ ] MAX_CLIENTS ngoài range 2–20 → inline error, không lưu
- [ ] Thay đổi hiển thị warning "áp dụng lần host tiếp theo"

**Reset to Default:**
- [ ] Mỗi tab có nút Reset to Default riêng
- [ ] Reset chỉ ảnh hưởng settings của tab đó
- [ ] Reset apply ngay lập tức + lưu file

**Persistence:**
- [ ] App khởi động → load toàn bộ settings từ `SETTINGS_SAVE_PATH`
- [ ] File không tồn tại → toàn bộ default, không crash
- [ ] Mỗi thay đổi lưu ngay vào file

**Settings Screen Access:**
- [ ] Mở được từ Startup Screen và Lobby Screen
- [ ] Không mở được khi PLAYING — nút disabled
- [ ] Đóng Settings → trở về màn hình trước

**Edge Cases:**
- [ ] [EC1] Startup Screen → Network tab ẩn (chưa có role)
- [ ] [EC3] SERVER_PORT để trống / gõ chữ → reject, giữ giá trị cũ
- [ ] [EC4] Đổi port khi server đang chạy → warning, không restart server
- [ ] [EC5] settings.cfg corrupt → toàn bộ default, không crash

---
