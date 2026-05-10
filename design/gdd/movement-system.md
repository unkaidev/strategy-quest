# Movement System

**Last Updated**: 2026-04-28
**Status**: TIER 2 | 🔄 In Design

---

## 1. Overview

Movement System quản lý vị trí của từng player trên lưới 12×12 và chi phí năng lượng để di chuyển giữa các location. Mỗi player có một **energy pool** (tối đa 12 đơn vị, hồi phục đầy đủ khi bắt đầu mỗi trận). Để di chuyển đến một location, player tốn năng lượng dựa trên **terrain cost** của các ô dọc theo đường đi ngắn nhất (Dijkstra). Nếu không đủ năng lượng, di chuyển bị từ chối. Năng lượng bị trừ ngay khi player **xác nhận di chuyển** (không phải khi đến nơi). Movement System là tiền điều kiện cho mọi hành động gameplay (làm quiz, tấn công lâu đài, mở Vault) — không di chuyển được đến location thì không thể tương tác với location đó.

---

## 2. Player Fantasy

Người chơi cảm thấy **"Mỗi bước di chuyển là một quyết định chiến lược."**

- **Năng lượng = tài nguyên chiến thuật**: Tôi có 12 năng lượng mỗi trận. Tôi đi xa để khai thác Sắt (tốn nhiều) hay ở gần để làm nhiều câu hỏi gỗ dễ (tốn ít)? Không thể làm tất cả — phải chọn.
- **Xem trước trước khi đi**: Khi hover vào location, tôi thấy ngay chi phí năng lượng và đường đi sáng lên trên bản đồ. Tôi biết mình có đủ năng lượng hay không *trước khi* nhấn xác nhận — không có bất ngờ bực bội.
- **Terrain tạo cảm giác thế giới sống động**: Đi qua rừng tốn hơn đi đồng bằng, leo núi tốn nhất. Bản đồ không phải lưới phẳng vô hồn — có chiều sâu địa lý thực sự.
- **Không bị phạt vì không biết**: Nếu không đủ năng lượng, game nói rõ lý do và không trừ gì cả. Không có "silent fail" gây bối rối.

---

## 3. Detailed Rules

**Rule 1: Energy Pool**
- Mỗi player có 1 energy pool riêng (không chia sẻ với team)
- Giá trị khởi đầu: 12 đơn vị — hồi phục đầy đủ khi match bắt đầu
- Năng lượng **không hồi phục** trong suốt trận (fixed budget per match)
- Năng lượng không thể xuống dưới 0 — di chuyển bị từ chối trước khi trừ

**Rule 2: Terrain Cost (bảng thống nhất)**

| Terrain | Cost per tile |
|---------|--------------|
| Plain (đồng bằng) | 1 |
| Forest (rừng) | 2 |
| Mountain (núi) | 3 |
| Water (sông/hồ) | 1.3 |

Water: passable (không blocking), chỉ tốn nhiều hơn Plain.

**Rule 3: Pathfinding**
- Dùng Dijkstra từ vị trí hiện tại của player → location đích
- Chi phí path = tổng terrain cost các ô trên đường đi ngắn nhất
- Nếu không tồn tại path nào (tất cả đường bị chặn): move bị từ chối, hiển thị thông báo "Không thể đến vị trí này"

**Rule 4: Xác nhận di chuyển**
- Năng lượng bị trừ ngay khi player nhấn xác nhận — không phải khi đến nơi
- Nếu sau khi trừ energy < 0: move bị từ chối, energy không đổi
- Sau khi trừ: player position cập nhật tức thì (không có animation di chuyển từng bước)

**Rule 5: Player Position**
- Mỗi player có 1 position duy nhất trên lưới (location_id hoặc null nếu chưa di chuyển)
- Nhiều player có thể đứng cùng 1 tile (không có collision)
- Position khởi đầu: spawn tile của team (xác định bởi Spawn Placement System)

**Rule 6: Path Preview (UI)**
- Khi player hover vào location: hiển thị đường đi + tổng cost
- Màu xanh lá = đủ năng lượng; màu đỏ = không đủ
- Preview cập nhật mỗi 100ms (PATH_PREVIEW_UPDATE_RATE_MS)

---

## 4. Formulas

**Formula 1: Chi phí di chuyển (Path Cost)**
```
path = Dijkstra(player.position, target_location)
path_cost = sum(terrain_cost[tile] for tile in path)

terrain_cost:
  Plain    = 1.0
  Forest   = 2.0
  Mountain = 3.0
  Water    = 1.3

Ví dụ: Plain → Forest → Mountain
  path_cost = 1.0 + 2.0 + 3.0 = 6.0
```

**Formula 2: Kiểm tra đủ năng lượng**
```
can_move = (player.energy >= path_cost)

IF can_move:
  player.energy -= path_cost
  player.position = target_location
ELSE:
  reject_move("Không đủ năng lượng. Cần %d, còn %d" % [path_cost, player.energy])
```

**Formula 3: Path Preview (UI fill ratio)**
```
fill_ratio = player.energy / ENERGY_MAX   // 0.0 → 1.0
path_affordable = (player.energy >= path_cost)

bar_color:
  IF path_affordable: GREEN
  ELSE:               RED

Hiển thị: "Chi phí: %d / %d năng lượng" % [path_cost, player.energy]
```

**Formula 4: Reset năng lượng khi match bắt đầu**
```
ON match_start():
  FOR each player:
    player.energy = ENERGY_MAX  // = 12
    player.position = team_spawn_tile
```

---

## 5. Edge Cases

**EC1: Không đủ năng lượng**
- Tình huống: Player chọn location cách 8 ô (cost=10), chỉ còn 7 energy
- Xử lý: Move bị từ chối, energy giữ nguyên, hiện thông báo "Không đủ năng lượng. Cần 10, còn 7"
- Kết quả: Player không bị phạt, có thể chọn location gần hơn

**EC2: Player ở vị trí null (chưa di chuyển lần nào)**
- Tình huống: Match vừa bắt đầu, player chưa rời spawn tile
- Xử lý: Position = spawn tile, Dijkstra tính từ spawn tile bình thường
- Kết quả: Lần đi đầu tiên hoạt động như mọi lần khác

**EC3: Không có path đến đích (all paths blocked)**
- Tình huống: Cấu hình map đặc biệt khiến location bị vây hoàn toàn
- Xử lý: Dijkstra trả về null path → move bị từ chối, hiện "Không thể đến vị trí này"
- Kết quả: Energy không bị trừ, player không bị stuck

**EC4: Match bị pause khi player đang xem path preview**
- Tình huống: Host pause đúng lúc player hover xem chi phí di chuyển
- Xử lý: Path preview bị ẩn cùng với Action Overlay; energy và position không thay đổi; resume → preview hoạt động lại bình thường
- Kết quả: Pause không gây mất dữ liệu di chuyển

**EC5: Player disconnect khi đang ở giữa move confirm**
- Tình huống: Player gửi move request lên server rồi mất kết nối
- Xử lý: Server đã validate → move được thực hiện, energy bị trừ, position cập nhật; khi reconnect player thấy vị trí mới và energy mới
- Kết quả: Server-authoritative, không rollback vì đã confirmed

---

## 6. Dependencies

**Upstream (Movement System phụ thuộc vào):**

1. **Spawn Placement System** (`design/gdd/spawn-placement.md`)
   - Cung cấp: spawn tile của mỗi team → làm position khởi đầu của player
   - Contract: Spawn tile phải là Plain terrain, hợp lệ trên lưới 12×12

2. **Map System** (`design/gdd/map-system.md`)
   - Cung cấp: terrain type của từng ô → dùng để tính path cost
   - Cung cấp: danh sách location hợp lệ → validate move target
   - Contract: Map System phải expose `get_terrain(tile)` và `get_location(tile)`

3. **Match State Machine** (`design/gdd/match-state-machine.md`)
   - Lắng nghe: `on_match_start()` → reset energy + position cho tất cả players
   - Lắng nghe: `on_match_paused()` → freeze path preview
   - Contract: Movement chỉ hoạt động khi `match_state == PLAYING`

**Downstream (các hệ thống phụ thuộc vào Movement System):**

1. **Input System** (`design/gdd/input-system.md`)
   - Dùng: `get_path_cost(player, target)` để preview trước khi submit move
   - Dùng: `validate_move(player, target)` khi player xác nhận di chuyển

2. **Quiz System** (`design/gdd/quiz-system.md`)
   - Dùng: `player.position` để xác định location type → chọn độ khó câu hỏi

3. **UI/HUD System** (`design/gdd/ui-hud-system.md`)
   - Lắng nghe: `energy_updated(player_id, energy)` → cập nhật hiển thị energy bar
   - Lắng nghe: `position_updated(player_id, location_id)` → cập nhật token trên map

---

## 7. Tuning Knobs

| Thông số | Default | Safe Range | Gameplay Impact |
|----------|---------|-----------|-----------------|
| **ENERGY_MAX** | 12 | 8 – 20 | Budget di chuyển mỗi trận. Thấp = buộc player ở gần, ít khám phá. Cao = tự do hơn, chiến lược rộng hơn. |
| **TERRAIN_COST_PLAIN** | 1.0 | 1.0 (fixed) | Baseline — không nên thay đổi |
| **TERRAIN_COST_FOREST** | 2.0 | 1.5 – 3.0 | Tăng = rừng khó đi hơn, tài nguyên Gỗ đắt hơn để tiếp cận |
| **TERRAIN_COST_MOUNTAIN** | 3.0 | 2.0 – 4.0 | Tăng = núi khó đi hơn, tài nguyên Sắt đắt hơn để tiếp cận |
| **TERRAIN_COST_WATER** | 1.3 | 1.0 – 2.0 | Tăng = sông trở thành rào cản đáng kể thay vì chỉ nhẹ hơn rừng |
| **PATH_PREVIEW_UPDATE_RATE_MS** | 100 | 50 – 200 | Tốc độ cập nhật preview khi hover. Thấp = mượt hơn, tốn CPU hơn |

---

## 8. Acceptance Criteria

**Energy Pool:**
- [ ] Match start → mỗi player có đúng 12 energy, position = spawn tile
- [ ] Di chuyển hợp lệ → energy bị trừ đúng path cost, position cập nhật
- [ ] Di chuyển vượt energy → bị từ chối, energy không đổi, hiện thông báo rõ lý do
- [ ] Energy không bao giờ xuống dưới 0

**Pathfinding:**
- [ ] Dijkstra trả về đường đi ngắn nhất theo terrain cost (không phải Manhattan distance)
- [ ] Path cost = tổng terrain cost các ô trên path (Plain=1, Forest=2, Mountain=3, Water=1.3)
- [ ] Location không có path → move bị từ chối, hiện "Không thể đến vị trí này"

**Path Preview:**
- [ ] Hover vào location → hiển thị đường đi + tổng cost trên map
- [ ] Đủ energy → đường đi màu xanh lá
- [ ] Không đủ energy → đường đi màu đỏ
- [ ] Preview cập nhật khi hover sang location khác (≤ 100ms)
- [ ] Pause → preview ẩn; resume → preview hoạt động lại

**Position:**
- [ ] Nhiều player cùng tile → không conflict, cả hai tồn tại bình thường
- [ ] Reconnect sau disconnect → player thấy đúng position và energy hiện tại

**Edge Cases:**
- [ ] [EC1] Thông báo lỗi hiển thị đúng số energy cần và còn
- [ ] [EC2] Player chưa di chuyển lần nào vẫn pathfind được từ spawn tile
- [ ] [EC3] All paths blocked → từ chối không trừ energy
- [ ] [EC4] Pause mid-preview → không trừ energy, không di chuyển
- [ ] [EC5] Disconnect sau confirm → server commit move, client sync khi reconnect
