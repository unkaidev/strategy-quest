# StrategyQuest — Game Concept Document

---

## 1. Overview

**StrategyQuest** là một hybrid game kết hợp **RPG + Puzzle + Real-time Strategy**, được thiết kế cho học sinh/sinh viên. Người chơi chia thành các đội (3 người/đội) và cạnh tranh nhau để chiếm đóng lâu đài trên bản đồ isometric. Để khai thác tài nguyên và công thủ lâu đài, đội phải trả lời các câu hỏi trắc nghiệm (đa môn). Game kết hợp 3 yếu tố:
- **Thông minh** (trả lời câu hỏi chính xác → tài nguyên)
- **Chiến lược** (quản lý tài nguyên, quyết định mua vũ khí hay xây phòng thủ)
- **Tốc độ** (real-time, 10 phút/hiệp, best-of-3)

---

## 2. Player Fantasy

Người chơi muốn cảm nhận:
- **"Tôi thắng vì tôi thông minh AND có chiến lược tốt"** — không phải may mắn
- **"Tôi là một tướng chiến lược"** — quyết định từng nước đi ảnh hưởng đến kết quả
- **"Mỗi quyết định đều quan trọng"** — mua Fence hay tiết kiệm? Tấn công hay phòng thủ?
- **"Tôi học được thứ gì đó thực tế"** — câu hỏi dạy kiến thức, không phải random

---

## 3. Target Audience

- **Primary**: Học sinh/sinh viên (13-25 tuổi)
- **Context**: Chơi trong lớp học hoặc ngoài giờ với bạn bè
- **Motivation**: Giải trí + giáo dục (giáo viên có thể treo thưởng)
- **Skill Level**: Các game thích thử thách chiến lược, không cần reflexes cao

---

## 4. Core Gameplay Loop

### 4.1 30-Second Loop (Moment-to-Moment)

Người chơi **trả lời 1 câu hỏi trắc nghiệm**.

**Quy trình:**
1. Đội chọn một bãi khai thác hoặc lâu đài trên bản đồ
2. Một câu hỏi trắc nghiệm xuất hiện
3. Đội có **tối đa 30 giây** để trả lời
4. **Nếu đúng**: Nhận tài nguyên (hoặc vàng nếu là lâu đài)
5. **Nếu sai**: Không nhận gì, phải chọn địa điểm khác

**Cảm giác**: Không bắt buộc trả lời câu hỏi khó. Bạn có thể **bypass** bằng chiến lược (kiếm tài nguyên từ câu dễ → mua vũ khí → tấn công).

---

### 4.2 5-Minute Loop (Short-term Goals)

Đội quản lý **tài nguyên và chiến lược** để xây dựng hoặc tấn công.

**Quy trình:**
1. Trả lời nhiều câu hỏi để tích lũy tài nguyên (gỗ, đá, sắt)
2. Sử dụng tài nguyên để:
   - **Xây phòng thủ** (Fence, Wood Wall, Stone Wall, Legend Wall) — nếu đang giữ lâu đài
   - **Mua vũ khí** (Ballista, Catapult, Cannon) — để tấn công lâu đài của đối thủ
3. Tấn công hoặc phòng thủ dựa trên tình hình trận đấu

**"One more round" feeling**: "Thêm 30 giây nữa tôi có đủ tài nguyên để mua vũ khí" → "Thêm 1 phút nữa tôi có thể chiếm lâu đài"

---

### 4.3 Session Loop (10 Minutes / 1 Hiệp)

Một hiệp kéo dài **10 phút** — từ khi bắt đầu đến khi kết thúc, xếp hạng các đội dựa trên:
1. **Vàng** (từ lâu đài)
2. **Sắt** (từ bãi khai thác)
3. **Đá** (từ bãi khai thác)
4. **Gỗ** (từ bãi khai thác)

**Đội có tài nguyên nhiều nhất → Thứ hạng cao**

---

### 4.4 Full Match Loop (30 Minutes / Best-of-3)

**Định dạng**: 3 hiệp, thắng 2 hiệp là thắng chung cuộc.

- Hiệp 1: 10 phút (bản đồ 1)
- Hiệp 2: 10 phút (bản đồ 2 hoặc reset bản đồ 1)
- Nếu cần Hiệp 3: 10 phút (quyết định)

**Progressional Feeling**: Mỗi hiệp, các đội học được chiến lược tốt hơn từ hiệp trước.

---

### 4.5 Player Motivation (Self-Determination Theory)

| Yếu tố | Cách game thể hiện |
|--------|------------------|
| **Autonomy** (Tự chủ) | Bạn chọn cách chơi: trả lời quiz hay dùng chiến lược bypass? Mua phòng thủ hay vũ khí? |
| **Competence** (Thành thạo) | Trả lời đúng câu hỏi → skill được thể hiện. Quản lý tài nguyên tốt → chiến lược hiệu quả → thắng. |
| **Relatedness** (Kết nối) | Chơi với bạn bè (team 3 người). Phải trao đổi chiến lược với nhau. Cảm giác "chúng ta cùng một đội". |

---

## 5. Game Pillars & Anti-Pillars

### 5.1 Pillars (4 Trụ Cột)

| Trụ Cột | Định nghĩa | Design Test |
|---------|-----------|------------|
| **Strategic Depth** | Chiến lược là vua. Người chơi thắng vì quyết định thông minh, không phải may mắn. | Nếu phải chọn giữa thêm RNG hay cải thiện depth → chọn depth. |
| **Skill Expression** | Kiến thức (quiz) + Chiến thuật (quản lý) đều quan trọng như nhau. Cả hai cách chơi (quiz-first hoặc strategy-first) đều có thể thắng. | Nếu phải chọn giữa may mắn hay skill → chọn skill. |
| **Accessible Complexity** | Game dễ học (trắc nghiệm đơn giản) nhưng sâu để chơi (chiến lược phức tạp). Người mới có thể chơi được, người cũ vẫn tìm được depth. | Nếu phải chọn giữa đơn giản hay sâu → chọn vừa cả hai. |
| **Educational Value** | Câu hỏi dạy gì đó thực tế (kiến thức Toán, Lịch sử, Khoa học, v.v.). Không phải random. | Nếu phải chọn giữa fun hay dạy học → chọn vừa cả hai. |

### 5.2 Anti-Pillars (5 Những Gì KHÔNG Làm)

1. ❌ **Không có RNG/Random loot mạnh** — Phá vỡ Strategic Depth. Tài nguyên từ quiz đúng/sai, không phải random drop.
2. ❌ **Không có cosmetic grinding** — Game không cần grind cosmetics. Mục tiêu là giáo dục + giải trí ngắn hạn.
3. ❌ **Không có pay-to-win** — Phá vỡ Skill Expression. Tất cả đội đều bắt đầu công bằng.
4. ❌ **Không có fake/misleading questions** — Phá vỡ Educational Value. Câu hỏi phải chính xác, dạy kiến thức thực.
5. ❌ **Không có violence/mature content** — Đối tượng là học sinh. Toàn bộ nội dung phải an toàn và phù hợp độ tuổi.

---

## 6. MDA Analysis (Mechanics → Dynamics → Aesthetics)

| Tầng | Chi tiết |
|-----|---------|
| **Mechanics** | Quiz (trắc nghiệm) + Quản lý tài nguyên (mua phòng thủ/vũ khí) + Occupancy (chiếm/mất lâu đài) + Turn-based selection (chọn bãi/lâu đài) |
| **Dynamics** | Tính toán tối ưu ("tôi nên trả lời câu khó hay câu dễ?"), Pressure (10 phút mau lắm), Bluffing (đối thủ không biết tài nguyên thực của tôi), Tactical positioning (lâu đài nào tôi giữ?) |
| **Aesthetics** | Challenge (phải thông minh), Strategy (phải tính toán), Competition (tranh đua), Narrative (chiếm lâu đài như một tướng chiến lược) |

---

## 7. Mechanics Summary

### 7.1 Tài Nguyên (Resources)

| Tài nguyên | Nơi nhận | Đơn vị cơ bản | Tác dụng |
|-----------|---------|------------|---------|
| **Gỗ** | Bãi khai thác | 30 đv/30s | Xây phòng thủ, mua vũ khí |
| **Đá** | Bãi khai thác | 15 đv/30s | Xây phòng thủ, mua vũ khí |
| **Sắt** | Bãi khai thác | 5 đv/30s | Xây phòng thủ, mua vũ khí |
| **Vàng** | Lâu đài (khi sở hữu) | 5 đv/30s | Xếp hạng cuối hiệp |

### 7.2 Bãi Khai Thác (Resource Points)

- **Số lượng**: 6 bãi trên bản đồ
- **Cơ chế**: Mỗi bãi có 3 câu hỏi trắc nghiệm (tương ứng 3 loại tài nguyên: gỗ, đá, sắt)
- **Trả lời đúng**: +30 đv gỗ (hoặc +15 đá, +5 sắt) cho mỗi 30 giây
- **Trả lời sai**: Không nhận gì, bãi vẫn tồn tại
- **Chiếm đóng**: Không cần chiếm, các đội có thể khai thác cùng một bãi

### 7.3 Lâu Đài (Castles)

- **Số lượng**: 3 lâu đài trên bản đồ
- **Cơ chế**: Mỗi lâu đài có 1 câu hỏi (độ khó cao)
- **Chiếm đóng**:
  1. Trả lời đúng câu hỏi → Chiếm lâu đài
  2. Câu hỏi thay đổi khi có đội chiếm mới
  3. Khi sở hữu, nhận +5 vàng mỗi 30 giây
  4. Các đội khác có thể tấn công để chiếm

### 7.4 Phòng Thủ (Defense Items)

Đội giữ lâu đài có thể xây **1 phòng thủ tại một thời điểm**. Phải hủy cái cũ để xây cái mới.

| Phòng thủ | DEF | Chi phí | Tác dụng |
|----------|-----|--------|---------|
| **Fence** | +200 | 200 gỗ, 50 đá | Rẻ, bảo vệ cơ bản |
| **Wood Wall** | +1000 | 1000 gỗ, 100 đá, 100 sắt | Trung bình |
| **Stone Wall** | +3000 | 200 gỗ, 1000 đá, 200 sắt | Mạnh |
| **Legend Wall** | +8000 | 1000 gỗ, 2000 đá, 1000 sắt | Cực mạnh, tốn nhiều tài nguyên |

### 7.5 Vũ Khí (Attack Weapons)

Dùng một lần để tấn công và phá phòng thủ.

| Vũ khí | ATK | Chi phí | Tác dụng |
|--------|-----|--------|---------|
| **Ballista** | +1000 | 1500 gỗ, 200 sắt | Tấn công yếu |
| **Catapult** | +3000 | 400 gỗ, 1500 đá, 300 sắt | Tấn công trung bình |
| **Cannon** | +8000 | 500 gỗ, 2500 đá, 1800 sắt | Tấn công cực mạnh |

**Cơ chế tấn công:**
- ATK ≥ DEF → Chiếm lâu đài
- ATK < DEF → Tấn công thất bại, vũ khí bị mất

### 7.6 Thông Tin Công Khai (Perfect Information)

Mỗi đội **đều biết**:
- Lượng tài nguyên của các đội khác (gỗ, đá, sắt, vàng)
- Sức phòng thủ của mỗi lâu đài
- Ai giữ lâu đài nào
- Thời gian còn lại

→ Tạo cơ hội cho **bluffing** và **strategic reading**.

---

## 8. Quiz System (Câu Hỏi)

### 8.1 Nội Dung

- **Thể loại**: Đa môn (Toán, Lịch sử, Khoa học, Địa lý, v.v.)
- **Định dạng**: Trắc nghiệm 4 đáp án (A, B, C, D)
- **Độ khó**: Phụ thuộc vào **mạnh yếu của đội**
  - Nếu đội có nhiều tài nguyên → có thể bypass câu khó bằng vũ khí
  - Nếu đội thiếu tài nguyên → phải trả lời câu khó để tồn tại

### 8.2 Số Lượng Câu Hỏi

**Tính toán:**
- 1 hiệp = 10 phút = 600 giây
- Mỗi 30 giây = 1 câu hỏi
- 1 câu hỏi/đội/bãi → ~20 câu/đội/hiệp
- 3 đội → ~60 câu/hiệp (tính overlap)
- Best-of-3 (3 hiệp) → **~300 câu hỏi tối thiểu**

**Khuyến nghị**: Chuẩn bị **300-400 câu hỏi** để tránh lặp lại.

---

## 9. Networking & Multiplayer

### 9.1 Multiplayer Mode (Chính)

- **Kiểu**: Online multiplayer, 3 máy khác nhau qua internet
- **Vai trò**: 3 đội (A, B, C), mỗi đội 3 người = 9 người chơi/trận (hoặc 3 người chơi, 1 người/đội)
- **Server**: Cần backend server để:
  - Quản lý trạng thái trò chơi (bản đồ, tài nguyên, lâu đài)
  - Xử lý quiz submissions
  - Đồng bộ hóa real-time giữa 3 client
  - Xác thực câu trả lời

### 9.2 Test Mode (Solo)

- **Kiểu**: Single-player, test cơ chế
- **Mục đích**: Dev test core loop
- **Cấu trúc**: Người chơi vs 2 AI team (không cần AI thông minh, chỉ cần random moves)

---

## 10. Scope & Constraints

### 10.1 Technical Stack

| Thành phần | Giải pháp |
|-----------|---------|
| **Engine** | Godot 4.6 |
| **Rendering** | Pixel art 2D isometric |
| **Networking** | WebSocket (hoặc Godot's built-in networking) |
| **Backend** | Node.js / Python / Go (simple REST API + WebSocket) |
| **Database** | JSON files (MVP) → PostgreSQL (production) |

### 10.2 Art Style

- **2D Pixel Art Isometric** (như Might and Magic, Diablo)
- **Dễ làm một mình** — không cần 3D modeling
- **Tileset**: Cần tileset cho terrain, buildings, UI
- **Animation**: Cần animation cho **unit movement, building construction, effects**

### 10.3 Content Scope

| Thành phần | Số lượng |
|-----------|---------|
| **Bản đồ** | 1 (MVP) → 3-5 (full game) |
| **Bãi khai thác** | 6 per map |
| **Lâu đài** | 3 per map |
| **Câu hỏi** | 300-400 (chia thành môn học) |
| **UI screens** | Menu, Game, Results |

### 10.4 Development Time Estimate

| Phase | Thời gian (ước tính) |
|-------|------------------|
| **MVP** (core loop + 1 map + 30 Q) | 2-3 tuần |
| **Full content** (300 Q + 3 maps) | 1-2 tháng |
| **Polish + Networking** | 2-4 tuần |
| **Total** | 2-4 tháng (solo dev) |

---

## 11. Biggest Risks

| Risk | Impact | Mitigation |
|------|--------|-----------|
| **Networking Complexity** | CRITICAL | Bắt đầu với single-player MVP, sau đó thêm networking. Dùng solution đơn giản (WebSocket basic) trước. |
| **Quiz Content Creation** | HIGH | Tạo question template sớm, dùng script để import bulk. Có thể crowdsource từ giáo viên. |
| **Balancing Economy** | MEDIUM | Playtest nhiều, điều chỉnh chi phí vũ khí/phòng thủ dựa trên dữ liệu. |
| **UI Clarity** | MEDIUM | Playtest với người mới, đảm bảo tất cả thông tin rõ ràng. Hình ảnh > text. |
| **Real-time Sync** | HIGH | Test lag/desync scenarios. Cần robust state reconciliation. |

---

## 12. MVP Definition

**Minimum Viable Product** để test "core loop vui không":

- ✅ **1 bản đồ** (6 bãi + 3 lâu đài)
- ✅ **2 đội chơi** (hoặc 1 đội vs AI test)
- ✅ **30 câu hỏi** (test đủ cho 1-2 hiệp)
- ✅ **Animation đẹp** (movement, building placement, destruction)
- ✅ **UI hoạt động** (hiển thị tài nguyên, lâu đài, timer)
- ❌ Không cần: 3 đội, networking đầy đủ, 300 câu hỏi, polish tuyệt đối

**Target**: Có thể chơi một hiệp 10 phút đầy đủ với 2 đội (local hoặc simple networking).

---

## 13. Player Type Profile (Bartle + Quantic Foundry)

| Loại người chơi | Phù hợp? | Lý do |
|----------------|---------|------|
| **Achievers** | ✅ YES | Thắng/thua rõ ràng, xếp hạng |
| **Strategists** | ✅ YES | Deep strategy, resource management |
| **Explorers** | ⚠️ MAYBE | Map nhỏ, ít khám phá |
| **Competitors** | ✅ YES | PvP direct, real-time race |
| **Socializers** | ✅ YES | Team communication cần thiết |
| **Storytellers** | ❌ NO | Không có narrative |
| **Casual/Relaxers** | ❌ NO | Real-time pressure, 10 phút intense |

**Primary**: Achievers, Strategists, Competitors
**Secondary**: Socializers
**NOT for**: Casual players, story-focused players

---

## 14. Success Criteria

Game thành công khi:

1. ✅ **Core loop vui** — 2 người chơi cùng nhau 10 phút, cảm thấy "thêm nữa"
2. ✅ **Chiến lược rõ ràng** — Có 3+ cách chơi khác nhau mà đều có thể thắng
3. ✅ **Câu hỏi có ý** — Người chơi nói "tôi học được gì đó" sau trận
4. ✅ **Networking ổn định** — 3 client online đồng bộ được, <100ms latency
5. ✅ **Dễ setup** — Giáo viên có thể setup 1 trận trong 2 phút

---

## 15. Next Steps

1. **Run `/setup-engine godot 4.6`** → Configure Godot + engine reference docs
2. **Run `/design-review design/gdd/game-concept.md`** → Validate concept completeness
3. **Run `/map-systems`** → Decompose into individual systems (Quiz, Resource Management, Occupancy, Networking)
4. **Run `/design-system`** → Author detailed GDDs for each system
5. **Run `/prototype core-loop`** → Build MVP (1 map, 2 teams, 30 questions, local multiplayer)
6. **Run `/playtest-report`** → Gather feedback from test session
7. **Run `/sprint-plan`** → Plan first sprint (content creation, networking foundation)

---

## Appendix: Terminology

- **Hiệp (Round)**: 10 phút chơi
- **Trận (Match)**: Best-of-3 (30 phút tổng cộng)
- **Đội (Team)**: 3 người chơi (hoặc 1 người trong test mode)
- **Bãi (Resource Point)**: Khai thác tài nguyên
- **Lâu đài (Castle)**: Chiếm để kiếm vàng + điểm chiến lược
- **Phòng thủ (Defense)**: Xây để bảo vệ lâu đài
- **Vũ khí (Weapon)**: Mua để tấn công lâu đài
