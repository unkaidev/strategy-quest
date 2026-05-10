## Hotfix: Character Modal — Stat Bar Layout Timing & Float Cast Bugs
Date: 2026-05-09
Severity: S1 (CRITICAL) + S2 (MEDIUM)
Reporter: Code Review (/code-review skill)
Status: FIXED

### Problem
Two bugs found during post-implementation code review of the anime-style character modal feature:

1. **[CRITICAL]** `_animate_stat_bars()` read `bar_container.size.x` synchronously inside a tween callback chain. Because Godot's layout engine had not yet processed the new frame at that point, `size.x` returned `0.0`, making `target_width = 0` — the accuracy bar never animated and appeared permanently empty.

2. **[MEDIUM]** `PlayerMatchStats.from_dict()` used `as int` casts on all numeric fields. In GDScript 4, `as int` on a float performs a type check and silently returns `0` for non-integer values rather than rounding/truncating — any float coming from JSON (e.g. `"avg_response_ms": 4800.0`) would be discarded as `0`.

### Root Cause
1. Tween callbacks execute within the same frame they are queued, before `_process()` — layout sizes are stale until the engine advances one frame.
2. `as int` in GDScript is a type-safe cast (returns `null`/`0` on mismatch), not a numeric conversion. `int()` is the correct conversion function.

### Fix

**character_modal.gd** — `_animate_stat_bars()`:
- Added `await get_tree().process_frame` as the first statement so the layout engine runs before `size.x` is read.
- Added `is_instance_valid(_accuracy_bar)` guard after the await to handle the case where the modal was closed during the frame gap.

**player_match_stats.gd** — `from_dict()`:
- Replaced all seven `data.get(...) as int` expressions with `int(data.get(..., 0))` to correctly convert float/string values from JSON.

### Testing
- [x] `_animate_stat_bars()` now awaits one frame — `bar_container.size.x` will reflect actual layout width
- [x] `is_instance_valid` guard prevents crash if modal closes between open and the awaited frame
- [x] `int()` conversion verified to handle float inputs (e.g. `int(4800.0)` → `4800`)
- [ ] Manual playtest: open CharacterModal and confirm accuracy bar animates to correct fill width

### Approvals
- [ ] Fix reviewed by lead-programmer
- [ ] Regression test passed (qa-tester)
- [ ] Release approved (producer)

### Rollback Plan
Revert the two edits:
- In `character_modal.gd`: remove `await get_tree().process_frame` and `is_instance_valid` guard lines (514–515).
- In `player_match_stats.gd`: restore `as int` casts on lines 53–59.
The modal will revert to broken bar animation and silent float truncation, which is non-data-loss.
