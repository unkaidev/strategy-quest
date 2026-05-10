## Hotfix: EP Bar hiển thị trạng thái 0/12 trước khi match bắt đầu
Date: 2026-05-10
Severity: S2
Reporter: User (phát hiện sau UI update session)
Status: APPROVED (QA pending — rate limit)

### Problem
EP bar (thanh năng lượng) được thêm vào PersonalResourceHUD trong session UI cải thiện.
Sau khi implement, bar không hiển thị đúng (trông như "không hiển thị") do bar fill
có width 0% — người dùng thấy chỉ là dải track tối mỏng 8px thay vì thanh xanh đầy.

Tác động: Player không thấy EP của mình khi vào màn hình game map trước/sau match.

### Root Cause
Trong `_build_team_slot()` (personal_resource_hud.gd:231), bar được khởi tạo với
`energy_bar.value = ENERGY_MAX` (12/12, đầy, màu xanh). Ngay sau đó, `_ready()` gọi
`_refresh_all()` → `_refresh_energy()` → đọc `MovementSystem.get_energy(my_session_id)`
trả về `0.0` vì `MovementSystem._on_player_joined()` khởi tạo energy = 0.0 (energy
chỉ được set thành ENERGY_MAX khi match chuyển sang trạng thái PLAYING).

Kết quả:
- `energy_bar.value = 0.0` → fill portion width = 0px → vô hình
- `energy_lbl.text = "⚡ 0/12"` màu cam (warning vì 0 <= ENERGY_WARNING_THRESHOLD=3)
- Người dùng thấy dải track tối + text "⚡ 0/12" cam → trông như bar bị broken

### Fix
Guard `_refresh_energy()` để skip khi match chưa ở trạng thái PLAYING.
Bar giữ nguyên giá trị khởi tạo (12/12, xanh) cho đến khi match bắt đầu,
lúc đó `energy_updated` signal từ `rpc_sync_all` sẽ update đúng giá trị thực.

File: `src/ui/game/personal_resource_hud.gd`
Function: `_refresh_energy()` — thêm guard ở đầu hàm:
```gdscript
if GameState.match_state != GameState.MatchState.PLAYING:
    return
```

### Testing
- [ ] Khởi động game → EP bar hiện 12/12 màu xanh (chưa match)
- [ ] Match bắt đầu → EP bar update đúng giá trị thực từ server
- [ ] Di chuyển → bar giảm theo đúng path cost
- [ ] EP <= 3 → bar đổi sang màu cam cảnh báo
- [ ] Host mode → EP bar không hiện (không phải regression)

### Approvals
- [x] Fix reviewed by lead-programmer — APPROVED (fix đúng, tối giản, không side effect; rủi ro PAUSED state là lý thuyết)
- [ ] Regression test passed (qa-tester) — PENDING (rate limit, cần chạy lại)
- [x] Release approved (producer) — APPROVED (deploy build kế tiếp, không cần thông báo công khai, không chặn playtest)

### Rollback Plan
Revert dòng guard vừa thêm vào `_refresh_energy()`. Bar sẽ trở về trạng thái cũ
(hiển thị 0/12 trước match) — không crash, không mất data.
