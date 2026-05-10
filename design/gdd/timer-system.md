# Timer System

> **Status**: In Design
> **Author**: Claude + User
> **Last Updated**: 2026-03-30
> **Implements Pillar**: Strategic Depth, Skill Expression

---

## 1. Overview

**Timer System** là hệ thống quản lý thời gian cho hai cấp độ: (1) **Quiz Timer 30 giây** tự động bắt đầu khi một câu hỏi trắc nghiệm xuất hiện (khi đội chọn khai thác tài nguyên hoặc công thành), tự động submit câu trả lời mà đội chọn khi hết giờ, và (2) **Match Timer 10 phút** đếm ngược toàn bộ hiệp, hiển thị trên HUD, và dừng cứng tại 0:00. Hệ thống cũng hỗ trợ pause/resume: khi pause, cả Quiz Timer và Match Timer đều dừng, các câu hỏi đang trả lời bị che để không nhìn thấy đáp án. Timer System là hạ tầng vô hình nhưng **không thể thiếu** — nó tạo ra áp lực thời gian, làm cho game real-time và buộc đội phải quyết định nhanh.

---

## 2. Player Fantasy

Người chơi cảm thấy **áp lực thời gian** — mỗi giây đếm ngược tạo ra căng thẳng, buộc họ phải quyết định nhanh chóng mà không có thời gian suy ngẫm quá lâu. Khoái cảm đến từ **việc quyết định dưới áp lực**: "Tôi chỉ có 30 giây để trả lời câu hỏi này" hoặc "Tôi phải công thành trước khi hết 10 phút" — những quyết định này tạo ra một **adrenaline rush** (cảm giác hưng phấn). Áp lực không làm người chơi **tuyệt vọng**, mà là **kích thích**: nó buộc họ tập trung 100% vào quyết định tiếp theo, vào "đây và bây giờ". Khi một quyết định dưới áp lực mang lại kết quả tốt (trả lời đúng trong 10 giây cuối cùng, công thành thành công ở phút cuối), người chơi cảm thấy **chiến thắng ngọt ngào hơn** — vì họ đã làm được điều đó trong điều kiện khó khăn.

---

## 3. Detailed Design

### Core Rules

**Quiz Timer (30 giây):**
1. Timer tự động bắt đầu từ 30 giây khi một câu hỏi trắc nghiệm xuất hiện (khi đội di chuyển tới bãi khai thác hoặc lâu đài để công/phòng)
2. Timer đếm ngược liên tục (cập nhật mỗi frame)
3. Người chơi có tối đa 30 giây để chọn một trong 4 đáp án (A, B, C, D)
4. Khi hết 0:00:
   - Nếu đã chọn đáp án → **tự động submit** câu trả lời đó
   - Nếu chưa chọn → **submit không có đáp án** (tính là sai)
5. Quiz Timer là **độc lập** với Match Timer — cả hai chạy song song (khi Quiz Timer chạy, Match Timer vẫn đếm ngược)

**Match Timer (10 phút):**
1. Timer tự động bắt đầu từ 10:00 khi hiệp bắt đầu
2. Timer đếm ngược liên tục trên HUD để tất cả đội nhìn thấy
3. Khi hết 0:00, hiệp **kết thúc ngay lập tức** (hard stop)
4. Nếu một câu hỏi đang chạy khi Match Timer hết → **hủy câu hỏi đó** (không submit, không tính sai), và đưa ra thông báo cho người chơi ("Hết giờ hiệp")

**Pause/Resume:**
1. Chỉ **Host (giáo viên)** có quyền pause một trận
2. Khi pause:
   - Cả Quiz Timer và Match Timer đều **dừng lại** (frozen) — server ngừng tick cả hai
   - Các câu hỏi đang hiển thị bị **che/ẩn** để không nhìn thấy đáp án
   - Server **không gửi auto-submit** khi quiz timer về 0 trong trạng thái PAUSED
   - Player không thể submit đáp án trong lúc PAUSED
3. Khi resume: Cả hai timer **tiếp tục từ nơi chúng dừng** (không reset về giá trị cũ)

### States and Transitions

**Quiz Timer States:**

| Trạng thái | Mô tả | Chuyển tiếp tới |
|-----------|-------|-----------------|
| **IDLE** | Không có câu hỏi đang chạy | RUNNING (khi câu hỏi xuất hiện) |
| **RUNNING** | Đang đếm ngược 30→0 | SUBMITTED (khi người chơi chọn đáp án), ENDED (khi hết 0:00 chưa chọn) |
| **SUBMITTED** | Câu trả lời đã submit, chờ xác thực | IDLE (khi kết quả được ghi nhận, quay về IDLE chờ câu hỏi tiếp theo) |
| **ENDED** | Hết 30 giây, auto-submit | IDLE |

**Match Timer States:**

| Trạng thái | Mô tả | Chuyển tiếp tới |
|-----------|-------|-----------------|
| **IDLE** | Chưa bắt đầu hiệp | RUNNING (khi hiệp bắt đầu) |
| **RUNNING** | Đang đếm ngược 10:00→0:00 | PAUSED (khi Host bấm pause), ENDED (khi hết 0:00) |
| **PAUSED** | Cả Quiz Timer và Match Timer đang dừng | RUNNING (khi Host bấm resume) |
| **ENDED** | Hết 10 phút, hiệp kết thúc | IDLE (hiệp tiếp theo hoặc chuyển sang kết quả) |

### Interactions with Other Systems

**↔️ Quiz System:**
- **Đầu vào**: Khi Quiz System yêu cầu một câu hỏi, Timer System bắt đầu Quiz Timer (30 giây)
- **Đầu ra**: Khi Quiz Timer hết, Timer System gửi signal `quiz_timer_ended` cho Quiz System để auto-submit hoặc hủy câu hỏi

**↔️ Match State Machine:**
- **Đầu vào**: Khi Match State Machine chuyển sang trạng thái PLAYING, Timer System bắt đầu Match Timer (10 phút)
- **Đầu ra**: Khi Match Timer hết 0:00, Timer System gửi signal `match_timer_ended` để Match State Machine chuyển sang trạng thái RESULTS

**↔️ UI/HUD System:**
- **Đầu ra**: Timer System gửi giá trị countdown thực thời (30 giây, 10 phút) để UI/HUD hiển thị trên màn hình
- **Đầu vào**: Khi Host bấm nút Pause, UI gửi lệnh `pause_match` tới Timer System

**↔️ Input System:**
- **Đầu vào**: Khi Host bấm nút Pause/Resume, Input System chuyển lệnh tới Timer System

---

## 4. Formulas

**1. Quiz Timer Countdown:**
```
current_time = initial_time - elapsed_time

where:
  - initial_time = 30 (giây)
  - elapsed_time = (current_frame_time - quiz_start_time)
  - current_time = thời gian còn lại (giây)
```

**Điều kiện submit:**
- Khi `current_time <= 0` → trigger auto-submit
- Hoặc người chơi chọn đáp án trước khi hết 30 giây → submit ngay

**Ví dụ:**
- Quiz bắt đầu lúc t=0s
- Người chơi chọn đáp án lúc t=8s → submit tại t=8s (elapsed_time = 8)
- Quiz hết giờ lúc t=30s → auto-submit tại t=30s (elapsed_time = 30)

**2. Match Timer Countdown:**
```
current_time = initial_time - elapsed_time

where:
  - initial_time = 600 (giây, tương ứng 10 phút 0 giây)
  - elapsed_time = (current_frame_time - match_start_time)
  - current_time = thời gian còn lại (giây)
```

**Điều kiện kết thúc:**
- Khi `current_time <= 0` → trigger match_timer_ended signal

**Ví dụ:**
- Match bắt đầu lúc t=0s
- Sau 300s (5 phút) → current_time = 600 - 300 = 300 giây (5:00 còn lại)
- Sau 600s (10 phút) → current_time = 600 - 600 = 0 → kết thúc hiệp

**3. Pause/Resume Logic:**
```
if (pause_requested):
    paused_time = current_time  # lưu giữ thời gian khi pause
    timer_state = PAUSED

if (resume_requested):
    # Không reset, tiếp tục từ paused_time
    elapsed_time += (current_frame_time - pause_start_time)
    current_time = initial_time - elapsed_time
    timer_state = RUNNING
```

**Ví dụ:**
- Quiz chạy 10 giây → current_time = 30 - 10 = 20 giây
- Host pause → paused_time = 20 giây
- 5 giây sau, Host resume → elapsed_time = 10 + 5 = 15, current_time = 30 - 15 = 15 giây (tiếp tục đếm ngược từ 20 → 15)

**4. Frame-based Update (mỗi frame):**
```
delta_time = current_frame_delta  # thời gian của frame (khoảng 0.0167s @ 60fps)
current_time -= delta_time

if (current_time < 0):
    current_time = 0  # clamp về 0 để tránh âm
```

---

## 5. Edge Cases

**1. Frame rate drops (Giật hình):**
- Nếu game giật và delta_time > 50ms, **clamp delta_time về 50ms** để tránh timer "nhảy" quá lớn
- Cách xử lý:
  ```
  clamped_delta_time = min(delta_time, MAX_DELTA_TIME)  # MAX_DELTA_TIME = 0.05s (50ms)
  current_time -= clamped_delta_time
  ```
- Kết quả: Timer sẽ đếm ngược mượt hơn, tránh "nhảy" bất ngờ

**2. Pause/Resume lặp lại:**
- Host có thể pause → resume → pause → resume nhiều lần
- Mỗi lần pause, lưu `paused_time = current_time`
- Mỗi lần resume, tiếp tục từ `paused_time` (không reset)
- Kết quả: Timer luôn track chính xác, không bị mất thời gian

**3. Quiz Timer + Match Timer kết thúc cùng lúc:**
- Nếu trong cùng 1 frame, cả hai timer đều về 0:
  - **Match Timer được ưu tiên** → trigger `match_timer_ended` trước
  - Quiz Timer bị hủy (không submit câu hỏi)
- Lý do: Match kết thúc là sự kiện quan trọng hơn, nó ảnh hưởng tới toàn bộ hiệp

**4. Pause khi timer = 0:**
- Nếu Host cố pause khi Match Timer đã ở 0:00 hoặc Quiz Timer ở 0:00:
  - **Chặn (block)** lệnh pause
  - Hiện thông báo: "Không thể pause khi hiệp đã kết thúc" (hoặc "Không thể pause khi câu hỏi đã hết giờ")
- Lý do: Timer đã kết thúc, state machine đã chuyển sang trạng thái mới, pause không có ý nghĩa

**5. Người chơi chọn đáp án ở giây cuối + Timer kết thúc cùng frame:**
- Nếu người chơi chọn đáp án lúc current_time = 0:01s, nhưng trong cùng frame Quiz Timer đã hết:
  - **Hủy lựa chọn** (ignore answer selection)
  - Trigger auto-submit với "không có đáp án" (TIMEOUT)
  - Kết quả: Tính là sai
- Lý do: Timer đã hết, không chấp nhận lựa chọn muộn

**6. Skip câu hỏi:**
- Người chơi và Host **không thể skip/bỏ qua** câu hỏi trước khi 30s hết
- Phải chờ hết 30s (hoặc chọn đáp án để submit sớm)
- Lý do: Quiz là bắt buộc, không được phép bỏ qua

---

## 6. Dependencies

**Upstream Dependencies (Timer System phụ thuộc vào):**
- ✅ **NONE** — Timer System là hạ tầng độc lập, không phụ thuộc hệ thống khác
  - (Input System cung cấp lệnh pause/resume, nhưng Input System không phải tiền điều kiện — Timer System có thể hoạt động mà không cần pause)

**Downstream Dependencies (Hệ thống phụ thuộc vào Timer System):**
1. **Quiz System** (phụ thuộc, hard dependency)
   - Quiz System yêu cầu Timer System để:
     - Bắt đầu Quiz Timer khi câu hỏi xuất hiện
     - Tự động submit khi hết 30 giây
     - Hủy câu hỏi nếu Quiz Timer hết giữa câu
   - Data flow: `quiz_timer_ended` signal → Quiz System auto-submit

2. **Match State Machine** (phụ thuộc, hard dependency)
   - Match State Machine yêu cầu Timer System để:
     - Bắt đầu Match Timer khi Match chuyển sang PLAYING
     - Kết thúc hiệp khi Match Timer = 0:00 (hard stop)
   - Data flow: `match_timer_ended` signal → Match State Machine chuyển sang RESULTS

3. **UI/HUD System** (phụ thuộc, soft dependency)
   - UI/HUD yêu cầu Timer System để:
     - Hiển thị Quiz Timer countdown (30s)
     - Hiển thị Match Timer countdown (10 phút)
     - Cập nhật real-time
   - Data flow: `timer_value` real-time update → UI/HUD hiển thị

4. **Input System** (phụ thuộc, soft dependency)
   - Input System cung cấp lệnh pause/resume từ Host
   - Data flow: `pause_request` / `resume_request` → Timer System

**Summary Data Flow:**

```
Input System
    ↓ (pause/resume commands)
Timer System
    ├→ Quiz System (quiz_timer_ended)
    ├→ Match State Machine (match_timer_ended)
    ├→ UI/HUD System (timer_value updates)
    └→ Input System (feedback: pause blocked/allowed)
```

---

## 7. Tuning Knobs

**1. QUIZ_TIMER_DURATION (Thời gian Quiz Timer):**
- **Default**: 30 giây
- **Range**: 15-60 giây
  - Min 15s: Quá khó, áp lực quá lớn, người chơi căng thẳng quá
  - Max 60s: Quá dễ, người chơi có thời gian suy ngẫm, mất áp lực
- **Tác dụng**:
  - Giảm (15-25s) → Game khó hơn, áp lực lớn hơn
  - Tăng (35-60s) → Game dễ hơn, người chơi suy ngẫm hơn
- **Chú ý**: Thay đổi này ảnh hưởng đến số câu hỏi mà người chơi có thể trả lời trong 10 phút (60 phút / 30s = 20 câu hỏi tối đa)

**2. MATCH_TIMER_DURATION (Thời gian Match Timer):**
- **Default**: 10 phút (600 giây)
- **Range**: 5-15 phút
  - Min 5 phút: Match quá ngắn, ít tài nguyên tích lũy, ít cơ hội chiến lược
  - Max 15 phút: Match quá dài, game dự kiến là nhanh gọn
- **Tác dụng**:
  - Giảm (5-7 phút) → Game nhanh hơn, ít câu hỏi, ít chiến lược
  - Tăng (12-15 phút) → Game dài hơn, nhiều câu hỏi, depth cao hơn
- **Chú ý**: Best-of-3 format = 3 hiệp, thay đổi này ảnh hưởng tới tổng thời gian toàn bộ match (3 × 10 phút = 30 phút)

**3. MAX_DELTA_TIME (Clamp Frame Delta):**
- **Default**: 50 miligiây (0.05s)
- **Range**: 30-100 miligiây
  - Min 30ms: Timer sẽ "lấp lửng" nếu frame rate rất thấp, nhưng countdown mượt hơn
  - Max 100ms: Timer cho phép "nhảy" lớn hơn, nhưng tránh lag quá nhiều
- **Tác dụng**:
  - Giảm → Timer mượt hơn nhưng có thể lag trên thiết bị yếu
  - Tăng → Bù đắp frame drops nhưng countdown có thể trông kỳ cục
- **Khuyến nghị**: Giữ ở 50ms để cân bằng giữa mượt và responsive

**4. TIMER_UPDATE_FREQUENCY (Tần Suất Cập Nhật Timer):**
- **Default**: Every frame (60 FPS = mỗi ~16.7ms)
- **Range**: Every frame / Every 50ms / Every 100ms
  - Every frame: Timer quá mượt (tốt nhất)
  - Every 50ms: Timer update chậm hơn, nhưng vẫn cảm thấy real-time
  - Every 100ms: Timer cập nhật "lấp lửng", không recommended
- **Tác dụng**:
  - Frequent → Mượt, responsive, nhưng tốn CPU hơn
  - Infrequent → Tiết kiệm CPU nhưng countdown trông lẻ
- **Khuyến nghị**: Giữ ở "every frame" để tốt nhất

---

## 8. Acceptance Criteria

**Functional (Chức Năng):**

1. **Quiz Timer bắt đầu đúng lúc:**
   - ✅ Khi câu hỏi xuất hiện → Quiz Timer tự động bắt đầu từ 30s
   - ✅ Thời gian bắt đầu khớp với thời gian câu hỏi xuất hiện (±1 frame)

2. **Quiz Timer đếm ngược chính xác:**
   - ✅ Sau 1 giây thực tế → current_time = 29s
   - ✅ Sau 10 giây → current_time = 20s
   - ✅ Sau 30 giây → current_time = 0s (hết giờ)
   - Tolerance: ±50ms (do frame rate)

3. **Quiz Timer auto-submit:**
   - ✅ Khi hết 30s → auto-submit câu trả lời mà người chơi chọn
   - ✅ Nếu chưa chọn → submit "không có đáp án" (TIMEOUT)
   - ✅ Signal `quiz_timer_ended` được gửi đúng lúc

4. **Match Timer bắt đầu đúng lúc:**
   - ✅ Khi hiệp bắt đầu (Match State = PLAYING) → Match Timer tự động từ 10:00
   - ✅ Thời gian bắt đầu khớp (±1 frame)

5. **Match Timer đếm ngược chính xác:**
   - ✅ Sau 1 phút → current_time = 9:00
   - ✅ Sau 5 phút → current_time = 5:00
   - ✅ Sau 10 phút → current_time = 0:00 (hết giờ)
   - Tolerance: ±50ms

6. **Match Timer hard stop:**
   - ✅ Khi hết 10:00 → hiệp kết thúc ngay lập tức
   - ✅ Nếu có câu hỏi đang chạy → câu hỏi bị hủy
   - ✅ Signal `match_timer_ended` được gửi
   - ✅ Thông báo "Hết giờ hiệp" xuất hiện

7. **Pause/Resume hoạt động:**
   - ✅ Host bấm Pause → cả Quiz Timer và Match Timer dừng
   - ✅ Câu hỏi đang hiển thị bị che (không thấy đáp án)
   - ✅ Host bấm Resume → cả hai timer tiếp tục từ nơi chúng dừng
   - ✅ Thời gian không bị mất khi pause/resume

8. **Pause chặn tại 0:00:**
   - ✅ Nếu Host cố pause khi Match Timer = 0:00 → lệnh bị chặn
   - ✅ Thông báo "Không thể pause khi hiệp đã kết thúc"

**Performance (Hiệu Năng):**

9. **Timer update mượt:**
   - ✅ Timer cập nhật mỗi frame (60 FPS) → countdown mượt
   - ✅ Không có "nhảy" lớn trong countdown
   - ✅ Frame rate không rơi dưới 55 FPS khi timer chạy

10. **Frame rate drop handling:**
    - ✅ Nếu frame rate rơi xuống 30 FPS → delta_time bị clamp, timer vẫn chính xác
    - ✅ Nếu lag spike → timer không "nhảy" >50ms

11. **Memory usage:**
    - ✅ Timer System chiếm < 1 MB RAM
    - ✅ Không có memory leak khi pause/resume nhiều lần

**Integration (Tích Hợp):**

12. **Quiz System integration:**
    - ✅ Quiz System nhận được signal `quiz_timer_ended` khi Quiz Timer hết
    - ✅ Auto-submit hoạt động đúng khi nhận signal

13. **Match State Machine integration:**
    - ✅ Match State Machine nhận được signal `match_timer_ended` khi Match Timer hết
    - ✅ Match chuyển sang RESULTS state đúng lúc

14. **UI/HUD integration:**
    - ✅ UI nhận được giá trị countdown thực thời
    - ✅ Countdown hiển thị chính xác (format: M:SS)
    - ✅ UI update mỗi frame, không lag

15. **Input System integration:**
    - ✅ Host có thể pause/resume thông qua Input System
    - ✅ Pause/resume lệnh được nhận đúng

**Edge Cases:**

16. **Multiple pause/resume:**
    - ✅ Pause → Resume → Pause → Resume nhiều lần → Timer vẫn chính xác
    - ✅ Không bị mất thời gian khi pause lặp lại

17. **Quiz + Match Timer collision:**
    - ✅ Nếu cả hai timer hết cùng frame → Match Timer ưu tiên
    - ✅ Quiz Timer bị hủy, không submit

18. **Answer selection + Timer expiry (cùng frame):**
    - ✅ Nếu người chơi chọn đáp án ở giây cuối nhưng Quiz Timer hết → answer bị hủy
    - ✅ Auto-submit TIMEOUT (sai)

---

## 9. Open Questions

**1. Networking & Multiplayer Sync:**
- ✅ **ĐÃ GIẢI QUYẾT**:
  - **Match Timer** là **source of truth trên Server** (realtime sync)
  - **Quiz Timer** là **server-authoritative** — server tick và broadcast `quiz_timer_tick(quiz_id, remaining_ms)` mỗi giây để client cập nhật UI
  - Nếu client disconnect và reconnect: server trả về `remaining_ms` hiện tại, client sync lại từ giá trị đó (không reset về 30s)
  - Owner: Networking Layer System

**2. Visual/Audio Feedback:**
- ✅ **ĐÃ GIẢI QUYẾT**:
  - Khi Quiz Timer hết (0:00) → có **sound effect**
  - Khi Quiz Timer hết → có **visual feedback** (shake, flash, v.v.)
  - **UI/Feedback System** quyết định chi tiết (loại effect, timing, v.v.)
  - Owner: UI/Feedback System, Sound Designer

**3. Timer Display Format:**
- ✅ **ĐÃ GIẢI QUYẾT**:
  - Quiz Timer format: **"0:30"** (M:SS)
  - Match Timer format: **"10:00"** (M:SS)
  - Localization: **Không cần** (không thêm tiếng Việt như "phút", "giây")
  - Owner: UI/HUD System

**4. Pause Notification:**
- ✅ **ĐÃ GIẢI QUYẾT**:
  - Khi Host pause → **tất cả 3 đội** thấy thông báo "Trận đang tạm dừng"
  - Hiển thị **pause screen** cho mọi người
  - Owner: UI/HUD System, Match State Machine
