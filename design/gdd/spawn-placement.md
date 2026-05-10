# Spawn & Placement System

> **Status**: In Design
> **Author**: Claude + User
> **Last Updated**: 2026-04-01
> **Implements Pillar**: Strategic Depth, Accessible Complexity

---

## 1. Overview

**Spawn & Placement System** là initialization engine cho StrategyQuest, chịu trách nhiệm:

1. **Procedural map generation** — Mỗi lúc match start, tạo layout mới trên 12×12 isometric grid với 10 fixed locations (6 resource nodes + 3 castles + 1 Knowledge Vault)
2. **Deterministic placement with constraints** — Đặt locations sao cho: (a) symmetric castle triangle, (b) balanced resource distribution (2 Wood/Forest, 2 Stone/Mountain, 2 Iron/Water), (c) spawn points equidistant từ resources, (d) minimum 3-tile distance between all locations
3. **Terrain assignment** — Assign terrain types (plain/forest/mountain/water) matching resource locations: Forest ↔ Wood, Mountain ↔ Stone, Water ↔ Iron
4. **Spawn point initialization** — Place 3 spawn points (1 per team) công bằng, cách đều từ tài nguyên và lâu đài

Sau khi layout được tạo, **Map System** tiếp quản quản lý trạng thái động (ownership, depletion, terrain changes). Spawn & Placement là **one-time initialization**, không can thiệp sau match start. Nếu không có nó, game không có chỗ để đặt resources, castles, hay tính toán movement.

---

## 2. Player Fantasy

Người chơi cảm thấy **"Tôi là một tướng chiến lược phải adapt với bản đồ mới, và lên kế hoạch route tối ưu."**

Mỗi lúc match start, layout ngẫu nhiên được tạo, và player phải:

1. **Strategic Route Planning** — "Tôi phải lên kế hoạch route tối ưu để kiếm tài nguyên, bảo vệ lâu đài, và cạnh tranh với đối thủ." Vị trí của mỗi resource, castle, và spawn point quyết định chiến lược của team. Không có "route tốt nhất" duy nhất — nó phụ thuộc vào tình hình match.

2. **Risk vs Reward Tension** — "Tôi sẽ冒險 để lấy tài nguyên tốt hơn." Resources ở xa (mountain/water) khó tiếp cận (tốn energy) nhưng reward cao hơn. Resources gần (forest/plain) dễ lấy nhưng ít value. Player phải **quyết định**: tối ưu energy hay tối ưu profit?

3. **Fair but Competitive** — "Tất cả team đều có cơ hội ngang nhau, nhưng tôi phải chơi thông minh để chiến thắng." Spawn points equidistant (công bằng), nhưng chiến lược khác nhau sẽ dẫn đến kết quả khác. Layout không ưu tiên team nào → nó là **skill test**, không phải **luck test**.

4. **Adaptability** — "Tôi phải adapt với map mới mỗi trận." Random layout mỗi match → player không thể "memorize optimal path", mà phải **assess situation nhanh** và điều chỉnh strategy on-the-fly. Cảm giác **flexibility + quick thinking** được reward.

→ **Kết quả**: Player thấy Spawn & Placement không phải random chaos, mà **fair puzzle** nơi strategic thinking, risk assessment, và quick adaptation quyết định thắng thua.

---

## 3. Detailed Design

### Core Rules

**Rule 1: Grid & Location Count**
- **Grid size**: 12×12 isometric grid
- **Total locations**: 10 fixed locations
  - 6 resource nodes (2 Wood/Forest, 2 Stone/Mountain, 2 Iron/Water)
  - 3 castles (Gold Castle, Stone Castle, Wood Castle)
  - 1 Knowledge Vault (central)
- Locations được place một lần lúc match start, sau đó cố định (không di chuyển)

**Rule 2: Castle Placement (Symmetric Triangle)**
- Đặt 3 castles sao cho tạo thành **equilateral triangle** (tam giác cân ±5% tolerance)
- Center of triangle ≈ center of grid (6,6) để tránh bias
- Castle distance: Mỗi cặp castles cách nhau ~6-8 tiles
- Ví dụ: Gold Castle (3,3), Stone Castle (9,3), Wood Castle (6,9)

**Rule 3: Resource Placement (Balanced Distribution)**
- **6 resource nodes**, phân bố symmetric quanh castles:
  - 2 Wood resources (Forest terrain, dễ, gần spawn points)
  - 2 Stone resources (Mountain terrain, trung bình, medium distance)
  - 2 Iron resources (Water/Plains terrain, khó, xa nhất)
- **Constraint**: Mỗi cặp resources loại giống nhau cách nhau ≥ 4 tiles (tránh cluster)
- **Minimum distance**: Tất cả locations (resources + castles) cách nhau ≥ 3 tiles

**Rule 4: Knowledge Vault Placement (Central)**
- Đặt vault ở **center of grid** (6,6) hoặc gần center (±1 tile)
- **Equidistant access**: Mỗi spawn point cách vault ≈ 7-9 tiles (same distance)
- Vault **visible trên perfect information map** từ match start

**Rule 5: Spawn Point Placement & Dice-Based Selection**

*Procedure:*
1. Định sẵn **3 potential spawn regions** trên grid, mỗi region gần khác castles/resources:
   - Region A: Gần Wood + Stone (ưu thế)
   - Region B: Gần Stone + Iron (trung bình)
   - Region C: Gần Iron + Wood (trung bình)

2. **Dice roll at match start**:
   - Mỗi team roll 1 dice (1-6)
   - Team roll cao nhất → **chọn Region A trước** (best resources nearby)
   - Team roll thứ 2 → chọn từ Region B/C
   - Team roll thứ 3 → chọn Region còn lại

3. **Spawn point placement**: Mỗi spawn region chứa 1 spawn tile:
   - Region A spawn point: (2, 4)
   - Region B spawn point: (10, 4)
   - Region C spawn point: (6, 10)
   - (Tổng quát: 3 spawn points tạo tam giác quanh grid, equidistant từ vault)

4. **Fairness guarantee**:
   - Equidistance ratio (nearest vs farthest resource) = ≤ 2.0x cho mỗi spawn
   - Ví dụ: Spawn A cách Wood 2 tiles, cách Iron 4 tiles (ratio = 2.0x) ✓

**Rule 6: Terrain Assignment**
- **Forest terrain** → Wood resources (low energy cost, easy access)
- **Mountain terrain** → Stone resources (high energy cost, medium reward)
- **Water + Plains** → Iron resources (high energy cost + water penalty, hard access)
- **Remaining tiles** → Plain terrain (1 energy cost, neutral)
- **Water placement**: Scattered around Iron mines + castle routes (obstacles, strategic routing)

### States and Transitions

**Spawn & Placement Initialization States:**

| State | Mô tả | Chuyển tiếp tới |
|-------|-------|-----------------|
| **IDLE** | System chờ match start signal | GENERATING (khi match start) |
| **GENERATING** | Đang roll dice, tính toán spawn points, place locations theo algorithms | VALIDATING (khi generation complete) |
| **VALIDATING** | Kiểm tra tất cả constraints: min distance ≥ 3, equidistance ratio ≤ 2.0x, castle triangle ±5%, no overlap | COMPLETED (if valid) hoặc GENERATING (if invalid, retry) |
| **COMPLETED** | Layout valid, gửi location data tới Map System | IDLE (ready for next match) |

**Retry mechanism:**
- Nếu validation fail (e.g., 2 locations quá gần): Quay lại GENERATING, retry placement algorithm
- Max retries: 10 (nếu vẫn fail, log error + use fallback layout)

**Data handoff to Map System:**
- Khi COMPLETED → Spawn & Placement gửi:
  - Location list: `[{id, type, x, y, terrain, owner}]`
  - Spawn points: `[{team_id, x, y}]`
  - Grid metadata: `{grid_size, terrain_map}`
- Map System loads data → Game ready

### Interactions with Other Systems

**↔️ Match State Machine (upstream):**
- **Input**: Match State Machine signals `match_start()` → trigger Spawn & Placement
- **Output**: Spawn & Placement completes, returns ready signal
- **Ownership**: Match State Machine orchestrates; Spawn & Placement executes
- **Contract**: Spawn & Placement must complete within 2 seconds (performance requirement)

**↔️ Map System (downstream):**
- **Input**: Spawn & Placement requests Map System to load layout data
- **Output**: Spawn & Placement sends:
  - Location list: `{id, type, x, y, terrain, owner, state}`
    - Example: `{id: "wood_1", type: "resource", x: 2, y: 4, terrain: "forest", owner: null, state: "AVAILABLE"}`
  - Castle list: `{id, x, y, terrain, owner, defense_level}`
  - Vault location: `{id, x, y, terrain, keys: [Gold, Stone, Wood]}`
  - Spawn points: `{team_id, x, y}`
  - Terrain map: 2D array of terrain types
- **Ownership**: Spawn & Placement owns generation; Map System owns management after handoff
- **Contract**: Data must be validated before sending to Map System

**↔️ Quiz System (indirect):**
- **Indirect dependency**: Quiz System receives location info from Map System
- **Impact**: Spawn & Placement placement affects quiz difficulty assignment:
  - Wood resource (Easy) → Quiz System loads Easy questions
  - Stone resource (Medium) → Medium questions
  - Iron resource (Hard) → Hard questions
  - Castles (Medium) → Medium questions
  - Vault (Max) → Max difficulty questions
- **Ownership**: Spawn & Placement defines location types; Quiz System uses types

**↔️ Resource Management System (indirect):**
- **Indirect dependency**: Resource locations determine which resources are available
- **Impact**: Spawn & Placement placement of resources affects economy:
  - Resource proximity (easy/hard access) affects spawn rate (energy cost)
  - Resource distribution affects strategic choices
- **Ownership**: Spawn & Placement defines locations; Resource Management uses them

**↔️ UI/HUD System:**
- **Input**: UI requests location/terrain data for rendering map
- **Output**: Spawn & Placement provides via Map System (location positions, terrain types, ownership)
- **Ownership**: Spawn & Placement defines spatial data; UI renders it

---

## 4. Formulas

**Formula 1: Castle Placement (Equilateral Triangle)**
```
Center: (cx, cy) = (6, 6)  [center of 12x12 grid]
Radius: r ≈ 3 tiles (distance từ center tới mỗi castle vertex)

Gold Castle:    (cx + r, cy)           = (9, 6)
Stone Castle:   (cx - r, cy)           = (3, 6)
Wood Castle:    (cx, cy + r)           = (6, 9)

Distance between castles:
  dist(Gold, Stone) = sqrt((9-3)² + (6-6)²) = 6 tiles
  dist(Gold, Wood)  = sqrt((9-6)² + (6-9)²) = √18 ≈ 4.24 tiles
  dist(Stone, Wood) = sqrt((3-6)² + (6-9)²) = √18 ≈ 4.24 tiles

Tolerance: ±5% (tất cả distances trong range 6±0.3 tiles)
```

**Formula 2: Resource Placement (Distance Constraints)**
```
For each resource type (Wood, Stone, Iron):
  Constraint 1: Min distance từ castles ≥ 2 tiles
  Constraint 2: Min distance từ other resources (same type) ≥ 4 tiles
  Constraint 3: Min distance từ other resources (diff type) ≥ 3 tiles
  
Example placement:
  Wood_1: (2, 4)    [near castle Stone (3,6)]
  Wood_2: (10, 4)   [near castle Gold (9,6)]
  Stone_1: (2, 9)   [corner, medium distance from castles]
  Stone_2: (10, 8)  [opposite corner]
  Iron_1: (1, 1)    [far corner, water terrain]
  Iron_2: (11, 11)  [far corner, water terrain]
  
Validation: dist(Wood_1, Wood_2) = sqrt(64 + 0) = 8 ✓ (≥ 4)
```

**Formula 3: Spawn Point Placement (3 Regions)**
```
3 Potential Regions (fixed):
  Region A: (2, 4)     [Northwest]
  Region B: (10, 4)    [Northeast]
  Region C: (6, 10)    [South]

Distance to resources (for balance):
  Region A: nearest = Wood (2 tiles), farthest = Iron (5 tiles)  [ratio = 2.5x]
  Region B: nearest = Wood (2 tiles), farthest = Iron (5 tiles)  [ratio = 2.5x]
  Region C: nearest = Stone (2 tiles), farthest = Wood (5 tiles) [ratio = 2.5x]

Equidistance to Vault (central at 6,6):
  dist(Region A to Vault) = sqrt((2-6)² + (4-6)²) = sqrt(20) ≈ 4.47 tiles
  dist(Region B to Vault) = sqrt((10-6)² + (4-6)²) = sqrt(20) ≈ 4.47 tiles
  dist(Region C to Vault) = sqrt((6-6)² + (10-6)²) = 4 tiles
  All ≈ 4-4.47 tiles (approximately equal)
```

**Formula 4: Dice Roll & Spawn Selection**
```
1. Each team rolls 1d6 (dice 1-6)
   Example: Team A rolls 4, Team B rolls 2, Team C rolls 5

2. Sort by roll (descending):
   Team C (5) → choose Region A first
   Team A (4) → choose Region B or C
   Team B (2) → choose remaining Region

3. Final spawn points:
   Team C: (2, 4)   [Region A - best resources]
   Team A: (10, 4)  [Region B - medium]
   Team B: (6, 10)  [Region C - medium]
```

**Formula 5: Equidistance Ratio (Fairness Validation)**
```
equidistance_ratio = (farthest_resource_distance) / (nearest_resource_distance)

Example for Region A spawn (2, 4):
  dist to Wood_1 (2, 4) = 0 tiles (same location, nearest)
  dist to Iron_1 (1, 1) = sqrt((2-1)² + (4-1)²) = sqrt(10) ≈ 3.16 tiles (farthest)
  ratio = 3.16 / 0 = INFINITE (problem!)
  
Fix: Spawn point should be 1 tile away from resources (adjacent):
  dist to Wood_1 = 1 tile (nearest)
  dist to Iron_1 = 4 tiles (farthest)
  ratio = 4 / 1 = 4.0x (needs to be ≤ 2.0x)

Resolution: Adjust resource placement to ensure ratio ≤ 2.0x for all spawns
  Constraint: For each spawn point, nearest resource = 2 tiles, farthest = 4 tiles
```

**Formula 6: Minimum Distance Validation**
```
For all pairs of locations (i, j):
  distance(i, j) = |xi - xj| + |yi - yj|  [Manhattan distance]
  
Constraint: distance(i, j) ≥ 3 tiles (minimum)

Example:
  dist(Gold_Castle (9,6), Wood_1 (2,4)) = |9-2| + |6-4| = 9 tiles ✓ (≥ 3)
  dist(Wood_1 (2,4), Wood_2 (10,4)) = |2-10| + |4-4| = 8 tiles ✓ (≥ 3)
```

**Formula 7: Terrain Assignment (Rule-based)**
```
For each location, assign terrain based on type:

if location.type == "Wood_resource":
  terrain = "forest"
  
if location.type == "Stone_resource":
  terrain = "mountain"
  
if location.type == "Iron_resource":
  terrain = "water" or "plains"  [water-surrounded]
  
if location.type == "castle":
  terrain = "plains" (neutral)
  
if location.type == "vault":
  terrain = "plains" (central, neutral)
  
Remaining tiles:
  terrain = "plains" (default, 1 energy cost)
  + scattered "water" around Iron mines (1.3x energy cost, obstacles)
```

---

## 5. Edge Cases

**Edge Case 1: Dice Roll Tie**
- **Situation**: 2+ teams roll cùng số (e.g., Team A & Team C roll 5)
- **Resolution**: 
  - Sub-tiebreaker: Roll lại cho teams có tie
  - Hoặc: Deterministic order (Team A → B → C) nếu roll bằng
- **Implementation**: If tie detected, sort by team_id (alphabetical) as secondary

**Edge Case 2: Validation Fails (Locations Too Close)**
- **Situation**: Generated layout violates min distance constraint (2 locations < 3 tiles)
- **Resolution**: 
  - Retry generation (up to 10 times)
  - If still fail after 10 retries: Use **fallback deterministic layout** (hardcoded safe layout)
  - Log warning: `"Layout generation failed after 10 retries, using fallback"`
- **Fallback layout**: Pre-defined safe coordinates that always pass validation

**Edge Case 3: Equidistance Ratio > 2.0x**
- **Situation**: After resource placement, equidistance ratio for some spawn point > 2.0x
- **Resolution**: Retry resource placement algorithm
  - Adjust resource positions to bring ratio within 2.0x
  - If impossible: Accept ratio ≤ 2.5x (looser constraint for MVP)

**Edge Case 4: Grid Too Small**
- **Situation**: 12×12 grid too small to fit 10 locations with min distance 3
- **Resolution**: 
  - For MVP: Not applicable (12×12 is sufficient for 10 locations)
  - For future: Increase GRID_SIZE tuning knob
- **Check**: Validate grid size ≥ 10×10 at initialization

**Edge Case 5: Vault Placement Conflict**
- **Situation**: Vault center (6,6) collides with another location
- **Resolution**: Shift vault to nearest valid position:
  - Try (6,6) → (6,5) → (5,6) → (5,5) (search in expanding box)
  - Maintain equidistance property (roughly equal distance from all spawns)

**Edge Case 6: Team Count Mismatch**
- **Situation**: System expects 3 teams but Match State Machine provides 4
- **Resolution**: 
  - Log error: `"Expected 3 teams, got 4"`
  - Only assign first 3 teams to spawn points
  - 4th team: rejected or queued for next match

**Edge Case 7: Terrain Assignment Overlap**
- **Situation**: Iron resource placement requires water terrain, but that tile is already assigned
- **Resolution**: 
  - Find nearest unassigned water tile within 2 tiles of Iron location
  - If no water available: Assign plains (1x energy cost instead of 1.3x)
  - Iron on plains counts as "accessible" but less risky

**Edge Case 8: Performance Timeout**
- **Situation**: Generation algorithm takes > 2 seconds (performance budget exceeded)
- **Resolution**: 
  - If generation incomplete after 2s: Abort, use fallback layout
  - Log warning: `"Layout generation timed out, using fallback"`
  - Fallback ensures game doesn't hang

**Edge Case 9: Spawn Point Too Close to Resource**
- **Situation**: After placement, spawn point (2,4) is exactly same as Wood location (2,4)
- **Resolution**: 
  - Shift spawn point 1 tile away: (2,5) or (3,4)
  - Recalculate equidistance to ensure fairness
  - If can't find valid shift: Use fallback layout

**Edge Case 10: Castle Triangle Invalid (Not Equilateral)**
- **Situation**: Calculated castle distances not ±5% of ideal (6 tiles each)
- **Resolution**: 
  - Retry castle placement with slightly different radius r
  - Try r = 2.5, 3.0, 3.5 (bounded search)
  - If none work: Use fallback positions (hardcoded equilateral)

---

## 6. Dependencies

**Upstream Dependencies (Spawn & Placement phụ thuộc vào):**

1. **Match State Machine** (hard dependency)
   - Spawn & Placement waits for `match_start()` signal from Match State Machine
   - Must complete initialization before Match State Machine transitions to PLAYING
   - Data flow: Match State Machine → Spawn & Placement

**Downstream Dependencies (Hệ thống phụ thuộc vào Spawn & Placement):**

1. **Map System** (hard dependency)
   - Map System loads location layout từ Spawn & Placement
   - Map System quản lý spatial state (ownership, depletion) dựa trên layout initial của Spawn & Placement
   - Data flow: Spawn & Placement → Map System (location list, spawn points, terrain map)
   - Contract: Spawn & Placement must provide valid, validated layout data

2. **Quiz System** (indirect dependency)
   - Quiz System receives location types from Map System (which gets from Spawn & Placement)
   - Quiz difficulty assignments depend on resource/castle types placed by Spawn & Placement
   - Data flow: Spawn & Placement → Map System → Quiz System
   - Example: If Spawn & Placement places Iron resource, Map System tells Quiz System → load Hard questions

3. **Resource Management System** (indirect dependency)
   - Resource Management availability depends on Spawn & Placement placement
   - Resource proximity affects energy costs (game economy)
   - Data flow: Spawn & Placement → Map System → Resource Management
   - Example: If Spawn & Placement places resources far from spawn, team must spend more energy

4. **UI/HUD System** (indirect dependency)
   - UI renders map layout provided by Spawn & Placement (via Map System)
   - Location positions, terrain types, ownership icons all depend on Spawn & Placement data
   - Data flow: Spawn & Placement → Map System → UI/HUD System

**Dependency Graph:**
```
Match State Machine
    ↓ (match_start signal)
Spawn & Placement
    ↓ (location data)
Map System
    ├→ Quiz System
    ├→ Resource Management
    ├→ Occupancy/Castle System
    └→ UI/HUD System
```

**Data Contracts:**
- Spawn & Placement → Map System: Must validate all constraints before sending
- Map System ← Spawn & Placement: Receive complete, consistent location dataset
- No circular dependencies: Spawn & Placement is pure initialization (read-only from other systems, write-only output)

---

## 7. Tuning Knobs

**Tuning Knob 1: GRID_SIZE**
- **Default**: 12×12
- **Safe range**: 10×10 to 16×16
  - Min 10×10: Minimal space for 10 locations
  - Max 16×16: Map becomes too large, movement too slow
- **Effect**: Larger grid → more space → easier placement → lower retry chance
- **Tác dụng**: Lớn hơn = game dài hơn, chiến lược di chuyển quan trọng hơn

**Tuning Knob 2: MIN_DISTANCE_BETWEEN_LOCATIONS**
- **Default**: 3 tiles
- **Safe range**: 2 to 5 tiles
  - Min 2: Locations very close, high density
  - Max 5: Locations very spread out, sparse
- **Effect**: Larger distance → less crowded → easier to navigate but longer routes
- **Balance**: 3 tiles = balanced spacing (medium density + medium routes)

**Tuning Knob 3: CASTLE_TRIANGLE_RADIUS**
- **Default**: 3 tiles (castle distance ≈ 6 tiles apart)
- **Safe range**: 2.5 to 3.5 tiles
  - Min 2.5: Castles closer together (clustering)
  - Max 3.5: Castles farther apart (spread)
- **Effect**: Affects castle accessibility and defense strategy
- **Balance**: 3 = symmetric, fair access from all spawns

**Tuning Knob 4: EQUIDISTANCE_RATIO_MAX**
- **Default**: 2.0x
- **Safe range**: 1.5x to 3.0x
  - Min 1.5x: Very tight fairness (hard to achieve)
  - Max 3.0x: Loose fairness (some teams favored)
- **Effect**: Stricter ratio = fairer but harder to generate; looser ratio = easier but less fair
- **MVP**: 2.0x (default), fallback to 2.5x if can't achieve

**Tuning Knob 5: RESOURCE_COUNT**
- **Default**: 6 total (2 Wood, 2 Stone, 2 Iron)
- **Safe range**: 4 to 9 total resources
  - Min 4: Tight resource economy (competition)
  - Max 9: Abundant resources (less pressure)
- **Effect**: More resources → easier to find nearby; fewer resources → must travel farther
- **Balance**: 6 = matches 3 teams (2 resources per team region)

**Tuning Knob 6: SPAWN_POINT_COUNT**
- **Default**: 3 (1 per team)
- **Safe range**: 2 to 4 spawn points
  - Min 2: Unlikely (game designed for 3 teams)
  - Max 4: Full 4-team mode
- **Effect**: Affects team count and fairness distribution
- **MVP**: Fixed at 3 (3 teams)

**Tuning Knob 7: VAULT_CENTER_TOLERANCE**
- **Default**: ±1 tile (vault at 6,6 ± 1 tile offset)
- **Safe range**: 0 to 2 tiles offset
  - Min 0: Vault must be exactly at (6,6)
  - Max 2: Vault can be up to 2 tiles away from center
- **Effect**: Affects vault accessibility and central positioning
- **Balance**: ±1 = flexible but still central

**Tuning Knob 8: GENERATION_RETRY_LIMIT**
- **Default**: 10 retries
- **Safe range**: 5 to 50 retries
  - Min 5: Fail fast, use fallback sooner
  - Max 50: Try harder, better quality layouts (slower)
- **Effect**: More retries → higher quality layouts but slower initialization
- **Performance**: For MVP, 10 retries = balance speed + quality

**Tuning Knob 9: GENERATION_TIMEOUT_SECONDS**
- **Default**: 2 seconds
- **Safe range**: 1 to 5 seconds
  - Min 1: Fail fast, always fallback sooner (lower risk)
  - Max 5: Allow more time (better quality but slower)
- **Effect**: Affects initialization speed and player perception
- **Performance**: 2 seconds = imperceptible delay + good quality

**Tuning Knob 10: RESOURCE_PROXIMITY_RATIO_SPAWN_A**
- **Default**: Wood (2 tiles nearest), Iron (5 tiles farthest) = 2.5x ratio
- **Safe range**: Adjustable per spawn point
- **Effect**: Team with good spawn gets easier resources; other teams must travel
- **Balance**: 2.5x = reasonable tradeoff (not too unfair, maintains tension)

---

## 8. Acceptance Criteria

**Layout Generation & Placement:**

1. ✅ **Grid initialization**
   - System creates 12×12 isometric grid at match start
   - Verify: Grid data structure initialized with correct dimensions

2. ✅ **Location count**
   - Exactly 10 locations placed: 6 resources + 3 castles + 1 vault
   - Verify: `location_list.length == 10`

3. ✅ **Resource distribution**
   - 2 Wood resources (Forest terrain) placed on grid
   - 2 Stone resources (Mountain terrain) placed on grid
   - 2 Iron resources (Water/Plains terrain) placed on grid
   - Verify: Count by type matches expected distribution

4. ✅ **Castle placement (Equilateral Triangle)**
   - 3 castles form equilateral triangle ±5% tolerance
   - Distance between any 2 castles: 6 tiles ± 0.3 tiles
   - Verify: `distance(castle1, castle2) between 5.7 and 6.3 for all pairs`

5. ✅ **Knowledge Vault placement**
   - Vault located at (6,6) ± 1 tile
   - Vault is equidistant from all spawn points
   - Verify: `distance(vault, spawn1) ≈ distance(vault, spawn2) ≈ distance(vault, spawn3)`

6. ✅ **Spawn point count & placement**
   - Exactly 3 spawn points placed (1 per team)
   - Each spawn point is 1 tile away from at least 1 resource
   - Verify: `spawn_point_list.length == 3` and distance checks

**Constraint Validation:**

7. ✅ **Minimum distance constraint**
   - All pairs of locations (i, j) are ≥ 3 tiles apart
   - Verify: For all location pairs: `distance(i, j) >= 3`

8. ✅ **Equidistance ratio constraint**
   - For each spawn point: ratio (farthest / nearest resource) ≤ 2.0x
   - Verify: For all spawns: `equidistance_ratio <= 2.0`

9. ✅ **No location overlap**
   - No 2 locations at same coordinates (x, y)
   - Verify: `unique_locations.length == 10`

10. ✅ **Terrain assignment correctness**
    - Wood resources on Forest terrain only
    - Stone resources on Mountain terrain only
    - Iron resources on Water/Plains terrain only
    - Castles & Vault on Plains terrain
    - Verify: For each location: `location.terrain matches location.type`

**Fairness & Balance:**

11. ✅ **Spawn region fairness (Region A)**
    - Region A spawn point has Wood nearby (easy access)
    - Region A has Iron far (requires effort)
    - Resource proximity ratio ≤ 2.5x
    - Verify: Nearest/farthest resource distance ratio

12. ✅ **Spawn region fairness (Region B)**
    - Region B spawn point balanced resource access
    - Verify: Equidistance ratio ≤ 2.5x

13. ✅ **Spawn region fairness (Region C)**
    - Region C spawn point balanced resource access
    - Verify: Equidistance ratio ≤ 2.5x

14. ✅ **Dice roll integration**
    - After 3 teams roll dice, highest roll team gets Region A
    - 2nd highest gets Region B or C
    - Lowest gets remaining Region
    - Verify: Spawn assignments match dice roll order

**Data Handoff:**

15. ✅ **Map System receives complete data**
    - Spawn & Placement sends location list with all required fields: {id, type, x, y, terrain, owner, state}
    - Verify: Map System receives all 10 locations with valid data

16. ✅ **Spawn points sent to Map System**
    - Map System receives 3 spawn points with team assignments
    - Verify: Spawn point data includes team_id, x, y coordinates

17. ✅ **Terrain map sent to Map System**
    - Map System receives 2D terrain array (12×12) with all terrain types assigned
    - Verify: No unassigned tiles (all tiles have terrain type)

18. ✅ **No missing location data**
    - Every location has: id, type, position (x,y), terrain, initial_owner, initial_state
    - Verify: No null/missing fields in location objects

**Performance:**

19. ✅ **Generation completes within timeout**
    - Layout generation completes in ≤ 2 seconds
    - Verify: Measure generation_time < 2.0 seconds

20. ✅ **Initialization doesn't block game**
    - Player sees "Generating map..." or loading bar during 2s window
    - Match State Machine can transition to PLAYING after generation completes
    - Verify: No frame drops, responsive UI during generation

**Edge Cases & Robustness:**

21. ✅ **Fallback layout used on failure**
    - If generation fails after 10 retries, fallback layout is used
    - Game doesn't hang or error
    - Verify: System logs "Using fallback layout" and continues

22. ✅ **Dice roll ties handled**
    - If 2+ teams roll same dice value, tiebreaker applied (alphabetical team_id)
    - Spawn points assigned correctly despite tie
    - Verify: No crash, deterministic tiebreaker result

23. ✅ **Team count validation**
    - System rejects if team_count != 3
    - Log error and use fallback or reject match
    - Verify: Error handling works for invalid team counts

24. ✅ **Multiple matches use different layouts**
    - Run 2 matches in sequence, verify layouts are different
    - (or same layout if fallback used repeatedly, but at least valid)
    - Verify: `layout_match1 != layout_match2` (randomness tested)

**Integration & Consistency:**

25. ✅ **Resource types match Quiz System expectations**
    - Wood location → Quiz System loads Easy questions
    - Stone location → Quiz System loads Medium questions
    - Iron location → Quiz System loads Hard questions
    - Castle location → Quiz System loads Medium questions
    - Vault location → Quiz System loads Max difficulty questions
    - Verify: Quiz System can query difficulty by location type

---

## 9. Open Questions

**1. Procedural Generation Algorithm Details**
- **Question**: Nên dùng thuật toán gì để place locations (random placement + validation, constraint satisfaction, evolutionary algorithm, vv)?
- **Current assumption**: Random placement + retry validation (simple, but may be slow)
- **Future**: Optimize with smarter algorithms (backtracking search, genetic algorithm) nếu retry limit là bottleneck
- **Owner**: Gameplay Programmer

**2. Fallback Layout Specification**
- **Question**: Fallback layout nên là hardcoded static positions hay procedurally-generated safe positions?
- **Current assumption**: Hardcoded safe positions (deterministic, guaranteed to work)
- **Risk**: Hardcoded layout might become boring after repeated matches (all fallback layouts identical)
- **Future**: If fallback usage > 10%, optimize generation algorithm hoặc increase retry limit
- **Owner**: Technical Director

**3. 4-Team Support (Future)**
- **Question**: MVP designed for 3 teams + 3 castles. Nếu expand to 4 teams later, nên:
  - Thêm 4th castle? → Không matching với game concept (3 castles correspond to 3 keys)
  - Mở rộng grid? → 14×14 hoặc 16×16?
  - Duplicate resources? → 8 resources instead of 6?
- **Current**: 3 teams/3 castles fixed for MVP
- **Future**: Decide before implementing 4-team mode
- **Owner**: Game Designer, Technical Director

**4. Dynamic Terrain Changes (Advanced Feature)**
- **Question**: Nếu Map System supports terrain changes lúc chơi (water appears, obstacles spawn), Spawn & Placement nên:
  - Định nghĩa terrain "allowed to change" vs "fixed"?
  - Pre-compute all possible terrain states?
  - Or let Map System handle dynamically?
- **Current**: All terrain fixed after initialization
- **Future**: Coordinate with Map System nếu dynamic terrain là requirement
- **Owner**: Map System Designer, Technical Director

**5. Performance Optimization Path**
- **Question**: Nếu generation timeout 2s không đủ (e.g., on slower devices), nên:
  - Increase timeout?
  - Use more aggressive fallback (fewer retries)?
  - Pre-compute 10 layouts at game startup?
  - Optimize algorithm?
- **Current**: 2s timeout, 10 retries, dynamic generation
- **Future**: Profile on target devices, optimize if needed
- **Owner**: Performance Analyst

**6. Seed Determinism (Balance vs Novelty)**
- **Question**: Layout should be:
  - Fully random mỗi match (novelty) → players adapt
  - Seeded random (reproducibility) → replay-able, debuggable
  - Fixed set of 10 layouts (rotate) → balanced variety
- **Current**: Fully random (no seed)
- **Tradeoff**: Fully random = fresh but unpredictable; seeded = fair but may feel repetitive
- **Future**: Collect telemetry on fallback usage, adjust strategy
- **Owner**: Game Designer

**7. Resource Reward Scaling by Proximity**
- **Question**: Nên resources reward high hơn nếu spawn point far away?
  - Current: Resource rewards = fixed (Wood 30, Stone 15, Iron 5) regardless of proximity
  - Alternative: Reward = base × (1 + distance_multiplier)
  - Risk: Economy imbalance nếu implement sai
- **Current**: Fixed rewards (simpler, balances with energy cost tại terrain)
- **Future**: A/B test nếu economy feels unfair
- **Owner**: Economy Designer, Game Designer

**8. Spawn Point Placement Randomization**
- **Question**: 3 fixed spawn regions (A, B, C) good enough, hoặc nên:
  - Randomize spawn point positions each match (within region)?
  - Rotate regions (Team A → Region B next match)?
  - Allow players to choose spawn regions?
- **Current**: Fixed 3 regions, dice determines assignment
- **Future**: Collect player feedback on perceived fairness
- **Owner**: Game Designer

**9. Validation Constraint Strictness**
- **Question**: Current constraints (min 3 tiles, ratio 2.0x) appropriate?
  - Too strict → fallback usage high
  - Too loose → fairness compromised
- **Current**: 2.0x equidistance ratio (default), fallback to 2.5x
- **Future**: Playtest, adjust based on fallback rate
- **Owner**: Game Designer, QA

**10. Knowledge Vault as "Game Changer" Mechanic**
- **Question**: Vault location central and equidistant = fair race. But:
  - Does this create "king of the hill" scenarios (team race to vault, winner takes all keys)?
  - Should there be cooldown between vault captures?
  - Should keys respawn or persist once captured?
- **Current**: Keys captured once, persist with team (no respawn)
- **Future**: Playtest early game dynamics, adjust if vault race too dominant
- **Owner**: Game Designer
