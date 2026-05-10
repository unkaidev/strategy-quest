# StrategyQuest — Production Sprint Plan

**Last Updated**: 2026-04-06
**Status**: Active
**Phase**: Pre-Production → Production

---

## Constraints

| Yếu tố | Giá trị |
|--------|---------|
| Team | Solo dev + AI (Claude Code) |
| Timeline | 4 tuần (28 ngày) từ 2026-04-07 |
| Target | MVP playable — full build với networking |
| Engine | Godot 4.6.1-stable |
| Architecture | Server-authoritative từ ngày đầu |
| Networking | Godot ENet (built-in MultiplayerAPI) |

> **Nguyên tắc**: Networking được tích hợp từ Sprint 1 — không có "local-first" rồi thêm network sau.
> Mỗi system được build server-authoritative ngay từ đầu.

---

## Milestones

| Milestone | Ngày | Tiêu chí |
|-----------|------|---------|
| **M0** Setup Complete | 2026-04-08 | Godot project chạy được, 2 instances kết nối ENet thành công |
| **M1** Lobby Playable | 2026-04-14 | 3 client join lobby, chọn team, host start match |
| **M2** Core Loop Playable | 2026-04-21 | Quiz → Gold → Place Unit → Castle Capture hoạt động end-to-end |
| **M3** Combat Complete | 2026-04-24 | Weapon/Defense/Combat/Occupancy hoạt động đúng formula GDD |
| **M4** MVP Playable | 2026-05-05 | Full match từ LOBBY → RESULTS, UI đầy đủ, 1 lớp học thử được |

---

## Sprint 0 — Project Setup (Day 1–2: 2026-04-07 → 2026-04-08)

**Mục tiêu**: Nền tảng kỹ thuật sẵn sàng trước khi code gameplay.

### Tasks

| # | Task | GDD Reference | Done When |
|---|------|--------------|-----------|
| S0-1 | Khởi tạo Godot 4.6.1 project, cấu trúc thư mục theo `directory-structure.md` | CLAUDE.md | `src/`, `assets/`, `tests/` tồn tại |
| S0-2 | ENet server/client skeleton — host lắng nghe port 7777, client kết nối | networking-layer.md | 2 instances ping nhau được |
| S0-3 | Autoload singletons: `GameState`, `NetworkManager`, `AudioManager`, `SettingsManager` | Tất cả | Scene tree load không crash |
| S0-4 | Cấu hình GUT (Godot Unit Test) | technical-preferences.md | `gut_runner.tscn` chạy 0 test, 0 fail |
| S0-5 | Tạo `Startup.tscn` — màn hình "Host / Join" cơ bản | ui-hud-system.md | Click Host → start server; Click Join → connect |

**Milestone M0 check**: 2 instances kết nối ENet, thấy nhau trong log.

---

## Sprint 1 — Core Foundation (Week 1: 2026-04-09 → 2026-04-14)

**Mục tiêu**: Lobby hoạt động đầy đủ — player join, chọn team, host start.

### Tasks

| # | Task | GDD Reference | Done When |
|---|------|--------------|-----------|
| S1-1 | **Questions Database** — JSON loader, schema validation, 30 test questions | questions-database.md | `QuestionDB.get_random()` trả về question hợp lệ |
| S1-2 | **Map System** — isometric grid, 5 castle nodes, ownership data | map-system.md | Map render, mỗi castle có `owner_team_id` |
| S1-3 | **Timer System** — match timer + quiz timer, server tick, sync đến client | timer-system.md | Client hiển thị timer đúng với server ±0.5s |
| S1-4 | **Team Management** — player join, chọn team, player_session_id (UUID) | team-management.md | 3 client join, mỗi người chọn Đỏ/Xanh/Vàng, không trùng |
| S1-5 | **Match State Machine** — LOBBY state đầy đủ (ready, veto, host kick) | match-state-machine.md | Host thấy "Start" khi đủ người ready |
| S1-6 | **COUNTDOWN state** — 10s countdown sync, chuyển sang PLAYING | match-state-machine.md | Tất cả client đếm ngược đồng bộ |
| S1-7 | Unit test: Timer drift ≤ 0.5s sau 10 phút | technical-preferences.md | GUT pass |

**Milestone M1 check**: 3 client join lobby, chọn team, host start → COUNTDOWN.

---

## Sprint 2 — Gameplay Loop (Week 2: 2026-04-15 → 2026-04-21)

**Mục tiêu**: Vòng lặp cốt lõi hoạt động — Quiz → Gold → Đặt quân → Chiếm lâu đài.

### Tasks

| # | Task | GDD Reference | Done When |
|---|------|--------------|-----------|
| S2-1 | **Resource Management** — gold tick +5G/30s per castle, server-authoritative | resource-management.md | Gold tăng đúng, client sync, không desync |
| S2-2 | **Quiz System** — server gửi câu hỏi, client trả lời, server validate | quiz-system.md | Đúng → gold tick; Sai → không có gì |
| S2-3 | **Input System** — client đề xuất action → server validate → broadcast | input-system.md | Illegal action bị reject, hợp lệ được broadcast |
| S2-4 | **Spawn & Placement** — đặt unit lên castle, cost gold, server validate | spawn-placement.md | Unit xuất hiện trên map tất cả clients |
| S2-5 | **Match State Machine** — PLAYING state, PAUSED, early termination | match-state-machine.md | Host pause/resume, tất cả client sync |
| S2-6 | **RESULTS state** — match kết thúc khi hết giờ, hiển thị basic results | match-state-machine.md | Match end → RESULTS state |
| S2-7 | **Reconnect flow** — client disconnect → reconnect bằng player_session_id | networking-layer.md | Client reconnect nhận đúng state snapshot |
| S2-8 | Unit test: Quiz answer validation (đúng/sai/timeout) | quiz-system.md | GUT pass |
| S2-9 | Unit test: Gold pool không bao giờ âm | resource-management.md | GUT pass |

**Milestone M2 check**: End-to-end loop — Quiz → Gold → Đặt quân → Chiếm castle.

---

## Sprint 3 — Combat + Network (Day 15–18: 2026-04-22 → 2026-04-25)

**Mục tiêu**: Combat system hoàn chỉnh, network hardening.

### Tasks

| # | Task | GDD Reference | Done When |
|---|------|--------------|-----------|
| S3-1 | **Weapon/Defense Purchase** — mua vũ khí/phòng thủ, cost gold, server validate | weapon-defense.md | Purchase deduct gold đúng, persist trên castle |
| S3-2 | **Combat Resolution** — server tính công thức ATK vs DEF, kết quả broadcast | combat-resolution.md | Combat log đúng với formula GDD |
| S3-3 | **Occupancy System** — castle capture, token requirement, gold income tick | occupancy-system.md | Castle đổi màu đúng, gold income đúng |
| S3-4 | **Anti-cheat** — rate limiting (sliding window), sequence number validation | anti-cheat.md | Flood attack bị drop, cheat log ghi file |
| S3-5 | **State Snapshot** — full state sync khi client connect/reconnect | networking-layer.md | Snapshot ~2KB, client nhận đủ state |
| S3-6 | **Scoring & Ranking** — server tính score cuối, competition ranking | scoring-ranking.md | RESULTS hiển thị đúng thứ hạng |
| S3-7 | Unit test: Combat formula (ATK/DEF/random seed) | combat-resolution.md | GUT pass |
| S3-8 | Unit test: Occupancy token requirement | occupancy-system.md | GUT pass |

**Milestone M3 check**: Full match với combat hoạt động đúng formula.

---

## Sprint 4 — UI + Polish + Playtest (Week 4: 2026-04-26 → 2026-05-05)

**Mục tiêu**: MVP playable cho lớp học thử — UI đầy đủ, âm thanh, accessibility.

### Tasks

| # | Task | GDD Reference | Done When |
|---|------|--------------|-----------|
| S4-1 | **UI/HUD** — 7 screens: Lobby, Countdown, Game HUD, Quiz Overlay, Action Overlay, Pause, Results | ui-hud-system.md | Tất cả screens render đúng layout GDD |
| S4-2 | **Host View** — All Pending Actions panel, event log | ui-hud-system.md | Host thấy tất cả actions pending của 3 team |
| S4-3 | **Animation & Feedback** — unit tween, castle capture animation, quiz flash | animation-feedback.md | Priority queue hoạt động, không có animation chồng |
| S4-4 | **Audio System** — 5 music tracks, 9 SFX events, fade transition | audio-system.md | Music chuyển state đúng, SFX phát đúng event |
| S4-5 | **Settings System** — 3-tab Settings Screen (Accessibility/Audio/Network) | settings-system.md | Reset to Default hoạt động, persist qua restart |
| S4-6 | **Accessibility** — colorblind mode (4 options), text size preset (3 options) | accessibility.md | Hot-swap màu ngay lập tức, TRIM_ELLIPSIS khi overflow |
| S4-7 | **Match Log** — ghi `match_YYYYMMDD_HHMMSS.json` sau mỗi match | scoring-ranking.md | File tồn tại với đúng format sau match |
| S4-8 | **Cheat Log** — ghi `cheat_log_YYYYMMDD_HHMMSS.json` khi phát hiện vi phạm | anti-cheat.md | Cheat event được ghi, không auto-kick |
| S4-9 | **Playtest #1** — 1 giáo viên + 3 học sinh thử, ghi bug report | — | Bug list tạo trong `tests/playtest/` |
| S4-10 | **Bug fix sprint** — fix bugs từ playtest | — | 0 blocker bugs trước MVP release |

**Milestone M4 check**: Full match LOBBY → RESULTS với UI đầy đủ, 1 lớp học chơi được.

---

## Risk Register

| Rủi ro | Khả năng | Impact | Mitigation |
|--------|---------|--------|-----------|
| ENet sync phức tạp hơn dự kiến | Cao | Cao | Prototype ENet trong Sprint 0; nếu trễ, cắt Reconnect flow cho MVP |
| Animation system tốn thời gian | Trung bình | Thấp | Dùng placeholder (instant swap) trong Sprint 1-3, polish ở Sprint 4 |
| Quiz Database chưa đủ nội dung | Thấp | Trung bình | 30 test questions đủ cho MVP; content thật thêm sau |
| Solo dev burnout (4 tuần dày) | Trung bình | Cao | Stick to sprint scope; cắt Audio/Accessibility nếu thiếu thời gian |
| Godot 4.6 API khác training data | Trung bình | Trung bình | Luôn verify với `docs/engine-reference/godot/VERSION.md` trước khi code |

---

## Cut List (nếu trễ tiến độ)

Cắt theo thứ tự này — cắt item sau trước:

1. **Cheat Log file** → log ra console thay vì file
2. **Accessibility** → hardcode NORMAL + MEDIUM
3. **Audio System** → im lặng hoàn toàn
4. **Animation** → instant swap (không có tween)
5. **Reconnect flow** → drop player nếu disconnect

> **Không được cắt**: Quiz System, Resource Management, Combat, Occupancy, Team Management, Match State Machine, ENet networking, UI/HUD cơ bản.

---

## Sprint 5 — Design Gap Implementation (2026-04-29 → 2026-05-09)

**Mục tiêu**: Implement tất cả logic được bổ sung vào design docs trong session trước —
Movement System (mới), per-player contribution, Purchase+Veto flow đầy đủ, token transfer,
quiz pause, timer server-authoritative, và inventory cap.

### Tasks

| # | Task | File | GDD Reference | Ước tính | Done When |
|---|------|------|--------------|----------|-----------|
| S5-1 | **Movement System** — tạo mới `movement_system.gd`: energy pool (ENERGY_MAX=12), Dijkstra pathfinding, terrain costs, server-authoritative validate | `src/core/movement_system.gd` (mới) | movement-system.md | 2 ngày | `move_unit()` deduct energy đúng, Dijkstra trả cost đúng theo terrain; 3 instances không desync |
| S5-2 | **Per-player contribution tracking** — thêm `player_contribution` dict vào ResourceManager, update khi quiz đúng, reset khi match start | `src/core/resource_manager.gd` | resource-management.md §Formula 7 | 0.5 ngày | `get_highest_contributor()` trả đúng player_id; tie-break = min(session_id) |
| S5-3 | **Purchase + Veto full flow** — highest contributor propose, 10s veto window, auto-approve on timeout, IDLE gate | `src/core/weapon_defense.gd` | weapon-defense.md §Rule 4, 7 | 1.5 ngày | Propose → veto countdown → approve/reject hoạt động đúng trên 3 clients |
| S5-4 | **Token transfer trong Combat** — sau khi capture castle, chuyển token từ defender sang attacker theo occupancy-system.md §3 | `src/core/combat_system.gd` | occupancy-system.md §Formula 3 | 0.5 ngày | Capture event bao gồm token_transferred field; server log xác nhận |
| S5-5 | **Energy check trong InputSystem** — validate energy_cost trước khi approve_move, reject nếu không đủ | `src/core/input_system.gd` | movement-system.md §Formula 1 | 0.5 ngày | Move bị reject khi energy < cost; signal `move_rejected(player_id, "INSUFFICIENT_ENERGY")` phát |
| S5-6 | **Quiz pause integration** — quiz_system.gd subscribe match_paused/match_resumed, freeze timer, ẩn overlay hoàn toàn | `src/core/quiz_system.gd` | quiz-system.md §Edge Case 11 | 0.5 ngày | PAUSED → overlay hidden, timer frozen, submit disabled; RESUME → timer tiếp từ điểm dừng |
| S5-7 | **Server-authoritative quiz timer** — timer_manager.gd broadcast `quiz_timer_tick(quiz_id, remaining_ms)` mỗi giây | `src/core/timer_manager.gd` | timer-system.md §Open Question 1 | 1 ngày | Client nhận tick mỗi giây; reconnect nhận remaining_ms đúng |
| S5-8 | **Inventory cap enforcement** — weapon_defense.gd kiểm tra MAX_WEAPONS=3/MAX_DEFENSE=3 trước khi approve purchase | `src/core/weapon_defense.gd` | weapon-defense.md | 0.5 ngày | Purchase bị reject khi inventory đầy; error `INVENTORY_FULL` gửi về client |
| S5-9 | **Unit tests** — viết GUT tests cho tất cả formula mới: energy Dijkstra, contribution tracking, veto flow, token transfer | `tests/unit/test_movement.gd`, `test_contribution.gd`, `test_veto.gd` | Tất cả GDD mới | 1 ngày | GUT pass 100%, cover cả edge cases (energy=0, tie-break, disconnect mid-veto) |

**Tổng ước tính**: 8 ngày | **Buffer 20%**: 1.6 ngày | **Deadline thực tế**: 2026-05-09

### Thứ tự thực hiện (dependencies)

```
S5-1 (Movement) → S5-5 (Energy check in Input)
S5-2 (Contribution) → S5-3 (Purchase+Veto, dùng highest_contributor)
S5-6 (Quiz pause) → S5-7 (Quiz timer server-auth) [parallel ok]
S5-4 (Token transfer) [độc lập]
S5-8 (Inventory cap) [độc lập]
S5-9 (Tests) [sau tất cả]
```

### Definition of Done cho Sprint 5

- [ ] Tất cả 9 tasks hoàn thành
- [ ] GUT pass 100% (bao gồm S5-9)
- [ ] 3-client smoke test: movement + quiz pause + veto flow không crash
- [ ] Không có hardcoded gameplay value mới
- [ ] Design docs không có gap mới (gap count = 0)

---

## Definition of Done (per task)

- [ ] Code implement đúng với GDD (không deviation chưa được approve)
- [ ] Server-authoritative — client không tự tính state
- [ ] Unit test viết và pass (với GUT) cho mọi formula/business logic
- [ ] Không có hardcoded gameplay value — dùng constant hoặc config
- [ ] Chạy được trên 3 instances đồng thời mà không crash

---
