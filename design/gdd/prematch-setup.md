# Pre-match Setup System

> **Status**: ✅ Approved
> **Author**: Claude + User
> **Last Updated**: 2026-04-06
> **Implements Pillar**: Educational Value, Teacher Control

---

## Decisions Locked

| Gap | Quyết định |
|-----|-----------|
| G1 | Màn hình riêng giữa Startup và Lobby — không tích hợp vào Startup |
| G2 | Host ấn "Cài đặt trận" trên Startup để vào — không auto-transition |
| G3 | Lưu câu hỏi tại `user://questions/khoi_X.json` — persist giữa các trận |
| G4 | Fallback load từ `res://assets/questions/khoi_X.json` nếu user file chưa tồn tại |
| G5 | Host có toàn quyền thêm / sửa / xóa câu hỏi |
| G6 | Phải chọn khối thi VÀ có đủ câu tối thiểu trước khi vào Lobby |
| G7 | Broadcast `match_config` (khối_id) tới tất cả client khi host nhấn "Mở Lobby" |

---

## 1. Overview

**Pre-match Setup** là màn hình dành riêng cho Host (giáo viên), xuất hiện sau khi server đã khởi động ở Startup và trước khi mở Lobby cho học sinh chọn team. Màn hình gồm 2 tab: **Tổ Hợp** — cho phép giáo viên chọn khối thi phù hợp với bài học hôm nay (A00, B00, C00...); và **Câu Hỏi** — cho phép xem, thêm, sửa, xóa từng câu hỏi trong khối đã chọn. Câu hỏi được lưu tại `user://questions/` trên máy host và tái sử dụng giữa các trận. Hệ thống này là cầu nối giữa Networking layer (server đang chạy, học sinh đang kết nối) và Lobby (học sinh chọn team, ready). Thiếu Pre-match Setup, giáo viên không thể chỉ định nội dung học tập cho trận đấu, làm mất tính giáo dục của game.

---

## 2. Player Fantasy

**Giáo viên** mở màn hình cài đặt và thấy ngay bộ câu hỏi của mình từ buổi trước — không cần cài lại từ đầu. Chỉnh sửa một câu lịch sử sai năm, thêm 2 câu toán mới vừa ra đề thi, xóa câu quá dễ — tất cả trong 2 phút. Khi sẵn sàng, nhấn **"Mở Lobby"** — học sinh lập tức thấy màn Lobby mở ra và bắt đầu chọn team. Cảm giác **"tôi đang dạy theo chương trình của mình, không phải chương trình mặc định"** — game phục vụ bài học, không phải ngược lại.

---

## 3. Detailed Rules

### Rule 1: Điều hướng

**Vào Pre-match Setup:**
- Trên màn Startup (Host), sau khi server đã start thành công, nút **"Cài đặt trận"** xuất hiện bên cạnh trạng thái server
- Học sinh vẫn có thể kết nối vào server trong lúc host đang ở màn này
- Host ấn "Cài đặt trận" → chuyển sang Pre-match Setup

**Ra khỏi Pre-match Setup:**
- Nút **"Quay lại"** → trở về Startup (server vẫn chạy, kết nối không bị ngắt)
- Nút **"Mở Lobby"** → broadcast `match_config` → chuyển toàn bộ (host + clients) sang Lobby
  - Điều kiện enable: đã chọn khối thi VÀ khối đó có ≥ `MIN_QUESTIONS_TO_START` câu (default 10)

### Rule 2: Tab Tổ Hợp — Chọn Khối Thi

Hiển thị **grid 8 khối học thuật**:

| Khối | Môn học |
|------|---------|
| A00  | Toán, Lý, Hóa |
| A01  | Toán, Lý, Anh |
| B00  | Toán, Hóa, Sinh |
| C00  | Văn, Sử, Địa |
| D01  | Toán, Văn, Anh |
| D02  | Toán, Văn, Nga |
| D03  | Toán, Văn, Pháp |
| D04  | Toán, Văn, Trung |

> Khối năng khiếu (H00, K00, M00) không hỗ trợ — định dạng trắc nghiệm A/B/C/D không phù hợp với thi năng khiếu.

Mỗi ô trong grid hiển thị:
- **Tên khối** (A00, B00...)
- **3 môn học** (Toán · Lý · Hóa)
- **Số câu hiện có** trong `user://questions/khoi_X.json`

Chọn khối → ô highlight, Tab "Câu Hỏi" **mở khoá và load câu của khối đó**.
Chỉ được chọn 1 khối tại 1 thời điểm.

**Trạng thái Tab "Câu Hỏi" khi chưa chọn khối:**
- Tab header vẫn visible nhưng **disabled** (không click được)
- Nội dung tab hiển thị placeholder: *"Vui lòng chọn tổ hợp khối thi ở tab Tổ Hợp để xem câu hỏi."*

### Rule 3: Tab Câu Hỏi — Danh Sách

**Filter bar** (trên cùng):
- Dropdown **Môn học**: Tất cả | Toán | Lý | Hóa | Văn | Sử | Địa | Anh | Sinh | ...
- Dropdown **Độ khó**: Tất cả | Dễ | Trung bình | Khó
- **Search box**: lọc theo text trong câu hỏi

**Danh sách câu** (dạng bảng cuộn — scroll, không phân trang):

| # | Câu hỏi (preview 80 ký tự) | Môn | Độ khó | |
|---|---------------------------|-----|--------|---|
| 1 | Tính giá trị của 2x + 3... | Toán | Dễ | [Sửa] [Xóa] |
| 2 | Nguyên nhân chiến tranh... | Sử | Khó | [Sửa] [Xóa] |

**Nút "+ Thêm câu hỏi"** → mở QuestionEditor dạng form overlay.

**Xóa câu**: hiển thị confirm dialog "Xóa câu hỏi này? Hành động không thể hoàn tác."

### Rule 4: QuestionEditor — Thêm / Sửa Câu Hỏi

Form overlay (che nền mờ):

```
Câu hỏi *
[______________________________] (multiline, tối đa 500 ký tự)

Đáp án *
A: [__________________]   B: [__________________]
C: [__________________]   D: [__________________]

Đáp án đúng *     ○ A   ○ B   ○ C   ○ D

Giải thích (hiển thị sau khi trả lời)
[______________________________] (optional, tối đa 300 ký tự)

Môn học *  [dropdown ▾]      Độ khó *  ○ Dễ  ○ Trung bình  ○ Khó

[Lưu]  [Hủy]
```

**Validate khi nhấn Lưu:**
- Câu hỏi text: không rỗng
- 4 options A/B/C/D: không rỗng, không trùng nhau
- Đáp án đúng: phải chọn
- Môn học: phải chọn
- Độ khó: phải chọn

Nếu hợp lệ → ghi ngay vào `user://questions/khoi_X.json` → cập nhật danh sách → đóng form.
Nếu không hợp lệ → hiển thị error inline, không đóng form.

### Rule 5: Lưu Trữ (Storage)

**Đường dẫn:**
```
user://questions/khoi_A00.json
user://questions/khoi_A01.json
...
user://questions/khoi_M00.json
```

**Ưu tiên load:**
1. `user://questions/khoi_X.json` — file của giáo viên (có sửa đổi)
2. `res://assets/questions/khoi_X.json` — file gốc bundled (nếu user file chưa tồn tại)

**Trigger save:** Mỗi lần Thêm / Sửa / Xóa → ghi ngay, không cần nút "Lưu tất cả".

**Format JSON:**
```json
{
  "khoi": "A00",
  "subjects": ["Toan", "Ly", "Hoa"],
  "questions": [
    {
      "id": "Q001_TOAN_DE_01",
      "subject": "Toan",
      "difficulty": "De",
      "question_text": "Tính giá trị của 2 + 2",
      "options": { "A": "3", "B": "4", "C": "5", "D": "6" },
      "correct_answer": "B",
      "explanation": "2 + 2 = 4"
    }
  ]
}
```

### Rule 6: Điều Kiện Mở Lobby

```
can_open_lobby = (selected_khoi != null)
             AND (question_count(selected_khoi) >= MIN_QUESTIONS_TO_START)
```

Nút "Mở Lobby":
- **Enabled** khi `can_open_lobby == true`
- **Disabled** + tooltip khi chưa đủ điều kiện:
  - Chưa chọn khối: "Vui lòng chọn tổ hợp khối thi"
  - Thiếu câu: "Cần ít nhất 10 câu hỏi để bắt đầu (hiện có: N)"

---

## 4. Formulas

**1. Số câu hỏi của khối:**
```
question_count(khoi_id) = questions_in_memory[khoi_id].size()
```

**2. Load path priority:**
```
function load_questions(khoi_id):
  user_path = "user://questions/khoi_" + khoi_id + ".json"
  res_path  = "res://assets/questions/khoi_" + khoi_id + ".json"

  if FileAccess.file_exists(user_path):
    return parse_json(user_path)
  elif FileAccess.file_exists(res_path):
    return parse_json(res_path)
  else:
    return { "khoi": khoi_id, "subjects": [], "questions": [] }
```

**3. Auto-generate question ID:**
```
// next_index = số lớn nhất trong tất cả id hiện có + 1
// Đảm bảo không bao giờ trùng, kể cả sau khi xóa câu hỏi
existing_numbers = questions_in_file.map(q => parse_int(q.id[1..3]))
next_index = max(existing_numbers, default=0) + 1

new_id = "Q" + zero_pad(next_index, 3)
       + "_" + subject.to_upper()
       + "_" + difficulty_code(difficulty)

difficulty_code:
  "De"         → "DE"
  "TrungBinh"  → "TB"
  "Kho"        → "KH"

Ví dụ: Đã có Q001..Q046, xóa Q023 → câu tiếp theo là Q047 (không tái dùng Q023)
```

**4. Filter logic:**
```
filtered = questions.filter(q =>
  (subject_filter == "Tất cả" OR q.subject == subject_filter)
  AND (difficulty_filter == "Tất cả" OR q.difficulty == difficulty_filter)
  AND (search_text.is_empty()
       OR q.question_text.to_lower().contains(search_text.to_lower()))
)
// Case-insensitive: "toán" matches "Toán", "TOÁN"
```

---

## 5. Edge Cases

**EC1: Khối thi chưa có file (cả user:// lẫn res://)**
- Trả về dataset rỗng: `{ "questions": [] }`
- Tab Câu Hỏi hiển thị: "Chưa có câu hỏi nào. Nhấn '+ Thêm câu hỏi' để bắt đầu."
- Nút "Mở Lobby" disabled cho đến khi đủ MIN_QUESTIONS_TO_START câu

**EC2: File JSON bị corrupt / parse lỗi**
- Log error: `"[PreMatchSetup] Corrupt JSON at user://questions/khoi_X.json"`
- Fallback về `res://assets/questions/khoi_X.json`
- Nếu cả 2 lỗi → dataset rỗng + hiển thị warning banner: "File câu hỏi bị lỗi, đã reset về mặc định"

**EC3: Học sinh ngắt kết nối trong lúc host đang setup**
- Server vẫn chạy — không ảnh hưởng Pre-match Setup
- Startup (background) cập nhật peer count nhưng host không thấy vì đang ở màn khác
- Khi vào Lobby, danh sách player phản ánh đúng số người đang kết nối lúc đó

**EC4: Host xóa câu đang được dùng trong match trước (file đã load)**
- Pre-match Setup chỉ chạy TRƯỚC match → không có xung đột với Questions Database đang chạy
- Sau khi vào PLAYING, file không được sửa (Pre-match Setup không accessible)

**EC5: QuestionEditor — 2 options có text giống nhau**
- Validate khi nhấn Lưu: kiểm tra A == B, A == C, A == D, B == C, B == D, C == D
- Nếu trùng → error inline: "Các đáp án phải khác nhau"
- Không lưu, không đóng form

**EC6: Host quay lại Startup sau khi đã chọn khối và sửa câu**
- Trạng thái lưu tạm: `selected_khoi` giữ nguyên khi quay lại rồi vào lại Pre-match Setup
- File đã được ghi khi sửa → không mất dữ liệu

**EC7: Disk full — không ghi được user:// file**
- `FileAccess.open()` trả về lỗi
- Câu hỏi vừa thêm/sửa vẫn **hiển thị trong danh sách** (giữ trong memory) nhưng được gắn badge **"⚠ Chưa lưu"** màu vàng
- Hiển thị toast: "Không thể lưu câu hỏi vào ổ đĩa. Kiểm tra dung lượng. Dữ liệu chỉ tồn tại đến khi đóng game."
- Khi host thoát app, câu hỏi chưa lưu sẽ mất — không restore lần sau

**EC8: JSON schema validation khi load file**
- Sau khi parse JSON thành công (không corrupt), validate từng question:
  - Required fields: `id`, `subject`, `difficulty`, `question_text`, `options` (A/B/C/D), `correct_answer`
  - `correct_answer` phải là một trong {A, B, C, D}
  - `options` phải có đủ 4 key A, B, C, D
- Nếu question thiếu/sai field → **skip question** + log warning: `"[PreMatchSetup] Invalid question skipped: {id}"`
- Các question hợp lệ trong cùng file vẫn được load bình thường
- Nếu tất cả questions trong file đều invalid → hiển thị warning banner: "File câu hỏi có lỗi dữ liệu. {N} câu bị bỏ qua."

---

## 6. Dependencies

**Upstream (Pre-match Setup phụ thuộc vào):**

| Hệ thống | Cần gì | Status |
|----------|--------|--------|
| **Networking Layer** | Server đã start tại Startup trước khi vào đây | ✅ Designed |
| **SettingsManager** | `current_language` để render text VI/EN | ✅ Implemented |
| **GameState** | `host_mode == true` để guard màn này | ✅ Implemented |

**Downstream (phụ thuộc vào Pre-match Setup):**

| Hệ thống | Nhận gì | Status |
|----------|---------|--------|
| **Questions Database** | Load từ `user://questions/khoi_X.json` do Pre-match Setup tạo ra | Pending |
| **Networking Layer** | `match_config { khoi_id }` broadcast khi vào Lobby | ✅ Designed |
| **Match State Machine** | Lobby chỉ mở sau khi Pre-match Setup phát broadcast | ✅ Designed |
| **UI/HUD System** | Pre-match Setup là screen thứ 0 trong flow host | ✅ Designed |

**Data flow:**
```
Startup (server running)
  ↓ host presses "Cài đặt trận"
Pre-match Setup
  ├─ reads/writes → user://questions/khoi_X.json
  └─ on "Mở Lobby" → NetworkManager.broadcast(match_config)
                          ↓
                        Lobby (all clients)
                          ↓
                        Game → Questions Database loads khoi_X
```

---

## 7. Tuning Knobs

| Knob | Default | Range | Tác dụng |
|------|---------|-------|----------|
| `MIN_QUESTIONS_TO_START` | 10 | 5–50 | Số câu tối thiểu để enable "Mở Lobby". **Dev/test: 10. Production recommend: ≥ 30** (trận 10 phút ~20 quiz, cần đủ câu để không lặp lại) |
| `MAX_QUESTION_TEXT_LENGTH` | 500 | 200–1000 | Giới hạn ký tự câu hỏi. Tăng → cho phép câu dài hơn (toán phức tạp) |
| `MAX_EXPLANATION_LENGTH` | 300 | 100–500 | Giới hạn ký tự giải thích |
| `QUESTION_PREVIEW_LENGTH` | 80 | 40–120 | Số ký tự preview trong danh sách câu hỏi (scroll list, không phân trang) |

---

## 8. Acceptance Criteria

**Điều hướng:**
1. ✅ Nút "Cài đặt trận" chỉ xuất hiện trên Startup khi server đã start thành công
2. ✅ Nút "Cài đặt trận" không xuất hiện trên Student view
3. ✅ Từ Pre-match Setup, nút "Quay lại" trở về Startup mà không ngắt kết nối server
4. ✅ Nút "Mở Lobby" disabled khi chưa chọn khối hoặc thiếu câu
5. ✅ Nút "Mở Lobby" enabled khi đã chọn khối VÀ có ≥ `MIN_QUESTIONS_TO_START` câu
6. ✅ Học sinh kết nối trong lúc host đang ở Pre-match Setup không bị reject

**Tab Tổ Hợp:**
7. ✅ Hiển thị đúng 8 khối học thuật với tên môn học (A00, A01, B00, C00, D01–D04)
8. ✅ Mỗi khối hiển thị số câu hiện có (từ user:// hoặc res://)
9. ✅ Chọn khối → highlight, Tab Câu Hỏi load câu của khối đó
10. ✅ Chỉ 1 khối được chọn tại 1 thời điểm

**Tab Tổ Hợp (tiếp):**
11. ✅ Tab "Câu Hỏi" disabled khi chưa chọn khối, hiển thị placeholder message
12. ✅ Tab "Câu Hỏi" enable ngay khi chọn khối

**Tab Câu Hỏi — Danh sách:**
13. ✅ Filter theo môn học hoạt động đúng
14. ✅ Filter theo độ khó hoạt động đúng
15. ✅ Search text lọc theo nội dung câu hỏi (case-insensitive)
16. ✅ Danh sách cập nhật ngay sau thêm/sửa/xóa

**QuestionEditor — Thêm câu:**
17. ✅ Mở form khi nhấn "+ Thêm câu hỏi"
18. ✅ Validate: câu hỏi rỗng → error, không lưu
19. ✅ Validate: option rỗng → error, không lưu
20. ✅ Validate: 2 options trùng → error, không lưu
21. ✅ Validate: chưa chọn đáp án đúng → error, không lưu
22. ✅ Validate: chưa chọn môn hoặc độ khó → error, không lưu
23. ✅ Câu hợp lệ → ghi file → xuất hiện trong danh sách → đóng form

**QuestionEditor — Sửa câu:**
24. ✅ Nhấn [Sửa] → form mở với dữ liệu câu đó đã điền sẵn
25. ✅ Sửa xong → ghi file → danh sách cập nhật

**Xóa câu:**
26. ✅ Nhấn [Xóa] → hiển thị confirm dialog
27. ✅ Xác nhận → xóa khỏi file và danh sách
28. ✅ Hủy → không xóa

**Lưu trữ:**
29. ✅ Load ưu tiên `user://questions/khoi_X.json`
30. ✅ Fallback sang `res://assets/questions/khoi_X.json` nếu user file không tồn tại
31. ✅ File corrupt → fallback + warning banner
32. ✅ Dữ liệu persist giữa các session (đóng game → mở lại → câu hỏi vẫn còn)
33. ✅ Question thiếu required field → skip + log warning, không crash
34. ✅ Disk full → câu mới hiển thị trong list với badge "⚠ Chưa lưu" + toast

**Broadcast:**
35. ✅ Nhấn "Mở Lobby" → NetworkManager gửi `match_config { khoi_id }` tới tất cả clients
36. ✅ Host và tất cả clients chuyển sang màn Lobby

**Localization:**
37. ✅ Toàn bộ UI text render theo `SettingsManager.current_language` (VI/EN)
38. ✅ Tên khối thi giữ nguyên (A00, B00...) — không dịch
