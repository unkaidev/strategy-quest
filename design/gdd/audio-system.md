# Audio System

**Last Updated**: 2026-04-06 (Approved)
**Status**: Additional | ✅ Approved

---

## Decisions Locked

| Gap | Quyết định |
|-----|-----------|
| G1 | Per-state music + intensity variant cho PLAYING (bình thường vs sắp kết thúc) |
| G2 | Full SFX: quiz, castle capture, combat, gold tick, UI click, purchase, unit movement, countdown beep |
| G3 | Fade out/in 0.5–1s giữa states |
| G4 | Tất cả audio global — không spatial |

---

## 1. Overview

Hệ thống Audio quản lý toàn bộ âm thanh của StrategyQuest qua **Godot AudioServer** với 2 bus: **Music** và **SFX**. Music có 5 tracks theo state: `LOBBY`, `PLAYING_NORMAL`, `PLAYING_INTENSE` (kích hoạt khi còn ≤2 phút), `RESULTS`, và `COUNTDOWN`. Chuyển đổi giữa tracks dùng **fade out/in 0.5s** — không cắt đột ngột. SFX bao gồm 8 events: quiz correct/wrong, castle capture, combat resolve, gold tick, UI click, purchase confirm, unit movement, countdown beep. Tất cả audio là **global** (không spatial). Volume điều chỉnh qua Settings System (`current_music_volume` và `current_sfx_volume`, 0–100), ánh xạ vào `AudioServer.set_bus_volume_db()`. Phù hợp môi trường lớp học: không có audio bạo lực, volume mặc định vừa phải, SFX ngắn gọn không gây mất tập trung.

---

## 2. Player Fantasy

Khi match bắt đầu, nhạc nền chuyển từ giai điệu lobby nhẹ nhàng sang **battle theme** với nhịp điệu rõ ràng — học sinh cảm nhận ngay "trận đấu đã bắt đầu" mà không cần nhìn timer. Khi trả lời quiz đúng, **chime ngắn** vang lên ngay lập tức — phần thưởng âm thanh tức thì reinforcing hành vi đúng. Khi sai, **buzz nhỏ** — thông báo rõ ràng nhưng không gây xấu hổ trước cả lớp.

Khoảnh khắc chiếm lâu đài: **fanfare 1 giây** — cả lớp nghe thấy, cùng nhìn lên màn hình host. Âm thanh biến sự kiện game thành khoảnh khắc chung của cả lớp.

Khi đồng hồ còn 2 phút, nhạc tự động **chuyển sang intense version** — tempo nhanh hơn, học sinh cảm nhận áp lực thời gian mà không cần nhìn timer. Những giây cuối countdown: **beep tăng dần** — đếm ngược bằng âm thanh.

**Giáo viên lo phòng ồn**: kéo SFX xuống 0 trong Settings — nhạc nền vẫn chạy tạo không khí, nhưng không có tiếng hiệu ứng làm phân tâm.

---

## 3. Detailed Rules

**Rule 1: Audio Buses**
- 2 buses: **Music** và **SFX**
- Volume mapping: `Settings volume (0–100)` → `AudioServer bus volume (dB)`
- Công thức: `db = linear_to_db(volume / 100.0)` — 0 = -inf dB (mute), 100 = 0 dB (full)
- Mute hoàn toàn khi volume = 0 (không phát âm thanh, không waste CPU)

**Rule 2: Music Tracks**

| Track | State | Trigger |
|-------|-------|---------|
| `music_lobby` | LOBBY | `on_lobby_open()` |
| `music_countdown` | COUNTDOWN | `on_countdown_start()` |
| `music_playing_normal` | PLAYING | `on_match_start()` |
| `music_playing_intense` | PLAYING | match_elapsed ≥ `INTENSE_MUSIC_THRESHOLD` |
| `music_results` | RESULTS | `on_match_end()` |

- Chỉ 1 track chạy tại 1 thời điểm
- Transition giữa tracks: fade out track cũ (0.5s) → fade in track mới (0.5s)
- Tất cả music tracks loop liên tục (trừ `music_results` — play 1 lần)

**Rule 3: PLAYING_INTENSE Trigger**
- Khi `match_elapsed >= match_duration - INTENSE_MUSIC_THRESHOLD` (default: 2 phút còn lại)
- Transition từ `music_playing_normal` → `music_playing_intense` bằng crossfade
- Không revert về normal nếu match kéo dài hơn dự kiến (pause không reset)

**Rule 4: SFX Events**

| Event | SFX File | Trigger |
|-------|---------|---------|
| Quiz đúng | `sfx_quiz_correct` | `quiz_answered(correct=true)` |
| Quiz sai | `sfx_quiz_wrong` | `quiz_answered(correct=false)` |
| Castle capture | `sfx_castle_capture` | `castle_ownership_changed()` |
| Combat resolve | `sfx_combat_hit` | `combat_resolved()` |
| Gold tick | `sfx_gold_tick` | `gold_pool_updated()` |
| UI click | `sfx_ui_click` | Mọi button press |
| Purchase confirm | `sfx_purchase_confirm` | `purchase_confirmed()` |
| Unit movement | `sfx_unit_move` | `action_proposed()` (unit bắt đầu tween) |
| Countdown beep | `sfx_countdown_beep` | Mỗi giây cuối khi timer ≤ `COUNTDOWN_BEEP_THRESHOLD` |

**Rule 5: Countdown Beep**
- Phát mỗi giây khi timer còn ≤ `COUNTDOWN_BEEP_THRESHOLD` giây (default: 5)
- Áp dụng cho cả quiz timer (30s) và match timer (10 phút)
- Beep cuối cùng (T=0) không phát — match/quiz kết thúc ngay

**Rule 6: Match Pause/Resume**
- `on_match_paused()` → pause tất cả music + SFX đang phát
- `on_match_resumed()` → resume từ đúng điểm dừng
- SFX ngắn (<0.5s) không cần pause — tự kết thúc trước khi pause có hiệu lực

**Rule 7: Audio khi RESULTS**
- Cancel tất cả SFX đang queue
- Fade out music hiện tại → fade in `music_results`
- `music_results` play 1 lần, không loop — im lặng sau khi kết thúc

---

## 4. Formulas

**Formula 1: Volume Setting → AudioServer dB**
```
// Gọi khi Settings thay đổi volume
apply_music_volume(volume: int) -> void:
  IF volume == 0:
    AudioServer.set_bus_mute(music_bus_idx, true)
  ELSE:
    AudioServer.set_bus_mute(music_bus_idx, false)
    AudioServer.set_bus_volume_db(music_bus_idx, linear_to_db(volume / 100.0))

apply_sfx_volume(volume: int) -> void:
  IF volume == 0:
    AudioServer.set_bus_mute(sfx_bus_idx, true)
  ELSE:
    AudioServer.set_bus_mute(sfx_bus_idx, false)
    AudioServer.set_bus_volume_db(sfx_bus_idx, linear_to_db(volume / 100.0))
```

---

**Formula 2: Music Track Transition (Fade)**
```
current_music_player: AudioStreamPlayer = null

play_music(track: AudioStream) -> void:
  IF current_music_player != null AND current_music_player.playing:
    // Fade out track cũ
    tween.tween_property(current_music_player, "volume_db",
      -80.0, MUSIC_FADE_DURATION)
    await tween.finished
    current_music_player.stop()

  // Fade in track mới
  current_music_player = music_player
  current_music_player.stream = track
  current_music_player.volume_db = -80.0
  current_music_player.play()
  tween.tween_property(current_music_player, "volume_db",
    0.0, MUSIC_FADE_DURATION)
```

---

**Formula 3: PLAYING_INTENSE Check**
```
// Gọi mỗi giây trong PLAYING state
ON timer_tick(match_elapsed: float):
  time_remaining = match_duration - match_elapsed
  IF time_remaining <= INTENSE_MUSIC_THRESHOLD AND NOT intense_triggered:
    intense_triggered = true
    play_music(music_playing_intense)
```

---

**Formula 4: Countdown Beep**
```
// Gọi mỗi giây khi timer đang đếm
ON timer_tick(seconds_remaining: float):
  IF seconds_remaining <= COUNTDOWN_BEEP_THRESHOLD AND seconds_remaining > 0:
    play_sfx(sfx_countdown_beep)
```

---

## 5. Edge Cases

**EC1: Nhiều SFX trigger đồng thời (castle capture + combat cùng lúc)**
- **Tình huống**: `combat_resolved` và `castle_ownership_changed` cùng fire trong 1 frame
- **Xử lý**: SFX dùng `AudioStreamPlayer` riêng biệt per event — phát đồng thời không vấn đề. Không có queue hay blocking cho SFX
- **Kết quả**: Cả 2 SFX phát cùng lúc — acceptable, không gây confusion

**EC2: Music track chưa load xong khi transition trigger**
- **Tình huống**: State chuyển nhanh (LOBBY → COUNTDOWN → PLAYING trong vài giây) trước khi track kịp load
- **Xử lý**: Godot `AudioStreamPlayer` load stream trước khi play. Nếu stream chưa sẵn sàng: skip transition, play track tiếp theo ngay khi sẵn sàng. Không crash
- **Kết quả**: Có thể bị im lặng vài giây — acceptable hơn crash

**EC3: Volume = 0 từ Settings, sau đó tăng lên**
- **Tình huống**: Học sinh set SFX = 0, sau đó đổi về 50 trong Settings
- **Xử lý**: Formula 1 — unmute bus + set volume_db theo giá trị mới. SFX tiếp theo phát bình thường
- **Kết quả**: Volume change áp dụng ngay lập tức cho SFX tiếp theo (SFX đang phát không bị ảnh hưởng)

**EC4: Match kết thúc trong khi countdown beep đang phát**
- **Tình huống**: Match timer về 0 đúng lúc beep đang phát
- **Xử lý**: Rule 7 — `on_match_end()` cancel SFX queue. Beep hiện tại tự kết thúc (< 0.5s). `music_results` fade in
- **Kết quả**: Không có audio overlap kỳ lạ

**EC5: PLAYING_INTENSE trigger sau khi match đã kết thúc (race condition)**
- **Tình huống**: Timer tick fire `play_music(intense)` cùng frame với `on_match_end()`
- **Xử lý**: Formula 3 check `intense_triggered` flag. `on_match_end()` set `match_state = RESULTS` → music_results override ngay. `intense_triggered` reset khi match mới bắt đầu
- **Kết quả**: `music_results` thắng — RESULTS state luôn có đúng nhạc

**EC6: Audio System chạy khi không có sound card**
- **Tình huống**: Thiết bị không có audio output (hiếm nhưng có thể trong phòng máy cũ)
- **Xử lý**: Godot AudioServer gracefully handle thiếu output — không crash, chỉ không phát âm thanh
- **Kết quả**: Game chạy bình thường không có âm thanh — không cần xử lý thêm

---

## 6. Dependencies

**Upstream (hệ thống này phụ thuộc vào):**

1. **Match State Machine** (design/gdd/match-state-machine.md)
   - Lắng nghe: `on_lobby_open()` → play `music_lobby`
   - Lắng nghe: `on_countdown_start()` → play `music_countdown`
   - Lắng nghe: `on_match_start()` → play `music_playing_normal`, reset `intense_triggered`
   - Lắng nghe: `on_match_paused()` → pause music + SFX
   - Lắng nghe: `on_match_resumed()` → resume music + SFX
   - Lắng nghe: `on_match_end()` → cancel SFX queue, play `music_results`

2. **Timer System** (design/gdd/timer-system.md)
   - Lắng nghe: `timer_tick(seconds_remaining)` → trigger countdown beep + PLAYING_INTENSE check

3. **Settings System** (design/gdd/settings-system.md)
   - Nhận: `current_music_volume`, `current_sfx_volume` khi khởi động và khi thay đổi
   - Lắng nghe: `on_music_volume_changed(value)` + `on_sfx_volume_changed(value)` → apply Formula 1

4. **Quiz System** (design/gdd/quiz-system.md)
   - Lắng nghe: `quiz_answered(correct)` → play `sfx_quiz_correct` hoặc `sfx_quiz_wrong`

5. **Occupancy System** (design/gdd/occupancy-system.md)
   - Lắng nghe: `castle_ownership_changed()` → play `sfx_castle_capture`

6. **Combat Resolution** (design/gdd/combat-resolution.md)
   - Lắng nghe: `combat_resolved()` → play `sfx_combat_hit`

7. **Resource Management** (design/gdd/resource-management.md)
   - Lắng nghe: `gold_pool_updated()` → play `sfx_gold_tick`

8. **Input System** (design/gdd/input-system.md)
   - Lắng nghe: `action_proposed()` → play `sfx_unit_move`
   - Lắng nghe: button press events → play `sfx_ui_click`

9. **Weapon/Defense Purchase** (design/gdd/weapon-defense.md)
   - Lắng nghe: `purchase_confirmed()` → play `sfx_purchase_confirm`

**Downstream (hệ thống được phụ thuộc bởi):**
- Không có — Audio System là pure output sink

---

## 7. Tuning Knobs

| Thông Số | Default | Safe Range | Gameplay Impact |
|----------|---------|-----------|-----------------|
| **MUSIC_FADE_DURATION** | `0.5s` | 0.1 - 2.0s | Thời gian fade out/in khi chuyển track. Ngắn = snappy. Dài = mượt mà hơn. |
| **INTENSE_MUSIC_THRESHOLD** | `120s` | 30 - 300s | Số giây còn lại khi chuyển sang `music_playing_intense`. Default = 2 phút cuối. |
| **COUNTDOWN_BEEP_THRESHOLD** | `5` | 3 - 10 | Số giây cuối của timer khi bắt đầu phát beep. Áp dụng cho cả quiz timer và match timer. |
| **MUSIC_VOLUME_DEFAULT** | `70` | 0 - 100 | Volume nhạc nền mặc định (delegate từ Settings System). |
| **SFX_VOLUME_DEFAULT** | `80` | 0 - 100 | Volume SFX mặc định (delegate từ Settings System). |
| **ENABLE_MUSIC** | `TRUE` | TRUE / FALSE | FALSE = tắt toàn bộ music (debug/test only). |
| **ENABLE_SFX** | `TRUE` | TRUE / FALSE | FALSE = tắt toàn bộ SFX (debug/test only). |

---

## 8. Acceptance Criteria

**Music Tracks:**
- [ ] `music_lobby` phát khi vào LOBBY, loop liên tục
- [ ] `music_countdown` phát khi COUNTDOWN bắt đầu
- [ ] `music_playing_normal` phát khi PLAYING bắt đầu
- [ ] `music_playing_intense` phát khi còn ≤ `INTENSE_MUSIC_THRESHOLD` giây — không revert về normal
- [ ] `music_results` phát khi RESULTS, play 1 lần (không loop)
- [ ] Chỉ 1 track phát tại 1 thời điểm

**Music Transition:**
- [ ] Chuyển track → fade out `MUSIC_FADE_DURATION` → fade in `MUSIC_FADE_DURATION`
- [ ] Không cắt đột ngột giữa states

**SFX Events:**
- [ ] Quiz đúng → `sfx_quiz_correct` phát ngay lập tức
- [ ] Quiz sai → `sfx_quiz_wrong` phát ngay lập tức
- [ ] Castle capture → `sfx_castle_capture`
- [ ] Combat resolve → `sfx_combat_hit`
- [ ] Gold tick → `sfx_gold_tick`
- [ ] Button press → `sfx_ui_click`
- [ ] Purchase confirm → `sfx_purchase_confirm`
- [ ] Unit bắt đầu tween → `sfx_unit_move`
- [ ] Timer ≤ `COUNTDOWN_BEEP_THRESHOLD` → `sfx_countdown_beep` mỗi giây

**Volume Control:**
- [ ] Music volume 0 → bus muted hoàn toàn
- [ ] SFX volume 0 → bus muted hoàn toàn
- [ ] Volume thay đổi trong Settings → áp dụng ngay lập tức

**Pause/Resume:**
- [ ] `on_match_paused()` → music + SFX pause tại chỗ
- [ ] `on_match_resumed()` → music + SFX resume từ đúng điểm dừng

**Edge Cases:**
- [ ] [EC1] Nhiều SFX đồng thời → phát cùng lúc, không blocking
- [ ] [EC4] Match kết thúc → SFX queue cancel, `music_results` fade in
- [ ] [EC5] Race condition INTENSE vs RESULTS → `music_results` thắng
- [ ] [EC6] Không có sound card → game chạy bình thường, không crash
- [ ] `ENABLE_MUSIC = FALSE` → tất cả music tắt (debug only)
- [ ] `ENABLE_SFX = FALSE` → tất cả SFX tắt (debug only)

---
