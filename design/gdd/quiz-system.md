# Quiz System

> **Status**: In Design
> **Author**: Claude + User
> **Last Updated**: 2026-04-01
> **Implements Pillar**: Skill Expression, Educational Value

---

## 1. Overview

**Quiz System** quản lý delivery và validation của questions trắc nghiệm trong StrategyQuest.
Khi một player reaches location (resource hoặc castle), Map System triggers Quiz System với
difficulty level tương ứng. Quiz System loads một question từ Questions Database, hiển thị 
question text + 4 options (A/B/C/D), và chạy một 30-second countdown timer (từ Timer System).
Player phải chọn một option trong 30 giây. Nếu hết time, Quiz System tự động submit answer
cuối cùng của player (hoặc "no answer" nếu player chưa chọn). Sau đó, Quiz System validates
correctness so với correct_answer từ Questions Database, và gửi result (correct/incorrect) 
tới Resource Management System (để award tài nguyên) hoặc Combat System (để resolve castle capture).

Quiz System là **mandatory foundation** — nếu không có nó, không có knowledge test, 
không có skill expression (player phải demonstrate kiến thức để thắng), và không có 
Educational Value (câu hỏi dạy gì đó thực tế). Nó là moment-to-moment core loop của game:
player chọn location → Quiz triggered → player trả lời → kết quả ảnh hưởng tài nguyên/lâu đài.

---

## 2. Player Fantasy

Người chơi cảm thấy **"Tôi phải demonstrate kiến thức để thắng."** — Quiz không phải 
may mắn hay guessing, mà là **moment of truth** nơi skill được test trực tiếp.

Mỗi câu hỏi là một cơ hội:
- **Nếu đúng**: Cảm giác **thỏa mãn & chiến thắng** — "Tôi biết câu này!" → nhận reward 
  (tài nguyên hoặc vàng hoặc castle key)
- **Nếu sai**: Cảm giác **tức giận nhưng công bằng** — "Tôi không biết, fair enough" → 
  miss opportunity, phải cố gắng lần sau

**Áp lực 30 giây** tạo **focused intensity**: Không có thời gian suy ngẫm lâu, phải 
quyết định nhanh. Cảm giác như một kỳ thi thực — adrenaline rush. Khi player trả lời đúng 
dưới áp lực time, cảm giác **chiến thắng ngọt ngào hơn** vì khó khăn.

**Không phải về may mắn**: Kết quả phụ thuộc hoàn toàn vào **kiến thức của player**, 
không có RNG, không có luck. Nếu team của bạn thông minh hơn, bạn thắng. Nếu sai, 
đó là vì bạn chưa học đủ — motivation để học thêm.

→ **Kết quả**: Player thấy Quiz là **fair test of knowledge**, một phần không thể tránh 
của game loop, và cảm giác **thỏa mãn khi succeed** hoặc **động lực khi fail** 
(không frustration vô cơ).

---

## 3. Detailed Design

### Core Rules

**1. Quiz Trigger & Question Loading:**
- Khi player moves đến location, Map System gửi signal: (location_id, difficulty_level)
- Quiz System loads question từ Questions Database theo difficulty level (Easy/Medium/Hard/Max)
- Nếu có multiple players ở cùng location: Mỗi player trigger riêng biệt quiz (khác questions)

**2. Question Display:**
- Quiz displays: Question text (Vietnamese, plain text or markdown)
- 4 options: A, B, C, D (mỗi option là 1-2 dòng text)
- Timer: 30 giây countdown, visible trên UI
- Player có thể thấy số giây còn lại

**3. Answer Selection:**
- Player bấm button A/B/C/D để chọn answer
- Khi bấm, option được highlight/selected
- Player **CÓ THỂ thay đổi** lựa chọn bằng cách bấm option khác (cho đến khi timer = 0)

**4. Timer & Auto-submit:**
- Timer bắt đầu lúc question display (30 giây)
- Timer countdown liên tục, visible trên UI
- Khi timer = 0:
  - Nếu player đã chọn answer → auto-submit answer đó
  - Nếu player CHƯA chọn → auto-submit "no answer" (cái này counts as incorrect)
- Sau auto-submit, Quiz locked (player không thể thay đổi)

**5. Answer Validation:**
- Quiz System compare player's choice vs correct_answer từ Questions Database
- Result: **CORRECT** hoặc **INCORRECT** (binary, không có partial credit)

**6. Reward Logic (Risk/Reward):**
- **Nếu CORRECT**:
  - Resource location: Award resource (Wood 20, Stone 21, Iron 19.5)
  - Castle location: Capture castle (ownership chuyển sang team)
  - Knowledge Vault: Award key (Gold/Stone/Wood tùy submit order)
- **Nếu INCORRECT**:
  - **KHÔNG nhận reward gì**
  - Energy đã tốn vì movement → bị lỏng (no refund)
  - → Player take loss (energy wasted, no gain)
  
**Ý nghĩa**: Mỗi location là **gamble** — bạn phải spend energy để test knowledge.
Nếu đúng → lãi. Nếu sai → lỗ. Tạo risk/reward tension.

**7. Result Display & Next Action:**
- Sau submission, Quiz hiển thị:
  - "✓ CORRECT!" hoặc "✗ INCORRECT"
  - Explanation (từ Questions Database)
  - Reward amount (nếu correct)
- Player quay lại Map, có thể chọn location tiếp theo

### States and Transitions

**Quiz Session States:**

| State | Mô tả | Chuyển tiếp tới |
|-------|-------|-----------------|
| **IDLE** | Không có quiz đang chạy, chờ Map trigger | LOADING (khi Map sends location_reached signal) |
| **LOADING** | Đang load question từ Questions Database | DISPLAYING (question loaded successfully) |
| **DISPLAYING** | Question + 4 options hiển thị, timer chưa bắt đầu | RUNNING (khi timer starts, typically < 1s) |
| **RUNNING** | Timer đang countdown (30→0), player có thể chọn option | SUBMITTED (player clicks option hoặc timer expires) |
| **SUBMITTED** | Player đã submit answer (hoặc auto-submit), chờ validation | VALIDATING (immediate, < 100ms) |
| **VALIDATING** | Kiểm tra answer vs correct_answer, tính reward | RESULTS (validation complete) |
| **RESULTS** | Hiển thị "✓ CORRECT!" / "✗ INCORRECT" + explanation + reward | COMPLETED (player acknowledges, auto-close sau 3-5s, hoặc click OK) |
| **COMPLETED** | Quiz session kết thúc, gửi result tới Resource/Combat System | IDLE (ready for next quiz) |

**Pause/Resume (nếu Host pause match):**
- Khi host pause: RUNNING → PAUSED (timer freeze)
- Khi host resume: PAUSED → RUNNING (timer continue từ vị trí cũ)

**Timeout (Match Timer expires):**
- Nếu Match Timer hết 10 phút, tất cả quizzes → CANCELLED (không submit, không count)

### Interactions with Other Systems

**↔️ Map System:**
- **Input**: Map sends signal `location_reached(location_id, difficulty_level, location_type)`
  - location_id: resource_1, castle_3, vault_1, etc.
  - difficulty_level: Easy/Medium/Hard/Max (tùy location)
  - location_type: Resource/Castle/KnowledgeVault
- **Output**: Quiz sends result `quiz_completed(quiz_id, player_id, is_correct, reward_value)`
- **Ownership**: Map decides when to trigger; Quiz executes

**↔️ Questions Database:**
- **Input**: Quiz requests `get_question(difficulty_level, subject, avoid_ids[])`
  - avoid_ids: questions already used in this match (no repeats)
  - subject: Toán/Lịch sử/Khoa học/etc (từ game-concept)
- **Output**: Database returns `{id, question_text, options[A/B/C/D], correct_answer, explanation}`
- **Ownership**: Database owns question content; Quiz owns selection logic

**↔️ Timer System:**
- **Input**: Quiz requests `start_timer(duration=30, callback=on_timer_expired)`
- **Output**: Timer sends callback `on_timer_expired()` → Quiz auto-submits
- **Ownership**: Timer System owns countdown; Quiz owns auto-submit logic

**↔️ Resource Management System:**
- **Input**: Quiz sends `award_resource(team_id, resource_type, amount)` if correct
  - Example: `award_resource(team_A, wood, 20)` khi team A trả lời đúng wood location
- **Output**: Resource Management acknowledges receipt
- **Ownership**: Resource Management owns pool management; Quiz owns award validation

**↔️ Combat System:**
- **Input**: Quiz sends `castle_capture_attempt(team_id, castle_id, is_correct)` khi player reaches castle
- **Output**: Combat System returns `{captured: bool, new_owner: team_id}`
- **Note**: Castle capture follows Combat rules (ATK vs DEF). If Quiz correct, team auto-captures NEUTRAL castle hoặc được advantage. If quiz wrong, capture attempt fails.
- **Ownership**: Combat owns resolution; Quiz owns answer validation

**↔️ Knowledge Vault (Special):**
- **Input**: Quiz sends `vault_key_capture(team_id, key_rank, is_correct)` khi player reaches vault
  - key_rank: 1st_correct/2nd_correct/3rd_correct (based on timestamp)
  - is_correct: bool
- **Output**: Occupancy System assigns key if correct
- **Ownership**: Map System owns key distance tiers; Quiz owns timestamp ordering

**↔️ UI/HUD System:**
- **Output**: Quiz sends question display data
  - `display_quiz(question_text, options[], timer_remaining)`
  - `update_timer(seconds_left)`
  - `show_result(is_correct, explanation, reward)`
- **Ownership**: Quiz owns quiz state; UI owns rendering

**↔️ Anti-cheat System (Monitoring):**
- **Output**: Quiz sends quiz event log
  - `quiz_submitted(player_id, question_id, choice, timestamp, response_time)`
  - response_time = submit_time - quiz_start_time
- **Ownership**: Anti-cheat monitors patterns (e.g., always correct, response time too fast, etc.)

---

## 4. Formulas

**1. Timer Countdown:**
```
current_time = initial_time - elapsed_time

where:
  - initial_time = 30 (seconds)
  - elapsed_time = (current_frame_time - quiz_start_time)
  - current_time = thời gian còn lại (giây)

Điều kiện submit:
  - Khi current_time <= 0 → trigger auto_submit
  - Nếu player đã chọn → submit choice đó
  - Nếu player chưa chọn → submit "no_answer"
```

**2. Response Time Calculation:**
```
response_time = submit_timestamp - quiz_start_timestamp

Unit: milliseconds (ms)

Example:
  quiz_start = 10000ms
  player_submit = 15432ms
  response_time = 5432ms (≈ 5.4 seconds)

Usage: Anti-cheat monitoring (flagging suspiciously fast/slow answers)
```

**3. Question Difficulty Assignment:**
```
Difficulty được assign từ Map System, dựa vào location_type:

- Resource locations:
  - Wood (Easy): load Easy questions
  - Stone (Medium): load Medium questions
  - Iron (Hard): load Hard questions
  
- Castle locations:
  - Capture quiz: Medium difficulty
  
- Knowledge Vault:
  - Key capture quiz: Max difficulty (always hardest questions)

Quiz không tự determine difficulty — nhận từ Map System.
```

**4. Correctness Validation (Binary):**
```
if (player_choice == correct_answer):
  is_correct = TRUE
  reward_amount = (từ Resource Management hoặc Combat System)
else:
  is_correct = FALSE
  reward_amount = 0

No partial credit. Không có "close enough" — chỉ đúng hoặc sai.
```

**5. Reward Dispatch:**
```
if (is_correct AND location_type == Resource):
  send_to_ResourceManagement: award_resource(team_id, resource_type, base_reward)
  base_reward = {wood: 20, stone: 21, iron: 19.5} (từ Map System)

if (is_correct AND location_type == Castle):
  send_to_CombatSystem: castle_capture_attempt(team_id, castle_id, TRUE)

if (is_correct AND location_type == KnowledgeVault):
  send_to_OccupancySystem: assign_key(team_id, key_id)

if (NOT is_correct):
  send_to_ResourceManagement: award_resource(team_id, resource_type, 0)
```

**6. Question Avoidance List (No Repeat):**
```
For each match:
  questions_used = [] (initially empty)
  
When requesting question:
  question = get_question(difficulty_level, subject, avoid_ids=questions_used)
  questions_used.append(question.id)
  
When match ends:
  questions_used.clear() (reset for next match)
  
Within same match (10 min, ~20 quizzes max):
  No question appears twice
```

---

## 5. Edge Cases

**1. Multiple Players at Same Location:**
- Nếu 2+ players move đến cùng resource location:
  - **Mỗi player trigger riêng biệt quiz** (không shared)
  - Mỗi người nhận khác questions từ Database
  - Cả 2 có thể trả lời đúng, cả 2 nhận resource
  - Khi 1 player trả lời sai → không ảnh hưởng người khác
  - **Resource location không bị "lock"** — vẫn available cho player khác

**2. Player Doesn't Select Any Option:**
- Nếu player không click option nào, timer hết (30s):
  - Auto-submit "no_answer" (không chọn A/B/C/D)
  - Cái này counts as **INCORRECT**
  - Player get **NO REWARD**
  - Energy vẫn bị tốn (lỏ)

**3. Player Spam-Clicking Options:**
- Nếu player rapid-click A → B → C → D trong 30 giây:
  - **Last click before timer = official choice**
  - Nếu lúc timer = 0, option C được highlight → submit C
  - Rapid-clicking không giúp, chỉ là confusing

**4. Quiz Triggered During Pause (Host pause match):**
- Nếu player move đến location lúc timer = 5s, host pause lúc timer = 3s:
  - Map triggers Quiz → Quiz starts loading
  - Host pause signal arrives → Quiz **PAUSED** (không bắt đầu timer countdown)
  - Question hiển thị, nhưng timer NOT counting
  - Player có thể nhìn question, nhưng không thể submit
  - Host resume → Quiz timer continue từ lúc pause

**5. Match Timer Expires During Quiz:**
- Nếu Match Timer = 0:00 nhưng Quiz còn RUNNING (player đang trả lời):
  - Match Timer triggers `match_ended` signal
  - Quiz → **CANCELLED** (không submit, không count)
  - Player không nhận reward, không bị penalize
  - Quiz result **NOT sent** tới Resource/Combat System
  - Game move to RESULTS phase

**6. Question Not Found in Database:**
- Nếu Quiz request question nhưng Database không có (hoặc hết questions):
  - **FALLBACK**: Load random Easy question từ generic pool
  - Ghi log error (für Anti-cheat monitoring)
  - Quiz proceed bình thường, player không nhận thấy
  - Nếu fallback fails too → quiz auto-fail (player receive INCORRECT + no reward)

**7. Multiple Players Reach Vault Simultaneously:**
- Nếu 3 players từ 3 teams reach Knowledge Vault cùng lúc:
  - Tất cả 3 trigger quiz **cùng lúc** (parallel)
  - Mỗi người nhận khác question (max difficulty)
  - Ai submit đúng **nhanh nhất** (timestamp) → Gold Key
  - 2nd correct → Stone Key
  - 3rd correct → Wood Key
  - Anyone submit sai → không lấy key

**8. Network Validation Mismatch:**
- Nếu client validate answer = CORRECT, nhưng server validate = INCORRECT:
  - **Server is source of truth** (server-authoritative)
  - Client hiển thị "✓ CORRECT" tạm thời
  - Server gửi correction → client update UI to "✗ INCORRECT"
  - Player không nhận reward (server result)
  - Ghi log để Anti-cheat review

**9. Duplicate Submit (Network Retry):**
- Nếu player submit lúc 15s, network packet lost, client retry lúc 16s:
  - Server deduplicate by (quiz_id, player_id, timestamp_range)
  - 2nd submit trong 2s window = **IGNORED** (same submission)
  - Result sent once, not twice

**10. Castle Capture Quiz - Defending Team:**
- Nếu attacking team quiz = CORRECT, nhưng defending team không online:
  - Quiz proceed normally → Attacking team **auto-captures** NEUTRAL castle
  - Nếu castle already owned → Combat System apply ATK vs DEF rule
  - Defending team không có chance to defend (trách nhiệm của Input System)

**11. Host pause khi quiz đang chạy (mid-quiz pause):**
- Tình huống: Player đã nhận câu hỏi, timer đang đếm ngược (ví dụ: còn 18s), host bấm pause
- Xử lý:
  1. Server ngừng tick quiz timer ngay lập tức — timer đóng băng tại 18s
  2. Quiz overlay bị ẩn hoàn toàn — question text không hiển thị (tránh lộ đáp án qua camera)
  3. Player không thể submit đáp án trong lúc paused (nút bị disabled)
  4. Server không gửi auto-submit khi timer về 0 trong trạng thái PAUSED
  5. Khi resume: quiz overlay hiện lại, timer tiếp tục từ 18s (không reset về 30s)
- Kết quả: Pause không tạo lợi thế — player không có thêm thời gian suy nghĩ

---

## 6. Dependencies

**Upstream Dependencies (Quiz phụ thuộc vào):**

1. **Questions Database** (TIER 1, ✅ Designed)
   - Quiz requests: `get_question(difficulty_level, subject, avoid_ids[])`
   - Database provides: question content, correct answer, explanation
   - Status: Ready — Quiz can load anytime

2. **Timer System** (TIER 1, ✅ Designed)
   - Quiz requests: `start_timer(30 seconds)`
   - Timer provides: countdown + auto-submit signal at 0s
   - Status: Ready — 30s timer is core mechanic

3. **Map System** (TIER 1, ✅ Designed)
   - Map sends: `location_reached(location_id, difficulty_level)`
   - Quiz triggered by Map signal
   - Status: Ready — location trigger is entry point

**Downstream Dependencies (Phụ thuộc vào Quiz):**

1. **Resource Management** (TIER 2, Not Yet Designed)
   - Quiz sends: `award_resource(team_id, resource_type, amount)` if correct
   - Resource Management receives: wood/stone/iron awards
   - Data contract: Must expect (wood: 20, stone: 21, iron: 19.5) per correct answer
   - Status: Pending — will design next

2. **Combat System** (TIER 3, Not Yet Designed)
   - Quiz sends: `castle_capture_attempt(team_id, castle_id, is_correct)`
   - Combat handles: ATK vs DEF resolution
   - Data contract: if is_correct=TRUE, NEUTRAL castles auto-capture
   - Status: Pending

3. **Occupancy/Castle System** (TIER 3, Not Yet Designed)
   - Quiz sends: Castle ownership changes
   - Data contract: Must track castle owner after Quiz result
   - Status: Pending

4. **UI/HUD System** (TIER 2, Not Yet Designed)
   - Quiz sends: question display data (text, options, timer)
   - UI renders quiz UI
   - Data contract: Must show 4 options, countdown timer, result feedback
   - Status: Pending

5. **Anti-cheat System** (TIER 4, Not Yet Designed)
   - Quiz sends: quiz event logs (response time, answer choice, timestamp)
   - Anti-cheat monitors: suspicious patterns
   - Data contract: Must include response_time (ms), player_id, question_id
   - Status: Pending

**Data Flow Diagram:**
```
Map System
    ↓ (location_reached + difficulty)
Quiz System
    ├→ Questions Database (load question)
    ├→ Timer System (30s countdown)
    ├→ UI/HUD (display question)
    └→ (auto-submit at timer=0)
         ↓ (validate answer)
         ├→ Resource Management (award resources)
         ├→ Combat System (castle capture)
         ├→ Occupancy System (update owner)
         └→ Anti-cheat System (log event)
```

**Hard vs Soft Dependencies:**
- **Hard**: Questions Database, Timer System, Map System (Quiz cannot function without these)
- **Soft**: Resource Management, Combat, Occupancy (Quiz can exist standalone, but game needs these downstream)

---

## 7. Tuning Knobs

**1. TIMER_DURATION:**
- **Default**: 30 seconds
- **Range**: 20-45 seconds
- **Tác dụng**: Cao hơn → dễ hơn. Thấp hơn → challenging hơn
- **Recommended**: Keep at 30s (matches time pressure pillar)

**2. DIFFICULTY_DISTRIBUTION:**
- **Resource locations**: Wood (40% Easy), Stone (40% Medium), Iron (20% Hard)
- **Range**: Easy 20%-60%, Medium 20%-60%, Hard 10%-40%
- **Tác dụng**: More Easy → easier game. More Hard → challenging
- **Castle/Vault**: Fixed (not tunable)

**3. QUESTION_REPEAT_POLICY:**
- **Default**: No repeats within same match
- **Options**: No repeats (current) | Allow repeats | Never repeat
- **Recommended**: Keep "No repeats in match" (novelty + question count balance)

**4. AUTO_SUBMIT_BEHAVIOR:**
- **Default**: Auto-submit "no_answer" if timer expires
- **Options**: Auto-submit no answer (current) | Force selection | Cancel quiz
- **Recommended**: Keep auto-submit (matches Skill Expression)

**5. EXPLANATION_VISIBILITY:**
- **Default**: Show explanation immediately after submit
- **Options**: Show immediately (current) | Hide until match end | Never show
- **Recommended**: Show immediately (Educational Value pillar)

**6. RESPONSE_TIME_THRESHOLD (Anti-cheat):**
- **Default**: Flag response_time < 500ms (suspiciously fast)
- **Range**: 200ms - 1000ms
- **Recommended**: 500ms (human reaction + click validation)

**7. RESULT_DISPLAY_TIME:**
- **Default**: Show result for 3 seconds, then auto-close
- **Range**: 1-5 seconds
- **Recommended**: 3 seconds (balance learning + pacing)

**8. MULTIPLE_CHOICE_COUNT:**
- **Default**: 4 options (A, B, C, D)
- **Range**: Fixed 4 (not tunable - questions authored with 4 options)

---

## 8. Acceptance Criteria

**Question Display & Loading:**

1. ✅ Question loads from Database within 500ms
2. ✅ Question text displays (Vietnamese, plain text or markdown)
3. ✅ All 4 options visible (A, B, C, D)
4. ✅ No questions repeat within same match (avoid_ids list working)

**Timer Mechanics:**

5. ✅ Timer starts at 30.00 seconds and counts down accurately
6. ✅ Countdown updates every frame (visible in UI)
7. ✅ When timer = 0.00, auto-submit triggers immediately
8. ✅ If player selected option → auto-submit that option
9. ✅ If player didn't select → auto-submit "no_answer"
10. ✅ Player cannot change answer after timer = 0 (locked)

**Answer Selection:**

11. ✅ Each option (A, B, C, D) is clickable
12. ✅ Click registers within 50ms
13. ✅ Selected option highlighted visually
14. ✅ Player can change answer before timeout (last click counts)
15. ✅ Rapid-clicking doesn't cause errors or double-submit

**Validation & Results:**

16. ✅ Correct answer validated against question.correct_answer
17. ✅ Binary result: CORRECT or INCORRECT (no partial credit)
18. ✅ Server validates (client → server for authoritative result)
19. ✅ "✓ CORRECT!" displays in green
20. ✅ "✗ INCORRECT" displays in red
21. ✅ Explanation visible after validation
22. ✅ Result auto-closes after 3 seconds

**Reward Dispatch:**

23. ✅ Wood location correct → award_resource(team, wood, 20) sent
24. ✅ Stone location correct → award_resource(team, stone, 21) sent
25. ✅ Iron location correct → award_resource(team, iron, 19.5) sent
26. ✅ Any incorrect → award_resource(team, X, 0) sent
27. ✅ Castle correct → castle_capture_attempt(team, castle_id, TRUE) sent
28. ✅ Knowledge Vault correct → vault_key_capture(team, key_rank, TRUE) sent

**Multi-player Scenarios:**

29. ✅ Multiple players at same location trigger separate quizzes
30. ✅ Player A correct & Player B incorrect processed independently
31. ✅ Multiple players at vault → key assignment by timestamp order

**Edge Cases:**

32. ✅ Quiz paused when host pauses match
33. ✅ Quiz cancelled when Match Timer expires
34. ✅ No answer selected → auto-submit "no_answer" (INCORRECT)

**Performance:**

35. ✅ Question load time < 500ms
36. ✅ Validation latency < 200ms
37. ✅ Timer accuracy ±100ms

**UI/UX:**

38. ✅ Question text wraps correctly (no overflow)
39. ✅ All 4 options visible (no scrolling needed)
40. ✅ Font size readable (1080p, mobile)
41. ✅ Timer display clear (MM:SS format, large font)
42. ✅ Contrast meets accessibility standards (WCAG AA)

**Anti-cheat Logging:**

43. ✅ Each submission logs: (player_id, question_id, choice, timestamp, response_time)
44. ✅ Logs sent to Anti-cheat System
45. ✅ Suspicious patterns (response_time < 500ms) logged for review

**Cross-system Integration:**

46. ✅ Quiz only triggers on Map.location_reached signal
47. ✅ Quiz respects difficulty_level from Map
48. ✅ Quiz requests start_timer(30) from Timer System
49. ✅ Quiz requests question from Questions Database
50. ✅ No questions repeat (avoid_ids parameter working)

---

## 9. Open Questions

**1. Answer Validation (Client vs Server):**
- ✅ **ĐÃ GIẢI QUYẾT**:
  - Client-side: Quiz displays question, player selects option, client shows "✓ CORRECT" immediately for feedback
  - Server-side: Server validates answer vs correct_answer (source of truth)
  - If mismatch: Server result wins, client UI corrects
  - Rationale: Client feedback for UX responsiveness, server validation for fairness + anti-cheat
- Owner: UI Programmer + Network Programmer

**2. Multiple Players at Same Location:**
- ✅ **ĐÃ GIẢI QUYẾT**:
  - Each player triggers separate quiz instance (different questions)
  - Both can answer correctly and both receive rewards
  - Resource locations don't "lock" — always available
  - Rationale: Fairness + opportunity for all teams
- Owner: Game Designer

**3. Energy Loss on Incorrect Answer:**
- ✅ **ĐÃ GIẢI QUYẾT**:
  - Energy consumed only by movement (Map System responsibility)
  - NO additional energy penalty for answering incorrectly
  - If wrong → loses energy + gains nothing (net loss)
  - Rationale: Risk/reward tension without double-punishment
- Owner: Game Designer

**4. Question Repetition Policy:**
- ✅ **ĐÃ GIẢI QUYẾT**:
  - No repeat within same match (10 min, ~20 quizzes max)
  - Questions can repeat between matches (acceptable)
  - Database tracks avoid_ids list per match
  - Rationale: Fresh feeling each match, avoids memorization within session
- Owner: Questions Database Designer

**5. Auto-submit Behavior:**
- ✅ **ĐÃ GIẢI QUYẾT**:
  - If timer expires and no selection → auto-submit "no_answer"
  - "no_answer" counts as INCORRECT
  - No partial credit for indecision
  - Rationale: Punishes hesitation, rewards decisive action (Skill Expression)
- Owner: Game Designer

**6. Pause/Resume Handling:**
- ✅ **ĐÃ GIẢI QUYẾT**:
  - If Quiz running and host pauses → Quiz pauses (timer frozen)
  - Question still visible, but cannot submit
  - Host resumes → Quiz timer resumes from paused point
  - Rationale: Prevents cheating, maintains progress
- Owner: Timer System Designer

**7. Match Timer Expiry During Quiz:**
- ✅ **ĐÃ GIẢI QUYẾT**:
  - If Match Timer = 0:00 while Quiz running → Quiz CANCELLED
  - No submission, no reward/penalty
  - Quiz result NOT counted in stats
  - Rationale: Fairness — incomplete quizzes don't affect final score
- Owner: Match State Machine Designer

**8. Resource Reward Amounts:**
- ✅ **ĐÃ GIẢI QUYẾT**:
  - Wood: 20 units (Easy location)
  - Stone: 21 units (Medium location)
  - Iron: 19.5 units (Hard location)
  - (FROM Map System balanced reward formula)
  - ⚠️ **FLAGGED FOR BALANCE CHECK**: During Resource Management design, verify these rewards allow meaningful weapon/defense purchases
- Owner: Economy Designer

**9. Question Difficulty Per Location:**
- ✅ **ĐÃ GIẢI QUYẾT**:
  - Wood → Easy | Stone → Medium | Iron → Hard
  - Castle → Medium | Knowledge Vault → Max
  - Difficulty assigned by Map System, not Quiz self-determination
  - Rationale: Map System knows location properties
- Owner: Game Designer

**10. Knowledge Vault Key Assignment Order:**
- ✅ **ĐÃ GIẢI QUYẾT**:
  - Multiple players reach vault → all quiz in parallel
  - 1st correct → Gold Key | 2nd correct → Stone Key | 3rd correct → Wood Key
  - Based on submit timestamp (ascending)
  - Rationale: Reward speed of correct answers (Skill Expression)
- Owner: Map System Designer + Quiz System coordination
