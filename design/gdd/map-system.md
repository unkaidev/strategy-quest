# Map System

> **Status**: In Design
> **Author**: Claude + User
> **Last Updated**: 2026-03-31
> **Implements Pillar**: Strategic Depth, Accessible Complexity

---

## 1. Overview

**Map System** là hạ tầng spatial của StrategyQuest, chịu trách nhiệm:
1. **Định nghĩa spatial layout** — isometric grid với 10 locations cố định (6 bãi khai thác + 3 lâu đài + 1 Knowledge Vault), mỗi location có tọa độ, loại, và trạng thái
2. **Rendering/Display** — hiển thị map isometric với camera view phù hợp, cho phép tất cả đội nhìn thấy tài nguyên, phòng thủ, và quyền sở hữu lâu đài (perfect information)
3. **Distance & Pathfinding** — tính toán khoảng cách giữa locations, xác định khi nào người chơi "chạm" vào location để trigger câu hỏi
4. **Energy Cost Calculation** — tính toán energy cost dựa trên **khoảng cách** (tương tự Heroes of Might and Magic). Mỗi player có energy pool riêng. Khi hết energy → không thể di chuyển. Player có thể chủ động "end day" để hồi full energy (day counter +1). **Ít days = cao hơn trong ranking**, incentivizing efficiency. Map System chỉ tính cost; Day System quản lý counter & pool.
5. **Dynamic State Management** — hỗ trợ 3 chế độ: (a) **Fixed** — layout không thay đổi, (b) **Variable** — layout khác giữa các match, (c) **Dynamic** — location có thể destroy/modify trong match

Map System là **foundation** — nếu không có nó, không có chỗ để đặt resources, castles, hay tính toán movement efficiency.

---

## 2. Player Fantasy

Người chơi cảm thấy **"Tôi là một tướng chiến lược quản lý không gian"** — không phải tìm đường đi tự do, mà phải tối ưu mỗi bước. Map không phải là backdrop vô hạn, mà là một **puzzle spatial chặt chẽ** nơi mỗi quyết định định hình chiến lược:

- **Tôi thấy toàn bộ map** (perfect information) — biết 3 lâu đài ở đâu, 6 bãi ở đâu, đối thủ có bao nhiêu tài nguyên/phòng thủ. Nhưng điều này không làm game dễ, mà **tạo áp lực**: tôi phải quyết định **route nào là tối ưu nhất**?

- **Mỗi bước là tradeoff** — di chuyển tốn energy. Nếu tôi chọn lâu đài xa, tôi sẽ hết energy sớm → buộc "end day" (tốn điểm). Nhưng nếu tôi chỉ chọn bãi gần, tôi sẽ chậm → đối thủ có thể tấn công trước.

- **Tối ưu hóa là chiến thắng** — "Tôi sử dụng 3 days để chiếm 3 lâu đài, đối thủ dùng 5 days" → tôi được +2 bonus points. Efficiency = skill.

Map System tạo ra **tension không gian** — không phải "tôi có thể đi đâu", mà **"tôi nên đi đâu để thắng?"**

---

## 3. Detailed Design

### Core Rules

**1. Grid Layout & Locations:**
- **Grid size**: 12x12 isometric grid (để fit 12 players + 9 locations mà không cramped)
- **10 Locations cố định** (6 bãi + 3 castles + 1 Castle Key), distribute **random nhưng đảm bảo**:
  - a) **Symmetric distribution**: 3 castles tạo thành tam giác cân; 6 bãi phân bố symmetric quanh castles
  - b) **Equidistant spawn points** (4 teams, 3 players/team): Spawn point của mỗi team cách **gần bằng nhau** đến resources/castles (công bằng)
  - c) **Minimum distance**: Không cho 2 locations quá gần (tối thiểu 3 tiles)
  - d) **Castle Key placement**: Nổi bật, visible, cách đều các castles (neutral territory)
- **Location types**: Resource (gỗ/đá/sắt) hoặc Castle hoặc Castle Key. Mỗi location lưu: coordinates (x,y), type, owner, state

**1a. Resource Placement Thematic:**
- **Forest terrain → Wood (gỗ) resource**: Dễ tiếp cận (near spawn)
- **Mountain terrain → Stone (đá) resource**: Khó tiếp cận (far from spawn)
- **Plains + Water around → Iron (sắt) resource**: Khó nhất (surrounded by water, high energy cost)
- Water tiles được đặt **quanh Iron mines và Castle routes** để tạo obstacles

**1b. Knowledge Vault (Special Location - Key Source):**
- **1 Knowledge Vault location** trên map, nổi bật, dễ thấy (perfect information)
- **3 chìa khóa tương ứng**: Gold Key, Stone Key, Wood Key (mỗi key mở 1 castle cụ thể)
- **Cơ chế lấy keys**:
  - Mỗi player chỉ lấy được **1 chìa khóa duy nhất** mỗi lần (không lấy tất cả)
  - **First come, first served**: Player tới sớm lấy key gần vault nhất
    - Ví dụ spawn points quanh vault: Gold Key (gần nhất) → Stone Key (giữa) → Wood Key (xa nhất)
  - Sau khi player capture key → key **remains in team's inventory** (không drop, không respawn)
  - Chỉ 1 team có thể hold 1 key tại 1 thời điểm
  - Nếu team mất castle liên quan, key vẫn giữ (để recapture hoặc attack khác)
- **Strategic race**: Teams cần quyết định ai chạy tới vault để secure keys sớm nhất

**1c. Castle Keys (After Vault Capture):**
- Sau khi player lấy key từ vault → key được unlock cho team
- Key chỉ mở được **1 castle cụ thể** (Gold Key → Gold Castle, etc.)
- **Bắt buộc** khi capture castle **lần đầu** (không cần vũ khí nếu có key)
- Nếu team mất castle, key vẫn ở team (có thể recapture nếu muốn)

**2. Terrain & Energy Cost:**
- **Varied terrain**: Một số tiles có **terrain difficulty** (plain, forest, mountain, water)
  - Plain: 1 energy/tile
  - Forest: 2 energy/tile
  - Mountain: 3 energy/tile
  - Water: 1.3 energy/tile — **passable** (không blocking), player có thể đi qua. Không có ô Water nào cô lập hoàn toàn một location.
- **Energy cost formula**: `total_cost = sum(terrain_cost_per_tile) * distance_multiplier`
- **Reward scales with difficulty**: Bãi trên mountain → +40% resources. Castle trên mountain → +30% gold/defense value.
- **Risk/Reward**: Chọn route expensive → nhưng target đó có reward tốt hơn

**3. Movement & Energy:**
- **Mỗi player có 12 energy/day** 
- **Two-Click Movement Mechanic**: 
  - Click 1 lần: Hiển thị path + energy cost tới target
  - Click lần 2: Confirm + execute movement (di chuyển)
  - Hoặc: Double-click nhanh để execute liền
- **Hết energy → không thể di chuyển** đến location mới
  - Player phải **chủ động chọn "end day"** (input action)
  - Khi "end day": energy reset = 12, day_counter += 1
  - Sau reset, có thể tiếp tục di chuyển
- **Perfect Information**: Tất cả đội thấy toàn bộ map (tài nguyên, phòng thủ, owner)

**4. Dynamic Mode** (nếu bật):
- **Resource locations**: Tài nguyên **mất đi khi khai thác hết** (không respawn). Một khi một bãi hết, nó không còn trên map nữa → strategic: team phải quyết định mining order
- **Castles**: **Không thể phá hủy**, chỉ **chuyển owner** khi bị công thành. Ownership thay đổi → tài nguyên income chuyển đến team mới

**Ý nghĩa game:**
- Resources là **limited & non-renewable** → tạo scarcity, buộc team khiêu khích nhau để giành tài nguyên
- Castles là **persistent & tradeable** → tạo back-and-forth (A giữ → B tấn công → C tấn công B → v.v.)

### States and Transitions

**Resource Location States:**

| State | Mô tả | Chuyển tiếp tới |
|-------|-------|-----------------|
| **AVAILABLE** | Bãi chưa khai thác hết | DEPLETED (khi resource drained hết) |
| **DEPLETED** | Bãi đã hết tài nguyên | (không quay lại, location bị xóa khỏi map) |

**Knowledge Vault States (Key Pool):**

| State | Mô tả | Chuyển tiếp tới |
|-------|-------|-----------------|
| **AVAILABLE** | 3 keys đầy đủ (initial state) | PARTIALLY_DEPLETED (khi player lấy 1 key) |
| **PARTIALLY_DEPLETED** | 1-2 keys còn lại | DEPLETED (khi 3 keys hết) |
| **DEPLETED** | Tất cả 3 keys đã captured | (không quay lại, vault empty) |

**Individual Key States (per Key):**

| State | Mô tả | Chuyển tiếp tới |
|-------|-------|-----------------|
| **UNCAPTURED** | Key chưa ai lấy (initial) | TEAM_A/B/C/D (khi player reach vault + capture) |
| **TEAM_A** | Team A giữ key | (không thay đổi, key locked với team) |
| **TEAM_B** | Team B giữ key | (không thay đổi) |
| **TEAM_C** | Team C giữ key | (không thay đổi) |
| **TEAM_D** | Team D giữ key | (không thay đổi) |

**Note**: Một khi key được captured, nó **cannot be recaptured** — team giữ key forever (hoặc đến khi match end)

**Castle Ownership States:**

| State | Mô tả | Chuyển tiếp tới |
|-------|-------|-----------------|
| **NEUTRAL** | Không ai sở hữu (initial state) | LOCKED_BY_TEAM_X (khi player start capture/attack), rồi TEAM_A/B/C/D (capture success) |
| **LOCKED_BY_TEAM_A** | Team A đang capture/attack (transient) | TEAM_A (if capture/attack success), hoặc NEUTRAL/TEAM_X (if attack fail, revert) |
| **LOCKED_BY_TEAM_B** | Team B đang capture/attack (transient) | TEAM_B (if success), hoặc revert |
| **LOCKED_BY_TEAM_C** | Team C đang capture/attack (transient) | TEAM_C (if success), hoặc revert |
| **LOCKED_BY_TEAM_D** | Team D đang capture/attack (transient) | TEAM_D (if success), hoặc revert |
| **TEAM_A** | Team A sở hữu | LOCKED_BY_TEAM_B/C/D (khi bị team khác attack), rồi TEAM_B/C/D (attack success) |
| **TEAM_B** | Team B sở hữu | LOCKED_BY_TEAM_A/C/D (khi bị team khác attack), rồi TEAM_A/C/D (attack success) |
| **TEAM_C** | Team C sở hữu | LOCKED_BY_TEAM_A/B/D (khi bị team khác attack), rồi TEAM_A/B/D (attack success) |
| **TEAM_D** | Team D sở hữu | LOCKED_BY_TEAM_A/B/C (khi bị team khác attack), rồi TEAM_A/B/C (attack success) |

**Castle Capture Rule Update:**
- **Lần đầu (NEUTRAL)**: Team cần **Key + Quiz đúng** HOẶC **ATK ≥ DEF (nếu không có key, phải dùng vũ khí)**
- **Sau này**: ATK ≥ DEF như bình thường

**Map States:**

| State | Mô tả | Chuyển tiếp tới |
|-------|-------|-----------------|
| **IDLE** | Chưa bắt đầu match | PLAYING (khi countdown kết thúc, match start) |
| **PLAYING** | Match đang chạy | PAUSED (nếu host pause), RESULTS (khi timer hết) |
| **PAUSED** | Host đã pause match | PLAYING (khi host resume) |
| **RESULTS** | Match kết thúc | IDLE (hiệp tiếp theo hoặc exit) |

### Interactions with Other Systems

**↔️ Input System:**
- **Đầu vào**: Player bấm location trên map
- **Đầu ra**: Map trả về location ID, coordinates, tài nguyên/phòng thủ info

**↔️ Spawn & Placement System:**
- **Đầu vào**: Spawn System yêu cầu initialize map với 9 locations
- **Đầu ra**: Map định nghĩa location layout (coordinates, types)

**↔️ UI/HUD System:**
- **Đầu ra**: Map gửi tất cả location data (positions, owners, terrain, depleted status) để render
- Map gửi real-time updates (khi castle ownership thay đổi, resource depleted)

**↔️ Day System:**
- **Đầu vào**: Player chọn target location, Day System yêu cầu energy cost
- **Đầu ra**: Map tính `energy_cost = sum(terrain_costs) * distance`
- Day System check nếu player có đủ energy

**↔️ Quiz System:**
- **Đầu vào**: Player di chuyển đến location
- **Đầu ra**: Map gửi signal `location_reached` → Quiz System trigger câu hỏi tại location đó

**↔️ Knowledge Vault & Quiz System:**
- **Đầu vào**: Player di chuyển đến Knowledge Vault location
- **Đầu ra**: Map gửi signal `vault_reached` → Quiz System trigger quiz (max difficulty)
- **After quiz**: Nếu correct → player capture 1 key (first come, first served từ gần nhất)

**↔️ Resource Management / Combat / Occupancy:**
- Map cung cấp **location state** (owner, type, coordinates)
- Khi resource DEPLETED → Resource Management remove từ pool
- Khi castle owner thay đổi → Occupancy System update
- Khi key captured → Occupancy System biết team A có Gold Key (ảnh hưởng castle capture rules)

---

## 4. Formulas

**1. Distance Calculation (Manhattan Distance on Isometric Grid):**
```
distance = |x1 - x2| + |y1 - y2|
```
Ví dụ:
- Từ (0, 0) đến (3, 2) → distance = |0-3| + |0-2| = 5 tiles

**2. Terrain Cost per Tile:**
```
terrain_cost = {
  plain:      1 energy
  forest:     2 energy
  mountain:   3 energy
  water:      1.3 energy (30% more costly than plain)
}

Resource location by terrain type:
  forest     → Wood (20 units base)
  mountain   → Stone (15 units base)
  plains+water → Iron (15 units base, surrounded by water = harder route)
```

**3. Pathfinding & Total Energy Cost:**
```
Algorithm: Dijkstra's Shortest Path (minimize energy cost, not distance)

Heuristic: For each tile movement:
  cost(tile) = terrain_cost(tile) [Plain=1, Forest=2, Mountain=3, Water=1.3]

total_energy_cost = sum of (cost(tile) for each tile on optimal path)

Example:
  Start: (0,0) [Plain]
  Target: (3,2) [Mountain]
  
  Path option 1: Plain (1) → Forest (2) → Mountain (3) = 6 energy
  Path option 2: Plain (1) → Plain (1) → Mountain (3) = 5 energy (shorter)
  
  Dijkstra selects Path option 2 (5 energy cost)
  
  If player has only 4 energy: Movement rejected
  If player has 5 energy: Movement accepted, energy = 0 after move
```

**4. Resource Reward Scaling (Balanced Difficulty = Reward):**
```
base_reward = {
  wood:   20 units (forest terrain, Easy)
  stone:  15 units (mountain terrain, Medium)
  iron:   15 units (plains + water terrain, Hard)
}

Terrain difficulty bonus:
if location on mountain terrain:
  actual_reward = base_reward * 1.4 (40% bonus for stone, medium difficulty)
else if location on water-surrounded terrain:
  actual_reward = base_reward * 1.3 (30% bonus for iron, hard difficulty)
else if location on forest:
  actual_reward = base_reward * 1.0 (no bonus for wood, easy difficulty)
else:
  actual_reward = base_reward * 1.0 (plains, no bonus)

Example:
  Wood on forest: 20 × 1.0 = 20 (Easy, balanced profit)
  Stone on mountain: 15 × 1.4 = 21 (Medium, medium profit)
  Iron on water: 15 × 1.3 = 19.5 (Hard, decent profit - worth the difficulty)

Design Rationale:
  - Difficulty ↑ → Reward → (balanced slope)
  - No single "best" location (team chooses based on risk tolerance)
  - Wood: quick & safe, but less exciting
  - Sắt: risky route, but reward xứng tầm effort
```

**5. Castle Gold Reward Scaling:**
```
base_gold = 5 units per 30 seconds

if castle on mountain:
  actual_gold = base_gold * 1.3 (30% bonus)
else:
  actual_gold = base_gold * 1.0 (no bonus)
```

**6. Energy Pool Management (per Day):**
```
max_energy_per_day = 12
current_energy -= total_energy_cost (khi player move)

if current_energy < 0:
  movement rejected (insufficient energy)

if player "end day":
  current_energy = 12 (reset)
  day_counter += 1
```

**7. Day Scoring Impact (Dynamic - No Max Days):**
```
day_bonus = team_A_days - team_B_days (rounded)

Example:
  Team A: 3 days, Team B: 5 days
  → day_bonus = 3 - 5 = -2 (Team A is +2 ahead in ranking)
  → Team B: 5 - 3 = +2 (Team B is -2 behind in ranking)

Usage in final ranking:
  final_rank = (gold_score × weight) + (resources_score × weight) + (day_bonus × weight)
  Team with lower days = higher rank bonus
```

**8. Knowledge Vault Quiz Difficulty & Key Assignment:**
```
vault_quiz_difficulty = MAX (hardest difficulty level)
All 3 keys at Knowledge Vault require answering max difficulty questions

Key Assignment (when multiple players submit simultaneously):
  order_of_correct_submissions = sort by (submit_timestamp ASC)
  
  for each correct_submission in order_of_correct_submissions:
    if (Gold_Key.state == UNCAPTURED):
      key_assigned = Gold_Key
      Gold_Key.state = Team_of_player
    else if (Stone_Key.state == UNCAPTURED):
      key_assigned = Stone_Key
      Stone_Key.state = Team_of_player
    else if (Wood_Key.state == UNCAPTURED):
      key_assigned = Wood_Key
      Wood_Key.state = Team_of_player
    else:
      key_assigned = NONE (all keys captured)

Example:
  Player A submits correct at t=5.2s → Gold Key
  Player B submits correct at t=5.8s → Stone Key
  Player C submits correct at t=6.1s → Wood Key
  Player D submits correct at t=6.5s → NONE (all keys taken)
```

---

## 5. Edge Cases

**1. Multiple Players at Same Resource Location:**
- Nếu 2+ players đến cùng bãi khai thác:
  - **Cả 2 trigger quiz riêng** (quiz questions khác nhau, từ cùng resource pool)
  - Mỗi player trả lời riêng, cả 2 đều nhận resources nếu đúng
  - Khi bãi depleted, tất cả players nhận thông báo "location depleted"

**2. Resource Depletion During Movement:**
- Nếu player A đang di chuyển đến bãi, nhưng player B khai thác hết nó:
  - **Player A vẫn move đến location, nhưng thấy "DEPLETED"**
  - Energy vẫn bị tốn (waste energy)
  - Không có quiz, không có reward

**3. Insufficient Energy for Movement:**
- Nếu player chọn target (cost = 10 energy) nhưng chỉ có 9 energy:
  - **Movement bị reject** (không thể execute)
  - UI hiển thị: "Insufficient energy. End day to reset?" (suggest action)
  - Player phải **chủ động chọn "end day"** (Input action, không auto)
  - Sau "end day": energy = 12, day_counter += 1
  - Player có thể chọn lại target cù hay target mới với energy pool mới

**4. Castle Cases (Complex):**

**4a. NEUTRAL Castle (chưa ai sở hữu):**
- Nếu 2+ players đến cùng lúc:
  - **Cả 2 trigger quiz riêng** (quiz questions khác nhau)
  - **Ai trả lời đúng trước → sở hữu castle**
  - Player kia thấy thông báo "castle captured by Team X"

**4b. OWNED Castle (có phòng thủ):**
- **Đội chủ sở hữu**: có thể trang bị/thay đổi DEF (Fence, Wood Wall, Stone Wall, Legend Wall)
- **Đội tấn công**: cần ATK vũ khí ≥ DEF của castle để chiếm
  - ATK ≥ DEF → Attack thành công, castle chuyển owner
  - ATK < DEF → Attack thất bại, castle vẫn thuộc team chủ

**4c. Castle Lock During Capture/Attack:**
- Khi player A đến castle để capture/attack:
  - Castle chuyển sang state **LOCKED_BY_TEAM_A** (tạm thời)
  - **Player B đến cùng lúc không thể can thiệp**
  - Player B thấy thông báo "castle locked, under attack by Team A"
  - Khi Player A capture/attack kết thúc → castle unlock

**5. Off-Map Boundary:**
- Nếu player cố move ngoài grid 12x12:
  - **Movement rejected**
  - Player **đứng ở vùng biên**, không thể vượt

**6. Terrain Dynamic Changes (nếu bật Dynamic Mode):**
- Nếu terrain thay đổi sau khi player chọn target:
  - **Cost được lock tại lúc movement start**
  - Người chơi biết cost di chuyển khi select target, không recalculate real-time

**7. Castle Key Scenarios:**

**7a. Multiple players reach key location:**
- Nếu 2+ players đến key location cùng lúc:
  - **Cả 2 trigger quiz riêng** (questions khác nhau)
  - **Ai trả lời đúng trước → capture key**
  - Player kia thấy "key captured by Team X"

**7b. Key already captured, team tries again:**
- Nếu Team A đã hold key, Team B cố "reach" key location:
  - **Key location không trigger quiz** (key đã gone)
  - Team B thấy "key already captured by Team A"
  - Không tốn energy, Player có thể move elsewhere

**7c. Castle capture without key:**
- Nếu Team A capture castle **mà chưa có key**:
  - **Phải dùng vũ khí** (ATK ≥ DEF)
  - Sau khi chiếm, Team A vẫn có thể đi lấy key later

**7d. Key + Castle capture timing:**
- Nếu Team A có key nhưng đến castle trong cùng frame khi Team B tấn công:
  - **Team A + Key + Quiz → capture BEFORE Team B ATK resolves**
  - Nếu Team A không reach trước, Team B attack đi (ATK vs DEF)

**8. Knowledge Vault Race (Multiple Players Arriving):**

**8a. Multiple players reach vault simultaneously:**
- Nếu 3 players từ 3 teams đến vault cùng lúc:
  - Tất cả 3 trigger quiz **cùng lúc** (parallel, không turn-based)
  - **Ai submit đúng nhanh nhất → capture Gold Key (gần nhất)**
  - **Ai submit đúng lần 2 → capture Stone Key (giữa)**
  - **Ai submit đúng lần 3 → capture Wood Key (xa nhất)**
  - Những ai submit sai → không lấy key, không trigger quiz tiếp
- **Input order**: Dựa trên **timestamp submit** (cái gửi đáp án đúng sớm nhất wins)
  - Quiz System gửi timestamp → Map System xác định order
  - Không dựa trên spawn point hay distance (fairness for all teams)

**8b. Vault already partially depleted:**
- Nếu Player A đã lấy Gold Key, Player B tới sau:
  - Player B không thấy Gold Key, chỉ thấy Stone Key + Wood Key
  - Nếu Player B answer correctly → lấy Stone Key (now closest available)

**8c. All keys depleted:**
- Nếu tất cả 3 keys đã captured (vault empty):
  - Player C tới vault → "Knowledge Vault depleted, no keys available"
  - Không có quiz, không có reward
  - Energy vẫn bị tốn (waste)

**9. No valid path to target (all paths blocked):**
- Tình huống: Cấu hình map đặc biệt khiến một location bị bao vây hoàn toàn (không tồn tại đường đi)
- Xử lý: Dijkstra trả về null path → movement bị từ chối, hiển thị "Không thể đến vị trí này", energy không bị trừ
- Kết quả: Player không bị stuck — có thể chọn target khác. (Trong thiết kế map mặc định tình huống này không xảy ra, nhưng phải handle để tránh crash.)

**8d. Key holder captured, key remains:**
- Nếu Team A hold Gold Key, nhưng Team B capture Team A's castle:
  - **Gold Key vẫn ở Team A** (không transfer, không drop)
  - Team B have castle nhưng không có key (phải attack với ATK ≥ DEF để defend/attack)

---

## 6. Dependencies

**Upstream Dependencies (Map phụ thuộc vào):**
- ✅ **NONE** — Map System là foundation, không phụ thuộc hệ thống khác

**Downstream Dependencies (Hệ thống phụ thuộc vào Map):**

1. **Spawn & Placement System** (hard dependency)
   - Spawn System yêu cầu Map layout để place 9 locations
   - Data flow: Map → Spawn location definitions

2. **Input System** (hard dependency)
   - Input System yêu cầu Map để xác định khi nào player "chạm" location
   - Data flow: Player input → Map collision check → location triggered

3. **Day System** (hard dependency)
   - Day System yêu cầu Map tính energy cost giữa locations
   - Data flow: Player select target → Map calculate cost → Day System check energy

4. **Quiz System** (hard dependency)
   - Quiz System trigger khi player reach location
   - Data flow: Map sends `location_reached` signal → Quiz System trigger question

5. **UI/HUD System** (hard dependency)
   - UI renders map, locations, owners, terrain, depletion status
   - Data flow: Map → UI real-time location state updates

6. **Resource Management** (hard dependency)
   - Resource Management tracks resources at locations
   - Data flow: When resource DEPLETED → Map updates location state → Resource Management removes

7. **Occupancy/Castle System** (hard dependency)
   - Occupancy tracks castle ownership
   - Data flow: When castle owner changes → Map updates castle state

**Summary Data Flow:**
```
Map System (spatial foundation)
├→ Spawn & Placement (initialize locations)
├→ Input System (detect location reach)
├→ Day System (calculate movement cost)
├→ Quiz System (trigger at location)
├→ UI/HUD System (render map)
├→ Resource Management (track depletion)
└→ Occupancy/Castle System (track ownership)
```

---

## 7. Tuning Knobs

**1. GRID_SIZE:**
- **Default**: 12x12
- **Range**: 10x10 - 16x16
  - Min 10x10: Map quá nhỏ, 12 players chật chội
  - Max 16x16: Map quá lớn, di chuyển quá lâu
- **Tác dụng**: Lớn hơn → game dài hơn, chiến lược di chuyển quan trọng hơn

**2. INITIAL_ENERGY_PER_DAY:**
- **Default**: 12 energy
- **Range**: 8-20 energy
  - Min 8: Player limited, forced to be strategic
  - Max 20: Player flexible, less pressure
- **Tác dụng**: Ít energy → forced efficiency, nhiều day → low score

**3. Terrain Cost (PLAIN/FOREST/MOUNTAIN/WATER):**
- **Default**: Plain = 1, Forest = 2, Mountain = 3, Water = 1.3
- **Range**: Flexible (but maintain order: Plain < Water < Forest < Mountain)
  - Plain: 0.5-2 energy
  - Water: 1.0-1.5 energy (30% penalty)
  - Forest: 1-3 energy
  - Mountain: 2-5 energy
- **Tác dụng**: Higher cost → location farther feels more expensive → strategic routing
- **Water placement**: Around Iron mines + Castle routes (obstacles, not blocking)

**4. Resource Reward Scaling:**
- **Default**: Mountain +40%, others 1.0x
- **Range**: +20% to +100%
- **Tác dụng**: Higher scaling → dangerous locations more rewarding

**5. Castle Gold Scaling:**
- **Default**: Mountain +30%, others 1.0x
- **Range**: +10% to +50%
- **Tác dụng**: Higher scaling → castle on mountain more valuable

**6. MIN_DISTANCE_BETWEEN_LOCATIONS:**
- **Default**: 3 tiles
- **Range**: 2-5 tiles
- **Tác dụng**: Larger distance → more spread out, longer routes

**7. Spawn Point Equidistance Ratio:**
- **Default**: Each spawn point ≤ 2x distance to nearest resource vs farthest
- **Range**: 1.5x - 3x
- **Tác dụng**: Tighter ratio → fairness, looser ratio → variety

**8. Knowledge Vault Key Distance Tiers:**
- **Default**: Gold Key (closest 5 tiles from vault), Stone (5-10 tiles), Wood (10+ tiles)
- **Range**: Adjustable based on map size
- **Tác dụng**: First-to-arrive advantage (closer key = faster capture)

**9. Knowledge Vault Quiz Difficulty:**
- **Default**: MAX difficulty (hardest question bank)
- **Range**: Cannot be lowered (always max to create challenge)
- **Tác dụng**: Creates meaningful race (hard quiz = strategic timing)

---

## 8. Acceptance Criteria

**Spatial & Layout (Không gian & Layout):**

1. **Grid initialization:**
   - ✅ Grid 12x12 được tạo đúng
   - ✅ 9 locations (6 resources + 3 castles) được place trên grid

2. **Symmetric distribution:**
   - ✅ 3 castles tạo thành tam giác cân ±5% tolerance
   - ✅ 6 resources phân bố symmetric quanh castles

3. **Equidistant spawn points:**
   - ✅ 4 spawn points (1 per team) cách đều các resources
   - ✅ Equidistance ratio ≤ 2.0x (nearest vs farthest)

4. **Minimum distance constraint:**
   - ✅ Không có 2 locations cách nhau < 3 tiles
   - ✅ Fairness check: no team spawn point bất lợi >10% vs others

**Distance & Energy Calculation:**

5. **Distance calculation accuracy:**
   - ✅ Manhattan distance công thức = |x1-x2| + |y1-y2|
   - ✅ Ví dụ: (0,0) → (3,2) = 5 tiles ✓

6. **Terrain cost per tile:**
   - ✅ Plain = 1 energy, Forest = 2, Mountain = 3
   - ✅ Path cost = sum of terrain costs trên shortest path

7. **Energy pool management:**
   - ✅ Player bắt đầu với 12 energy/day
   - ✅ Movement cost được subtract từ current_energy
   - ✅ current_energy < 0 → movement rejected
   - ✅ "end day" → reset to 12, day_counter +1

8. **Reward scaling:**
   - ✅ Mountain locations: resource +40%, castle gold +30%
   - ✅ Plains/Forest locations: 1.0x multiplier

**Location State Management:**

9. **Resource depletion:**
   - ✅ Resource location = AVAILABLE → player arrives + quiz → DEPLETED
   - ✅ DEPLETED location disappears from map
   - ✅ No respawn (non-renewable)

10. **Castle ownership transitions:**
    - ✅ Castle starts as NEUTRAL
    - ✅ NEUTRAL → TEAM_A (capture) when player answers quiz correctly
    - ✅ TEAM_A → TEAM_B (attacked) when ATK ≥ DEF

11. **Castle lock during combat:**
    - ✅ When player A starts capture/attack → castle = LOCKED_BY_TEAM_A
    - ✅ Player B cannot interfere, sees "locked" message
    - ✅ After combat ends → castle unlocked

**Multi-Player Scenarios:**

12. **Multiple players at resource:**
    - ✅ 2+ players trigger separate quizzes at same resource
    - ✅ Both can succeed independently
    - ✅ When resource depleted, all players get notification

13. **Resource depletion during movement:**
    - ✅ Player A moving to resource, Player B depletes it first
    - ✅ Player A still arrives, sees DEPLETED
    - ✅ Energy spent, no quiz, no reward

14. **Insufficient energy for movement:**
    - ✅ Player has 9 energy, target costs 10
    - ✅ Movement rejected (insufficient energy)
    - ✅ Player must choose "end day" to reset energy (not auto)
    - ✅ After reset, player can select target again with full energy pool

**Rendering & UI Integration:**

15. **Map rendering:**
    - ✅ Isometric view renders correctly
    - ✅ All 9 locations visible
    - ✅ Terrain types displayed (plain/forest/mountain)
    - ✅ Location owners shown (castle colors/badges)
    - ✅ DEPLETED resources grayed out or hidden

16. **Real-time updates:**
    - ✅ When resource depletes → map updates instantly
    - ✅ When castle owner changes → map updates instantly
    - ✅ Energy bar updates per frame

**Performance:**

17. **Spatial queries (fast):**
    - ✅ Location reach detection < 1ms
    - ✅ Distance calculation < 0.5ms
    - ✅ Pathfinding < 5ms

18. **Memory:**
    - ✅ Map data < 100KB (10 locations + grid metadata)
    - ✅ No memory leaks on state changes

**Castle Key Mechanic:**

19. **Key capture:**
    - ✅ Key location visible on map from start
    - ✅ When player reaches key → trigger quiz
    - ✅ Correct answer → Key captured by team
    - ✅ Key remains in team inventory (cannot drop/respawn)
    - ✅ Only 1 team holds key at any time

20. **Key + Castle capture:**
    - ✅ If team has key → can capture NEUTRAL castle with quiz (no ATK needed)
    - ✅ If team has no key → must use ATK ≥ DEF to capture
    - ✅ Key gives strategic advantage (cheaper castle capture)

21. **Resource + Terrain mapping:**
    - ✅ Forest locations spawn Wood resources
    - ✅ Mountain locations spawn Stone resources
    - ✅ Plains+Water locations spawn Iron resources
    - ✅ Water terrain cost = 1.3x plain
    - ✅ Mountain rewards +40%, Water surrounds +30%

22. **Water strategic placement:**
    - ✅ Water tiles placed around Iron mines
    - ✅ Water tiles placed around castle routes
    - ✅ Water visible on perfect information map

**Knowledge Vault Mechanic:**

23. **Knowledge Vault location & keys:**
    - ✅ 1 Knowledge Vault location on map
    - ✅ 3 keys (Gold, Stone, Wood) tương ứng 3 castles
    - ✅ Vault visible on map (perfect information)
    - ✅ Keys positioned by distance: Gold (closest) → Stone (middle) → Wood (farthest)

24. **Knowledge Vault quiz difficulty:**
    - ✅ All 3 keys require MAX difficulty questions
    - ✅ Questions are unique per key
    - ✅ Quiz triggers when player reaches vault

25. **Key capture - First come, first served:**
    - ✅ Player reaches vault, answers correctly → captures closest available key
    - ✅ First player gets Gold (closest), second gets Stone, third gets Wood
    - ✅ Order determined by input/arrival sequence
    - ✅ Once key captured → team holds it (cannot be recaptured)

26. **Key depletion:**
    - ✅ When all 3 keys captured → vault shows "DEPLETED"
    - ✅ New players reaching vault see no keys, no quiz, no reward
    - ✅ Energy still consumed (wasted journey)

27. **Key + Castle capture integration:**
    - ✅ Team holding Gold Key → can capture Gold Castle without ATK
    - ✅ Key requirement: Gold Key → Gold Castle, Stone Key → Stone Castle, Wood Key → Wood Castle
    - ✅ Team can capture castle with key OR with ATK (choice)
    - ✅ Key remains with team if castle captured/lost

---

## 9. Open Questions

**1. Map Layout Modes (Fixed vs Variable vs Dynamic):**
- ✅ **ĐÃ GIẢI QUYẾT**:
  - **Fixed mode**: Layout cố định (MVP)
  - **Variable mode**: Layout khác giữa 3 hiệp:
    - Hiệp 1: Mountain terrain (khó)
    - Hiệp 2: Water/Coastal terrain (trung bình)
    - Hiệp 3: Mixed terrain (xen kẽ)
  - **Dynamic mode**: Terrain + obstacles thay đổi trong match (advanced feature)
  - Trigger: Time-based (theo hiệp) hoặc event-based (có thể add obstacles sau N resources mined)
- Owner: Game Designer

**2. Map Generation: Deterministic vs Random?**
- ✅ **ĐÃ GIẢI QUYẾT**: **Random generation** (không deterministic seed)
  - Generate layout random
  - Validate symmetric distribution (castles = tam giác cân, resources = balanced)
  - Accept if valid, retry if not
- Owner: Technical Director

**3. Terrain Variety & Resource Mapping:**
- ✅ **ĐÃ GIẢI QUYẾT**:
  - **Plain**: 1 energy/tile (no resource)
  - **Forest**: 2 energy/tile → **Wood resource** (20 units base, 1.0x bonus)
  - **Mountain**: 3 energy/tile → **Stone resource** (15 units base, +40% bonus = 21 final)
  - **Water**: 1.3 energy/tile (30% penalty, strategic obstacle)
    - Placed around **Iron mines** (surrounded by water)
    - Placed around **Castle routes** (make paths harder)
    - **Iron resource**: 15 units base (+30% bonus for water difficulty = 19.5 final)
  - Thematic: Balanced Slope Design — Difficulty ↑ → Reward → (no dominant strategy)
- Owner: Game Designer

**4. Pathfinding Algorithm:**
- ✅ **ĐÃ GIẢI QUYẾT**: **Dijkstra's shortest path algorithm**
  - Tính minimum energy cost route (không chỉ distance)
  - Để optimize: có thể implement A\* nếu cần performance
- Owner: Gameplay Programmer

**5. Castle Defense Mechanics (Locked State Timing):**
- ✅ **ĐÃ GIẢI QUYẾT**:
  - Castle locks khi player A tấn công/capture
  - **Lock duration**: Cho đến khi quiz/combat kết thúc
  - Sau khi combat done → castle unlock ngay lập tức
- Owner: Game Designer

**6. "Day" Scoring Precision (Dynamic - No Max Days):**
- ✅ **ĐÃ GIẢI QUYẾT**:
  - **Formula**: `day_bonus = team_A_days - team_B_days` (chênh lệch, rounded)
  - NO max days limit → dynamic scoring
  - Team sử dụng ít days → được bonus cao hơn teams sử dụng nhiều days
  - Ví dụ: Team A (3 days) vs Team B (5 days) → Team A được +2 bonus points
  - Used in final ranking calculation (combined with gold/resources scores)
- Owner: Systems Designer

**7. Knowledge Vault (Kho Tri Thức) Mechanic:**
- ✅ **ĐÃ GIẢI QUYẾT**:
  - **1 Knowledge Vault location** với **3 chìa khóa** (Gold, Stone, Wood)
  - Mỗi player lấy được **1 chìa khóa duy nhất** mỗi lần
  - **First-to-submit-correct (Speed-based)**: Ai submit đáp án đúng nhanh nhất → Gold Key
    - Quiz System gửi timestamp submit
    - Map System sort by timestamp ASC
    - Player 1st correct → Gold, 2nd correct → Stone, 3rd correct → Wood
  - **Max difficulty quiz**: Tất cả 3 keys yêu cầu câu hỏi khó nhất
  - Key tương ứng castle: Gold Key → Gold Castle, etc.
  - **Strategic race**: Teams cần decision ai chạy tới vault để secure keys (speed test)
  - Key holder giữ key forever (không drop, không transfer nếu castle lost)
- Owner: Game Designer, Systems Designer

**8. Player-to-Player Combat Scope:**
- ✅ **ĐÃ GIẢI QUYẾT**:
  - **Players không tấn công nhau trực tiếp** (không PvP battles)
  - Chỉ **tấn công castles** (castle capture/defense)
  - Nếu 2 players ở cùng location (resource hoặc castle):
    - Mỗi người trigger quiz riêng (song song)
    - Cả 2 có thể succeed hoặc fail độc lập
    - Không có conflict mechanics (ai không can thiệp ai)
- Owner: Game Designer

**9. Resource Reward Balance (Difficulty = Reward):**
- ✅ **ĐÃ GIẢI QUYẾT**:
  - **Balanced Slope Design**: Difficulty ↑ → Reward →
  - Wood (Easy): 20 units base (1.0x multiplier) = **20 units final**
  - Stone (Medium): 15 units base (1.4x multiplier) = **21 units final**
  - Iron (Hard): 15 units base (1.3x multiplier) = **19.5 units final**
  - Rationale: No single "best" location
    - Wood: quick & safe profit
    - Stone: balanced risk/reward
    - Iron: difficult route but decent reward (worth it)
  - Result: Team chooses based on risk tolerance, all paths viable
- Owner: Economy Designer, Game Designer
