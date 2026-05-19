# Movement System

**Last Updated**: 2026-05-10
**Status**: TIER 2 | ✅ Implemented

---

## 1. Overview

Movement System quản lý vị trí của từng player trên lưới **20×20** và chi phí năng lượng để di chuyển giữa các location. Mỗi player có một **energy pool** (**8 EP/lượt**, tự động nạp đầy sau mỗi lần di chuyển được commit). Để di chuyển đến một location, player tốn EP dựa trên **khoảng cách Manhattan × hệ số terrain** của location đích (Dijkstra trên complete graph). Nếu không đủ EP, di chuyển bị từ chối ngay lập tức.

Cơ chế "reset sau mỗi move" **tự nhiên giới hạn player 1 move/lượt**: sau khi dùng 7–8 EP để di chuyển, EP còn lại là 0–1, không đủ để đi thêm bước nào. Sau khi quiz hoàn thành (commit), EP nạp đầy 8 cho lượt tiếp theo. Vault (**Kho Tri Thức**) được thiết kế cách xa tất cả spawn điểm để đảm bảo **không thể đến trong lượt đầu tiên**: gần nhất là Gold (9 EP), vượt quá budget 8 EP.

---

## 2. Player Fantasy

Người chơi cảm thấy **"Mỗi lượt tôi có đúng một quyết định di chuyển thực sự."**

- **Năng lượng theo lượt**: Tôi có 8 EP mỗi lượt — vừa đủ để đi đến tài nguyên gần nhất, không đủ để chaining nhiều địa điểm. Mỗi lượt là một câu hỏi rõ ràng: tôi đi đâu hôm nay?
- **Vault là mục tiêu dài hạn**: Kho Tri Thức ở trung tâm bản đồ — không thể đến ngay lượt 1. Phải qua một điểm trung gian (tài nguyên), mở ra câu chuyện "lập kế hoạch 2 lượt".
- **Terrain tạo sắc thái chiến lược**: Rừng Gỗ gần Gold hơn nhưng tốn thêm 20% EP vì hệ số rừng. Núi Đá gần Red/Blue hơn nhưng tốn thêm 30%. Không phải mọi bước đi đều như nhau.
- **Xem trước rõ ràng**: Hover vào location → thấy ngay chi phí EP và đường đi sáng lên — không có bất ngờ bực bội.

---

## 3. Detailed Rules

**Rule 1: Energy Per Turn**
- Mỗi player có 1 energy pool riêng (không chia sẻ với team)
- EP khởi đầu: **8 EP** khi match bắt đầu (`ENERGY_PER_TURN = 8`)
- EP **tự động nạp đầy về 8 ngay sau mỗi `commit_move()`** (sau khi quiz hoàn thành)
- EP không thể xuống dưới 0 — di chuyển bị từ chối trước khi trừ
- EP còn lại sau move không tích lũy sang lượt tiếp — luôn reset về 8

**Rule 2: Edge Cost (công thức cạnh đồ thị)**

Tất cả 10 location (+ spawn tents) tạo thành **complete graph** — mọi cặp location đều nối thẳng. Chi phí cạnh A → B:

```
edge_cost(A, B) = manhattan_distance(A, B) × terrain_mult(B)
```

Hệ số terrain của location **đích** (`terrain_mult`):

| Terrain      | Multiplier | Áp dụng cho             |
|--------------|-----------|-------------------------|
| Plain (đồng) | ×1.0      | Castles, Iron, Vault     |
| Forest (rừng)| ×1.2      | Wood resources           |
| Mountain (núi)| ×1.3     | Stone resources          |

**Rule 3: Pathfinding**
- Dùng Dijkstra trên complete graph từ vị trí hiện tại → location đích
- Trong complete graph với cost dựa trên khoảng cách, **direct hop luôn rẻ nhất** (triangle inequality)
- Dijkstra được giữ nguyên để tương thích API và hỗ trợ partial-graph trong tương lai

**Rule 4: Xác nhận di chuyển (commit flow)**
1. Player chọn location → `check_move_valid()` kiểm tra đủ EP và path tồn tại
2. Nếu hợp lệ → Quiz System bắt đầu quiz (resource/vault) hoặc skip quiz (castle)
3. Quiz pass → `commit_move()` được gọi:
   - Trừ EP (sync qua RPC đến tất cả client)
   - Cập nhật position
   - Reset EP về 8 (`rpc_reset_turn_energy`) — tín hiệu `turn_reset` được emit

**Rule 5: Single-Move Enforcement (tự nhiên)**
- Không có flag `has_moved` — giới hạn 1 move/lượt được đảm bảo bởi kinh tế EP:
  - Move ngắn nhất (tài nguyên gần nhất từ spawn): ≥ 6.5 EP
  - EP còn lại sau move: ≤ 1.5 EP — không đủ cho bất kỳ move hợp lệ nào

**Rule 6: Vault Gate (tự nhiên qua địa lý)**
- Vault tại grid (10, 11) — khoảng cách đến các spawn:
  - Gold (10, 2): 9 tiles × ×1.0 = **9.0 EP** > 8 → không thể lượt 1
  - Red (2, 18): 15 tiles × ×1.0 = **15.0 EP** > 8 → không thể lượt 1
  - Blue (18, 18): 15 tiles × ×1.0 = **15.0 EP** > 8 → không thể lượt 1

**Rule 7: Player Position**
- Mỗi player có 1 position duy nhất (location_id hoặc "" nếu chưa di chuyển)
- Nhiều player có thể đứng cùng location (không có collision)
- Position khởi đầu: spawn tent của team (xác định bởi SpawnPlacement System)

**Rule 8: Path Preview (UI)**
- Hover vào location → hiển thị đường đi và cost EP
- Xanh = đủ EP; đỏ = không đủ EP

---

## 4. Formulas

**Formula 1: Manhattan Distance**
```
manhattan_distance(A, B) = |A.grid_x - B.grid_x| + |A.grid_y - B.grid_y|

Ví dụ: castle_gold (10,2) → resource_wood1 (8,6)
  = |10-8| + |2-6| = 2 + 4 = 6 tiles
```

**Formula 2: Edge Cost**
```
edge_cost(A → B) = manhattan_distance(A, B) × terrain_mult(B)

terrain_mult:
  Plain    = 1.0   (Castle, Iron, Vault)
  Forest   = 1.2   (Wood)
  Mountain = 1.3   (Stone)

Ví dụ: castle_gold → resource_wood1
  = 6 tiles × 1.2 (Forest) = 7.2 EP

Ví dụ: castle_red → resource_stone1 (4,15)
  = |2-4| + |18-15| × 1.3 = 5 × 1.3 = 6.5 EP
```

**Formula 3: Path Cost (Dijkstra)**
```
path_cost = Dijkstra(from_id, to_id)
          = direct_edge_cost(from, to)  [trong complete graph — direct luôn optimal]

can_move = (player.energy >= path_cost)

IF can_move:
  rpc_sync_move(player_id, target_id, player.energy - path_cost)
  rpc_reset_turn_energy(player_id, ENERGY_PER_TURN)  // = 8
ELSE:
  reject("Không đủ năng lượng. Cần %.0f, còn %.0f" % [path_cost, player.energy])
```

**Formula 4: Bảng chi phí từ spawn (turn 1)**

| Từ | Đến | Dist | Mult | EP Cost | Trong budget? |
|----|-----|------|------|---------|--------------|
| castle_gold (10,2)  | resource_wood1 (8,6)   | 6  | 1.2 | **7.2** | ✅ |
| castle_gold (10,2)  | resource_wood2 (12,6)  | 6  | 1.2 | **7.2** | ✅ |
| castle_gold (10,2)  | vault (10,11)          | 9  | 1.0 | **9.0** | ❌ |
| castle_red (2,18)   | resource_iron1 (6,15)  | 7  | 1.0 | **7.0** | ✅ |
| castle_red (2,18)   | resource_stone1 (4,15) | 5  | 1.3 | **6.5** | ✅ |
| castle_red (2,18)   | vault (10,11)          | 15 | 1.0 | **15.0**| ❌ |
| castle_blue (18,18) | resource_iron2 (14,15) | 7  | 1.0 | **7.0** | ✅ |
| castle_blue (18,18) | resource_stone2 (16,15)| 5  | 1.3 | **6.5** | ✅ |
| castle_blue (18,18) | vault (10,11)          | 15 | 1.0 | **15.0**| ❌ |

**Formula 5: Chi phí turn 2 đến Vault (sau EP reset)**

| Từ | Đến | Dist | Mult | EP Cost | Trong budget? |
|----|-----|------|------|---------|--------------|
| resource_wood1 (8,6)   | vault (10,11) | 7 | 1.0 | **7.0** | ✅ |
| resource_wood2 (12,6)  | vault (10,11) | 7 | 1.0 | **7.0** | ✅ |
| resource_iron1 (6,15)  | vault (10,11) | 8 | 1.0 | **8.0** | ✅ (sát budget) |
| resource_iron2 (14,15) | vault (10,11) | 8 | 1.0 | **8.0** | ✅ (sát budget) |
| resource_stone1 (4,15) | vault (10,11) | 10| 1.0 | **10.0**| ❌ → cần thêm 1 hop |
| resource_stone2 (16,15)| vault (10,11) | 10| 1.0 | **10.0**| ❌ → cần thêm 1 hop |

---

## 5. Edge Cases

**EC1: Không đủ năng lượng**
- Tình huống: Player cố đi đến vault từ spawn gold (9.0 EP > 8 EP)
- Xử lý: `check_move_valid()` reject, emit `move_rejected(session_id, "Không đủ năng lượng. Cần 9, còn 8")`; `rpc_move_rejected` gửi thông báo đến client
- Kết quả: EP không đổi, player chọn lại được

**EC2: Player chưa di chuyển lần nào (position = "")**
- Tình huống: Match vừa bắt đầu, `_position[session_id] = ""`
- Xử lý: `_dijkstra_cost` resolve "" thành `_first_plain_location()` làm fallback start
- Kết quả: Dijkstra vẫn hoạt động — nhưng trong thực tế spawn tent đã được gán trước

**EC3: Không có path đến đích**
- Tình huống: `to_id` không tồn tại trong `MapManager.all_locations()`
- Xử lý: `check_move_valid()` reject với "invalid_location" trước khi gọi Dijkstra
- Kết quả: EP không trừ, không crash

**EC4: Đứng ngay tại location đích**
- Tình huống: Player nhấn "Đến đây" ngay tại location hiện tại
- Xử lý: `from_id == target_id` → reject "already_at_location"
- Kết quả: EP không trừ

**EC5: Match bị pause khi player đang xem path preview**
- Tình huống: Host pause đúng lúc player hover xem chi phí di chuyển
- Xử lý: Action Overlay bị disable, path preview ẩn; EP và position không thay đổi
- Kết quả: Resume → preview hoạt động lại, không mất data

**EC6: Player disconnect sau khi server gọi commit_move**
- Tình huống: Server commit → RPC gửi nhưng client đã offline
- Xử lý: Server-authoritative — move và EP reset đều committed; khi reconnect client nhận `rpc_sync_all` snapshot đầy đủ
- Kết quả: Client sync về đúng state, không rollback

**EC7: Stone teams đến Vault (turn 2 không đủ EP)**
- Tình huống: Red/Blue team đến stone1/stone2 (turn 1), stone→vault = 10 EP > 8
- Xử lý: Move bị reject; player phải đi qua iron1/iron2 trước (iron→vault = 8 EP ✅)
- Kết quả: Stone users cần thêm 1 turn so với iron users — asymmetry có chủ ý

---

## 6. Dependencies

**Upstream (Movement System phụ thuộc vào):**

1. **Map System** (`design/gdd/map-system.md`)
   - Cung cấp: `all_locations()` — dict gồm LOCATIONS + dynamic_locations
   - Cung cấp: `grid_x`, `grid_y`, `terrain` của từng location → dùng để tính `_edge_cost`
   - Contract: Map System phải cung cấp đủ `grid_x`, `grid_y` cho mọi location

2. **Spawn Placement System** (`design/gdd/spawn-placement.md`)
   - Cung cấp: spawn location_id của mỗi team slot → position khởi đầu
   - Contract: Spawn location phải tồn tại trong `all_locations()`

3. **Match State Machine** (`design/gdd/match-state-machine.md`)
   - Lắng nghe: `match_state_changed(PLAYING)` → gọi `_reset_all_players()`
   - Contract: Movement chỉ validate move khi `match_state == PLAYING`

**Downstream (các hệ thống phụ thuộc vào Movement System):**

1. **Quiz System** (`design/gdd/quiz-system.md`)
   - Dùng: `check_move_valid()` để kiểm tra trước quiz; `commit_move()` sau khi quiz pass
   - Lắng nghe: không trực tiếp — GameMap điều phối luồng check → quiz → commit

2. **UI/HUD System** (`design/gdd/ui-hud-system.md`)
   - Lắng nghe: `energy_updated(player_id, energy)` → cập nhật energy bar
   - Lắng nghe: `position_updated(player_id, location_id)` → cập nhật token trên map
   - Lắng nghe: `turn_reset(player_id)` → reset energy bar về đầy, hiện trạng thái "lượt mới"
   - Lắng nghe: `move_rejected(player_id, reason)` → hiện toast lý do từ chối

3. **Input System / GameMap** (`design/gdd/input-system.md`)
   - Dùng: `get_path_cost(from, to)` để preview cost khi hover
   - Dùng: `check_move_valid()` → quiz gate → `commit_move()` sequence

---

## 7. Tuning Knobs

| Thông số | Giá trị | Safe Range | Gameplay Impact |
|----------|---------|-----------|-----------------|
| **ENERGY_PER_TURN** | 8 | 6 – 10 | Budget EP mỗi lượt. Giảm → ít location tiếp cận được từ spawn. Tăng → có thể đến nhiều nơi hơn, vault có thể bị đến sớm. **Giữ ≤ 8 để vault (9 EP từ Gold) không bị đến lượt 1.** |
| **ENERGY_WARNING_THRESHOLD** | 2 | 1 – 3 | EP dưới ngưỡng này UI hiện cảnh báo "Sắp hết EP". Không ảnh hưởng gameplay. |
| **TERRAIN_MULT_PLAIN** | 1.0 | 1.0 (fixed) | Baseline — không thay đổi để giữ công thức nhất quán |
| **TERRAIN_MULT_FOREST** | 1.2 | 1.1 – 1.5 | Tăng → Rừng Gỗ đắt hơn từ Gold; giảm → Gold có lợi thế tiếp cận wood dễ hơn |
| **TERRAIN_MULT_MOUNTAIN** | 1.3 | 1.1 – 1.6 | Tăng → Núi Đá đắt hơn từ Red/Blue; có thể khiến Stone → Vault (10 EP) ngày càng khó với Red/Blue |

**Ràng buộc quan trọng khi tune:**
- `ENERGY_PER_TURN` phải < (manhattan_distance(castle_gold, vault) × TERRAIN_MULT_PLAIN)
  = 9 × 1.0 = 9.0. Giữ `ENERGY_PER_TURN ≤ 8` để vault luôn cần ≥ 2 turns.
- (castle_gold → wood) + (wood → vault) phải ≤ 8 EP để team Gold có thể đến vault turn 2:
  7.2 EP (wood1 từ gold) → reset → 7.0 EP (vault từ wood1) ✅

---

## 8. Acceptance Criteria

**Energy Pool:**
- [ ] Match start → mỗi player có đúng 8 EP, position = spawn tent
- [ ] Di chuyển hợp lệ → EP bị trừ đúng `manhattan_distance × terrain_mult`, position cập nhật
- [ ] Sau `commit_move` → EP reset về 8, `turn_reset(player_id)` được emit trên tất cả client
- [ ] Di chuyển vượt EP → bị từ chối, EP không đổi, thông báo rõ số EP cần và còn
- [ ] EP không bao giờ xuống dưới 0

**Vault Gate:**
- [ ] Từ castle_gold: `get_path_cost("castle_gold", "vault")` = 9.0 EP
- [ ] `check_move_valid(gold_session, "vault")` trả về false khi EP = 8 (turn 1)
- [ ] Từ resource_wood1: `get_path_cost("resource_wood1", "vault")` = 7.0 EP ≤ 8 → hợp lệ turn 2
- [ ] Từ resource_iron1: `get_path_cost("resource_iron1", "vault")` = 8.0 EP ≤ 8 → hợp lệ turn 2

**Single-Move Enforcement:**
- [ ] Sau mỗi `commit_move`, player còn ≤ 1 EP (không đủ cho bất kỳ valid move nào) trước khi reset
- [ ] EP reset xảy ra **sau** khi trừ chi phí (không thể dùng EP reset để chain move trong cùng lượt)
- [ ] Không có flag `has_moved` trong code — kiểm tra bằng EP economics

**Pathfinding:**
- [ ] `get_path_cost("castle_gold", "resource_wood1")` = 7.2 EP
- [ ] `get_path_cost("castle_red", "resource_stone1")` = 6.5 EP
- [ ] `get_path_cost("castle_blue", "resource_iron2")` = 7.0 EP
- [ ] Location không tồn tại → `check_move_valid` từ chối "invalid_location"
- [ ] `from_id == to_id` → từ chối "already_at_location"

**Path Preview:**
- [ ] Hover vào location → hiển thị EP cost và đường đi trên map
- [ ] Đủ EP → đường màu xanh lá; không đủ → đường màu đỏ

**Multiplayer Sync:**
- [ ] `rpc_sync_move` cập nhật đúng position và EP trên tất cả 3 client
- [ ] `rpc_reset_turn_energy` nạp đúng EP = 8 trên tất cả 3 client sau mỗi commit
- [ ] `rpc_sync_all` khi match start đồng bộ đúng EP=8 và position cho tất cả players
- [ ] Reconnect → `rpc_sync_all` gửi snapshot đầy đủ, client sync về đúng state
