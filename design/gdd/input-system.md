# Input System

> **Status**: In Design
> **Author**: Claude + User
> **Last Updated**: 2026-04-01
> **Implements Pillar**: Skill Expression, Accessible Complexity

---

## 1. Overview

**Input System** là central input handler cho StrategyQuest, chịu trách nhiệm:

1. **Player Input Detection** — Detect mouse clicks / touch taps trên isometric map grid, quiz UI, menus, và buttons
2. **Host/Admin Input Detection** — Detect keyboard input cho host (giáo viên) quản lý quiz library, admin panels, settings
3. **Input Type Classification** — Xác định input type: 
   - **Gameplay**: location selection (map), answer selection (quiz A/B/C/D), purchase request, team veto, end day action
   - **Menu**: menu navigation, button clicks
   - **Admin** (host only): quiz library edit, settings management, match control (pause/resume)
4. **Input Validation & Deduplication** — Validate input hợp lệ (grid bounds, quiz options, text input), reject spam/duplicate submissions (chỉ accept input đầu tiên per action)
5. **Event Routing** — Route input đến đúng system (Map System, Quiz System, Resource Management, Match State Machine, UI, Admin Panel) dựa trên game state hiện tại
6. **Input Feedback** — Provide visual feedback (button highlight, selection indicator, keyboard focus indicator) để player/host biết input được registered

**Scope**: Input System là **pure input handler** — nó detect, validate, và route input, nhưng **không quyết định game logic**. Nếu không có nó, player/host không thể tương tác với game.

---

## 2. Player Fantasy

Người chơi cảm thấy **"Input của tôi được register ngay, chính xác, và công bằng."**

1. **Instant Responsiveness** — "Tôi nhấp chuột/touch, game phản ứng ngay lập tức." Visual feedback (button highlight, location selection indicator) xuất hiện < 100ms. Không có delay cảm thấy, không có "did my input register?" stress.

2. **Precise Targeting** — "Tôi chọn được vị trí chính xác mà tôi muốn trên bản đồ isometric." Hit box cho location rõ ràng, không quá nhỏ. Nếu chọn sai → thấy "invalid selection" feedback, không silent fail.

3. **Smooth Quiz Experience** — "4 buttons rõ ràng, tôi chọn nhanh được dưới áp lực 30 giây." Buttons dễ phân biệt (A/B/C/D), dễ nhấp, visual feedback on selection.

4. **Fair Veto Mechanic** — "Tôi có thời gian đủ để quyết định & click veto nếu cần." **Veto window = 10 giây** → đủ thời gian để team members thảo luận và click veto button. Cảm giác **công bằng & không vội vàng**.

5. **Admin Ease of Use** — "Là giáo viên, tôi có thể dễ dàng edit quiz library mà không cần nhớ hotkeys." Keyboard navigation intuitive, text input rõ ràng, buttons labeled. Admin panel accessible, không bị ẩn sau menus phức tạp.

→ **Kết quả**: Input System cảm giác **responsive, fair, intuitive** — player tập trung vào gameplay, không bị frustrate bởi input mechanics.

---

## 3. Detailed Design

### Core Rules

**Rule 1: Input Device Support**
- **Mouse**: Left-click on UI elements (buttons, map locations)
- **Touch**: Tap on UI elements (mobile/tablet)
- **Keyboard**: Text input (admin panels), keyboard shortcuts (host controls)
- All 3 devices supported simultaneously (player can switch between mouse/touch mid-game)

**Rule 2: Input Buffering & Deduplication**
- System maintains **input queue** per action type (location selection, quiz answer, purchase, veto)
- **Accept only first input** per action within a defined time window (100ms)
- Subsequent inputs within 100ms window → rejected (logged as spam)
- After 100ms window closes → queue reset, ready for next input
- *Rationale*: Prevent double-click/spam-tap from registering twice

**Rule 3: Location Selection (Map)**
- Player clicks/taps on map grid
- Input System detects:
  - Mouse position → convert to grid coordinates (x, y)
  - Validate coordinates within 12×12 grid bounds
  - Check if location exists at (x, y)
- If valid:
  - Send `location_selected(location_id, team_id, player_id)` to Map System
  - Show visual feedback: location highlight + "Selected: [location_name]"
- If invalid:
  - Show error: "Invalid selection. Try again."
  - No event sent

**Rule 4: Quiz Answer Selection**
- When quiz is RUNNING (from Quiz System state), Input System enables 4 answer buttons (A/B/C/D)
- Player clicks/taps button
- Input System detects:
  - Which button clicked (A/B/C/D)
  - Validate button is enabled (not grayed out)
  - Record submission timestamp (for response time tracking)
- Send `quiz_answer_submitted(player_id, answer_choice, timestamp)` to Quiz System
- Show visual feedback: button highlight + answer locked (can't change)
- If quiz timer expires before submission → auto-submit with "TIMEOUT" value

**Rule 5: Purchase Request Input**
- Player clicks weapon/defense item in shop
- Input System detects:
  - Which item clicked
  - Which team player belongs to
  - Validate team authorized (only IDLE players can initiate purchase)
- Send `purchase_request(team_id, item_type, item_id)` to Resource Management
- Show visual feedback: item highlight + "Purchase requested: [item_name]"
- Show veto window countdown (10 seconds)

**Rule 6: Team Veto Input (10-second Window)**
- When purchase request sent, veto window opens for 10 seconds
- Other 2 team members see veto prompt: "Team A requests [weapon]. Approve/Veto?"
- Players can:
  - Click "Veto" button → send `veto_submitted(team_id, veto=true)` to Resource Management
  - Click "Approve" → send `veto_submitted(team_id, veto=false)`
  - Do nothing → auto-approve after 10s
- Input System enforces: **Only accept 1 veto per team member per request** (deduplication)
- Show countdown timer (10s → 0s)

**Rule 7: Admin Input (Host Only)**
- Host can access quiz library editor via keyboard
- Keyboard controls:
  - Hotkey (e.g., Ctrl+Q): Open quiz library editor
  - Text input: Type question text, answers
  - Tab/Enter: Navigate between fields
  - Ctrl+S: Save quiz
- Input System validates:
  - Host is authenticated (has admin role)
  - Quiz text not empty
  - 4 options provided
  - 1 correct answer selected
- If valid → save to Questions Database
- If invalid → show error message

### States and Transitions

**Input System Global States:**

| State | Mô tả | Chuyển tiếp tới |
|-------|-------|-----------------|
| **GAMEPLAY** | Match đang chạy, player có thể chọn location/answer/purchase | MENU (player click menu button) hoặc ADMIN (host press Ctrl+Q) |
| **MENU** | Menu screen, input enabled cho menu buttons (settings, pause, resume) | GAMEPLAY (click resume) |
| **ADMIN** | Host editing quiz library (keyboard input only) | GAMEPLAY (click back/close) |

**Action Input States (per action):**

| State | Mô tả | Chuyển tiếp tới |
|-------|-------|-----------------|
| **IDLE** | Chờ player input cho action (location, answer, purchase, veto) | AWAITING_INPUT |
| **AWAITING_INPUT** | Accepting input từ player (mouse/touch/keyboard) | SUBMITTED (khi player click/tap) hoặc TIMEOUT (timer expires) |
| **SUBMITTED** | Input nhận được, Input System xác nhận. Showing visual feedback | PROCESSING (khi routing event tới other system) |
| **PROCESSING** | Input đang được xử lý bởi downstream system (Map, Quiz, Resource Mgmt) | COMPLETED (khi downstream system xác nhận) |
| **COMPLETED** | Action hoàn tất. Ready for next action | IDLE (queue reset) |

**Input Buffering State (Deduplication):**

| State | Mô tả | Duration |
|-------|-------|----------|
| **ACCEPTING** | Input queue mở, accept first input | 100ms |
| **LOCKED** | Input queue đóng, reject subsequent inputs | Cho đến khi action complete |

### Interactions with Other Systems

**↔️ Map System (upstream dependency):**
- **Input**: Input System sends `location_selected(location_id, player_id, team_id)`
- **Output**: Map System returns `{location_type, available_actions, quiz_difficulty, location_state}`
  - Example: `{type: "Wood_resource", actions: ["extract"], difficulty: "Easy", state: "AVAILABLE"}`
  - Example: `{type: "Castle", actions: ["attack", "equip_defense"], difficulty: "Medium", state: "TEAM_A", owner: "Team A"}`
- **Contract**: Map System decides what actions are available
- **Ownership**: Map System owns location logic; Input System owns input routing

**↔️ Quiz System (downstream dependency):**
- **Input**: Input System sends `quiz_answer_submitted(player_id, answer_choice, timestamp)`
- **Output**: Quiz System sends result: `quiz_result(is_correct, explanation)`
- **Contract**: Input System routes answer; Quiz System validates
- **Ownership**: Input System handles input; Quiz System handles validation

**↔️ Resource Management System (downstream dependency):**
- **Input**: Input System sends:
  - `purchase_request(team_id, item_type, item_id)` when player clicks weapon/defense in shop
  - `veto_submitted(team_id, player_id, veto=true/false)` during 10s veto window
- **Output**: Resource Management sends confirmation: `{purchase_approved, item_deducted}`
- **Contract**: 
  - Input System enforces veto window (10 seconds)
  - Input System deduplicates veto inputs
  - Resource Management enforces resource sufficiency
- **Ownership**: Input System manages timing/deduplication; Resource Management manages economy

**↔️ UI/HUD System (downstream dependency):**
- **Input**: UI requests input feedback
- **Output**: Input System sends UI instructions:
  - `show_location_highlight(location_id)` — highlight selected location
  - `show_action_prompt(location_type, available_actions)` — show "Extract", "Attack", "Equip", etc
  - **`show_shop_ui()`** — open shop when player selects shop location or clicks weapon/defense
    - Shows available items, costs, team resources
    - Input System routes purchases from shop → Resource Management
  - **`show_castle_equipment_ui(castle_id)`** — when player selects own castle
    - Shows current defense, available defense options
    - Player can click defense to replace/remove
    - Input System routes changes → Resource Management
  - **`show_path_preview(target_location)`** — highlight path from current position to target
    - Shows energy cost per tile
    - Shows total energy cost to reach target (like Heroes of Might and Magic!)
    - Updates in real-time as player hovers over locations
  - `show_veto_countdown(seconds_remaining)` — show 10s veto timer
  - `show_error(error_message)` if input invalid
- **Contract**: Input System tells UI what to show; UI renders it
- **Ownership**: Input System decides what UI to show; UI System renders

**↔️ Match State Machine (upstream dependency):**
- **Input**: Match State Machine sends state: `match_state = PLAYING | PAUSED | RESULTS`
- **Output**: Input System adjusts behavior:
  - PLAYING → accept all gameplay inputs
  - PAUSED → accept menu/resume only
  - RESULTS → accept menu only
- **Contract**: Input System respects match state
- **Ownership**: Match State Machine orchestrates; Input System executes

---

## 4. Formulas

**Formula 1: Input Buffering Window**
```
buffer_window = 100 milliseconds

If input_1_timestamp - input_2_timestamp < 100ms:
  input_2 is REJECTED (spam)
Else:
  input_2 is ACCEPTED (new action)

Example:
  Player clicks A at t=1000ms
  Player clicks A again at t=1050ms (within 100ms)
  → 2nd click REJECTED
  
  Player clicks A at t=1000ms
  Player clicks B at t=1120ms (after 100ms)
  → 2nd click ACCEPTED (new action)
```

**Formula 2: Veto Window Countdown**
```
veto_start_time = when purchase_request sent
veto_window_duration = 10 seconds
veto_end_time = veto_start_time + 10000ms

current_time_remaining = veto_end_time - current_time

If current_time > veto_end_time:
  veto_window CLOSED → auto-approve purchase
Else:
  veto_window OPEN → accept veto/approve submissions

Example:
  Purchase request at t=5000ms
  Veto window closes at t=15000ms
  
  Player submits veto at t=8000ms (5 seconds remaining)
  → ACCEPTED
  
  Player tries to submit veto at t=16000ms (window closed)
  → REJECTED
```

**Formula 3: Path Visualization - Energy Cost Calculation**
```
For path from source (x1, y1) to target (x2, y2):

1. Dijkstra's shortest path algorithm (from Map System)
   path_tiles = [tile_1, tile_2, ..., tile_n]

2. Calculate energy cost per tile (from Map System terrain):
   For each tile in path_tiles:
     energy_cost_tile = terrain_type_cost
     (Plain = 1, Forest = 2, Mountain = 3, Water = 1.3)

3. Total energy cost:
   total_energy_cost = sum(energy_cost_tile for each tile)

4. Display to player:
   For each tile: show "1 energy", "2 energy", "1.3 energy", etc
   Final: "Total: X energy"

Example:
  Path: Plain → Forest → Mountain
  Cost: 1 + 2 + 3 = 6 energy total
  
  Player has 12 energy → ✅ CAN MOVE (green highlight)
  Player has 4 energy → ❌ CANNOT MOVE (red highlight)
```

**Formula 4: Spam Detection Threshold**
```
spam_threshold = 5 rejected inputs within 2 seconds

If count(rejected_inputs_last_2s) >= 5:
  Trigger: `player_spam_detected(player_id)`
  Action: Log warning, optionally disable input for 5s cooldown
  
Else:
  Allow player to continue normal input

Example:
  Player rapid-clicks same button: click, click, click, click, click
  Each click within 100ms of previous → all rejected
  After 5 rejections in 2s window → spam detected
  → Disable input for 5 seconds
  → Player sees message: "Too many inputs. Please wait."
```

**Formula 5: Quiz Answer Submission Timestamp**
```
response_time = submit_timestamp - quiz_start_timestamp

Unit: milliseconds

Recorded for:
- Anti-cheat monitoring (suspicious patterns)
- Analytics (average response time per difficulty)
- Research (learning speed metrics)

Example:
  Quiz starts at t=1000ms
  Player submits answer at t=15432ms
  response_time = 14432ms ≈ 14.4 seconds

  Normal range: 3-25 seconds
  Suspicious: < 1s (likely guessing/cheating)
  Suspicious: > 28s (timeout, didn't answer in time)
```

**Formula 6: Location Selection Hit Box (Isometric Grid)**
```
For mouse position (screen_x, screen_y):

1. Convert screen coordinates to grid coordinates:
   grid_x = (screen_x - screen_origin_x) / tile_width
   grid_y = (screen_y - screen_origin_y) / tile_height

2. Snap to nearest grid cell:
   grid_x = round(grid_x)
   grid_y = round(grid_y)

3. Validate bounds:
   If grid_x in [0, 11] AND grid_y in [0, 11]:
     location_found = check_location_at(grid_x, grid_y)
     If location_found:
       Send location_selected(location_id)
     Else:
       Send error: "No location at this position"
   Else:
     Send error: "Out of bounds"

Hit box size: 1 tile = 64×64 pixels (example)
```

**Formula 7: Veto Deduplication (Per Team Member)**
```
For each purchase request:
  veto_submissions = {}  (key: player_id, value: veto_bool)

When player_1 submits veto:
  If player_1 already in veto_submissions:
    REJECT: "You already voted"
  Else:
    ADD: veto_submissions[player_1] = true/false
    ACCEPT

When veto window closes:
  veto_count = count(veto_submissions where veto == true)
  
  If veto_count >= 1:
    Purchase REJECTED (at least 1 team member vetoed)
  Else:
    Purchase APPROVED (all approved or timed out)

Example:
  Player A submits veto=true at t=8s
  Player A tries to submit veto=false at t=9s
  → REJECTED (already voted)
  
  Player B submits veto=false at t=10s
  → ACCEPTED (different player)
  
  Final tally: 1 veto, 1 approve, 1 timeout
  → Purchase REJECTED (1 veto = block)
```

---

## 5. Edge Cases

**Edge Case 1: Player Spam-Clicks Same Button**
- **Situation**: Player rapidly clicks A/B/C/D button 10 times in 500ms
- **Resolution**:
  - First click (t=0ms) → ACCEPTED
  - Clicks 2-10 (within 100ms window) → REJECTED (spam)
  - After 100ms, queue resets → ready for next action
  - If spam threshold hit (5+ rejections in 2s): disable input for 5s cooldown
  - Show message: "Too many inputs. Please wait 5 seconds."

**Edge Case 2: Double-Click on Location**
- **Situation**: Player double-clicks same location (accidentally or intentionally)
- **Resolution**:
  - First click → location_selected event sent to Map System
  - Second click (within 100ms) → REJECTED (buffering window)
  - Player sees no error (expected behavior), location stays selected
  - If player clicks different location → new event sent

**Edge Case 3: Click During Veto Window, Then Click Again After Window Closes**
- **Situation**: Player submits veto at t=9s, then tries to submit again at t=11s (after 10s window closes)
- **Resolution**:
  - First veto (t=9s) → ACCEPTED
  - Second veto (t=11s, window closed) → REJECTED
  - Show message: "Veto window has closed."

**Edge Case 4: Input During Quiz Auto-Submit (Timer Expires)**
- **Situation**: Player clicks answer at t=29.9s (just before 30s timer expires)
- **Resolution**:
  - Input received at t=29.9s → ACCEPTED
  - Quiz timer expires at t=30s
  - Input submitted first → uses player's answer (not auto-submit "TIMEOUT")
  - Quiz System validates answer normally

**Edge Case 5: Player Clicks Invalid Location (Empty Tile)**
- **Situation**: Player clicks on grid tile with no location
- **Resolution**:
  - Input System validates: "Is there a location at (x,y)?"
  - Check fails → NO LOCATION FOUND
  - Show error: "No location here. Try again."
  - No event sent to Map System
  - Input queue resets, ready for next action

**Edge Case 6: Click Outside Grid Bounds**
- **Situation**: Player clicks outside 12×12 grid (off-map)
- **Resolution**:
  - Input System validates grid coordinates
  - Check fails: grid_x not in [0,11] or grid_y not in [0,11]
  - Show error: "Out of bounds. Click within map."
  - No event sent
  - Input queue resets

**Edge Case 7: Host (Admin) Opens Quiz Editor During Match**
- **Situation**: Host presses Ctrl+Q to open quiz editor while match is PLAYING
- **Resolution**:
  - Check: Is match state PLAYING?
  - If yes → show confirmation: "Exit match to edit quiz? (Y/N)"
  - If host confirms: save match state, pause match, open editor
  - Host can edit quiz, then resume match
  - If host cancels: stay in match, don't open editor

**Edge Case 8: Veto Window Expires Before All 3 Players Voted**
- **Situation**: Purchase request sent. Player A votes at t=8s, Player B votes at t=9s, Player C doesn't vote. Window closes at t=10s.
- **Resolution**:
  - Veto window closes → check veto_submissions
  - Player A: veto=true (1 veto)
  - Player B: veto=false (1 approve)
  - Player C: (no entry, auto-approve on timeout)
  - Final: 1 veto ≥ 1 → Purchase REJECTED
  - Show message: "Purchase blocked by team vote."

---

## 6. Dependencies

**Upstream Dependencies (Input System phụ thuộc vào):**

1. **Map System** (hard) — location data, terrain, grid bounds
2. **Match State Machine** (hard) — game state (PLAYING, PAUSED, RESULTS)
3. **Quiz System** (hard) — quiz state, timer signals
4. **Team Management** (hard) — team membership, player authorization

**Downstream Dependencies (phụ thuộc vào Input System):**

1. **Map System** (hard) — receives location_selected events
2. **Quiz System** (hard) — receives quiz_answer_submitted events
3. **Resource Management** (hard) — receives purchase_request, veto_submitted events
4. **UI/HUD System** (hard) — receives UI instruction events (show_shop_ui, show_path_preview, etc)
5. **Match State Machine** (soft) — input behavior changes based on match state

---

## 7. Tuning Knobs

**Tuning Knob 1: INPUT_BUFFER_WINDOW_MS**
- **Default**: 100ms
- **Safe range**: 50-200ms
- **Effect**: Stricter (50ms) = reject more spam; looser (200ms) = more forgiving on double-clicks
- **Balance**: 100ms = feels responsive, prevents accidental double-submit

**Tuning Knob 2: VETO_WINDOW_DURATION_SECONDS**
- **Default**: 10 seconds
- **Safe range**: 5-15 seconds
- **Effect**: Shorter (5s) = faster decisions, more stress; longer (15s) = more time to discuss
- **Balance**: 10s = fair discussion time without dragging pace

**Tuning Knob 3: SPAM_DETECTION_THRESHOLD**
- **Default**: 5 rejected inputs in 2 seconds
- **Safe range**: 3-10 inputs in 2 seconds
- **Effect**: Stricter (3) = penalize impatient players sooner; looser (10) = allow more spam before penalty
- **Balance**: 5 = reasonable threshold

**Tuning Knob 4: SPAM_COOLDOWN_SECONDS**
- **Default**: 5 seconds
- **Safe range**: 3-10 seconds
- **Effect**: Penalty duration after spam detected
- **Balance**: 5s = teaches player to slow down without frustrating

**Tuning Knob 5: LOCATION_HITBOX_SIZE_PIXELS**
- **Default**: 64×64 pixels per tile
- **Safe range**: 48-80 pixels
- **Effect**: Smaller (48px) = harder to click; larger (80px) = easier to hit
- **Balance**: 64px = matches isometric tile size, feels natural

**Tuning Knob 6: PATH_PREVIEW_UPDATE_RATE_MS**
- **Default**: 100ms (10 updates per second)
- **Safe range**: 50-200ms
- **Effect**: Faster (50ms) = smoother path preview, more CPU; slower (200ms) = stuttery but cheaper
- **Balance**: 100ms = smooth, performant

**Tuning Knob 7: QUIZ_ANSWER_LOCKOUT_MS**
- **Default**: 0ms (instant lock after submission)
- **Safe range**: 0-500ms
- **Effect**: Lockout delay before disabling buttons
- **Balance**: 0ms = immediate feedback, no accidental double-submit

---

## 8. Acceptance Criteria

**Input Detection & Validation:**

1. ✅ **Mouse click detection** — Clicking on map detects mouse position, converts to grid coordinates
2. ✅ **Touch tap detection** — Tapping on mobile/tablet registers as location selection
3. ✅ **Keyboard input detection** — Pressing Ctrl+Q opens quiz editor (host only)
4. ✅ **Valid grid coordinates** — Click within 12×12 grid bounds is accepted
5. ✅ **Invalid grid coordinates** — Click outside bounds shows error "Out of bounds"

**Input Buffering & Deduplication:**

6. ✅ **First input accepted** — First click/tap within action is processed
7. ✅ **Duplicate input rejected** — 2nd click within 100ms of first is rejected
8. ✅ **100ms buffer window** — After 100ms, input queue resets, ready for new action
9. ✅ **Spam detection** — 5+ rejected inputs in 2s triggers cooldown
10. ✅ **Spam cooldown enforced** — Player cannot submit input for 5 seconds after spam

**Location Selection:**

11. ✅ **Location exists check** — Clicking empty tile shows "No location here" error
12. ✅ **Valid location sends event** — Clicking valid location sends location_selected(location_id) to Map System
13. ✅ **Map System receives location** — Map System receives event and returns location type

**Quiz Answer Selection:**

14. ✅ **Quiz buttons enabled during RUNNING** — A/B/C/D buttons appear when quiz is RUNNING
15. ✅ **Quiz buttons disabled during IDLE** — Buttons hidden when no quiz active
16. ✅ **Answer selection registers** — Clicking A/B/C/D sends quiz_answer_submitted(player_id, answer_choice)
17. ✅ **Answer locked after submission** — Selected button stays highlighted, cannot change answer
18. ✅ **Response time recorded** — Submission timestamp recorded for analytics/anti-cheat

**Purchase & Veto:**

19. ✅ **Purchase request accepted** — Clicking weapon/defense sends purchase_request to Resource Management
20. ✅ **Veto window opens** — 10-second countdown timer displayed after purchase request
21. ✅ **Veto submission deduped** — Player can only vote once per purchase request
22. ✅ **Veto window closes** — After 10s, veto button disabled
23. ✅ **Auto-approve on timeout** — If no veto submitted, purchase approved after 10s

**Path Visualization:**

24. ✅ **Path preview shows on hover** — Hovering over location shows path from current position
25. ✅ **Energy cost displayed** — Path shows energy cost per tile + total cost
26. ✅ **Green/red highlighting** — Green if affordable, red if insufficient energy
27. ✅ **Path updates in real-time** — Hovering over different locations updates path

**Admin Input:**

28. ✅ **Ctrl+Q opens editor** — Host can press Ctrl+Q to access quiz library
29. ✅ **Host auth required** — Non-host cannot access quiz editor
30. ✅ **Match state protected** — Quiz editor shows confirmation before pausing match

**Match State Handling:**

31. ✅ **PLAYING state** — All input types accepted (location, answer, purchase, veto)
32. ✅ **PAUSED state** — Only menu/resume input accepted
33. ✅ **RESULTS state** — Only menu input accepted

**UI Feedback:**

34. ✅ **Location highlight** — Selected location shows visual highlight
35. ✅ **Error messages** — Invalid input shows appropriate error text
36. ✅ **Veto countdown** — Countdown timer updates each second
37. ✅ **Shop UI opens** — Clicking weapon/defense icon opens shop UI

---

## 9. UI Requirements

**Input System UI Elements:**

- Location highlight (glow/border when selected)
- Action prompt ("Extract", "Attack", "Equip", etc)
- Path preview (line + energy cost per tile)
- Shop UI (weapon/defense items + costs + team resources)
- Castle equipment UI (current defense + replacement options)
- Quiz buttons (A/B/C/D answer buttons with highlight on selection)
- Veto window (countdown timer + "Veto"/"Approve" buttons)
- Error messages (red text for "No location here", "Out of bounds", "No resources", etc)
- Spam cooldown message ("Too many inputs. Please wait X seconds")
- Veto countdown display (10s → 9s → ... → 0s with color change near end)

---

## 10. Open Questions

1. **Path preview performance**: Should path update in real-time (100ms) or on-click only?
   - Real-time = smoother UX, more CPU cost
   - On-click = cheaper, but less informative

2. **Touch sensitivity**: Touch hitbox size — same as mouse (64px) or larger for fat-finger tolerance?
   - Same = consistent, but harder to tap
   - Larger (80px) = easier for mobile, but may cause accidental clicks

3. **Keyboard shortcuts**: Besides Ctrl+Q (quiz editor), what other hotkeys for host?
   - Ctrl+P for pause? Ctrl+S for save? ESC for menu?

4. **Accessibility**: Support keyboard-only controls for quiz answers?
   - Number keys (1-4 instead of A-D mouse clicks)
   - Tab to navigate between buttons + Enter to select

5. **Input lag budget**: What's acceptable latency between click and visual feedback?
   - < 16ms (1 frame @ 60fps) = feels instant
   - 16-50ms = barely noticeable
   - > 50ms = noticeable lag
