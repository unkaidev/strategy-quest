# Team Management

**Last Updated**: 2026-04-03 (Approved)
**Status**: TIER 3 #4 | ✅ Approved

---

## Decisions Locked

| Gap | Quyết định |
|-----|-----------|
| G1 | 3 players/team (9 players tổng) |
| G2 | Player tự chọn team trong lobby |
| G3 | Option B — Team owns membership only; resource/gold/token data owned by respective systems |
| G4 | Tên/màu cố định: Đỏ (TEAM_A) / Xanh (TEAM_B) / Vàng (TEAM_C) |
| G5 | Disconnect = drop (chơi thiếu người); player có thể reconnect chơi tiếp |

---

## 1. Overview

Hệ thống Team Management quản lý cấu trúc thành viên của 3 team trong suốt vòng đời một trận đấu — từ giai đoạn lobby (player tự chọn team) đến khi match kết thúc. Mỗi team có tên và màu cố định (Đỏ/Xanh/Vàng), tối đa 3 player. Team Management là **source of truth duy nhất** cho thông tin thành viên: ai đang trong team nào, trạng thái kết nối của từng player, và ai được phép thực hiện hành động trong trận. Team Management **không** sở hữu resource pool hay gold — những dữ liệu đó thuộc Resource Management và Occupancy System — nhưng cung cấp `team_id` và `player_id` làm khóa để các system khác tra cứu. Khi player disconnect, team tiếp tục chơi với số thành viên còn lại; player có thể reconnect và tiếp tục với đúng team cũ.

---

## 2. Player Fantasy

Khi bước vào lobby, người chơi thấy 3 ô team màu Đỏ / Xanh / Vàng — mỗi ô hiển thị danh sách thành viên đang chờ. Cảm giác **"chọn phe"** tạo ra sự cam kết ngay từ đầu: bạn bè rủ nhau vào cùng team Đỏ, hoặc chia ra để cạnh tranh. Khi đủ 3 người ấn Ready, màu team sáng lên — cảm giác **"đội mình đã sẵn sàng chiến."**

Trong trận, mỗi hành động — trả lời quiz, đề xuất mua vũ khí, vote veto — đều mang màu sắc của team. Bảng xếp hạng hiển thị màu Đỏ/Xanh/Vàng rõ ràng, tạo ra **cảm giác đại diện cho màu cờ**. Khi một đồng đội disconnect, cảm giác **"phải gánh thêm"** — team vẫn tiếp tục, không bỏ cuộc.

---

## 3. Detailed Rules

**Rule 1: Cấu trúc dữ liệu**
- `Team` struct: `{ team_id, name, color, members: [Player] }`
- `Player` struct: `{ player_id, display_name, team_id, connection_status ∈ {CONNECTED, DISCONNECTED}, is_ready }`
- 3 team cố định: `TEAM_A` (Đỏ), `TEAM_B` (Xanh), `TEAM_C` (Vàng)

**Rule 2: Team Selection trong Lobby**
- Mỗi player chọn 1 trong 3 team bằng cách ấn vào ô team
- Player chưa chọn team không thể ấn Ready — nút Ready bị disabled cho đến khi join team
- Player có thể đổi team bất kỳ lúc nào trong lobby (trước khi match start)
- Tối đa 3 player/team. Team đã đủ 3 người → ô bị khóa, player khác không vào được
- Tối thiểu 1 player/team để match có thể bắt đầu

**Rule 3: Match Start Condition**
- Match chỉ start khi: tất cả player đã chọn team + ấn Ready + giáo viên/host xác nhận
- Nếu một team có 0 player khi host start → match bị chặn, báo lỗi
- Host có thể kick player chưa ready khỏi lobby → player bị remove, slot team giải phóng

**Rule 4: Player Actions trong Match**
- Chỉ player có `connection_status = CONNECTED` mới thực hiện được hành động
- Mọi hành động (quiz answer, purchase proposal, veto vote, attack proposal) đều gắn `player_id` của người thực hiện
- Không có "AI substitution" — team thiếu người hoạt động với số thành viên còn lại

**Rule 5: Disconnect Handling**
- Khi player disconnect: `connection_status = DISCONNECTED` ngay lập tức
- Team tiếp tục chơi bình thường với thành viên còn lại
- Hành động đang pending của player disconnect (vd: đang trong veto window) bị tính là **không vote** (abstain)
- Player reconnect: `connection_status = CONNECTED`, giữ nguyên team cũ, tiếp tục bình thường

**Rule 6: Team Immutability sau Match Start**
- Sau khi match start, không thể đổi team
- `team_id` của player là bất biến suốt trận

---

## 4. Formulas

**Formula 1: Team Capacity Check**
```
can_join(team_id, player_id):
  IF count(team.members WHERE connection_status == ANY) >= MAX_TEAM_SIZE: RETURN FALSE
  RETURN TRUE

// MAX_TEAM_SIZE = 3
```

**Formula 2: Active Player Count**
```
active_count(team_id) = count(team.members WHERE connection_status == CONNECTED)
```
**Phạm vi:** 0 (tất cả disconnect) → 3 (đủ thành viên)
**Dùng bởi:** Veto system — `active_count` xác định ngưỡng vote hợp lệ

**Formula 3: Veto Quorum với Disconnect**
```
// Kế thừa từ Input System: ≥1 veto = blocked
// Disconnect không tạo implicit veto — chỉ CONNECTED players mới vote
veto_triggered(team_id) = count(veto_votes WHERE player.connection_status == CONNECTED) >= 1
```
**Ví dụ:** Team 3 người, 1 disconnect → 2 người còn lại vote. 1 người veto = blocked.

**Formula 4: Match Start Validation**
```
can_start_match():
  FOR each team IN [TEAM_A, TEAM_B, TEAM_C]:
    IF count(team.members) == 0: RETURN FALSE
  IF count(all_players WHERE is_ready == FALSE) > 0: RETURN FALSE
  RETURN TRUE
```

---

## 5. Edge Cases

**EC1: Team bị full khi player muốn vào**
- **Tình huống**: Team Đỏ đã có 3 người, player thứ 4 cố vào
- **Xử lý**: Ô Team Đỏ bị khóa (disabled), player chỉ thấy 2 ô còn lại
- **Kết quả**: Không thể join, không có error — UI prevent luôn

**EC2: Tất cả player dồn vào 1 team**
- **Tình huống**: 9 player muốn vào Team Đỏ, nhưng cap = 3
- **Xử lý**: Chỉ 3 người đầu vào được. Người còn lại phải chọn team khác
- **Kết quả**: Rule 3 chặn match start nếu có team 0 player

**EC3: Tất cả player của 1 team disconnect**
- **Tình huống**: Team Xanh mất kết nối hoàn toàn (active_count = 0) giữa trận
- **Xử lý**: Match tiếp tục. Team Xanh không thực hiện được hành động nào. Tài nguyên và castle vẫn thuộc Team Xanh cho đến khi bị chiếm qua combat
- **Kết quả**: Team Xanh thua thực tế nhưng match không tự kết thúc

**EC4: Player reconnect đúng lúc veto window**
- **Tình huống**: Player disconnect lúc T=5, reconnect lúc T=8 trong veto window 10s
- **Xử lý**: Player reconnect với `connection_status = CONNECTED` ngay, có thể vote veto trong 2s còn lại
- **Kết quả**: Reconnect restore quyền hành động ngay lập tức

**EC5: Player đổi team liên tục trong lobby**
- **Tình huống**: Player A vào Đỏ → Xanh → Vàng → Đỏ trước khi start
- **Xử lý**: Mỗi lần đổi team cũ giải phóng 1 slot, team mới tăng 1 player. Final team = team lúc match start
- **Kết quả**: Hợp lệ — lobby cho phép đổi tự do

**EC6: Host start match khi có player chưa ready**
- **Tình huống**: 8/9 player ready, host bấm start
- **Xử lý**: `can_start_match()` trả về FALSE. Hiển thị danh sách player chưa ready
- **Kết quả**: Match không start cho đến khi tất cả ready hoặc host kick player chưa ready

---

## 6. Dependencies

**Upstream (hệ thống này phụ thuộc vào):**

1. **Match State Machine** (TIER 3, chưa thiết kế)
   - Cung cấp lifecycle events: `on_lobby_open()`, `on_match_start()`, `on_match_end()`
   - Team Management lock team composition khi nhận `on_match_start()`

2. **Input System** (design/gdd/input-system.md)
   - Cung cấp player input events: team selection, ready toggle, veto vote
   - Input System cần `player_id` từ Team Management để route input đúng team

3. **Networking Layer** (TIER 4, chưa thiết kế)
   - Cung cấp `on_player_connected(player_id)` / `on_player_disconnected(player_id)`
   - Team Management cập nhật `connection_status` dựa trên networking events

**Downstream (hệ thống được phụ thuộc bởi):**

1. **Quiz System** (design/gdd/quiz-system.md)
   - Nhận: `get_active_players(team_id)` → danh sách player CONNECTED để giao quiz
   - Nhận: `get_team_id(player_id)` → xác định team của người trả lời

2. **Resource Management** (design/gdd/resource-management.md)
   - Nhận: `get_team_id(player_id)` → cộng resource vào đúng team khi quiz correct

3. **Combat Resolution** (design/gdd/combat-resolution.md)
   - Nhận: `get_active_count(team_id)` → kiểm tra team có player nào CONNECTED không trước khi cho phép attack

4. **Weapon/Defense Purchase** (design/gdd/weapon-defense.md)
   - Nhận: `get_active_players(team_id)` → xác định highest contributor trong số player CONNECTED

5. **Input System** (design/gdd/input-system.md)
   - Nhận: `is_player_connected(player_id)` → validate input có hợp lệ không

6. **UI/HUD System** (TIER 4, chưa thiết kế)
   - Nhận: `team_composition_updated(...)`, `player_connection_changed(player_id, status)`

---

## 7. Tuning Knobs

| Thông Số | Default | Safe Range | Gameplay Impact |
|----------|---------|-----------|-----------------|
| **MAX_TEAM_SIZE** | 3 | 1 - 5 | Số player tối đa/team. 1 = 1v1v1 solo. 5 = team lớn hơn, nhiều veto hơn. |
| **MIN_PLAYERS_PER_TEAM** | 1 | 1 - 3 | Team cần tối thiểu bao nhiêu player để match start. 1 = linh hoạt. 3 = bắt buộc đủ team. |
| **ALLOW_TEAM_SWITCH_IN_LOBBY** | TRUE | TRUE / FALSE | TRUE = player đổi team tự do. FALSE = lock ngay khi chọn. |
| **DISCONNECT_ABSTAIN_VETO** | TRUE | TRUE / FALSE | TRUE = player disconnect không tính là veto (abstain). FALSE = disconnect = implicit veto. |
| **ALLOW_RECONNECT** | TRUE | TRUE / FALSE | TRUE = player disconnect có thể rejoin cùng team. FALSE = drop vĩnh viễn. |
| **HOST_CAN_KICK_UNREADY** | TRUE | TRUE / FALSE | TRUE = host có thể kick player chưa ready để start match. FALSE = phải chờ tất cả ready. |

---

## 8. Acceptance Criteria

**Lobby — Team Selection:**
- [ ] 3 ô team hiển thị: Đỏ (TEAM_A), Xanh (TEAM_B), Vàng (TEAM_C)
- [ ] Player chọn team → tên xuất hiện trong ô team đó
- [ ] Team đủ 3 người → ô bị khóa, player khác không join được
- [ ] Player đổi team → slot team cũ +1, slot team mới -1
- [ ] Player ấn Ready → `is_ready = TRUE`, hiển thị trạng thái ready

**Match Start:**
- [ ] `can_start_match()` = FALSE nếu bất kỳ team nào có 0 player
- [ ] `can_start_match()` = FALSE nếu có bất kỳ player nào `is_ready = FALSE`
- [ ] Match start → team composition locked, không đổi được nữa
- [ ] Host kick player chưa ready → player bị remove, slot giải phóng

**Player Actions trong Match:**
- [ ] Player DISCONNECTED không thực hiện được hành động nào
- [ ] Mọi hành động đều gắn đúng `player_id` của người thực hiện
- [ ] `get_team_id(player_id)` trả về đúng team cho mọi player

**Disconnect & Reconnect:**
- [ ] Player disconnect → `connection_status = DISCONNECTED` ngay lập tức
- [ ] Player disconnect đang trong veto window → tính là abstain (không veto)
- [ ] Team vẫn tiếp tục hoạt động khi có player disconnect
- [ ] Player reconnect → `connection_status = CONNECTED`, đúng team cũ, không mất state
- [ ] Tất cả player 1 team disconnect → match vẫn tiếp tục, team không hành động được

**Edge Cases:**
- [ ] [EC1] Team full → ô UI disabled
- [ ] [EC2] 9 player cùng chọn 1 team → chỉ 3 người vào, còn lại phải chọn team khác
- [ ] [EC3] Team 0 active players → match không tự kết thúc
- [ ] [EC4] Reconnect trong veto window → có thể vote trong thời gian còn lại
- [ ] [EC5] Đổi team nhiều lần trong lobby → hợp lệ
- [ ] [EC6] Host start với player chưa ready → bị chặn, hiển thị danh sách chưa ready

---
