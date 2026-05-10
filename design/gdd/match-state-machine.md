# Match State Machine

**Last Updated**: 2026-04-03 (Approved)
**Status**: TIER 3 #5 | ✅ Approved

---

## Decisions Locked

| Gap | Quyết định |
|-----|-----------|
| G1 | States: LOBBY → COUNTDOWN → PLAYING ⇌ PAUSED → RESULTS |
| G2 | COUNTDOWN duration = 10 giây |
| G3 | RESULTS ở lại cho đến khi host dismiss |
| G4 | Host có thể pause/resume → state PAUSED |
| G5 | Early termination: 2+ team có 0 active player → host được option kết thúc sớm |

---

## 1. Overview

Hệ thống Match State Machine điều phối toàn bộ vòng đời một trận đấu StrategyQuest qua 5 trạng thái: `LOBBY → COUNTDOWN → PLAYING ⇌ PAUSED → RESULTS`. Đây là **orchestrator trung tâm** — mọi hệ thống khác (Timer, Quiz, Resource Management, Occupancy, Team Management) lắng nghe các state transition event để biết khi nào bắt đầu, khi nào dừng. Match State Machine không implement logic gameplay mà chỉ **phát event và enforce điều kiện chuyển trạng thái**: LOBBY chờ host confirm, COUNTDOWN đếm ngược 10 giây, PLAYING chạy 10 phút cho đến khi timer hết hoặc host kết thúc sớm, PAUSED đóng băng toàn bộ timer và hành động, RESULTS hiển thị bảng xếp hạng cho đến khi host dismiss. Host là người duy nhất có quyền trigger các transition thủ công (start, pause, resume, end sớm, dismiss results).

---

## 2. Player Fantasy

Khi host ấn "Bắt đầu", màn hình đếm ngược 10 giây xuất hiện — tất cả 9 người chơi nhìn thấy cùng một bộ đếm. Cảm giác **"sắp vào trận"** tạo ra sự hồi hộp tập thể. Đến giây 0, bản đồ hiện ra và mọi thứ bắt đầu đồng loạt.

Trong trận, nếu giáo viên cần dừng để giải thích một điểm lịch sử, host pause — **toàn bộ game đóng băng ngay lập tức**. Học sinh không mất tiến trình, không bị thiệt thòi. Resume là tiếp tục từ đúng chỗ dừng.

Khi trận kết thúc, màn hình RESULTS hiển thị bảng vàng với tổng gold tích lũy — **khoảnh khắc tổng kết** dành cho giáo viên giải thích tại sao team chiếm lâu đài lâu hơn thì thắng. Host dismiss khi đã khai thác xong bài học, không bị ép vội.

---

## 3. Detailed Rules

**Rule 1: Các trạng thái và ý nghĩa**

| State | Mô tả | Timer chạy? | Player action? |
|-------|-------|-------------|----------------|
| `LOBBY` | Chờ player chọn team, ấn Ready | ❌ | Chỉ team selection |
| `COUNTDOWN` | Đếm ngược 10s trước khi vào trận | ❌ (match timer) | ❌ |
| `PLAYING` | Trận đang diễn ra | ✅ | ✅ |
| `PAUSED` | Host pause — game đóng băng | ❌ (tất cả frozen) | ❌ |
| `RESULTS` | Trận kết thúc, hiển thị kết quả | ❌ | ❌ (chỉ xem) |

**Rule 2: Transition Table**

| Từ | Sang | Trigger | Điều kiện |
|----|------|---------|-----------|
| `LOBBY` | `COUNTDOWN` | Host ấn "Bắt đầu" | `can_start_match() == TRUE` |
| `COUNTDOWN` | `PLAYING` | Countdown timer hết (10s) | Tự động |
| `COUNTDOWN` | `LOBBY` | Host hủy | Bất kỳ lúc nào trong countdown |
| `PLAYING` | `PAUSED` | Host pause | Bất kỳ lúc nào |
| `PAUSED` | `PLAYING` | Host resume | Bất kỳ lúc nào |
| `PLAYING` | `RESULTS` | Match timer hết (10 phút) | Tự động |
| `PLAYING` | `RESULTS` | Host end sớm | Bất kỳ lúc nào (hoặc early termination) |
| `RESULTS` | `LOBBY` | Host dismiss | Bất kỳ lúc nào |

**Rule 3: Events phát ra khi transition**

- `LOBBY → COUNTDOWN`: phát `on_countdown_start()`
- `COUNTDOWN → PLAYING`: phát `on_match_start()` → Timer bắt đầu, gold tick bắt đầu, token distribution, spawn resources
- `COUNTDOWN → LOBBY`: phát `on_lobby_reset()`
- `PLAYING → PAUSED`: phát `on_match_paused()` → tất cả timer freeze
- `PAUSED → PLAYING`: phát `on_match_resumed()` → tất cả timer resume từ điểm dừng
- `PLAYING → RESULTS`: phát `on_match_end()` → tính partial tick, tính final score
- `RESULTS → LOBBY`: phát `on_lobby_open()` → reset toàn bộ state

**Rule 4: PAUSED behavior**
- Tất cả timer đóng băng: match timer, quiz timer, gold tick, veto window, countdown
- Không player nào thực hiện được hành động mới
- Hành động đang pending (veto window đang mở) bị **suspend** — timer tiếp tục từ điểm dừng khi resume
- UI hiển thị overlay "GAME PAUSED — Chờ giáo viên"

**Rule 5: Early Termination**
- Điều kiện: ≥2 team có `active_count == 0` đồng thời
- Khi điều kiện đúng: hiển thị **cảnh báo cho host** "2 team không có người chơi — kết thúc sớm?"
- Host quyết định: end sớm (→ RESULTS) hoặc tiếp tục chờ reconnect
- Không auto-terminate — host luôn quyết định cuối cùng

---

## 4. Formulas

**Formula 1: State Transition Guard**
```
can_transition(from_state, to_state, trigger):
  IF from_state == LOBBY AND to_state == COUNTDOWN:
    RETURN can_start_match()  // từ Team Management
  IF from_state == COUNTDOWN AND to_state == LOBBY:
    RETURN trigger == HOST_CANCEL
  IF from_state == PLAYING AND to_state == PAUSED:
    RETURN trigger == HOST_PAUSE
  IF from_state == PAUSED AND to_state == PLAYING:
    RETURN trigger == HOST_RESUME
  IF from_state == PLAYING AND to_state == RESULTS:
    RETURN trigger == MATCH_TIMER_EXPIRED OR trigger == HOST_END
  IF from_state == RESULTS AND to_state == LOBBY:
    RETURN trigger == HOST_DISMISS
  RETURN FALSE
```

**Formula 2: Paused Time Tracking**
```
// Khi pause:
pause_start_time = current_time

// Khi resume:
pause_duration = current_time - pause_start_time
match_elapsed += 0  // match_elapsed không tăng khi paused
// Tất cả timer offsets được điều chỉnh:
FOR each active_timer:
  timer.deadline += pause_duration
```
**Ý nghĩa:** Timer không bị reset khi pause — chỉ deadline bị đẩy lùi thêm `pause_duration`.

**Formula 3: Early Termination Check**
```
check_early_termination():
  disconnected_teams = count(teams WHERE active_count(team_id) == 0)
  IF disconnected_teams >= 2:
    notify_host("early_termination_available")
```
**Tần suất:** Kiểm tra mỗi khi `on_player_disconnected()` được gọi.

**Formula 4: Match Duration**
```
match_remaining = MATCH_DURATION_SECONDS - match_elapsed
// match_elapsed chỉ tăng khi state == PLAYING
// Khi state == PAUSED: match_elapsed đóng băng
```
**Phạm vi:** `match_elapsed` ∈ [0, 600] giây (10 phút)

---

## 5. Edge Cases

**EC1: Host hủy countdown**
- **Tình huống**: Host ấn "Bắt đầu" rồi đổi ý trong 10s countdown
- **Xử lý**: `COUNTDOWN → LOBBY` ngay lập tức. `on_lobby_reset()` phát — state sạch như trước
- **Kết quả**: Không có side effect — chưa có gì được khởi tạo ở COUNTDOWN

**EC2: Player disconnect đúng lúc COUNTDOWN**
- **Tình huống**: 1 player disconnect lúc T=5s countdown
- **Xử lý**: COUNTDOWN tiếp tục. Khi vào PLAYING, team đó thiếu 1 người (EC3 của Team Management)
- **Kết quả**: Match vẫn start bình thường — disconnect sau khi host đã confirm

**EC3: Host pause đúng lúc veto window**
- **Tình huống**: Veto window đang chạy (T=7/10s), host pause
- **Xử lý**: Veto timer suspend tại T=7. Khi resume, veto timer tiếp tục từ T=7 còn 3s
- **Kết quả**: Player không bị mất veto window do pause

**EC4: Match timer hết đúng lúc đang PAUSED**
- **Tình huống**: Match timer được tính khi PLAYING — không thể hết khi PAUSED
- **Xử lý**: `match_elapsed` đóng băng khi PAUSED, nên timer không thể expire khi paused
- **Kết quả**: Không xảy ra — bất biến đảm bảo bởi Formula 4

**EC5: Host dismiss RESULTS ngay lập tức**
- **Tình huống**: Host dismiss trước khi học sinh xem xong kết quả
- **Xử lý**: `RESULTS → LOBBY` ngay lập tức. State reset hoàn toàn
- **Kết quả**: Cho phép — host có toàn quyền

**EC6: Nhiều lần pause/resume liên tiếp**
- **Tình huống**: Host pause → resume → pause → resume trong 1 trận
- **Xử lý**: Mỗi pause cycle tích lũy `pause_duration` vào timer offsets. Không giới hạn số lần pause
- **Kết quả**: Match time luôn chính xác bất kể số lần pause

**EC7: Early termination khi 1 team còn 1 player**
- **Tình huống**: Team A: 0 active, Team B: 1 active, Team C: 0 active
- **Xử lý**: `disconnected_teams = 2 ≥ 2` → host nhận cảnh báo. Host quyết định end hay chờ
- **Kết quả**: Không force end — host luôn có lựa chọn

---

## 6. Dependencies

**Upstream (hệ thống này phụ thuộc vào):**

1. **Team Management** (design/gdd/team-management.md)
   - `can_start_match()` → guard cho LOBBY → COUNTDOWN transition
   - `active_count(team_id)` → kiểm tra early termination condition

2. **Timer System** (design/gdd/timer-system.md)
   - Cung cấp match countdown (10s) và match timer (10 phút)
   - Nhận `on_match_paused()` → freeze tất cả timers
   - Nhận `on_match_resumed()` → resume tất cả timers với adjusted deadlines

3. **Input System** (design/gdd/input-system.md)
   - Nhận host input: START, CANCEL, PAUSE, RESUME, END, DISMISS
   - Input System phải biết state hiện tại để validate input hợp lệ
   - Input System phân biệt host input với player input dựa trên role

4. **Networking Layer** (TIER 4, chưa thiết kế)
   - Cung cấp host identity: định nghĩa ai là host, xử lý host disconnect
   - ⚠️ **Defer**: Host identity, host disconnect handling, host reassignment → Networking Layer chịu trách nhiệm

**Downstream (hệ thống lắng nghe events từ Match State Machine):**

1. **Timer System** (design/gdd/timer-system.md)
   - Lắng nghe: `on_match_start()` → bắt đầu match timer + gold tick
   - Lắng nghe: `on_match_paused()` / `on_match_resumed()` → freeze/resume
   - Lắng nghe: `on_match_end()` → stop tất cả timers

2. **Resource Management** (design/gdd/resource-management.md)
   - Lắng nghe: `on_match_start()` → khởi tạo resource pools
   - Lắng nghe: `on_lobby_open()` → reset resource pools

3. **Occupancy System** (design/gdd/occupancy-system.md)
   - Lắng nghe: `on_match_start()` → token distribution, init castle states
   - Lắng nghe: `on_match_end()` → trigger partial tick + final score
   - Lắng nghe: `on_match_paused()` → freeze gold tick

4. **Spawn & Placement** (design/gdd/spawn-placement.md)
   - Lắng nghe: `on_match_start()` → spawn resources + castles trên map
   - Lắng nghe: `on_lobby_open()` → clear map

5. **Quiz System** (design/gdd/quiz-system.md)
   - Lắng nghe: `on_match_start()` → bắt đầu quiz cycle
   - Lắng nghe: `on_match_paused()` → suspend quiz timer
   - Lắng nghe: `on_match_end()` → stop quiz

6. **UI/HUD System** (TIER 4, chưa thiết kế)
   - Lắng nghe tất cả transitions để hiển thị đúng màn hình

---

## 7. Tuning Knobs

| Thông Số | Default | Safe Range | Gameplay Impact |
|----------|---------|-----------|-----------------|
| **COUNTDOWN_DURATION_SECONDS** | 10 | 3 - 30 | Thời gian đếm ngược trước khi vào trận. Ngắn = vào nhanh. Dài = chuẩn bị tâm lý. |
| **MATCH_DURATION_SECONDS** | 600 | 300 - 1800 | Thời lượng trận (10 phút default). 300s = nhanh cho demo. 1800s = trận dài cho lớp học. |
| **EARLY_TERMINATION_THRESHOLD** | 2 | 2 - 3 | Số team 0 active player để trigger cảnh báo early termination. 2 = còn 1 team chơi. 3 = tất cả disconnect. |
| **ALLOW_HOST_PAUSE** | TRUE | TRUE / FALSE | FALSE = không pause được, trận chạy liên tục (tournament mode). |
| **ALLOW_HOST_EARLY_END** | TRUE | TRUE / FALSE | FALSE = chỉ kết thúc khi timer hết tự nhiên. |
| **ALLOW_COUNTDOWN_CANCEL** | TRUE | TRUE / FALSE | FALSE = khi đã bấm Start không hủy được countdown. |

---

## 8. Acceptance Criteria

**State Transitions:**
- [ ] LOBBY → COUNTDOWN chỉ xảy ra khi `can_start_match() == TRUE`
- [ ] COUNTDOWN → PLAYING tự động sau đúng 10 giây
- [ ] COUNTDOWN → LOBBY khi host cancel
- [ ] PLAYING → PAUSED ngay lập tức khi host pause
- [ ] PAUSED → PLAYING ngay lập tức khi host resume
- [ ] PLAYING → RESULTS tự động khi match timer hết
- [ ] PLAYING → RESULTS khi host end sớm
- [ ] RESULTS → LOBBY khi host dismiss
- [ ] Không có transition nào ngoài bảng Rule 2

**Events:**
- [ ] `on_match_start()` phát khi COUNTDOWN → PLAYING
- [ ] `on_match_paused()` phát khi PLAYING → PAUSED
- [ ] `on_match_resumed()` phát khi PAUSED → PLAYING
- [ ] `on_match_end()` phát khi PLAYING → RESULTS
- [ ] `on_lobby_open()` phát khi RESULTS → LOBBY

**PAUSED behavior:**
- [ ] Tất cả timer đóng băng khi PAUSED (match timer, quiz timer, veto window, gold tick)
- [ ] Veto window suspend tại đúng thời điểm pause, resume từ đó
- [ ] UI hiển thị overlay "GAME PAUSED" khi PAUSED
- [ ] Không player nào thực hiện được hành động khi PAUSED

**Match Duration:**
- [ ] `match_elapsed` chỉ tăng khi state == PLAYING
- [ ] Match timer hết sau đúng `MATCH_DURATION_SECONDS` thời gian PLAYING (không tính thời gian PAUSED)
- [ ] Nhiều lần pause/resume: tổng thời gian PLAYING = MATCH_DURATION_SECONDS khi kết thúc

**Early Termination:**
- [ ] Khi ≥2 team có 0 active player: host nhận cảnh báo
- [ ] Host có thể chọn end sớm hoặc tiếp tục
- [ ] Không auto-terminate khi điều kiện đúng

**Edge Cases:**
- [ ] [EC1] Hủy countdown → state clean như trước khi start
- [ ] [EC2] Disconnect trong countdown → match vẫn start bình thường
- [ ] [EC3] Pause trong veto window → veto timer suspend, resume đúng
- [ ] [EC4] Match timer không thể hết khi PAUSED
- [ ] [EC6] Nhiều lần pause/resume → match time chính xác

---
