# Scoring & Ranking

**Last Updated**: 2026-04-03 (Approved)
**Status**: TIER 4 #1 | ✅ Approved

---

## Decisions Locked

| Gap | Quyết định |
|-----|-----------|
| G1 | Cả hai: live HUD suốt trận + full RESULTS screen — UI design khác nhau |
| G2 | Không có quiz gold — điểm chỉ từ castle income. Quiz chỉ cho gỗ/đá/sắt (resources), không cho vàng |
| G3 | Team ranking + individual top contributor per team |
| G4 | Lưu file/log kết quả sau mỗi trận cho giáo viên |
| G5 | Tie-break cuối: đồng hạng (draw) |

---

## 1. Overview

Hệ thống Scoring & Ranking tính toán và hiển thị thứ hạng của 3 team trong suốt trận và tại màn hình kết quả. **Nguồn điểm duy nhất là castle income** — +5G mỗi 30 giây per castle sở hữu, tích lũy suốt trận. Quiz chỉ cho gỗ/đá/sắt (mua vũ khí/phòng thủ), không cho vàng. Gold pool được quản lý bởi Resource Management; Scoring & Ranking chỉ đọc và hiển thị, không sở hữu dữ liệu. Trong trận, **live HUD** cập nhật real-time khi gold thay đổi. Khi match kết thúc, **RESULTS screen** hiển thị bảng xếp hạng đầy đủ với tie-break (castle count → token count → đồng hạng) và top contributor (nhiều câu đúng nhất) của từng team. Kết quả được **xuất ra file log** để giáo viên lưu trữ sau mỗi trận.

---

## 2. Player Fantasy

Trong trận, nhìn lên góc màn hình thấy **"Đỏ: 47G | Xanh: 31G | Vàng: 52G"** — con số thay đổi mỗi khi trả lời đúng hay khi gold tick. Cảm giác **"mình đang đuổi kịp"** khi Team Đỏ bắt đầu leo từ 31G lên 47G nhờ chiếm được Thành Cổ Loa.

Khi màn hình RESULTS xuất hiện, bảng vàng hiện ra với thứ hạng rõ ràng — không chỉ tổng điểm mà còn **"Top Contributor: Nguyễn Văn A — 18 câu đúng"**. Cảm giác được ghi nhận cá nhân dù chơi theo team. Học sinh thấy mình đã đóng góp cụ thể bao nhiêu vào chiến thắng của đội.

Với giáo viên, file log sau trận là **"bằng chứng học tập"** — ai trả lời đúng nhiều nhất, team nào kiểm soát lâu đài hiệu quả nhất, có thể dùng cho điểm số hoặc nhận xét trực tiếp.

---

## 3. Detailed Rules

**Rule 1: Nguồn điểm**
- Gold pool của team = **chỉ từ castle income**: +5G mỗi 30s per castle sở hữu
- Quiz correct → chỉ cho gỗ/đá/sắt (không cho vàng)
- Gold chỉ cộng, không bao giờ trừ
- Gold pool được lưu trong Resource Management — Scoring & Ranking chỉ đọc

**Rule 2: Team Ranking**
- Xếp hạng team dựa trên `gold_pool` tại thời điểm tính (live hoặc cuối trận)
- Tie-break theo thứ tự:
  1. `gold_pool` cao hơn → thắng
  2. Bằng gold → team sở hữu nhiều castle hơn lúc đó → thắng
  3. Bằng castle → team có nhiều token hơn → thắng
  4. Bằng tất cả → **đồng hạng** (cùng vị trí, không random)

**Rule 3: Individual Top Contributor**
- Mỗi team có đúng 1 "Top Contributor" = player trong team trả lời quiz đúng nhiều nhất
- Tính bằng `quiz_correct_count[player_id]` — đếm số câu đúng tích lũy cả trận
- Nếu 2 player cùng team bằng nhau → cả hai đều được hiển thị là top contributor
- Top Contributor chỉ hiển thị ở RESULTS screen (không live HUD)

**Rule 4: Live HUD Scoring**
- Cập nhật ngay lập tức khi `gold_pool` của bất kỳ team nào thay đổi
- Hiển thị: tên team + màu + gold hiện tại + thứ hạng hiện tại
- Không hiển thị tie-break chi tiết — chỉ thứ hạng số (1st/2nd/3rd)

**Rule 5: RESULTS Screen**
- Hiển thị sau khi `on_match_end()` được phát
- Nội dung: thứ hạng team + gold_pool + castle_count + token_count + top contributor per team
- Ở lại cho đến khi host dismiss
- Tie-break hiển thị rõ lý do (ví dụ: "Xanh thắng Đỏ do nhiều castle hơn")

**Rule 6: Match Log Export**
- Khi `on_match_end()`: tự động tạo file log
- Format: JSON hoặc CSV (cấu hình được)
- Nội dung log: timestamp, match duration, team results, individual quiz_correct_count per player
- Lưu vào thư mục cố định trên máy host
- Filename format: `match_YYYYMMDD_HHMMSS.json` (hoặc `.csv`) — timestamp đảm bảo không overwrite

---

## 4. Formulas

**Formula 1: Team Score**
```
score(team_id) = team.gold_pool  // đọc từ Resource Management
```
**Nguồn:** castle income duy nhất (Occupancy System, +5G/30s per castle)

---

**Formula 2: Team Ranking**
```
rank_teams(teams):
  sort by gold_pool DESC
  FOR ties in gold_pool:
    sort by castle_count DESC  // lấy từ Occupancy System
    FOR ties in castle_count:
      sort by token_count DESC  // lấy từ Occupancy System
      FOR ties in token_count:
        assign same rank (DRAW)

// Competition ranking — tied teams share same rank, next rank skipped
// Ví dụ 3 teams: 1st, 2nd, 2nd → không có 3rd
// Ví dụ 3 teams đồng hạng hoàn toàn: 1st, 1st, 1st
```
**Ví dụ:**
- Đỏ: 120G, 2 castles → 1st
- Xanh: 95G, 1 castle → 3rd (tie gold với Vàng, thua castle)
- Vàng: 95G, 2 castles → 2nd (tie gold với Xanh, thắng castle)

---

**Formula 3: Top Contributor per Team**
```
top_contributor(team_id):
  max_correct = max(quiz_correct_count[p] FOR p IN team.members)
  RETURN [p FOR p IN team.members WHERE quiz_correct_count[p] == max_correct]
```
**Phạm vi:** 1-3 player (nếu tất cả bằng nhau → cả 3 là top contributor)

---

**Formula 4: Match Log Record**
```
log = {
  timestamp: match_end_time,
  match_duration_seconds: match_elapsed,
  teams: [
    {
      team_id, name, color,
      final_gold: gold_pool,
      final_rank: rank,
      castle_count: castle_count_at_end,
      token_count: token_count_at_end,
      top_contributors: [player_id, ...],
      members: [
        { player_id, display_name, quiz_correct_count }
      ]
    }
  ]
}
```

---

## 5. Edge Cases

**EC1: Đồng hạng hoàn toàn (3 tie-break đều bằng)**
- **Tình huống**: Cả 3 team có gold, castle, token bằng nhau lúc kết thúc
- **Xử lý**: Tất cả 3 team được xếp hạng 1 (1st/1st/1st). RESULTS hiển thị "Đồng hạng — 3 team"
- **Kết quả**: Không có tiebreaker random — kết quả phản ánh đúng thực tế

**EC2: Đồng hạng một phần (2 team tie)**
- **Tình huống**: Đỏ 100G (1st), Xanh 80G (tie), Vàng 80G (tie) — castle bằng nhau, token bằng nhau
- **Xử lý**: Đỏ = 1st, Xanh = 2nd, Vàng = 2nd. Không có 3rd
- **Kết quả**: Vị trí 2 được dùng 2 lần, vị trí 3 bỏ trống

**EC3: Team có 0 gold (không chiếm castle + không trả lời đúng)**
- **Tình huống**: Team Vàng: 0 castle, 0 quiz correct → gold_pool = 0
- **Xử lý**: Hạng 3 với 0G. Top Contributor = tất cả player (đều 0 câu đúng)
- **Kết quả**: Hợp lệ — không loại team khỏi ranking

**EC4: Top Contributor của team disconnect hoàn toàn**
- **Tình huống**: Team Xanh: 2 player disconnect, 1 player còn lại có 5 câu đúng
- **Xử lý**: Player còn lại = Top Contributor. Player disconnect vẫn có quiz_correct_count từ trước khi disconnect
- **Kết quả**: Đếm đúng tất cả câu trả lời kể cả khi sau đó disconnect

**EC5: File log không ghi được (disk full / permission)**
- **Tình huống**: `on_match_end()` trigger log export nhưng ghi file thất bại
- **Xử lý**: Log thất bại được ghi vào in-memory buffer, hiển thị cảnh báo cho host. RESULTS screen vẫn hoạt động bình thường
- **Kết quả**: Lỗi log không ảnh hưởng gameplay hay RESULTS display

**EC6: Live HUD ranking thay đổi liên tục**
- **Tình huống**: Gold tick mỗi 30s + quiz correct liên tục → ranking thay đổi nhiều lần/giây
- **Xử lý**: HUD cập nhật mỗi khi `gold_pool_updated` event nhận được — không throttle
- **Kết quả**: Real-time chính xác, không lag nhân tạo

---

## 6. Dependencies

**Upstream (hệ thống này phụ thuộc vào):**

1. **Resource Management** (design/gdd/resource-management.md)
   - Cung cấp: `get_gold_pool(team_id)` → gold tích lũy hiện tại
   - Lắng nghe: `gold_pool_updated(team_id, new_gold)` → trigger HUD refresh

2. **Occupancy System** (design/gdd/occupancy-system.md)
   - Cung cấp: `get_castle_count(team_id)`, `get_token_count(team_id)` → tie-break và RESULTS display

3. **Quiz System** (design/gdd/quiz-system.md)
   - Cung cấp: `get_quiz_correct_count(player_id)` → tính Top Contributor (không liên quan đến gold)

4. **Team Management** (design/gdd/team-management.md)
   - Cung cấp: `get_team_members(team_id)` → danh sách player để tính Top Contributor và ghi log

5. **Match State Machine** (design/gdd/match-state-machine.md)
   - Lắng nghe: `on_match_start()` → reset tất cả counters
   - Lắng nghe: `on_match_end()` → trigger final ranking + log export
   - Lắng nghe: `on_lobby_open()` → clear RESULTS data

**Downstream (hệ thống được phụ thuộc bởi):**

1. **UI/HUD System** (TIER 4, chưa thiết kế)
   - Nhận: `ranking_updated(ranked_teams[])` → refresh live HUD
   - Nhận: `final_ranking_ready(results)` → hiển thị RESULTS screen

---

## 7. Tuning Knobs

| Thông Số | Default | Safe Range | Gameplay Impact |
|----------|---------|-----------|-----------------|
| **SHOW_LIVE_RANKING_HUD** | TRUE | TRUE / FALSE | FALSE = ẩn ranking trong trận, chỉ thấy ở RESULTS. Tăng bất ngờ lúc kết thúc. |
| **SHOW_GOLD_VALUES_IN_HUD** | TRUE | TRUE / FALSE | FALSE = chỉ hiện thứ hạng (1/2/3), không hiện số gold. Giảm áp lực số. |
| **LOG_FORMAT** | JSON | JSON / CSV | CSV dễ mở Excel. JSON dễ parse programmatically. |
| **LOG_DIRECTORY** | `user://match_logs/` | Đường dẫn hợp lệ | Thư mục lưu log trên máy host. |
| **SHOW_TOP_CONTRIBUTOR** | TRUE | TRUE / FALSE | FALSE = chỉ hiện team ranking, không hiện cá nhân. |
| **SHOW_TIEBREAK_REASON** | TRUE | TRUE / FALSE | TRUE = RESULTS giải thích lý do tie-break. FALSE = chỉ hiện thứ hạng. |

---

## 8. Acceptance Criteria

**Live HUD:**
- [ ] HUD hiển thị 3 team với tên, màu, gold hiện tại, thứ hạng
- [ ] HUD cập nhật ngay khi `gold_pool_updated` nhận được
- [ ] Thứ hạng HUD phản ánh đúng tie-break (castle → token)
- [ ] Khi `SHOW_GOLD_VALUES_IN_HUD = FALSE`: chỉ hiển thị 1st/2nd/3rd

**Final Ranking:**
- [ ] Team nhiều gold nhất = hạng 1
- [ ] Tie gold → team nhiều castle hơn = thắng
- [ ] Tie gold + castle → team nhiều token hơn = thắng
- [ ] Tie gold + castle + token → đồng hạng, cùng vị trí
- [ ] Đồng hạng 2 team: vị trí tiếp theo bị bỏ (1st, 2nd, 2nd — không có 3rd)
- [ ] Đồng hạng 3 team: tất cả 1st

**Top Contributor:**
- [ ] Mỗi team hiển thị player có `quiz_correct_count` cao nhất
- [ ] Nếu nhiều player bằng nhau → hiển thị tất cả
- [ ] Team 0 câu đúng → tất cả player là top contributor (đều 0)
- [ ] Top Contributor chỉ hiển thị ở RESULTS, không ở HUD

**Match Log:**
- [ ] Log tự động tạo khi `on_match_end()`
- [ ] Log chứa: timestamp, match duration, team results, quiz_correct_count per player
- [ ] Log lưu vào `LOG_DIRECTORY` trên máy host
- [ ] Lỗi ghi log → cảnh báo host, RESULTS vẫn hoạt động bình thường
- [ ] Format JSON hoặc CSV theo `LOG_FORMAT`

**Nguồn điểm:**
- [ ] gold_pool chỉ tăng từ castle income — quiz không cho vàng
- [ ] Team 0 castle suốt trận = 0G cuối trận

**Edge Cases:**
- [ ] [EC1] 3 team đồng hạng hoàn toàn → tất cả 1st
- [ ] [EC2] 2 team đồng hạng → vị trí 3 bỏ trống
- [ ] [EC3] Team 0G → hạng cuối, top contributor = tất cả player
- [ ] [EC4] Player disconnect → quiz_correct_count trước đó vẫn tính
- [ ] [EC5] Log thất bại → RESULTS không bị ảnh hưởng
- [ ] [EC6] HUD không throttle — cập nhật real-time

---
