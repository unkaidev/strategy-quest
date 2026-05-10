## QuestionDatabase — Tải và phục vụ câu hỏi quiz cho trận đấu.
## Mỗi môn lưu riêng; load_for_match() gộp các môn của tổ hợp.
## Server-authoritative: correct_answer KHÔNG gửi cho client.
## See: design/gdd/questions-database.md
extends Node

# ---------------------------------------------------------------------------
# Constants
# ---------------------------------------------------------------------------

const USER_PATH_TEMPLATE: String = "user://questions/subject_%s.json"
const RES_PATH_TEMPLATE:  String = "res://assets/questions/subject_%s.json"

## Ánh xạ tổ hợp → danh sách môn thành phần.
const KHOI_DATA: Dictionary = {
	"A00": ["Toan", "Ly", "Hoa"],
	"A01": ["Toan", "Ly", "Anh"],
	"B00": ["Toan", "Hoa", "Sinh"],
	"C00": ["Van", "Su", "Dia"],
	"D01": ["Toan", "Van", "Anh"],
	"D02": ["Toan", "Van", "Nga"],
	"D03": ["Toan", "Van", "Phap"],
	"D04": ["Toan", "Van", "Trung"],
}

# ---------------------------------------------------------------------------
# State
# ---------------------------------------------------------------------------

## Toàn bộ câu hỏi của khối đang load (server giữ — có correct_answer).
var _questions:    Array          = []
## ID câu đã dùng trong trận hiện tại.
var _used_ids:     Array[String]  = []
## Khối thi đang được load.
var _current_khoi: String         = ""

# ---------------------------------------------------------------------------
# Public API — Match lifecycle
# ---------------------------------------------------------------------------

## Gọi khi host ấn Start Match.
## Gộp câu hỏi từ các môn thành phần của tổ hợp, rồi shuffle.
func load_for_match(khoi_id: String) -> void:
	_current_khoi = khoi_id
	_used_ids.clear()
	_questions = []
	var subjects: Array = KHOI_DATA.get(khoi_id, []) as Array
	for subj: String in subjects:
		_questions.append_array(_load_subject(subj))
	_questions.shuffle()
	push_warning("[QuestionDB] Loaded %d questions for khoi '%s' (subjects: %s)" % [
		_questions.size(), khoi_id, ", ".join(PackedStringArray(subjects))
	])


## Reset pool câu đã dùng (dùng giữa các hiệp best-of-3).
func reset_used() -> void:
	_used_ids.clear()


## Số câu đang có trong memory.
func get_question_count() -> int:
	return _questions.size()

# ---------------------------------------------------------------------------
# Public API — Serving questions
# ---------------------------------------------------------------------------

## Trả về câu hỏi tiếp theo (không có correct_answer — an toàn gửi cho client).
## Trả về {} nếu không có câu hỏi.
func get_next_question() -> Dictionary:
	var available := _questions.filter(func(item: Dictionary) -> bool:
		return not (item.get("id", "") in _used_ids)
	)
	if available.is_empty():
		# Hết câu — reset pool (acceptable cho best-of-3)
		push_warning("[QuestionDB] All questions used — resetting pool for '%s'" % _current_khoi)
		_used_ids.clear()
		available = _questions.duplicate()
	if available.is_empty():
		push_error("[QuestionDB] No questions available for '%s'" % _current_khoi)
		return {}
	# Chọn ngẫu nhiên từ pool còn lại
	var q: Dictionary = available[randi() % available.size()]
	_used_ids.append(q.get("id", ""))
	return _make_client_safe(q)


## Trả về câu hỏi theo độ khó cụ thể. Fallback sang get_next_question() nếu không đủ.
func get_next_question_by_difficulty(difficulty: String) -> Dictionary:
	var available := _questions.filter(func(item: Dictionary) -> bool:
		return item.get("difficulty", "") == difficulty and not (item.get("id", "") in _used_ids)
	)
	if available.is_empty():
		# Fallback: lấy bất kỳ câu chưa dùng
		return get_next_question()
	var q: Dictionary = available[randi() % available.size()]
	_used_ids.append(q.get("id", ""))
	return _make_client_safe(q)

# ---------------------------------------------------------------------------
# Public API — Server-side validation only
# ---------------------------------------------------------------------------

## Validate đáp án của player. Chỉ gọi trên server (multiplayer.is_server()).
## Trả về { is_correct, correct_answer, explanation }.
func validate_answer(question_id: String, answer: String) -> Dictionary:
	if not answer in ["A", "B", "C", "D", "TIMEOUT"]:
		push_warning("[QuestionDB] Invalid answer value '%s' for question '%s'" % [answer, question_id])
		return {"is_correct": false, "correct_answer": "", "explanation": ""}

	for q: Dictionary in _questions:
		if q.get("id", "") == question_id:
			var is_correct: bool = (answer != "TIMEOUT") and (q.get("correct_answer", "") == answer)
			return {
				"is_correct":      is_correct,
				"correct_answer":  q.get("correct_answer", ""),
				"explanation":     q.get("explanation", ""),
			}

	push_error("[QuestionDB] Question not found: '%s'" % question_id)
	return {
		"is_correct":     false,
		"correct_answer": "",
		"explanation":    "Câu hỏi không tìm thấy",
	}

# ---------------------------------------------------------------------------
# Private helpers
# ---------------------------------------------------------------------------

## Trả về bản sao câu hỏi không có correct_answer (an toàn gửi cho client).
func _make_client_safe(q: Dictionary) -> Dictionary:
	var safe := q.duplicate()
	safe.erase("correct_answer")
	safe.erase("encrypted_answer_hash")
	return safe


## Load tất cả câu hỏi hợp lệ từ file của 1 môn học.
func _load_subject(subject_key: String) -> Array:
	for path: String in [USER_PATH_TEMPLATE % subject_key, RES_PATH_TEMPLATE % subject_key]:
		if FileAccess.file_exists(path):
			var f := FileAccess.open(path, FileAccess.READ)
			if f:
				var parsed: Variant = JSON.parse_string(f.get_as_text())
				f.close()
				if parsed is Dictionary:
					var raw: Array = (parsed as Dictionary).get("questions", []) as Array
					var valid: Array = []
					for q in raw:
						if q is Dictionary and _valid_schema(q):
							valid.append(q)
						else:
							push_warning("[QuestionDB] Skipping invalid question in '%s'" % subject_key)
					return valid
				push_error("[QuestionDB] Corrupt JSON at '%s'" % path)
	push_warning("[QuestionDB] No question file found for subject '%s'" % subject_key)
	return []


func _valid_schema(q: Dictionary) -> bool:
	for field: String in ["id", "subject", "difficulty", "question_text", "options", "correct_answer"]:
		if not q.has(field):
			return false
	var opts: Variant = q.get("options", {})
	if not (opts is Dictionary and opts.has("A") and opts.has("B") and opts.has("C") and opts.has("D")):
		return false
	return q["correct_answer"] in ["A", "B", "C", "D"]
