# Chiếm Đóng Lâu Đài (Castle Occupancy System)

**Last Updated**: 2026-04-03 (Approved)
**Status**: TIER 3 #3 | ✅ Approved

---

## 1. Overview

Hệ thống Chiếm Đóng Lâu Đài quản lý toàn bộ vòng đời sở hữu của 3 lâu đài — Thành Cổ Loa, Thành Thăng Long, Kinh Thành Huế — từ trạng thái trung lập ban đầu đến khi team chiếm và duy trì quyền sở hữu. Mỗi lâu đài có trạng thái sở hữu `{NEUTRAL, TEAM_A, TEAM_B, TEAM_C}` và một ô phòng thủ duy nhất. Hệ thống này là **nguồn thu nhập vàng chính** của trận đấu: mỗi lâu đài sở hữu mang lại +5 vàng mỗi 30 giây, tích lũy đến cuối trận để xác định tổng điểm. Castle chỉ chuyển chủ qua combat (không có cơ chế passive recovery hay forced loss) và **không bao giờ trở về NEUTRAL** sau khi đã bị chiếm lần đầu. Defense chỉ được xây dựng khi team đang sở hữu lâu đài (castle trung lập không có defense). Token (Móng Thần Kim Quy, Chiếu Rời Đô, Bát Quái Đồ Hình) được phát hành từ Kho Tri Thức lúc đầu trận và di chuyển theo quyền sở hữu lâu đài — ai giữ lâu đài thì giữ token. Tất cả thông tin sở hữu và gold income là **thông tin hoàn hảo** — tất cả team đều thấy.

---

## 2. Player Fantasy

Người chơi cảm thấy **sự hấp dẫn của việc kiểm soát lãnh thổ** — mỗi lâu đài chiếm được là một "đồng hồ đếm tiền" bắt đầu chạy. Nhìn thấy con số vàng tăng dần mỗi 30 giây từ Thành Cổ Loa tạo ra cảm giác **"đầu tư đang sinh lời"**. Khi đội địch chiếm lại Thành Thăng Long, cảm giác **"mất nguồn thu nhập"** thúc đẩy phản công ngay lập tức.

Token tạo ra **chiều sâu chiến lược**: Team A đang giữ Chiếu Rời Đô — họ là người duy nhất có thể tấn công Thành Thăng Long (neutral). Điều này tạo ra **quyền lực tạm thời** và buộc các team khác phải cướp token trước. Cảm giác **"mình đang bảo vệ thứ quan trọng"** khi xây Stone Wall vào Thành Cổ Loa — không chỉ bảo vệ castle, mà bảo vệ luôn gold income và token.

Cuối trận, bảng xếp hạng hiển thị tổng gold tích lũy — **"đội nào kiểm soát lâu đài lâu nhất thì thắng"**. Không phải ai chiếm nhiều nhất lúc kết thúc, mà là ai **duy trì được lâu nhất** qua cả trận.

---

## 3. Detailed Rules

**Rule 1: Castle Initial State**
Lúc match bắt đầu:
- Tất cả 3 lâu đài ở trạng thái **NEUTRAL** (`castle.owner = NEUTRAL`)
- Không có defense nào (`castle_def = 0`)
- Không ai nhận gold income từ lâu đài
- Kho Tri Thức phát hành 3 token: Móng Thần Kim Quy, Chiếu Rời Đô, Bát Quái Đồ Hình — mỗi token vào một **team ngẫu nhiên** lúc match start

**Rule 2: Ownership States & Transitions**
Mỗi castle có đúng 1 trong 4 trạng thái: `NEUTRAL | TEAM_A | TEAM_B | TEAM_C`

| Từ | Sang | Điều kiện |
|----|------|-----------|
| NEUTRAL | TEAM_X | Combat outcome = CAPTURE + có token matching |
| TEAM_X | TEAM_Y | Combat outcome = CAPTURE (không cần token) |
| TEAM_X | NEUTRAL | **KHÔNG XẢY RA** — castle không bao giờ về NEUTRAL sau khi chiếm |
| TEAM_X | LOCKED_BY_TEAM_Y | Veto window mở cho attack của Team Y vào castle này |
| LOCKED_BY_TEAM_Y | TEAM_Y | Combat outcome = CAPTURE |
| LOCKED_BY_TEAM_Y | TEAM_X | Combat outcome = FAIL hoặc veto cancel |

**LOCKED_BY_TEAM_X**: Trạng thái tạm thời — bắt đầu khi veto window mở, kết thúc khi combat resolve (CAPTURE hoặc FAIL) hoặc khi veto cancel. Trong thời gian lock, team khác không thể tấn công castle này.

Ownership transition là **ATOMIC** — xảy ra ngay lập tức khi combat kết thúc, không có delay.

**Rule 3: Gold Income per Ownership**
- Mỗi 30 giây (game tick), mỗi castle team đang sở hữu → **+5 vàng** vào gold pool của team
- Stacking tuyến tính: sở hữu 2 castles = +10G/30s, 3 castles = +15G/30s
- Gold income **start ngay lập tức** khi capture (không phải lúc tick tiếp theo)
- Gold income **stop ngay lập tức** khi mất castle
- Gold chỉ dùng **scoring** — không dùng để mua vũ khí/phòng thủ

**Rule 4: Token Lifecycle**
- **Đầu trận**: Kho Tri Thức phát 3 token cho 3 team ngẫu nhiên (1 token/team)
- **Khi chiếm castle NEUTRAL**: Token matching chuyển từ team đang giữ → attacker team
- **Khi chiếm castle OWNED**: Token chuyển từ old_owner → attacker team
- Token **persistent** (không mất, không hết hạn, không bị destroy)
- Token **không thể mua hay bán** — chỉ di chuyển qua capture

**Rule 5: Defense Lifecycle per Castle**
- **Castle NEUTRAL**: Không thể xây defense (castle_def = 0 mãi cho đến khi bị chiếm)
- **Castle OWNED**: Team sở hữu có thể mua và gắn defense (tối đa 1 active)
- **Defense upgrade**: Mua mới → cái cũ DESTROYED ngay lập tức, cái mới active
- **Defense on castle lost**: Khi bị chiếm → defense cũ DESTROYED tự động (không refund)
- **Attacker nhận castle trống**: castle_def = 0 sau capture (phải tự xây defense mới)

**Rule 6: Perfect Information**
Tất cả team thấy real-time:
- Ownership của từng castle (badge trên bản đồ)
- Gold income rate của từng team (G/30s)
- Gold pool hiện tại của từng team
- Token ai đang giữ
- Defense đang active trên từng castle

**Rule 7: Final Score**
- **Final score = tổng gold tích lũy** toàn trận (không phải gold lúc kết thúc)
- Gold chỉ cộng, không bao giờ trừ
- Team nhiều gold nhất = **Winner**
- Tie-break 1: team sở hữu nhiều castle hơn lúc kết thúc
- Tie-break 2: team có nhiều token hơn

---

## 4. Formulas

**Formula 1: Gold Income per Tick**
```
gold_income_tick(team) = 5 × count(castles where castle.owner == team)

Mỗi 30 giây:
  FOR each team:
    team.gold_pool += gold_income_tick(team)
```

**Biến:**
- `castle.owner` ∈ {NEUTRAL, TEAM_A, TEAM_B, TEAM_C}
- `team.gold_pool` = tổng gold tích lũy (≥ 0, không giảm)

**Phạm vi:** 0 (0 castle) → 15G/30s (3 castles)

**Ví dụ:** Team A: 2 castles → +10G/30s | Team B: 1 castle → +5G/30s | Team C: 0 → +0G

---

**Formula 2: Gold Income Update on Ownership Change**
```
ON castle_ownership_changed(castle_id, old_owner, new_owner):
  IF old_owner != NEUTRAL:
    old_owner.gold_income_rate -= 5
  new_owner.gold_income_rate += 5
  
  // Partial tick credit — chỉ cộng cho new_owner, không trừ old_owner
  elapsed = current_time - last_tick_time[castle_id]
  partial_gold = floor((elapsed / 30.0) * 5)  // dùng floor, không ceil
  new_owner.gold_pool += partial_gold
  
  // Reset tick timer để tránh double-count tại tick tiếp theo
  last_tick_time[castle_id] = current_time
```

**Bất biến:** `gold_pool` chỉ cộng, không bao giờ trừ — old_owner giữ nguyên gold đã tích lũy.

**Ví dụ:** Castle tick T=0. Team A mất lúc T=15 → gold_pool giữ nguyên. Team B nhận +2.5G ngay. Tick T=45 (30s sau capture): Team B nhận thêm +5G.

---

**Formula 3: Token Initial Distribution**
```
tokens = [MONG_THAN_KIM_QUY, CHIEU_ROI_DO, BAT_QUAI_DO_HINH]

// Fisher-Yates shuffle, seed = hash(match_id) để reproducible khi debug
rng.seed(hash(match_id))
Fisher_Yates_shuffle(tokens, rng)

FOR i IN [0, 1, 2]:
  teams[i].tokens.add(tokens[i])
```

**Bất biến:** Mỗi team nhận đúng 1 token — không có team nào nhận 2 hoặc 0.

**Ví dụ:** Match start: Team A → Chiếu Rời Đô | Team B → Bát Quái | Team C → Móng Thần

---

**Formula 4: Final Score**
```
final_score(team) = team.gold_pool  // total accumulated gold

ranking = sort(teams, descending)

IF tie: tie_break_1 = castle_count_at_end
IF still tie: tie_break_2 = token_count_at_end
IF still tie: tie_break_3 = team đạt điều kiện thắng sớm nhất (timestamp server)
IF still tie (cùng millisecond — cực kỳ hiếm): thứ tự TEAM_A > TEAM_B > TEAM_C
```

**Biến:** `gold_pool` = castle income tích lũy (chỉ cộng, không bao giờ trừ). Quiz chỉ cho gỗ/đá/sắt, không cho vàng.

---

## 5. Edge Cases

**Edge Case 1: Token distribution asymmetry lúc match start**
- **Tình huống**: Team A nhận token của castle có lợi thế nhất
- **Xử lý**: Intentional design — asymmetry ngẫu nhiên tạo thú vị chiến thuật
- **Kết quả**: Chấp nhận, không cần xử lý đặc biệt

**Edge Case 2: Team giữ tất cả 3 tokens nhưng không chiếm được castle**
- **Tình huống**: Team A gom được 3 tokens qua combat sớm nhưng tấn công thất bại
- **Xử lý**: Token chỉ là điều kiện cần, không đảm bảo capture. Không timeout, không phân phối lại.
- **Kết quả**: Valid game state — tokens tích lũy mà không chiếm được castle

**Edge Case 3: Match kết thúc giữa tick interval**
- **Tình huống**: Match end lúc T=75, tick cuối T=60. Team A sở hữu 2 castles.
- **Xử lý**: Partial tick credit tính khi match end. elapsed=15s → +2.5G × 2 = +5G cho Team A.
- **Kết quả**: Fair — thời gian sở hữu được tính đủ

**Edge Case 4: Hai team capture cùng castle trong cùng tick**
- **Tình huống**: Team A capture T=14.9s, Team B capture T=15.0s, tick T=15.0s
- **Xử lý**: FIFO — Team A sở hữu tại tick time → nhận gold. Team B sở hữu từ T=15.0+.
- **Kết quả**: Không double-counting gold

**Edge Case 5: Defense race condition sau capture**
- **Tình huống**: Team A capture T=10, muốn mua defense ngay T=10.01
- **Xử lý**: Post-capture chain phải complete trước: defense_destroyed → ownership_updated → defense_purchase_unlocked
- **Kết quả**: Sequential event chain — không overlap

**Edge Case 6: Match kết thúc khi combat đang diễn ra**
- **Tình huống**: Match timer hết lúc Team A đang trong veto/quiz
- **Xử lý**: Match end = hard stop. Combat hủy ngay. Final score = gold tại T=end + partial tick.
- **Kết quả**: Match end trumps all

**Edge Case 7: Team không chiếm được castle nào suốt trận**
- **Tình huống**: Team C thất bại mọi lần tấn công
- **Xử lý**: gold_pool = 0 (không có castle income). Quiz chỉ cho gỗ/đá/sắt, không bù được gold.
- **Kết quả**: Team C kết thúc với 0G — đây là hậu quả của việc không kiểm soát được lâu đài

**Edge Case 8: Token chain (castle đổi chủ nhiều lần)**
- **Tình huống**: Thành Cổ Loa: Vault→A→B→C (capture liên tiếp)
- **Xử lý**: Mỗi capture → token transfer atomic cùng ownership change. Token luôn đúng 1 team.
- **Kết quả**: Token chain hoạt động đúng theo ownership

---

## 6. Dependencies

**Upstream (hệ thống này phụ thuộc vào):**

1. **Combat Resolution** (design/gdd/combat-resolution.md)
   - Cung cấp outcome để trigger ownership change
   - Event: `castle_captured(castle_id, attacker_team_id, old_owner_id)`

2. **Resource Management** (design/gdd/resource-management.md)
   - Nhận gold income update: `update_gold_income(team_id, delta_G_per_30s)`
   - Nhận token assignment: `assign_token(team_id, token_type)`

3. **Spawn & Placement** (design/gdd/spawn-placement.md)
   - Cung cấp castle data lúc init: `get_castle_list()` → [{id, type, location}]
   - Event: `match_started(castle_list)`

4. **Timer System** (design/gdd/timer-system.md)
   - Cung cấp 30s tick: `on_gold_tick()`
   - Cung cấp elapsed time: `get_elapsed_since(last_tick_time)` → giây

5. **Match State Machine** (TIER 3, chưa thiết kế)
   - Cung cấp match end event: `on_match_end()` → trigger final score + partial tick

**Downstream (hệ thống được phụ thuộc bởi):**

1. **Combat Resolution** (design/gdd/combat-resolution.md)
   - Nhận: `get_castle_owner(castle_id)`, `get_team_tokens(team_id)`

2. **Resource Management** (design/gdd/resource-management.md)
   - Nhận: `gold_income_updated(team_id, new_rate)`, `token_transferred(...)`

3. **Scoring & Ranking** (TIER 4, chưa thiết kế)
   - Nhận: `final_score(team_id, gold_pool, castle_count, token_count)`

4. **UI/HUD System** (TIER 4, chưa thiết kế)
   - Nhận: `castle_ownership_changed(...)`, `gold_income_updated(...)`, `token_transferred(...)`

---

## 7. Tuning Knobs

| Thông Số | Default | Safe Range | Gameplay Impact |
|----------|---------|-----------|-----------------|
| **GOLD_INCOME_PER_CASTLE** | 5 | 1 - 15 | Vàng/castle/30s. Thấp = quiz quan trọng hơn. Cao = castle quyết định trận. [Locked từ Resource Management] |
| **GOLD_TICK_INTERVAL_SECONDS** | 30 | 15 - 60 | Tần suất nhận gold. 15s = smooth. 60s = mỗi tick to hơn. |
| **TOKEN_DISTRIBUTION_MODE** | Random | Random / Fixed | Random = mỗi trận khác nhau (recommended). Fixed = predictable, ít chiến thuật. |
| **PARTIAL_TICK_ON_CAPTURE** | TRUE | TRUE / FALSE | Tính partial gold khi castle đổi chủ giữa tick. TRUE = fair. |
| **PARTIAL_TICK_ON_MATCH_END** | TRUE | TRUE / FALSE | Tính partial gold khi match kết thúc giữa tick. TRUE = fair. |
| **TIE_BREAK_1** | castle_count | castle_count / token_count | Tie-break khi gold bằng nhau. |
| **TIE_BREAK_2** | token_count | token_count / player_id | Tie-break khi cả gold lẫn castle_count bằng nhau. |

---

## 8. Acceptance Criteria

**Initial State:**
- [ ] Lúc match start, tất cả 3 castles có trạng thái NEUTRAL
- [ ] Lúc match start, tất cả 3 castles có castle_def = 0
- [ ] Kho Tri Thức phát 3 tokens ngẫu nhiên cho 3 teams (1 token/team)
- [ ] Không team nào nhận gold income lúc match start
- [ ] Tất cả teams thấy ownership, gold rate, tokens của nhau

**Ownership Transitions:**
- [ ] NEUTRAL → TEAM_X: chỉ xảy ra khi CAPTURE + có token matching
- [ ] TEAM_X → TEAM_Y: chỉ xảy ra khi CAPTURE (không cần token)
- [ ] Castle KHÔNG BAO GIỜ về NEUTRAL sau khi đã chiếm
- [ ] Ownership transition ATOMIC (ngay lập tức)
- [ ] Ownership badge cập nhật ngay trên bản đồ

**Gold Income:**
- [ ] +5G/30s per castle sở hữu (linear stacking)
- [ ] Gold income START ngay khi capture
- [ ] Gold income STOP ngay khi mất castle
- [ ] Partial gold credit đúng khi castle đổi chủ giữa tick
- [ ] Partial gold credit đúng khi match kết thúc giữa tick
- [ ] gold_pool chỉ cộng, không bao giờ giảm
- [ ] 0 castle → gold_income_rate = 0 (gold_pool không reset)

**Token System:**
- [ ] Móng Thần Kim Quy: required token để chiếm Thành Cổ Loa (khi NEUTRAL)
- [ ] Chiếu Rời Đô: required token để chiếm Thành Thăng Long (khi NEUTRAL)
- [ ] Bát Quái Đồ Hình: required token để chiếm Kinh Thành Huế (khi NEUTRAL)
- [ ] Token chuyển atomic cùng ownership khi capture
- [ ] Token chain A→B→C đúng khi castle đổi chủ liên tiếp
- [ ] Token không expire, không mất, không mua được

**Defense per Castle:**
- [ ] Castle NEUTRAL: không thể xây defense
- [ ] Castle OWNED: tối đa 1 defense active
- [ ] Defense upgrade: cũ DESTROYED ngay, mới active ngay
- [ ] Defense on castle lost: auto-DESTROYED (không refund)
- [ ] Attacker nhận castle trống (castle_def = 0 sau capture)

**Final Score:**
- [ ] Final score = tổng gold_pool tích lũy toàn trận
- [ ] Team nhiều gold nhất = Winner
- [ ] Tie-break 1: nhiều castle hơn lúc kết thúc
- [ ] Tie-break 2: nhiều token hơn lúc kết thúc
- [ ] gold_pool chỉ tăng từ castle income — quiz không cho vàng

**Edge Cases:**
- [ ] [EC1] Token distribution random mỗi match
- [ ] [EC2] 3 tokens nhưng thua combat = không chiếm được
- [ ] [EC3] Match end giữa tick → partial gold áp dụng
- [ ] [EC4] FIFO: capture T=14.9 nhận tick T=15, capture T=15.0 nhận tick sau
- [ ] [EC5] Post-capture chain complete trước khi defense purchase unlocked
- [ ] [EC6] Match end = hard stop, combat đang chạy bị hủy
- [ ] [EC7] Team 0 castle vẫn có gold từ quiz
- [ ] [EC8] Token chain hoạt động đúng

---
