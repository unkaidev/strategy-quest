# Weapon/Defense Purchase System

**Last Updated**: 2026-04-02 (In Design)  
**Status**: TIER 3 #1 | Currently designing

---

## 1. Overview

Hệ thống Mua Vũ Khí/Phòng Thủ quản lý cách các đội chi tiêu tài nguyên (gỗ, đá, sắt) để mua vũ khí (Ballista, Catapult, Cannon) và phòng thủ (Fence, Wood Wall, Stone Wall, Legend Wall). Hệ thống này nối kết giữa quản lý tài nguyên và giải quyết chiến đấu — tài nguyên kiếm được từ quiz được chuyển đổi thành sức tấn công/phòng thủ dùng trong tấn công lâu đài. Yêu cầu mua chỉ hợp lệ khi cả 3 cầu thủ đều IDLE (không trong quiz), và chịu cửa sổ veto 10 giây nơi bất kỳ cầu thủ nào cũng có thể chặn mua, buộc phải có sự đồng ý của đội. Vũ khí là tiêu hao dùng một lần bị phá hủy sau khi sử dụng; phòng thủ tồn tại trong lâu đài cho đến khi thay thế hoặc mất lâu đài. Hệ thống ngăn chặn tích trữ tài nguyên thông qua giới hạn kho (1 loại/mục) và thông tin hoàn hảo (tất cả đội thấy tất cả kho). Tất cả trao đổi tài nguyên và trạng thái kho được phát sóng cho đội.

---

## 2. Player Fantasy

Người chơi cảm thấy **sức mạnh tăng dần** khi tài nguyên họ kiếm được từ quiz được chuyển thành vũ khí/phòng thủ trong tay. Mỗi lần team đủ tài nguyên để mua Ballista hay Stone Wall, đó là **khoảnh khắc chiến lược** — đội họp lại, thảo luận: "Mua gì? Tấn công hay phòng thủ?". Veto mechanic tạo **khoảnh khắc nói không** — bất kỳ cầu thủ nào cũng có quyền dừng lại nói "chờ, chúng ta chưa sẵn sàng, hãy học thêm quiz để kiếm tài nguyên". Cảm giác này **buộc đội phải nói chuyện**, không phải một cầu thủ quyết định đơn phương.

Khi team tấn công và **chiếc Catapult bay lên, phá hủy Stone Wall của đội địch**, cảm giác **"chúng tôi đã chuẩn bị tốt"** bùng cháy. Nếu họ thua, mất Catapult, cảm giác **"chúng tôi mạo hiểm quá sớm"** lại dạy họ bài học. Qua đó, hệ thống trở thành **công cụ học tập quản lý chiến lược & làm việc nhóm**, không chỉ về giao diện.

---

## 3. Detailed Rules

**Rule 1: Item Catalog**
Hệ thống cung cấp 7 loại vũ khí/phòng thủ:
- **Vũ khí (weapons)**: Ballista (ATK 1,000), Catapult (ATK 3,000), Cannon (ATK 8,000)
- **Phòng thủ (defenses)**: Fence (DEF 200), Wood Wall (DEF 1,000), Stone Wall (DEF 3,000), Legend Wall (DEF 8,000)

Mỗi mục bị phân loại riêng biệt. Vũ khí là **hành động tấn công**; phòng thủ là **cấu trúc bảo vệ lâu đài**.

**Rule 2: Item Costs**
Mỗi mục có chi phí bằng gỗ (W), đá (S), sắt (I):

| Vũ khí | Chi phí |
|--------|---------|
| Ballista | 150W + 20I |
| Catapult | 250W + 30S + 50I |
| Cannon | 400W + 50S + 80I |

| Phòng thủ | Chi phí |
|-----------|---------|
| Fence | 30W + 10S |
| Wood Wall | 80W + 40S + 10I |
| Stone Wall | 50W + 150S + 30I |
| Legend Wall | 100W + 200S + 60I |

**Rule 3: Shop Access**
Cửa hàng mở khi:
- Team ở trạng thái **IDLE** (cả 3 cầu thủ không trong quiz, không tấn công, không phòng thủ)
- Cầu thủ bấm nút **"Cửa hàng"** ở HUD
- Để thay đổi phòng thủ của một lâu đài cụ thể: cầu thủ phải đứng tại lâu đài đó (hoặc chọn trên bản đồ) → bấm **"Trang bị Phòng Thủ"** để mở Castle Equipment UI

Nếu team không IDLE (ít nhất 1 cầu thủ trong quiz), nút Cửa hàng bị vô hiệu hóa (grayed out).

**Rule 4: Purchase Initiation**
Yêu cầu mua chỉ được phép khi:
- Tất cả 3 cầu thủ đều IDLE
- **Cầu thủ bắt đầu**: Cầu thủ có **tổng đóng góp tài nguyên cao nhất** = cầu thủ trả lời quiz đúng nhiều nhất trong trận (tính lũy tích W+S+I mà họ kiếm được). Nếu hòa, chọn cầu thủ có ID thấp nhất.
  - Ví dụ: Player 1 kiếm 150W+40S+15I=205 tổng, Player 2 kiếm 180W+50S+20I=250 ✓, Player 3 kiếm 120W+35S+15I=170
  - Player 2 là initiator (250 > 205 > 170)
- Cầu thủ này bấm vào mục trong Cửa hàng → UI hiển thị: **"[Player Name] muốn mua [Item Name]. Bạn đồng ý không?"**
- **IDLE check lock timing**: Trạng thái IDLE được kiểm tra tại thời điểm purchase request được tạo và không recalculate sau đó. Nếu 1 player vào quiz sau khi request đã tạo → veto window vẫn tiếp tục bình thường (xem Rule 5). Nếu quiz bắt đầu trước khi request tạo → nút Cửa hàng bị grayed out, không tạo được request.

**Rule 5: Veto Mechanic**
Cửa sổ veto mở 10 giây:
- Hai cầu thủ còn lại thấy đơn đề nghị và 2 nút: **"Đồng ý"** và **"Veto"**
- Nếu **bất kỳ cầu thủ nào** bấm "Veto" (veto ≥ 1): yêu cầu bị **hủy**, không trừ tài nguyên, thông báo _"[Player Name] đã veto. Hãy thảo luận!"_
- Nếu **không có veto** (tất cả bấm "Đồng ý" hoặc timeout): yêu cầu **tự động phê duyệt**
- Mỗi cầu thủ chỉ có thể vote **1 lần** trên mỗi yêu cầu (bản sao vote bị từ chối)

**Rule 6: Purchase Execution**
Sau khi phê duyệt:
- Hệ thống kiểm tra: tài nguyên team ≥ chi phí cho **tất cả** loại tài nguyên
- Nếu **không đủ**: yêu cầu **bị từ chối**, không trừ tài nguyên, thông báo _"Tài nguyên không đủ: cần 250W nhưng chỉ có 200W"_
- Nếu **đủ**: 
  - Trừ tài nguyên từ kho team ngay lập tức
  - Thêm mục vào kho team
  - Phát sóng: _"Đội A: -250W -30S -50I, +Catapult"_

**Rule 7: Inventory Rules**
- **Giới hạn trang bị**: Mỗi đội chỉ có thể sở hữu **tối đa 1 mục của mỗi loại**. Không thể mua Ballista thứ 2 cho đến khi Ballista đầu tiên bị sử dụng.
- **Vũ khí (one-time use)**: Được lưu trong kho team. Khi tấn công, cầu thủ chọn vũ khí từ kho → vũ khí được gửi đến quân tấn công. Sau khi tấn công kết thúc (thắng hoặc thua), vũ khí bị **phá hủy vĩnh viễn** (trạng thái: DESTROYED).
- **Phòng thủ (persistent)**: Được gắn vào một lâu đài cụ thể. Mỗi lâu đài chỉ có **1 phòng thủ hoạt động**. Khi đội xây phòng thủ mới tại lâu đài, cái cũ bị thay thế (bị xóa). Phòng thủ bị phá hủy nếu đội mất quyền sở hữu lâu đài.
- **Defense equipment là parallel**: Team có thể equip defense cho nhiều castles cùng lúc — không phải sequential. Ví dụ: equip Fence cho Thành Cổ Loa và Stone Wall cho Thành Thăng Long đồng thời (nếu đủ resources cho cả 2).

**Rule 8: Attack Preview**
Khi cầu thủ chọn mục tiêu tấn công (một lâu đài đối thủ), UI hiển thị:
- **Vũ khí được chọn**: Ballista (ATK 1,000)
- **Phòng thủ mục tiêu**: Stone Wall (DEF 3,000)
- **Kết quả dự đoán**: _"Phòng thủ bảo vệ. Ballista sẽ bị phá hủy."_

Nếu ATK = DEF: _"Sẽ có quiz quyết định."_

Dự đoán này **cập nhật real-time** nếu phòng thủ đối thủ thay đổi trước khi cầu thủ xác nhận tấn công.

---

## 4. Formulas

**Formula 1: Purchase Cost Validation**

```
CAN_PURCHASE = (team_pool.wood ≥ cost.wood) AND 
               (team_pool.stone ≥ cost.stone) AND 
               (team_pool.iron ≥ cost.iron)
```

**Biến:**
- `team_pool.wood`, `team_pool.stone`, `team_pool.iron` = tài nguyên hiện tại của đội (số nguyên ≥ 0)
- `cost.wood`, `cost.stone`, `cost.iron` = chi phí của mục (số nguyên > 0)

**Phạm vi:**
- Tài nguyên: 0 → 1,000+ (không giới hạn trên)
- Chi phí: Ballista (170 tổng) → Legend Wall (360 tổng)

**Ví dụ:**
- Đội A: 450W, 225S, 75I muốn mua Cannon (400W + 50S + 80I)
  - 450 ≥ 400 ✓, 225 ≥ 50 ✓, 75 ≥ 80 ✗ → **CAN_PURCHASE = FALSE** → từ chối

---

**Formula 2: Resource Deduction**

```
IF CAN_PURCHASE == TRUE:
  team_pool.wood -= cost.wood
  team_pool.stone -= cost.stone
  team_pool.iron -= cost.iron
  inventory.add_item(item_id)
  BROADCAST("Đội X: -[cost], +[item_name]")
```

**Biến:**
- `team_pool` = kho tài nguyên chia sẻ của đội
- `cost` = chi phí mục

**Ví dụ:**
- Trước: team_pool = {wood: 450, stone: 225, iron: 75}
- Sau mua Ballista: team_pool = {wood: 300, stone: 225, iron: 55}

---

**Formula 3: Veto Resolution**

```
veto_count = count(votes where vote == VETO)

IF veto_count ≥ 1:
  purchase_result = REJECTED
  BROADCAST("[Player Name] đã veto")
ELSE:
  purchase_result = APPROVED
  EXECUTE(Formula 2)
```

**Biến:**
- `veto_count` = số lượng cầu thủ veto (0-2)

**Ví dụ:**
- Player 2 bấm "Veto" → veto_count = 1 → yêu cầu bị từ chối

---

**Formula 4: Inventory Cap Check**

```
CAN_BUY_ITEM = (inventory[item_type] == NULL) OR 
               (inventory[item_type].state == DESTROYED)
```

**Biến:**
- `inventory[item_type]` = mục hiện tại (null hoặc object)
- `.state` = trạng thái (IN_INVENTORY, ATTACKING, DESTROYED, DEFENDING)

**Ví dụ:**
- inventory = {ballista: {state: IN_INVENTORY}} → CAN_BUY_ITEM = FALSE → từ chối
- inventory = {ballista: {state: DESTROYED}} → CAN_BUY_ITEM = TRUE → cho phép

---

**Formula 5: Attack Outcome Preview**

```
weapon_atk = weapons_table[selected_weapon].atk_value
castle_def = defenses_table[target_castle.defense].def_value

IF weapon_atk > castle_def:
  outcome = "ATTACKER WINS"
ELSE IF weapon_atk < castle_def:
  outcome = "DEFENDER WINS"
ELSE:
  outcome = "QUIZ TIEBREAKER"
```

**Biến:**
- `weapon_atk` ∈ {1000, 3000, 8000}
- `castle_def` ∈ {200, 1000, 3000, 8000}

**Ví dụ:**
- Ballista (1000) vs Stone Wall (3000): 1000 < 3000 → "DEFENDER WINS"
- Catapult (3000) vs Stone Wall (3000): 3000 = 3000 → "QUIZ TIEBREAKER"

---

**Formula 6: Highest Contributor Player (Per-Player Contribution Tracking)**

```
player_contribution[i] = SUM(resources earned by player i during match)
                       = SUM(quiz_correct[i] × reward_per_location[location])

highest_contributor = argmax(player_contribution[1,2,3])

IF tie:
  highest_contributor = min(player_id)
```

**Biến:**
- `player_contribution[i]` = tổng tài nguyên Player i đã kiếm (W+S+I lũy tích từ quiz)
- `quiz_correct[i]` = số lần Player i trả lời quiz đúng
- `reward_per_location[location]` = phần thưởng W/S/I tại location đó (từ Resource Management)

**Phạm vi:**
- player_contribution: 0 → 1,000+ (tăng theo quiz đúng)
- Mỗi quiz đúng = +30W hoặc +15S hoặc +5I (tùy location)

**Ví dụ:**
- Player 1 trả lời đúng 5 quiz wood, 2 quiz stone → contribution = 5×30 + 2×15 = 180 tổng
- Player 2 trả lời đúng 6 quiz wood, 3 quiz stone, 4 quiz iron → contribution = 6×30 + 3×15 + 4×5 = 235 ✓ (cao nhất)
- Player 3 trả lời đúng 4 quiz wood, 2 quiz stone → contribution = 4×30 + 2×15 = 150 tổng
- Result: **Player 2 là initiator** (235 > 180 > 150)

---

## 5. Edge Cases

**Edge Case 1: Cầu thủ bấm mua khi team không IDLE**
- **Tình huống**: Player 1 đang trong quiz, Player 2 bấm nút Cửa hàng
- **Xử lý**: Nút Cửa hàng bị **grayed out / disabled**. Thông báo: _"Tất cả đội phải IDLE để mua hàng. [Player 1] đang làm quiz."_
- **Kết quả**: Không mở shop, yêu cầu bị loại bỏ

**Edge Case 2: Cầu thủ vào quiz trong khi veto window mở**
- **Tình huống**: Veto window đang mở (đợi Player 2 và 3 vote), Player 1 suddenly nhận câu quiz mới
- **Xử lý**: **Veto window bị hủy ngay lập tức**. Thông báo: _"Quiz bắt đầu. Yêu cầu mua bị hủy vì team không còn IDLE."_ Resources **không bị trừ**.
- **Kết quả**: Yêu cầu mua bị loại bỏ, team trở lại IDLE sau khi xong quiz

**Edge Case 3: Tài nguyên thay đổi trong khi veto window mở**
- **Tình huống**: Veto window đang mở, đó đó Player 3 trả lời quiz → team kiếm 30W. Bây giờ team có đủ tài nguyên. Veto window đóng → kiểm tra CAN_PURCHASE.
- **Xử lý**: **Kiểm tra lại CAN_PURCHASE tại thời điểm phê duyệt** (khi veto window đóng). Nếu mới có đủ, yêu cầu **được phê duyệt**. Nếu không còn đủ (vì dùng vào chỗ khác), yêu cầu **bị từ chối**.
- **Kết quả**: Luôn kiểm tra lúc cuối cùng trước khi thực thi

**Edge Case 4: Phòng thủ mục tiêu bị thay đổi trong khi attack preview mở**
- **Tình huống**: Player 1 xem preview: Ballista (1000) vs Fence (200) → "Sẽ thắng". Khi đó, Đội B mua Stone Wall thay thế Fence.
- **Xử lý**: **Attack preview cập nhật real-time**. Player 1 thấy ngay: Ballista (1000) vs Stone Wall (3000) → "Sẽ thua".
- **Kết quả**: Player 1 có cơ hội thay đổi quyết định trước khi xác nhận tấn công

**Edge Case 5: Cầu thủ vote nhiều lần trên cùng yêu cầu**
- **Tình huống**: Player 2 bấm "Đồng ý" → 5 giây sau, bấm "Veto"
- **Xử lý**: **Vote thứ 2 bị từ chối**. Thông báo: _"Bạn đã vote rồi. Không thể thay đổi."_
- **Kết quả**: Vote đầu tiên (Đồng ý) được tính, vote thứ 2 bị bỏ qua

**Edge Case 6: Cầu thủ mua cùng loại phòng thủ trên 2 lâu đài khác nhau**
- **Tình huống**: Team A có 2 lâu đài (Gold Castle, Iron Castle). Họ muốn mua Stone Wall cho cả 2.
- **Xử lý**: **Mỗi lâu đài là slot riêng biệt**. Lâu đài 1 → Stone Wall #1 (active). Lâu đài 2 → Stone Wall #2 (active). Nhưng inventory cap là **per item type** (tối đa 1 Stone Wall trong kho team chưa được gắn). Nếu muốn mua Stone Wall thứ 2, phải kiểm tra: `inventory[STONE_WALL].state == DESTROYED` hoặc Stone Wall thứ 1 đã bị thay thế/mất lâu đài.
- **Kết quả**: Có thể mua Stone Wall thứ 2 nếu cái đầu tiên đã không còn hoạt động

**Edge Case 7: Vũ khí bị chọn bị phá hủy trước khi tấn công xác nhận**
- **Tình huống**: Player 1 chọn Ballista từ kho → xem attack preview. Lúc đó, Ballista bị dùng để tấn công lâu đài khác (hoặc bị hủy do lâu đài mất). Player 1 bấm "Xác nhận tấn công".
- **Xử lý**: **Kiểm tra vũ khí lúc xác nhận**. Nếu vũ khí không còn ở trạng thái IN_INVENTORY, tấn công bị **hủy**. Thông báo: _"Vũ khí không còn sẵn sàng."_
- **Kết quả**: Tấn công không được thực thi, team quay lại trạng thái IDLE

**Edge Case 8: Initiator thay đổi giữa yêu cầu được tạo và veto window đóng**
- **Tình huống**: Player 1 là initiator (cao nhất 220). Yêu cầu mua được tạo. Trong veto window, Player 2 trả lời quiz → giờ Player 2 có 230 tổng (cao nhất). Veto window đóng → phê duyệt.
- **Xử lý**: **Initiator được lock tại thời điểm yêu cầu được tạo**. Không tính lại. Player 1 vẫn là initiator dù sau này có người khác cao hơn.
- **Kết quả**: Fairness: người bắt đầu không thay đổi mid-vote

---

## 6. Dependencies

**Upstream Dependencies (Hệ thống này phụ thuộc vào):**

1. **Resource Management** (design/gdd/resource-management.md)
   - Cung cấp team_pool (W, S, I) và xác thực chi phí
   - Event: `team_resources_updated(team_id, {wood, stone, iron})`

2. **Input System** (design/gdd/input-system.md)
   - Capture purchase_request, veto_submitted, confirm_attack
   - Event: `purchase_request(team_id, item_id)`, `veto_submitted(team_id, player_id, veto=bool)`

3. **Match State Machine** (design/gdd/match-state-machine.md)
   - Cung cấp team state (IDLE, ATTACKING, DEFENDING)
   - Event: `team_state_changed(team_id, old_state, new_state)`

4. **UI/HUD System** (TIER 4, chưa thiết kế)
   - Hiển thị shop UI, veto window, attack preview, broadcast
   - Event nhận: `open_shop_ui()`, `show_veto_window(...)`, `update_attack_preview(...)`

**Downstream Dependencies (Hệ thống này được phụ thuộc bởi):**

1. **Combat Resolution** (TIER 3, chưa thiết kế)
   - Lấy vũ khí từ inventory, truy vấn weapon_atk
   - Event nhận: `weapon_used(team_id, weapon_id)` → weapon destroyed

2. **Team Management** (TIER 3, chưa thiết kế)
   - Cập nhật team inventory state
   - Event nhận: `inventory_updated(team_id, {items})`

3. **Map System** (TIER 1, đã thiết kế)
   - Cung cấp location type, castle_id, defense value
   - Event: `get_castle_defense(castle_id)`, `castle_updated(...)`

---

## 7. Tuning Knobs

| Thông Số | Default | Safe Range | Gameplay Impact |
|----------|---------|-----------|-----------------|
| **WEAPON_COST_MULTIPLIER** | 1.0 | 0.8 - 1.5 | Điều chỉnh chi phí **vũ khí toàn cục**. 0.8 = rẻ hơn, tấn công dễ dàng hơn. 1.5 = đắt hơn, phòng thủ trở nên tương đối lợi thế. [Từ Resource Management] |
| **DEFENSE_COST_MULTIPLIER** | 1.0 | 0.8 - 1.5 | Điều chỉnh chi phí **phòng thủ toàn cục**. 0.8 = phòng thủ rẻ hơn, giảm thiểu tấn công. 1.5 = phòng thủ đắt hơn, tấn công lợi thế. [Từ Resource Management] |
| **VETO_WINDOW_SECONDS** | 10 | 5 - 15 | Khoảng thời gian đội thảo luận mua hàng. 5s = nhanh, ít thảo luận. 15s = chậm, đủ thời gian tranh cãi. [Từ Resource Management, FIXED tại 10] |
| **INVENTORY_CAP_PER_ITEM_TYPE** | 1 | 1 - 3 | Số lượng tối đa của mỗi item. 1 = chặt chẽ. 3 = lỏng lẻo. **Recommended: 1** để buộc strategic play. |
| **ATTACK_PREVIEW_UPDATE_INTERVAL_MS** | Real-time | 100 - 500 | Cập nhật attack preview. Real-time = tức thì. 500ms = có delay. **Recommended: Real-time**. |

---

## 8. Acceptance Criteria

**Item Catalog & Costs:**
- [ ] Ballista có ATK = 1,000, chi phí = 150W + 20I
- [ ] Catapult có ATK = 3,000, chi phí = 250W + 30S + 50I
- [ ] Cannon có ATK = 8,000, chi phí = 400W + 50S + 80I
- [ ] Fence có DEF = 200, chi phí = 30W + 10S
- [ ] Wood Wall có DEF = 1,000, chi phí = 80W + 40S + 10I
- [ ] Stone Wall có DEF = 3,000, chi phí = 50W + 150S + 30I
- [ ] Legend Wall có DEF = 8,000, chi phí = 100W + 200S + 60I

**Shop Access:**
- [ ] Nút "Cửa hàng" visible khi team IDLE (cả 3 cầu thủ không trong quiz)
- [ ] Nút "Cửa hàng" grayed out khi team không IDLE
- [ ] Click nút mở shop UI hiển thị 7 items với chi phí
- [ ] Shop UI hiển thị team pool (W, S, I) hiện tại

**Purchase Initiation & Per-Player Contribution Tracking:**
- [ ] Yêu cầu mua chỉ khởi tạo khi cả 3 cầu thủ IDLE
- [ ] Initiator = cầu thủ có tổng đóng góp tài nguyên cao nhất (W+S+I lũy tích từ quiz đúng)
  - Player A đúng 5 wood quiz = 150W, Player B đúng 6 wood + 3 stone = 180W+45S=225 tổng ✓, Player C đúng 4 wood = 120W
  - Player B là initiator
- [ ] Khi hòa: chọn cầu thủ có player_id thấp nhất
- [ ] Per-player contribution tracking tính lũy tích từ đầu trận (reset khi trận mới)
- [ ] Veto window mở đúng 10 giây với countdown timer
- [ ] UI hiển thị: "[Initiator Name] muốn mua [Item Name]"

**Veto Mechanic:**
- [ ] Nếu ≥ 1 veto: yêu cầu từ chối, no resource deduction
- [ ] Nếu 0 veto (approve hoặc timeout): tự động phê duyệt
- [ ] Vote thứ 2 từ cùng cầu thủ bị từ chối
- [ ] Timeout 10s = auto-approve cho cầu thủ chưa vote
- [ ] Veto window hủy nếu cầu thủ vào quiz

**Purchase Execution:**
- [ ] Kiểm tra CAN_PURCHASE (tài nguyên ≥ chi phí cho **tất cả**)
- [ ] Không đủ: từ chối, no resource deduction, clear error message
- [ ] Đủ: trừ ngay, thêm vào inventory, phát sóng message
- [ ] Broadcast: "Đội X: -[cost], +[item_name]"
- [ ] Item state = IN_INVENTORY sau khi mua

**Inventory Rules - Weapon:**
- [ ] Không thể mua Ballista #2 nếu Ballista #1 = IN_INVENTORY
- [ ] Có thể mua Ballista #2 nếu Ballista #1 = DESTROYED
- [ ] Weapon state: IN_INVENTORY → ATTACKING → DESTROYED
- [ ] Vũ khí phá hủy vĩnh viễn (không khôi phục)

**Inventory Rules - Defense:**
- [ ] Mỗi lâu đài chỉ 1 phòng thủ hoạt động
- [ ] Mua phòng thủ mới = thay thế cái cũ (deleted)
- [ ] Phòng thủ phá hủy nếu đội mất lâu đài
- [ ] Có thể mua Stone Wall trên castle 1 + castle 2 (instances khác)

**Attack Preview:**
- [ ] Hiển thị: "[Weapon] (ATK [value]) vs [Defense] (DEF [value])"
- [ ] Outcome: "ATTACKER WINS" / "DEFENDER WINS" / "QUIZ TIEBREAKER"
- [ ] Ballista (1000) vs Fence (200) → ATTACKER WINS
- [ ] Ballista (1000) vs Stone Wall (3000) → DEFENDER WINS
- [ ] Catapult (3000) vs Stone Wall (3000) → QUIZ TIEBREAKER
- [ ] Preview cập nhật real-time nếu defense thay đổi
- [ ] Attack hủy nếu vũ khí không còn IN_INVENTORY

**Edge Cases:**
- [ ] [EC1] Shop disabled nếu bất kỳ cầu thủ nào không IDLE
- [ ] [EC2] Veto window hủy nếu cầu thủ vào quiz, no resource deduction
- [ ] [EC3] CAN_PURCHASE kiểm tra lại khi veto window đóng
- [ ] [EC4] Preview cập nhật real-time nếu defense mục tiêu thay đổi
- [ ] [EC5] Vote thứ 2 bị từ chối
- [ ] [EC6] Team mua Stone Wall #2 nếu #1 không active
- [ ] [EC7] Attack hủy nếu vũ khí không IN_INVENTORY
- [ ] [EC8] Initiator lock (không thay đổi mid-vote)

**Balance Validation:**
- [ ] 50% win rate afford Ballista + Fence ✓
- [ ] 75% win rate afford Catapult OR Stone Wall ✓
- [ ] 100% win rate afford Cannon ✓

---
