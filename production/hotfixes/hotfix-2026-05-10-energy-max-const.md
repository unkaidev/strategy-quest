# Hotfix: ENERGY_MAX constant không tồn tại gây crash khởi động

Date: 2026-05-10
Updated: 2026-05-12 (team-ui review — Fix 2/3 + Fix 4/5/6/7 avatar HUD & CharacterModal)
Severity: S1 — Game không thể khởi động
Reporter: User (runtime error log)
Status: FIX APPLIED — Chờ approval

## Problem

Game crash ngay khi `GameMap._ready()` chạy vì `PersonalResourceHUD._build_team_slot()`
truy cập `MovementSystem.ENERGY_MAX` — property/constant không tồn tại.
Toàn bộ màn hình game map không load được.

Ngoài ra, qua team-ui review phát hiện thêm 3 lỗi trong `PlayerAvatarHUD`: energy
cells hardcoded 12 (sai vs ENERGY_PER_TURN=8), CharacterModal không được wire
(click card không mở profile), và slot_index tính từ dict non-deterministic dẫn
đến tent marker sai.

## Root Cause

- **Fix 1:** `personal_resource_hud.gd` dùng `MovementSystem.ENERGY_MAX` (4 chỗ) nhưng
  constant thực tế là `ENERGY_PER_TURN`. Tên constant đã đổi trong refactor nhưng HUD
  chưa được cập nhật.

- **Fix 2:** `movement_system.gd` dùng hardcoded Vietnamese strings trong `_reject()` —
  vi phạm localization rule.

- **Fix 3:** `personal_resource_hud.gd` font size 11px cho "resources" và "weapon" dưới
  ngưỡng legibility chuẩn 12px.

- **Fix 4:** `player_avatar_hud.gd` tạo 12 energy cells và dùng `"E: %d/12"` thay vì
  `ENERGY_PER_TURN=8`. Hardcoded magic number sai.

- **Fix 5:** `game_map.gd._init_map_renderer()` tạo `PlayerAvatarHUD` nhưng không tạo
  `CharacterModal` → `_character_modal` luôn null → click player card không mở profile.

- **Fix 6:** `game_map.gd._on_placement_complete()` tính `slot_index` bằng cách iterate
  `GameState.players` dict (non-deterministic order) → tent marker có thể chỉ sai lều.

- **Fix 7 (Polish):** `CharacterModal` được add trước các widget khác → render dưới
  ScoreboardPanel/ResourceHUD/Toast; `energy_row` thiếu `alignment` tường minh.

## Fix

**Fix 1 — Crash (S1):** Thay toàn bộ `MovementSystem.ENERGY_MAX` → `MovementSystem.ENERGY_PER_TURN`
trong `src/ui/game/personal_resource_hud.gd` (dòng 224, 230, 231, 437).

**Fix 2 — Localization (phát hiện trong team-ui review):**
Thay hardcoded strings tiếng Việt trong `src/core/movement_system.gd` bằng reason codes:

- `"Không thể đến vị trí này"` → `"no_path"`
- `"Không đủ năng lượng. Cần %.0f, còn %.0f"` → `"insufficient_energy"`

Thêm localized strings vào `src/ui/game/game_map.gd` `_TEXTS` (VI + EN) và cập nhật
`_on_action_rejected()` để xử lý 2 reason codes mới.

**Fix 3 — Font size (phát hiện trong team-ui review):**
Nâng `_BASE_FONT["resources"]` và `_BASE_FONT["weapon"]` từ 11px lên 12px trong
`src/ui/game/personal_resource_hud.gd`.

**Fix 4 — Energy cells hardcoded 12 (team-ui review lần 2):**
Trong `src/ui/game/player_avatar_hud.gd`:

- `"energy_fmt": "E: %d/12"` → `"E: %d/%d"` (VI + EN, dòng 43/53)
- `for i in range(12)` → `range(MovementSystem.ENERGY_PER_TURN)` (dòng 423)
- Format string call sites: 1 arg → `[roundi(energy), MovementSystem.ENERGY_PER_TURN]` (dòng 475, 533)
- `clampi(..., 0, 12)` → `clampi(..., 0, MovementSystem.ENERGY_PER_TURN)` (dòng 594)

**Fix 5 — CharacterModal wiring (team-ui review lần 2):**
Trong `src/ui/game/game_map.gd._init_map_renderer()`: tạo `CharacterModal` programmatically,
add to group `"character_modal"`, add_child vào GameMap, gọi `_avatar_hud.set_modal_ref(modal)`.
CharacterModal được tạo trước `PlayerAvatarHUD._ready()` → group lookup thành công.

**Fix 6 — Slot_index desync (team-ui review lần 2):**
Trong `src/ui/game/game_map.gd._on_placement_complete()`: thay iterate `GameState.players` dict
bằng `GameState.teams.get(my_team, {})["members"]` array — deterministic order, khớp với
`SpawnPlacement.get_player_spawn_location_id()`.

**Fix 7 — Polish (Phase 5):**

- `src/ui/game/character_modal.gd.open()`: thêm `move_to_front()` để đảm bảo modal
  render trên mọi widget khác khi mở.
- `src/ui/game/player_avatar_hud.gd`: thêm `energy_row.alignment = BoxContainer.ALIGNMENT_BEGIN`
  để layout tường minh, tránh undefined HBoxContainer behavior.

Branch: `hotfix/energy-max-const`

Files thay đổi:

- `src/ui/game/personal_resource_hud.gd` (Fix 1 + Fix 3)
- `src/core/movement_system.gd` (Fix 2)
- `src/ui/game/game_map.gd` (Fix 2 + Fix 5 + Fix 6)
- `src/ui/game/player_avatar_hud.gd` (Fix 4 + Fix 7)
- `src/ui/game/character_modal.gd` (Fix 7)

## Testing

- [x] Xác nhận không còn `ENERGY_MAX` nào trong HUD code
- [x] Xác nhận không còn hardcoded strings tiếng Việt trong movement_system.gd
- [x] Xác nhận không còn hardcoded `12` liên quan energy trong player_avatar_hud.gd
- [x] UX verification 4.5/5 PASS (rejection flows, energy cells UX, CharacterModal flow, keyboard/gamepad, tent assignment)
- [x] Art Director APPROVED (energy cells 8px fit, compact label format, modal overlay)
- [ ] Game map load thành công không có runtime error (cần chạy thủ công trong Godot)
- [ ] Energy bar hiển thị đúng với `ENERGY_PER_TURN = 8` (8 cells, label "E: X/8")
- [ ] Click player card → CharacterModal mở đúng, render on top
- [ ] Tent marker đúng lều cho từng player
- [ ] Kiểm tra regression: host mode và player mode
- [ ] Xác nhận toast "⚠ Không đến được vị trí này" và "⚠ Không đủ năng lượng" hiển thị đúng

## Approvals

- [x] Fix 1-3 reviewed by lead-programmer — **APPROVED**: `ENERGY_PER_TURN` đúng ngữ nghĩa. Không có side effect mới.
- [x] Team-UI review lần 1 (2026-05-12) — **APPROVED**: UX 5/5 PASS, Art Director visual spec OK.
- [x] Team-UI review lần 2 (2026-05-12) — **APPROVED**: UX 4.5/5 PASS, Art Director APPROVED (2 polish fixes applied).
- [ ] Regression test passed (qa-tester) — cần chạy thủ công trong Godot
- [ ] Release approved (producer)

## Follow-up tickets (không block hotfix)

- Energy bar hiển thị "8/8 đầy" trong trạng thái pre-PLAYING (misleading UX) — nên ẩn row trước khi match bắt đầu
- Energy bar height 8px borderline ở 1080p — xem xét tăng lên 10px trong sprint sau
- `game_map.gd` team panel `_BASE_FONT["resources"]` vẫn 11px — cần review riêng
- `MovementSystem._reset_all_players()` vẫn iterate `GameState.players` dict (non-deterministic) — nên đổi sang `teams[team_id]["members"]` array để slot assignment server đồng bộ với client. Assign game-designer + ui-programmer.
- `CharacterModal` chưa có keyboard trigger (ui_accept khi card focused) — assign ui-programmer.
- Energy cells (`ENERGY_CELL_SIZE=8px`) chưa scale theo text preset — assign ui-programmer.
- Warning color cho 2 cells cuối trong `PlayerAvatarHUD._update_energy_cells()` (đổi màu orange khi energy ≤ 2) — nhất quán với PersonalResourceHUD.

## Rollback Plan

`git revert` commit hotfix trên branch `hotfix/energy-max-const`.
Game sẽ crash như cũ nhưng không mất dữ liệu người dùng.
Merge lại `v1` để restore trạng thái trước hotfix.
