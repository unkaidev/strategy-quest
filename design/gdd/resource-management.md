# Resource Management System

> **Status**: In Design
> **Author**: Claude + User
> **Last Updated**: 2026-04-01
> **Implements Pillar**: Strategic Depth, Skill Expression

---

## 1. Overview

**Resource Management System** quản lý 4 loại tài nguyên (Gỗ, Đá, Sắt, Vàng) cho mỗi đội trong StrategyQuest. Hệ thống này nhận tài nguyên từ hai nguồn: (1) phần thưởng từ **Quiz System** khi đội trả lời đúng (Gỗ 30, Đá 15, Sắt 5 units), và (2) lợi tức vàng từ **Castle ownership** (5 vàng mỗi 30 giây cho mỗi lâu đài được sở hữu). Resource Management cho phép đội **chi tiêu tài nguyên** để mua vũ khí (Ballista, Catapult, Cannon) hoặc xây phòng thủ (Fence, Wood Wall, Stone Wall, Legend Wall) nhằm công thành hoặc phòng ngự. Hệ thống duy trì **thông tin công khai** — tất cả đội đều biết chính xác tài nguyên của các đối thủ, tạo cơ hội để đọc chiến lược đối phương. Nếu không có Resource Management, tài nguyên vô ích, không có lý do để trả lời quiz hoặc chiếm lâu đài, và game mất đi **Strategic Depth** — yếu tố chính của pillar game.

---

## 2. Player Fantasy

Người chơi cảm thấy **"Tôi là một tướng chiến lược quản lý tài nguyên — mỗi đồng tiền tôi chi là một quyết định chiến lược"**.

- **Resource = Power**: Tôi trả lời quiz → nhận tài nguyên → tích lũy → mua vũ khí hoặc xây phòng thủ. Tài nguyên của tôi chính là quân sự của tôi. Tất cả đội nhìn thấy tôi có bao nhiêu → họ biết tôi có thể mua cái gì → họ có thể dự đoán chiến lược của tôi. Đó là cơ hội để "bluff" hoặc "read" đối thủ.

- **Mỗi quyết định chi tiêu là tradeoff**: _"Tôi có 300 gỗ. Tôi mua Ballista ngay (150W) để tấn công trước, hay chờ accumulate thêm để mua vũ khí mạnh hơn?"_ Nếu tôi tấn công sớm → đối thủ có thời gian xây phòng thủ. Nếu tôi chờ → đối thủ có thể tấn công tôi trước. **Cảm giác "race" giữa offense vs defense.**

- **Chi phí cân bằng = công bằng**: Mua Ballista (150W + 20I) để attack vs xây Fence (30W + 10S) để defend → cost khác nhau, nhưng efficiency bằng nhau. Tôi không thể "spam" vũ khí rẻ tiền để crush đối thủ. Chiến lược phòng ngự có tương xứng như chiến lược công thành. **Không có dominant meta.**

- **Teamwork trong purchasing**: Chỉ khi tất cả 3 thành viên ở IDLE (không ai trong quiz) mới khởi tạo mua hàng. Điều này **buộc team phải đồng bộ** — không thể vì một người đang trả lời mà bỏ lỡ mua đồ. Nó tạo **synchronized decision-making** — team phải plan cùng nhau.

- **Resource economy là gốc, không phải luck**: Không có RNG, không có "lucky drop", không có quiz để chiếm castle. Tất cả dựa trên **kinh tế tài nguyên** — bạn tích lũy được bao nhiêu, bạn quyết định chi tiêu bao nhiêu. Thắng hay thua phụ thuộc vào **resource management skill + strategic reading**.

Kết quả: Resource Management không phải "kiếm tiền vô hạn", mà là **tối ưu hóa dưới hạn chế + đọc đối thủ + team coordination** — đó chính là **Strategic Depth**.

---

## 3. Detailed Design

### Core Rules

**Rule 1: Resource Pool (Shared Team)**
- Mỗi team có **1 shared resource pool** gồm 4 loại: Gỗ, Đá, Sắt, Vàng
- **Khởi tạo**: Tất cả team start với 0 tài nguyên
- **Tất cả thành viên thấy** exact amount (Perfect Information)
- Resource pool **per-team, không per-player** — tất cả chia sẻ 1 pool

**Rule 2: Resource Faucets (Sources)**
- **Từ Quiz System** (khi trả lời đúng):
  - Gỗ: +30 units
  - Đá: +15 units
  - Sắt: +5 units
- **Từ Castle Ownership** (mỗi 30s):
  - Vàng: +5 units per castle owned
  - Ví dụ: 2 castles → +10 vàng/30s
- **Khác**: Knowledge Vault keys (không dùng resource pool)

**Rule 3: Purchase Authority (IDLE-Gated)**
- Purchase request **chỉ khởi tạo khi tất cả 3 player ở IDLE** (không ai trong quiz)
- System calculate: highest resource player (nếu tied → player ID ordering)
- Highest resource player **suggest purchase**: "Tôi muốn mua Ballista"
- 2 player khác có **10 giây để veto** (button: ⚠️ VETO) [Updated: Input System confirmed 10s for fair discussion]
  - Nếu ≥1 player veto → cancel purchase, resource hoàn toàn không bị trừ
  - Nếu 0 player veto → **auto-approve**, proceed to execution
- Nếu hết 10s (timeout) → **auto-approve**

**Rule 4: Purchase Execution (Spend Resources)**
- Nếu approve:
  - System deduct resources từ team pool
  - Nếu **insufficient resources** → purchase **REJECTED** (system prevents)
  - Nếu **sufficient** → resources deduct immediately
  - Weapon/Defense asset được **add vào inventory**
- **UI broadcast**: "Team A: -150W -20I, +Ballista"

**Rule 5: Weapon/Defense Inventory**
- **Weapons**: One-time use
  - Mua rồi lưu trong inventory
  - Khi attack → weapon được "fire/use"
  - Sau attack (success or fail) → weapon **destroyed, removed từ inventory**
  
- **Defenses**: Persistent (per castle)
  - Mỗi castle chỉ có **1 active defense**
  - Build rồi persist tới khi:
    - **Replace** (build defense mới → cái cũ destroy)
    - **Castle lost** (mất ownership → defense destroy)
  - Defense **không bị consume**, chỉ bị destroy khi castle mất

**Rule 6: Combat Resolution (ATK vs DEF)**

**6a. Nếu ATK > DEF (Attacker Advantage):**
- Attacker capture castle immediately
- Both weapon (ATK) and defense (DEF) destroyed
- Attacker gain castle ownership + **matching key** từ Knowledge Vault (Gold Key nếu Gold Castle, etc.)
- ⚠️ **Warning System**: Trước attack, system preview: "Ballista (1000 ATK) > Fence (200 DEF) → **Attack WILL succeed**"

**6b. Nếu ATK < DEF (Defender Advantage):**
- Attack fail immediately
- Weapon destroyed, Defense survives
- Castle ownership không thay đổi
- ⚠️ **Warning System**: "Ballista (1000 ATK) < Stone Wall (3000 DEF) → **Attack WILL fail**"

**6c. Nếu ATK = DEF (Tie-Breaking Quiz):**
- **Quiz trigger** từ Quiz System
- **Attacker team player** trả lời quiz (30 giây timer)
  - ✅ **CORRECT**: 
    - Attacker capture castle
    - Both weapon + defense destroyed
    - Attacker gain **matching key** từ Knowledge Vault
  - ❌ **INCORRECT**:
    - Attack fail
    - Weapon destroyed, Defense survives
    - Castle ownership không thay đổi
- ⚠️ **Warning System**: "Cannon (8000 ATK) = Legend Wall (8000 DEF) → **Quiz will appear, answer to capture**"

**Rule 7: Matching Key Assignment**
- Gold Castle (ownership capture) → gain **Gold Key**
- Stone Castle → gain **Stone Key**
- Wood Castle → gain **Wood Key**
- Key được assign vào team inventory (persistent, không mất)

### States and Transitions

**Resource Pool State**

| State | Mô Tả | Chuyển Tiếp Tới |
|-------|-------|-----------------|
| **ACCUMULATING** | Team nhận resource từ Quiz/Castle (không chi tiêu) | SPENDING (khi suggest purchase) |
| **SPENDING** | Team chi tiêu resource (purchase pending approval) | ACCUMULATING (purchase rejected/vetoed) hoặc SPENT (purchase approved) |
| **SPENT** | Resource đã deduct từ pool (purchase executed) | ACCUMULATING (resource tiếp tục tích lũy) |

**Purchase Request State**

| State | Mô Tả | Chuyển Tiếp Tới |
|-------|-------|-----------------|
| **PENDING** | Suggest purchase, chờ veto (10 giây) | APPROVED (hết 10s hoặc auto) hoặc VETOED (≥1 veto) |
| **APPROVED** | Veto window end, proceed to execution | EXECUTING (spend resources) |
| **EXECUTING** | Resources deducting, asset adding | COMPLETED (success) hoặc REJECTED (insufficient) |
| **COMPLETED** | Purchase success, weapon/defense in inventory | (end) |
| **REJECTED** | Insufficient resources, purchase cancelled | PENDING (suggest lại sau khi accumulate) |
| **VETOED** | ≥2 player veto, purchase cancelled | PENDING (suggest lại) |

**Weapon State**

| State | Mô Tả | Chuyển Tiếp Tới |
|-------|-------|-----------------|
| **IN_INVENTORY** | Weapon mua xong, chờ attack | ATTACKING (team initiate attack) |
| **ATTACKING** | Weapon fire at castle (ATK vs DEF) | DESTROYED (sau attack, success or fail) |
| **DESTROYED** | Weapon used, removed từ inventory | (end, không quay lại) |

**Defense State**

| State | Mô Tả | Chuyển Tiếp Tới |
|-------|-------|-----------------|
| **IN_INVENTORY** | Defense xây xong, active at castle | DEFENDING (chờ attack) |
| **DEFENDING** | Defense active, protect castle | REPLACED (team build defense mới) hoặc DESTROYED (castle mất ownership) |
| **REPLACED** | Defense mới xây, old defense destroy | IN_INVENTORY (new defense) |
| **DESTROYED** | Defense hủy (castle mất ownership), removed | (end) |

**Castle Ownership State** (từ Occupancy System, liên quan Resource)

| State | Resource Impact | Chuyển Tiếp Tới |
|-------|-----------------|-----------------|
| **NEUTRAL** | No vàng income | TEAM_A/B/C (capture via weapon ATK > DEF hoặc quiz correct) |
| **TEAM_A** | +5 vàng/30s to Team A pool | NEUTRAL (mất ownership) hoặc TEAM_B/C (capture từ team khác) |
| **TEAM_B** | +5 vàng/30s to Team B pool | NEUTRAL hoặc TEAM_A/C |
| **TEAM_C** | +5 vàng/30s to Team C pool | NEUTRAL hoặc TEAM_A/B |

### Interactions with Other Systems

**↔️ Quiz System**
- **Input**: Quiz gửi `quiz_completed(correct, location_type)` khi player trả lời
- **Output**: Resource Management award resources (W30/S15/I5 hoặc 0 nếu sai)
- **Contract**: Correct answer tại location → award resource match location type
- **Data Flow**: `quiz_completed(player_id, team_id, correct, location_type)` → `add_resources(team_id, resource_type, amount)`

**↔️ Castle Occupancy System**
- **Input**: `castle_ownership_changed(castle_id, new_owner_team)` khi capture/lose
- **Output**: Start/stop gold income (+5/castle/30s) + assign matching key
- **Contract**: Ownership change → gold income adjust ngay + key assign
- **Data Flow**: `castle_ownership_changed(castle_id, team_id)` → `update_gold_income_rate(team_id)` + `assign_key(team_id, key_type)`

**↔️ Combat System**
- **Input**: `get_weapon_atk(team_id, weapon_id)` để compare vs defense
- **Output**: `weapon_destroyed(team_id, weapon_id)` sau attack (thành công hoặc thất bại)
- **Contract**: Weapon one-time use → destroy sau attack. ATK = DEF → trigger quiz tie-breaker
- **Data Flow**: Combat ↔ Resource: weapon ATK values + destruction signal

**↔️ Timer System**
- **Input**: `timer_tick_30s()` callback mỗi 30 giây
- **Output**: Resource Management accumulate gold dựa trên castle ownership
- **Contract**: Mỗi 30s tick → add gold = 5 × castle_count_owned
- **Data Flow**: `timer_tick_30s()` → `accumulate_gold(team_id)`

**↔️ UI/HUD System**
- **Input**: UI request `get_team_resources_display()` mỗi frame
- **Output**: Real-time resource pool state (Perfect Information - tất cả teams see tất cả)
- **Contract**: Broadcast `resources_changed(team_id, delta)` khi có thay đổi
- **Data Flow**: UI ↔ Resource: display wood/stone/iron/gold for all teams

**↔️ Scoring System**
- **Input**: `get_team_gold_count(team_id)` cuối hiệp
- **Output**: Gold count cho ranking tiebreaker (Gold > Iron > Stone > Wood)
- **Contract**: Gold dùng CHỈ để xếp hạng, không dùng purchase
- **Data Flow**: `get_team_gold_count(team_id)` → return gold amount

**↔️ Team Management System**
- **Input**: `get_team_resource_pool(team_id)` query
- **Output**: Shared resource pool per team (không per-player)
- **Contract**: Highest resource player suggest purchase (Rule 3)
- **Data Flow**: Team Mgmt ↔ Resource: pool queries + veto decisions

**↔️ Knowledge Vault / Castle System**
- **Input**: `key_available(key_type)` khi team capture castle
- **Output**: Assign key vào team inventory (persistent, không expire)
- **Contract**: 1 key per castle type (Gold/Stone/Wood), không duplicate
- **Data Flow**: `castle_captured(castle_id, team_id)` → `assign_key(team_id, key_type)`

---

## 4. Formulas

**Formula 1: Resource Reward per Quiz**
```
Wood_reward = 30 units (nếu correct answer tại Wood location)
Stone_reward = 15 units (nếu correct answer tại Stone location)
Iron_reward = 5 units (nếu correct answer tại Iron location)
```

**Formula 2: Vàng Income (per 30 seconds)**
```
Gold_accumulated = 5 × castle_count_owned
Example: Team A own 2 castles → +10 gold / 30s
```

**Formula 3: Highest Resource Player (Purchase Authority)**
```
highest_resource_player = argmax(team_pool[W] + team_pool[S] + team_pool[I])
Note: Gold excluded từ calculation (chỉ dùng scoring)
```

**Formula 4: Purchase Cost Deduction**
```
IF team_pool[resource_type] >= cost[resource_type] FOR ALL resource types:
  team_pool -= cost
  asset_added_to_inventory()
ELSE:
  purchase_rejected()
```

**Formula 5: Combat Resolution (ATK vs DEF)**
```
weapon_atk = base_atk_value (Ballista: 1000, Catapult: 3000, Cannon: 8000)
castle_def = base_def_value (Fence: 200, Wood Wall: 1000, Stone Wall: 3000, Legend Wall: 8000)

IF weapon_atk > castle_def:
  outcome = "CAPTURE"
  weapon_destroyed = TRUE
  defense_destroyed = TRUE
ELSE IF weapon_atk < castle_def:
  outcome = "FAIL"
  weapon_destroyed = TRUE
  defense_destroyed = FALSE
ELSE IF weapon_atk == castle_def:
  quiz_triggered = TRUE
  IF quiz_correct:
    outcome = "CAPTURE"
    weapon_destroyed = TRUE
    defense_destroyed = TRUE
  ELSE:
    outcome = "FAIL"
    weapon_destroyed = TRUE
    defense_destroyed = FALSE
```

**Formula 6: Key Assignment on Capture**
```
IF outcome == "CAPTURE":
  key_type = castle_type (Gold Castle → Gold Key, etc.)
  team_keys[key_type] = TRUE (persistent, không mất)
```

**Formula 7: Per-player Contribution Tracking**
```
// Khởi tạo lúc match start
player_contribution[player_id] = 0  // cho tất cả players

// Cập nhật real-time sau mỗi quiz đúng
ON quiz_completed(player_id, correct, wood, stone, iron):
  IF correct:
    player_contribution[player_id] += (wood + stone + iron)
  // Gold KHÔNG tính vào contribution

// Xác định người đề xuất mua hàng
highest_contributor = argmax(player_contribution)
// Tie-break: min(session_id) theo thứ tự lexicographic

Ví dụ:
  Player A: 30W + 15S + 5I = 50 contribution
  Player B: 30W + 15S + 5I = 50 contribution  → tie → min(session_id)
  Player C: 30W + 0S  + 0I = 30 contribution
  → Người đề xuất = Player A hoặc B (session_id nhỏ hơn)
```

---

## 5. Edge Cases

1. **Insufficient resources**: Team suggest purchase nhưng không đủ resources → system reject, broadcast "Insufficient W/S/I"
2. **Veto during quiz**: Veto invalid nếu ai trong quiz (chỉ khởi tạo khi 3 IDLE)
3. **Weapon destroyed immediately**: Weapon mua xong, team immediately attack fail → weapon destroy, resource spent
4. **Defense destroyed on castle loss**: Team own castle + defense, lose castle → defense auto-destroy
5. **Attack preview changed**: Preview stale nếu Team B thay defense trước khi Team A execute
6. **Tie after defense replaced**: Team A replace Fence with Wood Wall, Team B attack: 1000 = 1000 → tie quiz
7. **Gold accumulation timing**: Gold income increase nếu capture thêm castle at 30s tick
8. **Key already captured**: Team capture castle lần 2 → no duplicate key
9. **Resource unlimited**: No overflow cap (unlimited accumulation)
10. **Multiple castle ownership**: Team own 3 castles → gold_income = 3 × 5 = 15/30s
11. **Player disconnect mid-match**: `player_contribution[player_id]` giữ nguyên — không reset, không xóa. Nếu reconnect: contribution tiếp tục tích lũy từ giá trị cũ. Nếu không reconnect: server vẫn dùng contribution cũ để xác định highest_contributor.

---

## 6. Dependencies

**Upstream (Hard Dependencies):**
- ✅ **Quiz System** — provides resource rewards (W30/S15/I5 per correct)
- ✅ **Castle Occupancy System** — provides gold income (+5/castle/30s) + key source
- ✅ **Timer System** — 30s tick for gold income calculation

**Downstream (Soft Dependencies):**
- ⏳ **Combat System** — consumes weapons (ATK resolution)
- ⏳ **Scoring System** — consumes gold (final ranking)
- ⏳ **Team Management System** — interfaces shared pool
- ⏳ **UI/HUD System** — displays resource state

**Data Contracts:**
- Quiz → Resource: `quiz_completed(correct, location_type)` → award resources
- Occupancy → Resource: `castle_captured(team_id, castle_type)` → assign key, start gold income
- Timer → Resource: `timer_tick_30s()` → accumulate gold per ownership
- Resource ↔ Combat: `get_weapon_atk()` / `weapon_destroyed()`

---

## 7. Tuning Knobs

| Knob | Default | Range | Impact |
|------|---------|-------|--------|
| **WOOD_REWARD_PER_QUIZ** | 30 | 20-50 | Wood accumulation speed |
| **STONE_REWARD_PER_QUIZ** | 15 | 10-30 | Stone availability (ballast) |
| **IRON_REWARD_PER_QUIZ** | 5 | 3-10 | Iron scarcity (constraint) |
| **GOLD_INCOME_PER_CASTLE** | 5 | 3-10 | Ownership incentive value |
| **VETO_WINDOW_SECONDS** | 10 | 5-15 | Purchase decision speed [Updated: Input System confirmed 10s for fair discussion] |
| **WEAPON_COST_MULTIPLIER** | 1.0 | 0.8-1.5 | Offense economy scaling |
| **DEFENSE_COST_MULTIPLIER** | 1.0 | 0.8-1.5 | Defense economy scaling |

---

## 8. Acceptance Criteria

**Resource Accumulation:**
- [ ] Quiz correct → team receive exact reward (30W or 15S or 5I) based on location
- [ ] Castle ownership → team receive +5G per 30s tick (verified in gold_income formula)
- [ ] Resource displayed accurate in real-time (all teams see all pools - perfect information)
- [ ] Resource pool never go negative (purchase rejected if insufficient)

**Purchase Authority & Veto:**
- [ ] Purchase request only triggered when all 3 players IDLE
- [ ] Highest resource player correctly identified (W+S+I, no gold)
- [ ] Veto mechanic: ≥1 player veto blocks → cancel, resources refunded
- [ ] Auto-approve after 10 second timeout
- [ ] UI shows veto countdown and decision state

**Purchase Execution:**
- [ ] Insufficient resources → reject with clear error message
- [ ] Sufficient resources → deduct immediately, asset added to inventory
- [ ] Weapon in inventory → one-time use (destroyed after attack regardless of outcome)
- [ ] Defense in inventory → persistent (survives until replaced or castle lost)
- [ ] Broadcast message: "Team X: -150W -20I, +Ballista"

**Combat Resolution:**
- [ ] ATK > DEF → capture, both destroyed, key assigned
- [ ] ATK < DEF → fail, weapon destroyed, defense stays
- [ ] ATK = DEF → quiz trigger (attacker answers), correct = capture, incorrect = fail
- [ ] Attack preview shows outcome prediction before execution
- [ ] Key assignment matches castle type (Gold Castle → Gold Key)

**Resource Economy Balance:**
- [ ] 50% win rate (10 correct) → ~300W/150S/50I → can afford Ballista + Fence
- [ ] 75% win rate (15 correct) → ~450W/225S/75I → can afford Catapult OR Stone Wall
- [ ] 100% win rate (20 correct) → ~600W/300S/100I → can afford Cannon
- [ ] Defense cost-efficiency ≈ Weapon cost-efficiency (balanced)

**Edge Cases:**
- [ ] Defense destroyed when team loses castle ownership
- [ ] Attack preview refreshes if defense changes before execution
- [ ] No duplicate key assignments (Gold Key can only assign once per capture)
- [ ] Resource pools unlimited (no overflow penalty)
- [ ] Team switching from offense to defense (or vice versa) mid-match works smoothly

---

## 9. Open Questions

Sau khi thiết kế Resource Management System, các design decisions sau đã được make và approved:

**1. ✅ Resource Types (3 vs 4)**
- Decision: 3 loại resource (W/S/I), Vàng chỉ dùng scoring
- Rationale: Đơn giản + clear economy (purchase vs accumulation)

**2. ✅ Shared Pool vs Individual**
- Decision: 1 shared team pool (không per-player)
- Rationale: Team coordination + prevent solo play

**3. ✅ Purchase Authority**
- Decision: Highest resource player suggest (dynamic, 3s veto window)
- Rationale: Balance autonomy + fairness + decision-making speed

**4. ✅ Weapon = One-Time Use**
- Decision: One-time use (destroy sau attack)
- Rationale: Strategic cost (single attack window), balanced với defense persistence

**5. ✅ Defense = Persistent**
- Decision: Persistent (survive attacks until replace/castle lost)
- Rationale: Defense là investment (long-term), weapon là tactical (short-term)

**6. ✅ ATK = DEF Tie-Breaking**
- Decision: Quiz tie-breaker (attacker answer, correct = capture)
- Rationale: Educational (quiz matters), comeback mechanic, fair

**7. ✅ Key Assignment**
- Decision: Specific key match castle type (Gold Castle → Gold Key)
- Rationale: Thematic + predictable + strategic depth

**8. ✅ Cost Balance (W/S/I)**
- Decision: Adjusted costs = Ballista ≈ Fence, Catapult ≈ Stone Wall, Cannon ≈ Legend Wall
- Rationale: Cost-efficiency balanced → no dominant meta

**9. ✅ Gold Income Role**
- Decision: Vàng = scoring only (không dùng purchase)
- Rationale: Separate economy (ownership incentive ≠ buying power)

**10. ✅ Perfect Information**
- Decision: All teams see all resource pools + purchases
- Rationale: Enable bluffing + strategic reading (Strategic Depth pillar)
