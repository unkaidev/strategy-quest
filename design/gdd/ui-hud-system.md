# UI/HUD System

**Last Updated**: 2026-04-04 (Approved)
**Status**: TIER 4 #2 | ✅ Approved

---

## Decisions Locked

| Gap | Quyết định |
|-----|-----------|
| G1 | Platform: Desktop/laptop 1920×1080 (primary target) |
| G2 | 1 máy host (giáo viên) + học sinh dùng thiết bị riêng → 2 layout: Host View & Student View |
| G3 | Perfect info: tất cả thấy gỗ/đá/sắt + gold của cả 3 team |
| G4 | Quiz: overlay toàn màn hình |
| G5 | Song ngữ Việt-Anh, chọn từ đầu (startup language select) |

---

## 1. Overview

Hệ thống UI/HUD System định nghĩa toàn bộ giao diện hiển thị của StrategyQuest — từ màn hình Lobby đến RESULTS. Hệ thống hoạt động theo **2 chế độ hiển thị**: **Host View** (máy giáo viên — điều khiển match, xem toàn bộ) và **Student View** (thiết bị học sinh — tập trung vào team mình + map chung). Giao diện hỗ trợ **song ngữ Việt-Anh**, chọn lúc khởi động. Mọi thông tin là **perfect info**: tất cả player thấy gỗ/đá/sắt/gold của cả 3 team. UI/HUD System **không chứa logic game** — chỉ subscribe events từ các system khác và render lại. Gồm 7 màn hình: Lobby, Countdown, Game HUD, Quiz Overlay, Action Overlay (purchase/attack/veto), Pause Overlay, và Results Screen.

---

## 2. Player Fantasy

**Học sinh (Student View):** Mở thiết bị lên thấy ngay map với 3 lâu đài và màu team rõ ràng. Khi quiz bật lên, toàn màn hình tập trung — không bị phân tâm bởi thông tin khác. Nhìn thấy gỗ/đá/sắt tăng dần sau mỗi câu đúng tạo cảm giác **"công sức được ghi nhận ngay lập tức"**. Khi đội mình chiếm được Thành Cổ Loa, badge màu đỏ bật sáng trên map — **khoảnh khắc tập thể** cả team nhìn thấy cùng lúc.

**Giáo viên (Host View):** Nhìn một màn hình thấy toàn bộ trận đấu — 3 team, tài nguyên, lâu đài, thứ hạng, timer. Nút Pause nổi bật, luôn trong tầm tay. Khi cần giải thích bài học, pause → toàn bộ học sinh thấy overlay "Tạm dừng". Cuối trận, màn hình RESULTS tự đẹp đủ để chiếu lên bảng cho cả lớp xem.

---

## 3. Detailed Rules

**Rule 1: Màn hình inventory (8 screens)**

| Screen | Trigger vào | Trigger ra | Host View | Student View |
|--------|-------------|------------|-----------|--------------|
| Pre-match Setup | Host ấn "Cài đặt trận" trên Startup | Host ấn "Mở Lobby" hoặc "Quay lại" | ✅ Chọn khối thi + quản lý câu hỏi | ❌ Không hiển thị |
| Lobby | `match_config` broadcast từ Pre-match Setup | `on_countdown_start()` | ✅ Team list, Start button | ✅ Team select, Ready |
| Countdown | `on_countdown_start()` | `on_match_start()` | ✅ Đếm ngược + Cancel | ✅ Đếm ngược |
| Game HUD | `on_match_start()` | `on_match_end()` | ✅ Full view + Pause/End | ✅ Map + resources + ranking |
| Quiz Overlay | Quiz event | Quiz end / timeout | ❌ Không hiển thị | ✅ Toàn màn hình |
| Action Overlay | Purchase/Attack/Veto event | Action resolved | ✅ Xem tất cả proposals | ✅ Chỉ action của team mình |
| Pause Overlay | `on_match_paused()` | `on_match_resumed()` | ✅ Resume button | ✅ "Tạm dừng" overlay |
| Results Screen | `on_match_end()` | `on_lobby_open()` | ✅ Full results + Dismiss | ✅ Full results (read-only) |

**Rule 2: Game HUD layout (Student View)**
- **Vùng trung tâm (60%)**: Map isometric — 3 lâu đài + badge owner + token icon trên castle, 6 vị trí khai thác tài nguyên
- **Bảng trái (20%)**: Team panel × 3 — tên + màu, gỗ/đá/sắt/gold, thứ hạng hiện tại, token đang giữ (icon nhỏ)
- **Thanh trên**: Match timer (đếm ngược), tên trận
- **Thanh dưới**: Event log — `EVENT_LOG_SIZE` dòng gần nhất (default 3) — capture, purchase, combat

**Rule 3: Game HUD layout (Host View)**
- Giống Student View + thêm:
- **Thanh dưới phải**: Nút Pause (nổi bật), Nút End Match
- **Cảnh báo early termination**: Banner đỏ khi ≥2 team 0 active player

**Rule 4: Quiz Overlay**
- Toàn màn hình — che hoàn toàn Game HUD
- Hiển thị: câu hỏi, 4 đáp án, timer bar (30s), tên player đang trả lời
- Ngôn ngữ theo cài đặt startup
- Kết quả hiển thị ngay sau submit: ✅ Đúng / ❌ Sai + đáp án đúng

**Rule 5: Action Overlay (purchase/attack/veto)**
- Panel bán transparent đè lên Game HUD (không che map hoàn toàn)
- Purchase: hiển thị item muốn mua, cost, ai đề xuất, countdown veto 10s
- Attack: hiển thị castle target, ATK value, ai đề xuất, countdown veto 10s
- Veto: nút Veto nổi bật cho player cùng team, 10s countdown bar

**Rule 6: Language (song ngữ)**
- Startup screen: chọn Tiếng Việt / English
- Toàn bộ UI text render theo lựa chọn
- Tên lâu đài (Thành Cổ Loa, Thành Thăng Long, Kinh Thành Huế) luôn giữ nguyên tiếng Việt
- Tên resource: Gỗ/Đá/Sắt/Vàng (VI) hoặc Wood/Stone/Iron/Gold (EN)

---

## 4. Formulas

**Formula 1: Screen State Machine**
```
current_screen = f(match_state, active_overlay):

  IF match_state == LOBBY:       show Lobby
  IF match_state == COUNTDOWN:   show Countdown
  IF match_state == PLAYING:
    IF paused:                   show Pause Overlay over Game HUD
    ELIF quiz_active:            show Quiz Overlay (Student) / Game HUD (Host)
    ELIF action_pending:
      IF viewer == HOST:         show All Pending Actions panel over Game HUD
      ELIF action.team_id == viewer.team_id: show Action Overlay over Game HUD
      ELSE:                      show Game HUD  // student không liên quan
    ELSE:                        show Game HUD
  IF match_state == RESULTS:     show Results Screen
```
**Ưu tiên overlay:** Pause > Quiz > Action > Game HUD

---

**Formula 2: Team Panel render**
```
FOR each team IN [TEAM_A, TEAM_B, TEAM_C]:
  render(
    name: team.name,
    color: team.color,
    wood: team.wood_pool,
    stone: team.stone_pool,
    iron: team.iron_pool,
    gold: team.gold_pool,
    rank: current_rank(team),
    castles: castle_count(team)
  )
```
**Cập nhật khi:** `resource_updated`, `gold_pool_updated`, `castle_ownership_changed`

---

**Formula 3: Event Log**
```
event_log = circular_buffer(size=3)  // giữ 3 event gần nhất

ON any game event (capture, purchase, combat_result):
  event_log.push(format_event(event, language))
  render_event_log(event_log.last(3))
```
**Format ví dụ (VI):** `"Team Đỏ chiếm Thành Cổ Loa"` | `"Team Xanh mua Ballista"`

---

**Formula 4: Veto Countdown Bar**
```
veto_bar_fill = veto_time_remaining / VETO_WINDOW_SECONDS
// 1.0 = full (vừa bắt đầu) → 0.0 = hết giờ
// Màu: xanh lá (>0.5) → vàng (0.2-0.5) → đỏ (<0.2)
```

---

## 5. Edge Cases

**EC1: Quiz Overlay hiện trên Host View**
- **Tình huống**: Host đang xem Game HUD, học sinh của team A đang làm quiz
- **Xử lý**: Host View KHÔNG hiển thị Quiz Overlay — giữ nguyên Game HUD để giáo viên quan sát toàn bộ. Host thấy indicator nhỏ "Team A đang quiz"
- **Kết quả**: Giáo viên không bị mất visibility khi học sinh làm quiz

**EC2: Nhiều Action Overlay đồng thời**
- **Tình huống**: Team A đang trong veto window mua Ballista, Team B đồng thời đề xuất tấn công
- **Xử lý**: Mỗi student chỉ thấy action overlay liên quan đến team mình. Host thấy cả 2 trong danh sách pending actions
- **Kết quả**: Student không bị overwhelmed — chỉ thấy 1 overlay tại 1 thời điểm

**EC3: Màn hình nhỏ hơn 1920×1080**
- **Tình huống**: Học sinh dùng tablet/laptop 1366×768
- **Xử lý**: UI scale xuống proportionally, không cắt content. Minimum supported: 1280×720
- **Kết quả**: Layout vẫn usable ở 1280×720 — elements nhỏ hơn nhưng không chồng lên nhau

**EC4: Chuyển ngôn ngữ sau khi đã vào lobby**
- **Tình huống**: Giáo viên muốn đổi từ Việt sang Anh sau khi app đã chạy
- **Xử lý**: Ngôn ngữ chỉ chọn được ở startup screen. Trong match không thể đổi để tránh UI flicker
- **Kết quả**: Language lock sau startup — nhất quán suốt session

**EC5: Event log overflow (quá nhiều event cùng lúc)**
- **Tình huống**: Combat + capture + purchase xảy ra trong 1 giây
- **Xử lý**: Circular buffer giữ 3 event mới nhất theo timestamp. Events cũ bị đẩy ra
- **Kết quả**: Log luôn hiển thị 3 event gần nhất — không scroll, không overflow

**EC6: Pause Overlay đè lên Action Overlay**
- **Tình huống**: Host pause đúng lúc veto window đang mở
- **Xử lý**: Pause Overlay ưu tiên cao nhất (Formula 1). Action Overlay bị ẩn. Khi resume, Action Overlay hiển thị lại với timer đã được suspend
- **Kết quả**: Pause trumps all overlays, action vẫn tiếp tục sau resume

---

## 6. Dependencies

**Upstream (hệ thống này phụ thuộc vào):**

1. **Match State Machine** (design/gdd/match-state-machine.md)
   - Lắng nghe: tất cả state transition events để trigger screen changes
   - `on_match_start()`, `on_match_paused()`, `on_match_resumed()`, `on_match_end()`, `on_lobby_open()`

2. **Resource Management** (design/gdd/resource-management.md)
   - Lắng nghe: `resource_updated(team_id, wood, stone, iron)` → refresh team panel
   - Lắng nghe: `gold_pool_updated(team_id, gold)` → refresh gold display

3. **Scoring & Ranking** (design/gdd/scoring-ranking.md)
   - Lắng nghe: `ranking_updated(ranked_teams[])` → refresh rank display trong HUD
   - Lắng nghe: `final_ranking_ready(results)` → render Results Screen

4. **Quiz System** (design/gdd/quiz-system.md)
   - Lắng nghe: `quiz_started(player_id, question)` → show Quiz Overlay cho đúng student
   - Lắng nghe: `quiz_answered(player_id, correct, answer)` → show kết quả trong overlay
   - Lắng nghe: `quiz_timeout(player_id)` → hide Quiz Overlay

5. **Occupancy System** (design/gdd/occupancy-system.md)
   - Lắng nghe: `castle_ownership_changed(castle_id, new_owner)` → update castle badge trên map
   - Lắng nghe: `token_transferred(token_id, new_owner)` → update token display

6. **Input System** (design/gdd/input-system.md)
   - Lắng nghe: `purchase_proposed(team_id, item)` → show Action Overlay
   - Lắng nghe: `attack_proposed(team_id, castle_id)` → show Action Overlay
   - Lắng nghe: `veto_window_tick(remaining_ms)` → update veto countdown bar

7. **Team Management** (design/gdd/team-management.md)
   - Lắng nghe: `player_connection_changed(player_id, status)` → update connection indicator
   - Cung cấp: team composition cho Lobby screen

**Downstream (hệ thống được phụ thuộc bởi):**
- Không có — UI/HUD là hệ thống đầu ra (sink), không có system nào phụ thuộc vào nó

---

## 7. Tuning Knobs

| Thông Số | Default | Safe Range | Gameplay Impact |
|----------|---------|-----------|-----------------|
| **MIN_SUPPORTED_RESOLUTION** | 1280×720 | 1280×720 - 1920×1080 | Resolution tối thiểu để UI không vỡ layout. |
| **EVENT_LOG_SIZE** | 3 | 1 - 10 | Số event hiển thị trong event log. 3 = gọn. 10 = verbose. |
| **VETO_BAR_COLOR_THRESHOLDS** | 0.5 / 0.2 | 0.1 - 0.9 | Ngưỡng đổi màu veto bar (xanh→vàng→đỏ). |
| **QUIZ_RESULT_DISPLAY_DURATION** | 2s | 1 - 5s | Thời gian hiển thị kết quả quiz (✅/❌) trước khi đóng overlay. |
| **DEFAULT_LANGUAGE** | VI | VI / EN | Ngôn ngữ mặc định khi không có lựa chọn startup. |
| **HOST_INDICATOR_QUIZ_ACTIVE** | TRUE | TRUE / FALSE | TRUE = Host thấy indicator "Team X đang quiz". FALSE = ẩn. |
| **ACTION_OVERLAY_OPACITY** | 0.85 | 0.5 - 1.0 | Độ mờ của Action Overlay đè lên Game HUD. |

---

## 8. Acceptance Criteria

**Screen Navigation:**
- [ ] App start → Lobby screen
- [ ] `on_countdown_start()` → Countdown screen
- [ ] `on_match_start()` → Game HUD
- [ ] `on_match_paused()` → Pause Overlay đè lên Game HUD
- [ ] `on_match_resumed()` → Pause Overlay ẩn, Game HUD tiếp tục
- [ ] `on_match_end()` → Results Screen
- [ ] `on_lobby_open()` → Lobby screen, reset toàn bộ UI state

**Game HUD:**
- [ ] Team panel hiển thị gỗ/đá/sắt/gold + thứ hạng của cả 3 team
- [ ] Castle badge trên map cập nhật màu ngay khi ownership thay đổi
- [ ] Match timer đếm ngược chính xác
- [ ] Event log hiển thị 3 event gần nhất, cập nhật real-time
- [ ] Host View có nút Pause và End Match nổi bật
- [ ] Host View hiển thị banner cảnh báo khi ≥2 team 0 active player

**Quiz Overlay:**
- [ ] Student View: Quiz Overlay toàn màn hình khi quiz bắt đầu
- [ ] Host View: Game HUD giữ nguyên khi student làm quiz, có indicator "Team X đang quiz"
- [ ] Kết quả (✅/❌) hiển thị `QUIZ_RESULT_DISPLAY_DURATION` giây sau submit
- [ ] Overlay đóng tự động sau khi hết thời gian hiển thị kết quả

**Action Overlay:**
- [ ] Student thấy overlay khi team mình có purchase/attack proposal
- [ ] Veto countdown bar đổi màu xanh→vàng→đỏ theo ngưỡng
- [ ] Pause Overlay ưu tiên hơn Action Overlay (Action bị ẩn khi pause)
- [ ] Action Overlay hiện lại sau resume với timer đúng

**Language:**
- [ ] Startup screen có lựa chọn Tiếng Việt / English
- [ ] Toàn bộ UI text render đúng ngôn ngữ đã chọn
- [ ] Tên lâu đài luôn tiếng Việt bất kể ngôn ngữ chọn
- [ ] Language lock sau startup — không thể đổi trong session

**Resolution:**
- [ ] Layout hoàn chỉnh ở 1920×1080
- [ ] Layout usable (không chồng, không cắt) ở 1280×720

**Edge Cases:**
- [ ] [EC1] Host không thấy Quiz Overlay của student
- [ ] [EC2] Student chỉ thấy 1 Action Overlay (team mình)
- [ ] [EC3] 1280×720 không vỡ layout
- [ ] [EC4] Language không thể đổi sau startup
- [ ] [EC5] Event log không overflow — circular buffer 3 items
- [ ] [EC6] Pause ẩn Action Overlay, resume hiện lại đúng

---
