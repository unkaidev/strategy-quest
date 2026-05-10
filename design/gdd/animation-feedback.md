# Animation & Feedback

**Last Updated**: 2026-04-04 (Approved)
**Status**: TIER 4 #3 | ✅ Approved

---

## Decisions Locked

| Gap | Quyết định |
|-----|-----------|
| G1 | Có character/unit di chuyển trên map — visual style tham khảo Heroes of Might and Magic |
| G2 | Quiz feedback: text + màu + animation nhỏ (bounce/flash) |
| G3 | Castle capture: badge đổi màu + animation cờ kéo lên |
| G4 | Screen shake nhẹ chỉ cho combat — không particle phức tạp (classroom context) |
| G5 | Priority queue — event quan trọng hơn được ưu tiên khi đồng thời |

---

## 1. Overview

Hệ thống Animation & Feedback định nghĩa tất cả phản hồi trực quan và chuyển động trong StrategyQuest — từ unit di chuyển trên map đến hiệu ứng chiếm lâu đài. Visual style tham khảo **Heroes of Might and Magic**: map isometric fantasy, unit/hero di chuyển theo lưới ô, lâu đài có animation cờ đổi màu khi chiếm. Animation được chia thành 3 nhóm: **Map Animations** (di chuyển unit, capture effect, resource spawn), **UI Animations** (quiz feedback bounce/flash, gold tick pop-up, veto countdown pulse), và **Combat Animations** (screen shake nhẹ, combat result flash). Khi nhiều animation xảy ra đồng thời, hệ thống dùng **Priority Queue** để đảm bảo event quan trọng nhất luôn được phát trước và không bị che khuất. Animation không chứa game logic — chỉ là visual response cho các events từ gameplay systems.

---

## 2. Player Fantasy

Khi unit team Đỏ di chuyển từ vị trí khai thác gỗ về hướng Thành Cổ Loa, học sinh cảm thấy **"đội mình đang tiến quân"** — không phải chỉ bấm nút trừu tượng. Khi combat xảy ra, màn hình rung nhẹ + flash vàng → cảm giác **"va chạm có trọng lượng"** dù chỉ là game giáo dục.

Khoảnh khắc chiếm lâu đài là đỉnh điểm: cờ màu Đỏ từ từ kéo lên trên Thành Cổ Loa trong khoảng 1 giây — **"nghi lễ chiến thắng"** mà cả lớp nhìn thấy cùng lúc. Học sinh sẽ nhớ lâu đài nào đội mình chiếm được vì có hình ảnh rõ ràng.

Khi trả lời quiz đúng, con số gỗ/đá/sắt bounce lên với màu xanh — **"phần thưởng tức thì"** reinforcing hành vi trả lời đúng. Khi sai, số không thay đổi nhưng câu hỏi flash đỏ nhẹ — thông báo rõ ràng mà không gây xấu hổ.

---

## 3. Detailed Rules

**Rule 1: Animation Groups & Priority**

| Priority | Group | Ví dụ | Blocking? |
|----------|-------|-------|-----------|
| 1 (cao nhất) | Combat | Screen shake, combat flash, castle capture flag | ✅ Blocking — animations khác chờ |
| 2 | Map Events | Unit movement, resource spawn/despawn | ✅ Blocking cho map layer |
| 3 | UI Feedback | Quiz bounce/flash, gold tick pop-up | ❌ Non-blocking — chạy song song |
| 4 (thấp nhất) | Idle/Ambient | Castle idle glow, map ambient | ❌ Non-blocking |

**Rule 2: Unit Movement (HoMM style)**
- Mỗi team có 1 unit/hero icon trên map, màu theo team (Đỏ/Xanh/Vàng)
- Unit di chuyển theo lưới ô isometric — tween từ ô này sang ô kia
- Speed: 2 ô/giây (không configurable per move — chỉ 1 speed)
- Unit không block gameplay — movement là purely visual, logic xử lý ngay lập tức
- Unit di chuyển đến vị trí liên quan đến action (khai thác, tấn công castle)

**Rule 3: Castle Capture Animation**
- Trigger: `castle_ownership_changed(castle_id, old_owner, new_owner)`
- **NEUTRAL → TEAM_X** (0.9s tổng — không có cờ cũ):
  1. Flash trắng 0.1s
  2. Cờ mới kéo lên 0.6s (màu team mới)
  3. Badge glow 0.2s
- **TEAM_X → TEAM_Y** (1.2s tổng — có cờ cũ):
  1. Flash trắng 0.1s
  2. Cờ cũ hạ xuống 0.3s
  3. Cờ mới kéo lên 0.6s (màu team mới)
  4. Badge glow 0.2s
- Trong suốt animation: Priority 1 blocking — animations khác queue lại

**Rule 4: Quiz Feedback Animation**
- **Đúng**: Resource number bounce scale 1.0→1.3→1.0 trong 0.3s + màu xanh lá flash
- **Sai**: Câu hỏi shake ngang 3 lần trong 0.4s + màu đỏ flash nhẹ (0.5s fade out)
- Non-blocking — Game HUD vẫn cập nhật bình thường

**Rule 5: Combat Animation**
- Trigger: `combat_resolved(castle_id, outcome)`
- Screen shake: amplitude 8px, duration 0.5s, decay linear — chỉ trên map area
- Flash: màu vàng/cam 0.15s overlay trên castle bị tấn công
- Áp dụng cho tất cả outcomes (CAPTURE, FAIL, QUIZ_TIEBREAKER)

**Rule 6: Gold Tick Animation**
- Trigger: mỗi 30s khi team sở hữu castle
- "+5G" pop-up nhỏ nổi lên từ castle → tan biến sau 1s
- Non-blocking — chạy song song với mọi animation khác

---

## 4. Formulas

**Formula 1: Priority Queue**
```
animation_queue = priority_queue(key=priority, order=DESC)

ON new_animation_event(anim):
  animation_queue.push(anim)

EACH frame:
  IF current_blocking_anim == NULL OR current_blocking_anim.finished:
    IF NOT animation_queue.is_empty():
      next = animation_queue.pop_highest_priority()
      IF next.blocking:
        current_blocking_anim = next
        play(next)
      ELSE:
        play(next)  // non-blocking: chạy song song ngay
```

---

**Formula 2: Unit Movement Tween**
```
// Godot tween từ cell A → cell B
tween.tween_property(unit, "position",
  map.cell_to_local(target_cell),
  distance_cells / UNIT_SPEED_CELLS_PER_SEC
)
// UNIT_SPEED_CELLS_PER_SEC = 2
// distance_cells = manhattan_distance(start, target)
```

---

**Formula 3: Castle Capture Sequence**
```
ON castle_ownership_changed(castle_id, new_owner):
  anim = CaptureAnimation(castle_id, new_owner, priority=1, blocking=TRUE)
  animation_queue.push(anim)

CaptureAnimation.play():
  flash_white(castle, 0.1s)
  lower_flag(castle.old_flag, 0.3s)
  raise_flag(castle.new_flag[new_owner], 0.6s)
  glow_badge(castle.badge, new_owner.color, 0.2s)
```

---

**Formula 4: Quiz Feedback**
```
ON quiz_answered(player_id, correct):
  IF correct:
    bounce(resource_number, scale_peak=1.3, duration=0.3s)
    flash_color(resource_number, GREEN, duration=0.3s)
  ELSE:
    shake(quiz_panel, amplitude=5px, count=3, duration=0.4s)
    flash_color(quiz_panel, RED, alpha=0.3, fade=0.5s)
```

---

## 5. Edge Cases

**EC1: Capture animation xảy ra khi match PAUSED**
- **Tình huống**: Host pause đúng lúc castle capture animation đang chạy (T=0.5s/1.2s)
- **Xử lý**: `on_match_paused()` → tất cả tweens/timers freeze tại frame hiện tại. Animation resume từ đúng điểm dừng khi `on_match_resumed()`
- **Kết quả**: Animation không bị reset hay skip — tiếp tục mượt sau resume

**EC2: Nhiều castle capture đồng thời (FIFO combat)**
- **Tình huống**: Team A capture Thành Cổ Loa lúc T=14.9s, Team B capture Thành Thăng Long lúc T=15.0s — xảy ra gần như cùng lúc
- **Xử lý**: Cả 2 animation đều priority 1 → queue theo thứ tự timestamp. Animation 1 play trước (1.2s), sau đó Animation 2
- **Kết quả**: Tổng delay tối đa 1.2s cho capture thứ 2 — acceptable

**EC3: Animations đang chạy khi match kết thúc**
- **Tình huống**: Unit đang tween / capture animation đang chạy khi `on_match_end()` trigger
- **Xử lý**: `on_match_end()` → cancel **tất cả animations** (kể cả Priority 1). Clear queue. Chuyển sang Results Screen ngay
- **Lý do**: Match end = hard stop (nhất quán với Match State Machine). Visual completeness không quan trọng bằng chuyển màn hình kịp thời
- **Kết quả**: Results Screen luôn xuất hiện ngay lập tức khi match end

**EC4: Quiz feedback khi game PAUSED**
- **Tình huống**: Học sinh submit quiz answer đúng lúc host pause (race condition)
- **Xử lý**: Nếu answer được submit trước pause → quiz feedback animation vẫn hoàn thành (non-blocking, ngắn 0.3-0.5s). Nếu pause trước → answer bị block theo Input System rules
- **Kết quả**: Không có animation orphan — quiz feedback luôn gắn với quiz event hợp lệ

**EC5: Gold tick animation khi capture animation đang chạy**
- **Tình huống**: Gold tick xảy ra đúng lúc capture animation (Priority 1) đang chạy
- **Xử lý**: Gold tick là non-blocking (Priority 3) → chạy song song. "+5G" pop-up hiển thị từ castle đang animate
- **Kết quả**: Hai animation chạy cùng lúc — không xung đột vì khác layer

**EC6: Unit destination không hợp lệ (cell bị chiếm)**
- **Tình huống**: Unit đang tween đến ô, nhưng logic game đã xử lý xong, ô đó không còn là target hợp lệ
- **Xử lý**: Unit animation là purely visual — không cần validate destination. Unit di chuyển đến vị trí cuối cùng của action đã xảy ra, bất kể state hiện tại của map
- **Kết quả**: Visual path có thể "stale" tối đa 1-2 giây — acceptable cho game này

---

## 6. Dependencies

**Upstream (hệ thống này phụ thuộc vào):**

1. **Match State Machine** (design/gdd/match-state-machine.md)
   - Lắng nghe: `on_match_paused()` → freeze tất cả tweens
   - Lắng nghe: `on_match_resumed()` → resume tweens từ điểm dừng
   - Lắng nghe: `on_match_end()` → cancel Priority 2+ animations

2. **Occupancy System** (design/gdd/occupancy-system.md)
   - Lắng nghe: `castle_ownership_changed(castle_id, new_owner)` → trigger capture animation (Priority 1)

3. **Quiz System** (design/gdd/quiz-system.md)
   - Lắng nghe: `quiz_answered(player_id, correct, resource_type)` → trigger quiz feedback animation

4. **Combat Resolution** (design/gdd/combat-resolution.md)
   - Lắng nghe: `combat_resolved(castle_id, outcome)` → trigger screen shake + flash (Priority 1)

5. **Resource Management** (design/gdd/resource-management.md)
   - Lắng nghe: `gold_pool_updated(team_id, delta)` → trigger gold tick pop-up animation (Priority 3)

6. **Input System** (design/gdd/input-system.md)
   - Lắng nghe: `action_proposed(team_id, action_type, target)` → trigger unit movement tween đến target (Priority 2)

7. **Map System** (design/gdd/map-system.md)
   - Cung cấp: `cell_to_local(cell)` → chuyển tọa độ ô sang pixel position cho unit tween

**Downstream (hệ thống được phụ thuộc bởi):**
- Không có — Animation & Feedback là pure visual sink

---

## 7. Tuning Knobs

| Thông Số | Default | Safe Range | Gameplay Impact |
|----------|---------|-----------|-----------------|
| **UNIT_SPEED_CELLS_PER_SEC** | 2 | 1 - 5 | Tốc độ unit di chuyển. Thấp = dramatic. Cao = snappy. |
| **CAPTURE_ANIM_DURATION** | 1.2s | 0.5 - 3.0s | Tổng thời gian animation chiếm lâu đài. Ngắn = fast-paced. Dài = ceremonial. |
| **FLAG_RAISE_DURATION** | 0.6s | 0.2 - 1.5s | Riêng phần cờ kéo lên trong capture animation. |
| **QUIZ_BOUNCE_SCALE** | 1.3 | 1.1 - 1.8 | Độ phóng to của số resource khi bounce. 1.1 = nhẹ. 1.8 = exaggerated. |
| **COMBAT_SHAKE_AMPLITUDE** | 8px | 2 - 20px | Độ rung màn hình khi combat. 2px = subtle. 20px = mạnh (distraction risk). |
| **COMBAT_SHAKE_DURATION** | 0.5s | 0.2 - 1.0s | Thời gian rung. |
| **GOLD_TICK_POPUP_DURATION** | 1.0s | 0.5 - 2.0s | Thời gian "+5G" pop-up hiển thị trước khi tan biến. |
| **ENABLE_SCREEN_SHAKE** | TRUE | TRUE / FALSE | FALSE = tắt hoàn toàn screen shake (cho học sinh nhạy cảm). |

---

## 8. Acceptance Criteria

**Priority Queue:**
- [ ] Combat animations (Priority 1) luôn được phát trước khi queue có nhiều events
- [ ] Blocking animations (Priority 1, 2) không bị gián đoạn bởi non-blocking
- [ ] Non-blocking animations (Priority 3, 4) chạy song song không ảnh hưởng nhau

**Unit Movement:**
- [ ] Mỗi team có 1 unit icon trên map với màu đúng (Đỏ/Xanh/Vàng)
- [ ] Unit tween mượt từ ô này sang ô kia theo tốc độ `UNIT_SPEED_CELLS_PER_SEC`
- [ ] Unit movement không block gameplay logic
- [ ] Unit di chuyển đến vị trí target của action vừa xảy ra

**Castle Capture Animation:**
- [ ] Flash trắng → cờ cũ hạ → cờ mới kéo lên → badge glow (đúng thứ tự)
- [ ] Tổng duration = `CAPTURE_ANIM_DURATION` (default 1.2s)
- [ ] Cờ màu đúng với team mới
- [ ] Animation freeze khi PAUSED, resume từ điểm dừng

**Quiz Feedback:**
- [ ] Đúng: resource number bounce scale `QUIZ_BOUNCE_SCALE` + flash xanh lá
- [ ] Sai: quiz panel shake ngang 3 lần + flash đỏ nhẹ fade out
- [ ] Feedback animation không block Game HUD

**Combat Animation:**
- [ ] Screen shake khi `combat_resolved` — amplitude `COMBAT_SHAKE_AMPLITUDE`
- [ ] Flash vàng/cam trên castle bị tấn công
- [ ] `ENABLE_SCREEN_SHAKE = FALSE` → shake bị tắt hoàn toàn

**Gold Tick:**
- [ ] "+5G" pop-up nổi lên từ castle khi gold tick
- [ ] Pop-up tan biến sau `GOLD_TICK_POPUP_DURATION`
- [ ] Chạy song song với mọi animation khác

**Edge Cases:**
- [ ] [EC1] Animation freeze/resume khi PAUSED — không reset
- [ ] [EC2] Nhiều capture đồng thời → queue theo timestamp, không overlap
- [ ] [EC3] `on_match_end()` → cancel TẤT CẢ animations (kể cả Priority 1), Results Screen hiện ngay
- [ ] [EC5] Gold tick pop-up chạy song song với capture animation
- [ ] [EC6] Unit movement không validate destination — purely visual

---
