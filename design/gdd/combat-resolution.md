# Combat Resolution System

**Last Updated**: 2026-04-02 (In Design)  
**Status**: TIER 3 #2 | Currently designing

---

## 1. Overview

Hệ thống Combat Resolution quản lý quá trình giải quyết tấn công lâu đài — từ lúc team chọn vũ khí và mục tiêu đến khi xác định chiến thắng/thất bại. Hệ thống so sánh ATK (vũ khí) với DEF (phòng thủ) theo công thức locked: ATK > DEF = **chiếm**, ATK < DEF = **thất bại**, ATK = DEF = **quiz tiebreaker**. Token (Móng Thần Kim Quy, Chiếu Rời Đô, Bát Quái Đồ Hình) **phát hành từ kho tri thức lúc đầu trận**, một token per loại castle. Để chiếm lâu đài trung lập, team phải **sở hữu token matching** (Móng Thần Kim Quy để mở Thành Cổ Loa, Chiếu Rời Đô cho Thành Thăng Long, Bát Quái Đồ Hình cho Kinh Thành Huế). Lâu đài đã sở hữu không cần token — chỉ cần vũ khí mạnh hơn phòng thủ hoặc quiz tiebreaker. Attack yêu cầu **veto 10 giây** (team đồng ý). Khi chiếm thành công, vũ khí bị phá hủy, phòng thủ cũ bị phá hủy, token **chuyển sang team mới sở hữu castle**, và team bắt đầu nhận gold income.

---

## 2. Player Fantasy

Người chơi cảm thấy **giây phút hồi hộp** khi khởi xướng tấn công — họ xem attack preview (Ballista vs Stone Wall: "Sẽ thua"), thảo luận với đội, bấm xác nhận tấn công → veto window mở 10s → team bàn bạc "tấn công hay chờ?". Khi veto window đóng, combat bắt đầu **ngay lập tức** — Ballista bay về, va đá Stone Wall... **"Phòng thủ bảo vệ!"** — tấn công thất bại, Ballista phá hủy, team mất tài nguyên.

Nếu ATK = DEF (Catapult vs Stone Wall), **quiz tiebreaker kích hoạt** — người tấn công nhận câu quiz, 30 giây để trả lời. **Đúng → chiếm! Stone Wall phá hủy, team sở hữu lâu đài, bắt đầu nhận gold.** Sai → tấn công thất bại, token vẫn ở tay (chưa chiếm).

Khi chiếm **Thành Cổ Loa (castle trung lập)**, nếu team có **Móng Thần Kim Quy**, cảm giác **"chúng ta đã chuẩn bị được"** — từng trận chiếm castle trước để kiếm token, giờ cuối cùng có cơ hội sử dụng nó. Token **truyền tay** sang team mới → cycle lặp lại.

---

## 3. Detailed Rules

**Rule 1: Combat Initiation & Veto**
Attack yêu cầu:
- Team ở trạng thái **IDLE** (cả 3 cầu thủ không trong quiz, không tấn công, không phòng thủ)
- Bất kỳ cầu thủ nào bấm "Tấn công" → chọn **vũ khí từ kho** (phải có weapon ở trạng thái IN_INVENTORY)
- Chọn **mục tiêu**: castle cụ thể trên bản đồ (click vào castle)
- **Veto window**: 10 giây mở, hai cầu thủ còn lại thấy: "[Player Name] muốn tấn công [Castle Name] với [Weapon Name]. Đồng ý không?"
- **Nếu ≥1 veto**: yêu cầu **hủy**, vũ khí **quay về IN_INVENTORY** (không bị trừ)
- **Nếu 0 veto** (approve hoặc timeout): yêu cầu **phê duyệt**, combat bắt đầu

**Rule 2: Defense Snapshot**
Khi attack được phê duyệt, **defense value của lâu đài mục tiêu bị lock ngay lập tức**:
- Nếu castle không có defense: `castle_def = 0`
- Nếu castle có defense: `castle_def = defense.atk_value` (200, 1000, 3000, hoặc 8000)
- Defense mới mua trong 30s quiz tiebreaker **không ảnh hưởng** combat này (dùng defense cũ đã lock)

**Rule 3: Combat Resolution Formula**
```
weapon_atk = vũ khí được chọn (1000, 3000, hoặc 8000)
castle_def = DEF value locked (0, 200, 1000, 3000, hoặc 8000)

IF weapon_atk > castle_def:
  outcome = "CAPTURE"
  weapon.state = DESTROYED
  defense.state = DESTROYED

ELSE IF weapon_atk < castle_def:
  outcome = "FAIL"
  weapon.state = DESTROYED
  defense.state = SURVIVED

ELSE IF weapon_atk == castle_def:
  quiz_triggered = TRUE
  IF quiz_correct:
    outcome = "CAPTURE"
    weapon.state = DESTROYED
    defense.state = DESTROYED
  ELSE:
    outcome = "FAIL"
    weapon.state = DESTROYED
    defense.state = SURVIVED
```

**Rule 4: Quiz Tiebreaker (ATK = DEF)**
- **Quiz được gửi tới**: Player có **highest contribution** trong **attacker team** (consistent với Weapon/Defense Rule 4)
- **Timer**: 30 giây
- **Nếu đúng**: outcome = CAPTURE
- **Nếu sai hoặc timeout**: outcome = FAIL
- **Defender team**: hoàn toàn passive, không thể interfere

**Rule 5: Castle Neutral vs Owned**

**Castle Neutral (chưa ai sở hữu):**
- Yêu cầu **token matching** để chiếm:
  - Thành Cổ Loa yêu cầu Móng Thần Kim Quy
  - Thành Thăng Long yêu cầu Chiếu Rời Đô
  - Kinh Thành Huế yêu cầu Bát Quái Đồ Hình
- Nếu outcome = CAPTURE + token available: castle.owner = attacker_team, token → attacker_team, gold_income start
- Nếu outcome = CAPTURE + token NOT available: **combat fails** (error message: "Team cần [Token Name] để chiếm [Castle Name]")
- Nếu outcome = FAIL: castle vẫn neutral, vũ khí phá hủy, không đạt được gì

**Castle Owned (đã có chủ):**
- **Không cần token** — chỉ cần ATK > DEF hoặc quiz correct
- Nếu outcome = CAPTURE: 
  - new_owner = attacker_team
  - old_owner mất castle, mất gold_income, mất defense
  - token **chuyển từ old_owner → attacker_team**

**Rule 6: Weapon & Defense Destruction**
- **Weapon**: LUÔN bị DESTROYED sau attack (thắng hay thua đều mất)
- **Defense**: 
  - DESTROYED nếu outcome = CAPTURE
  - SURVIVED nếu outcome = FAIL

**Rule 7: Team State During Combat**
- **Attacker team**: LOCKED (không thể quiz, không thể mua, không thể tấn công khác) từ lúc confirm attack đến khi combat kết thúc (outcome known)
- **Defender team**: Có thể tiếp tục quiz, mua hàng (nhưng defense mới không ảnh hưởng combat này)
- **Other teams**: Không bị ảnh hưởng

**Rule 8: Post-Capture Event Chain**
Sau khi outcome = CAPTURE, thực thi theo thứ tự:
1. weapon.state = DESTROYED
2. defense.state = DESTROYED
3. castle.owner = attacker_team
4. Assign token (nếu castle neutral): `token_type = castle_type; attacker_team.tokens[token_type] = TRUE`
5. Update gold_income_rate (nếu castle owned): old_owner -= 5G/30s, attacker_team += 5G/30s
6. BROADCAST: "Đội [Name] chiếm [Castle Name]! +[Token Name]" (hoặc không mention token nếu đã sở hữu)

---

## 4. Formulas

**Formula 1: Combat Outcome Resolution**
```
weapon_atk = weapons_table[selected_weapon].atk_value
castle_def = defenses_table[target_castle.defense].def_value (locked at confirm time)

IF weapon_atk > castle_def:
  outcome = "CAPTURE"
ELSE IF weapon_atk < castle_def:
  outcome = "FAIL"
ELSE:  // weapon_atk == castle_def
  quiz_triggered = TRUE
  attacker_answer = quiz_response (player input, 30s window)
  IF attacker_answer == correct_answer:
    outcome = "CAPTURE"
  ELSE:
    outcome = "FAIL"
```

**Biến:**
- `weapon_atk` ∈ {1000, 3000, 8000}
- `castle_def` ∈ {0, 200, 1000, 3000, 8000}

**Ví dụ:**
- Ballista (1000) vs Fence (200): CAPTURE
- Ballista (1000) vs Stone Wall (3000): FAIL
- Catapult (3000) vs Stone Wall (3000): Quiz tiebreaker

---

**Formula 2: Token Requirement Check (Castle Neutral)**
```
IF castle.owner == NEUTRAL:
  required_token = token_type_for_castle
  
  IF attacker_team.tokens[required_token] == TRUE:
    token_check_result = PASS
  ELSE:
    token_check_result = FAIL
    combat_result = "BLOCKED - Team cần [Token Name]"
ELSE:
  token_check_result = PASS (không cần token nếu castle owned)
```

**Biến:**
- `castle.owner` ∈ {NEUTRAL, TEAM_A, TEAM_B, TEAM_C}
- `attacker_team.tokens[token_type]` ∈ {TRUE, FALSE}

**Ví dụ:**
- Tấn công Thành Cổ Loa (NEUTRAL) + outcome=CAPTURE:
  - Có Móng Thần Kim Quy: ✓ capture success, token chuyển
  - Không có: ✗ blocked, error message

---

**Formula 3: Highest Contributor in Attacker Team (Quiz Tiebreaker)**
```
quiz_responder = argmax(player_contribution[i] for i in attacker_team)

IF tie:
  quiz_responder = min(player_id)
```

**Biến:**
- `player_contribution[i]` = W+S+I lũy tích
- `attacker_team_contributors` = [p1_contrib, p2_contrib, p3_contrib]

**Ví dụ:**
- Player 1: 200, Player 2: 250 ✓, Player 3: 180
- Player 2 trả lời quiz

---

**Formula 4: Post-Capture Gold Income Update**
```
IF outcome == "CAPTURE":
  old_owner.gold_income_rate -= 5G/30s
  attacker_team.gold_income_rate += 5G/30s
```

**Biến:**
- `old_owner` = team sở hữu trước (null nếu neutral)
- `attacker_team` = team tấn công thành công

---

## 5. Edge Cases

**Edge Case 1: Attacker team vào quiz khi veto window mở**
- **Tình huống**: Veto window đang mở, Player 1 nhận quiz mới
- **Xử lý**: Veto window bị hủy ngay, vũ khí quay về IN_INVENTORY (không bị trừ)
- **Kết quả**: Attack loại bỏ, team trở lại IDLE

**Edge Case 2: Vũ khí bị trừ trước khi veto window đóng**
- **Tình huống**: Veto window mở, vũ khí bị destroy (combat khác)
- **Xử lý**: Veto window tiếp tục, khi đóng → check vũ khí. Nếu không IN_INVENTORY → attack hủy
- **Kết quả**: Attack hủy, team IDLE

**Edge Case 3: Defense thay đổi khi veto window mở**
- **Tình huống**: Defense là Stone Wall (3000) lúc confirm, defender mua Legend Wall (8000)
- **Xử lý**: Defense value lock từ confirm attack. Mới không ảnh hưởng. Combat dùng Stone Wall
- **Kết quả**: Attack diễn ra như plan, information chính xác

**Edge Case 4: Castle neutral bị chiếm bởi team khác khi veto window mở**
- **Tình huống**: Team A attack Thành Cổ Loa (neutral), lúc veto mở Team B chiếm nó
- **Xử lý**: Combat resolve, outcome check fail (castle không neutral hoặc token blocked)
- **Kết quả**: Attack hủy, thông báo "Lâu đài đã bị chiếm"

**Edge Case 5: Token bị chuyển đi khi attack diễn ra**
- **Tình huống**: Team A attack Thành Cổ Loa, lúc veto mở Team A mất token (Chiếu Rời Đô)
- **Xử lý**: Token check khi resolve (không lock token từ trước)
- **Kết quả**: CAPTURE fail, thông báo "Team mất token cần thiết"

**Edge Case 6: Simultaneous attacks cùng 1 castle**
- **Tình huống**: Team A + Team B cùng attack Thành Cổ Loa, outcome cả 2 = CAPTURE
- **Xử lý**: FIFO queue — veto window close sớm hơn resolves trước. Nếu cùng timestamp (cùng millisecond): server dùng RNG seed từ `server_timestamp_ms` để chọn thứ tự xử lý (reproducible, seed được log để debug).
- **Kết quả**: Team resolve trước thắng, Team resolve sau → fail

**Edge Case 7: Quiz tiebreaker — quiz responder disconnect**
- **Tình huований**: Catapult vs Stone Wall, Player 2 timeout/disconnect
- **Xử lý**: Quiz timer 30s chạy. Timeout → outcome = FAIL
- **Kết quả**: Attack thất bại, defense survive

**Edge Case 8: Castle neutral không có token (lỏng lẻo)**
- **Tình huống**: Thành Cổ Loa cần token, nhưng không team nào có
- **Xử lý**: Knowledge Vault phát hành đầu trận. Nếu missing → log error
- **Kết quả**: Ideally không xảy ra. Fallback: capture thành công, không assign token (log)
- **Token initial distribution**: Xem `occupancy-system.md §3 Formula 3` — Fisher-Yates shuffle với seed từ `match_id`, mỗi team nhận đúng 1 token khi match start.

---

## 6. Dependencies

**Upstream Dependencies (hệ thống phụ thuộc vào):**

1. **Weapon/Defense Purchase** (design/gdd/weapon-defense.md)
   - Cung cấp vũ khí: `get_weapon_atk(team_id, weapon_id)` → ATK value
   - Cung cấp defense: `get_castle_defense(castle_id)` → DEF value
   - Event: `weapon_selected(...)`, `attack_target_selected(...)`

2. **Resource Management** (design/gdd/resource-management.md)
   - Cung cấp token: `check_team_token(team_id, token_type)` → TRUE/FALSE
   - Cung cấp gold rate: `get_gold_income_rate(team_id)`
   - Event: `team_tokens_updated(...)`

3. **Map System** (design/gdd/map-system.md)
   - Cung cấp castle info: `get_castle_info(castle_id)` → {owner, location, defense}
   - Event: `castle_ownership_changed(...)`

4. **Input System** (design/gdd/input-system.md)
   - Capture veto votes từ 2 cầu thủ
   - Event: `veto_submitted(team_id, player_id, veto=bool)`
   - Deliver quiz tiebreaker

5. **Match State Machine** (design/gdd/match-state-machine.md)
   - Cung cấp team state: `get_team_state(team_id)`
   - Lock team: `set_team_state(team_id, ATTACKING)`
   - Event: `team_state_changed(...)`

6. **Quiz System** (design/gdd/quiz-system.md)
   - Deliver quiz question (30s tiebreaker)
   - Validate answer: `quiz_correct(question_id, answer)` → TRUE/FALSE

**Downstream Dependencies (hệ thống được phụ thuộc bởi):**

1. **Team Management** (TIER 3, chưa thiết kế)
   - Nhận: `team_tokens_updated(...)`, `team_state_changed(...)`

2. **Resource Management** (design/gdd/resource-management.md)
   - Nhận: `castle_ownership_changed(...)`, `castle_gold_income_updated(...)`
   - Nhận: `token_transferred(from_team, to_team, token_type)`

3. **Weapon/Defense Purchase** (design/gdd/weapon-defense.md)
   - Nhận: `weapon_destroyed(...)`, `defense_destroyed(...)`

4. **UI/HUD System** (TIER 4, chưa thiết kế)
   - Nhận: `show_veto_window_attack(...)`, `show_attack_preview(...)`, `show_quiz_tiebreaker(...)`
   - Nhận: `broadcast_combat_result(...)`

---

## 7. Tuning Knobs

| Thông Số | Default | Safe Range | Gameplay Impact |
|----------|---------|-----------|-----------------|
| **QUIZ_TIEBREAKER_DURATION_SECONDS** | 30 | 20 - 60 | Thời gian trả lời quiz ATK=DEF. 20s = gấp rút. 60s = đủ suy nghĩ. |
| **VETO_WINDOW_SECONDS_ATTACK** | 10 | 5 - 15 | Cửa sổ veto cho attack. [FIXED từ Input System] |
| **CASTLE_GOLD_INCOME_PER_INTERVAL** | 5 | 1 - 10 | Vàng/30s/castle sở hữu. [Locked từ Resource Management] |
| **DEFENSE_SNAPSHOT_TIMING** | confirm | — | Lock defense tại: confirm_attack (FIXED) |
| **TOKEN_TRANSFER_DELAY_MS** | 0 | 0 - 1000 | Delay capture→token transfer. Recommended: 0 |

---

## 8. Acceptance Criteria

**Combat Resolution & Outcomes:**
- [ ] Ballista (1000) vs Fence (200) → CAPTURE ✓
- [ ] Ballista (1000) vs Stone Wall (3000) → FAIL ✓
- [ ] Catapult (3000) vs Stone Wall (3000) → Quiz tiebreaker triggered ✓
- [ ] Cannon (8000) vs Legend Wall (8000) → Quiz tiebreaker triggered ✓
- [ ] Weapon_atk > castle_def → CAPTURE, weapon destroyed, defense destroyed
- [ ] Weapon_atk < castle_def → FAIL, weapon destroyed, defense survives
- [ ] Weapon_atk = castle_def → Quiz delivered, correct=CAPTURE, incorrect=FAIL

**Attack Initiation & Veto:**
- [ ] Bất kỳ player nào bấm "Tấn công" (không cần highest contributor)
- [ ] Chọn vũ khí → chọn mục tiêu castle → veto window mở 10s
- [ ] Nếu ≥1 veto: attack hủy, vũ khí quay về IN_INVENTORY
- [ ] Nếu 0 veto: attack phê duyệt → combat bắt đầu
- [ ] Team phải IDLE khi attack initiate

**Defense Snapshot & Timing:**
- [ ] Defense value lock tại thời điểm confirm attack
- [ ] Castle không có defense → castle_def = 0 (CAPTURE tự động)
- [ ] Defense mới mua trong 30s tiebreaker không ảnh hưởng

**Quiz Tiebreaker (ATK = DEF):**
- [ ] Quiz gửi tới: player có highest contribution trong attacker team
- [ ] Timer: 30 giây
- [ ] Correct answer → CAPTURE
- [ ] Incorrect / timeout → FAIL
- [ ] Defender team: passive (không interfere)

**Token System (Castle Neutral):**
- [ ] Thành Cổ Loa yêu cầu Móng Thần Kim Quy
- [ ] Thành Thăng Long yêu cầu Chiếu Rời Đô
- [ ] Kinh Thành Huế yêu cầu Bát Quái Đồ Hình
- [ ] outcome=CAPTURE + token available: token chuyển sang attacker ✓
- [ ] outcome=CAPTURE + token NOT available: BLOCKED, error message
- [ ] Castle owned: không cần token

**Weapon & Defense Destruction:**
- [ ] Weapon luôn bị DESTROYED sau attack
- [ ] Defense DESTROYED nếu outcome = CAPTURE
- [ ] Defense SURVIVED nếu outcome = FAIL

**Team State Management:**
- [ ] Attacker team LOCKED từ confirm → outcome known
- [ ] Defender team: có thể tiếp tục quiz, mua hàng
- [ ] Other teams: không bị ảnh hưởng
- [ ] Team state auto-release khi combat resolve

**Post-Capture Event Chain:**
- [ ] weapon.state = DESTROYED ✓
- [ ] defense.state = DESTROYED ✓
- [ ] castle.owner = attacker_team ✓
- [ ] Token assigned (if neutral) ✓
- [ ] Gold income updated ✓
- [ ] BROADCAST: "Đội [Name] chiếm [Castle Name]!"

**Concurrent Combat Handling:**
- [ ] FIFO queue: first veto-window-close resolves trước
- [ ] Simultaneous attacks cùng castle: first wins, second fails
- [ ] 1 team attack 2 castles: only first lock, second rejected

**Edge Cases:**
- [ ] [EC1] Attack hủy nếu attacker vào quiz khi veto mở
- [ ] [EC2] Attack hủy nếu weapon destroyed trước veto đóng
- [ ] [EC3] Defense mới không ảnh hưởng (snapshot locked)
- [ ] [EC4] Castle neutral bị chiếm: attack hủy
- [ ] [EC5] Token mất: attack fail
- [ ] [EC6] FIFO queue: 2 teams attack cùng castle, first wins
- [ ] [EC7] Quiz timeout = FAIL
- [ ] [EC8] Token missing (fallback): log error

---
