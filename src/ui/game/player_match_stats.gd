## PlayerMatchStats — Data class chứa thống kê của một player trong match.
## Read-only từ góc nhìn UI: modal nhận object này, không được modify.
## Caller (PlayerAvatarHUD) build object từ GameState và truyền vào CharacterModal.open().
class_name PlayerMatchStats

# ---------------------------------------------------------------------------
# Tuning Knobs — ngưỡng cho badge logic
# ---------------------------------------------------------------------------

## Dưới ngưỡng này (ms) → badge "fast". ~5s tương đương phản xạ tốt.
const FAST_RESPONSE_THRESHOLD_MS: int = 5000

## Từ ngưỡng này trở lên → badge "streak".
const STREAK_BADGE_MIN: int = 3

# ---------------------------------------------------------------------------
# Fields
# ---------------------------------------------------------------------------

## Session ID của player (khớp với GameState.players key).
var player_id: String = ""

## Số câu trả lời đúng trong match.
var quiz_correct: int = 0

## Tổng số câu đã trả lời (không tính câu timeout).
var quiz_total: int = 0

## Thời gian phản hồi trung bình (milliseconds). 0 = chưa có data.
var avg_response_ms: int = 0

## Tổng tài nguyên đóng góp cho team (wood + stone + iron gộp lại).
var resource_contributed: int = 0

## Số lần dùng quyền phủ quyết thành công.
var veto_cast: int = 0

## Số lần veto của player này bị chặn bởi team.
var veto_blocked: int = 0

## Chuỗi trả lời đúng liên tiếp dài nhất trong match.
var correct_streak_max: int = 0

# ---------------------------------------------------------------------------
# Static Factory
# ---------------------------------------------------------------------------

## Tạo PlayerMatchStats từ dict (ví dụ GameState.players[id]["stats"]).
## Tất cả fields default = 0 — caller chỉ cần set những gì có sẵn.
static func from_dict(pid: String, data: Dictionary) -> PlayerMatchStats:
	var s := PlayerMatchStats.new()
	s.player_id            = pid
	s.quiz_correct         = int(data.get("quiz_correct",         0))
	s.quiz_total           = int(data.get("quiz_total",           0))
	s.avg_response_ms      = int(data.get("avg_response_ms",      0))
	s.resource_contributed = int(data.get("resource_contributed", 0))
	s.veto_cast            = int(data.get("veto_cast",            0))
	s.veto_blocked         = int(data.get("veto_blocked",         0))
	s.correct_streak_max   = int(data.get("correct_streak_max",   0))
	return s

# ---------------------------------------------------------------------------
# Public Helpers
# ---------------------------------------------------------------------------

## Trả về độ chính xác dạng phần trăm (0.0–100.0).
## Trả về 0.0 nếu quiz_total == 0 để tránh chia cho 0.
func get_accuracy_percent() -> float:
	if quiz_total == 0:
		return 0.0
	return (float(quiz_correct) / float(quiz_total)) * 100.0


## Trả về key badge dựa trên hiệu suất:
##   "fast"   — avg_response_ms > 0 và dưới FAST_RESPONSE_THRESHOLD_MS
##   "streak" — correct_streak_max >= STREAK_BADGE_MIN
##   "none"   — không đủ điều kiện
## "fast" ưu tiên hơn "streak".
func get_speed_badge() -> String:
	if avg_response_ms > 0 and avg_response_ms < FAST_RESPONSE_THRESHOLD_MS:
		return "fast"
	if correct_streak_max >= STREAK_BADGE_MIN:
		return "streak"
	return "none"
