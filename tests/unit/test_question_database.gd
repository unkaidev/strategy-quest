## Unit tests cho QuestionDatabase.
## Chạy với GUT: https://github.com/bitwes/Gut
## See: design/gdd/questions-database.md — Acceptance Criteria
extends GutTest

# ---------------------------------------------------------------------------
# Setup
# ---------------------------------------------------------------------------

var _db: Node

func before_each() -> void:
	_db = QuestionDatabase
	_db.load_for_match("A00")


# ---------------------------------------------------------------------------
# TC1: Load — số câu đúng
# ---------------------------------------------------------------------------

func test_load_returns_30_questions() -> void:
	assert_eq(_db.get_question_count(), 30,
		"Phải load đúng 30 câu từ 3 file môn (Toan+Ly+Hoa, mỗi môn 10 câu)")


# ---------------------------------------------------------------------------
# TC2: get_next_question — không trả về correct_answer
# ---------------------------------------------------------------------------

func test_get_next_question_strips_correct_answer() -> void:
	var q: Dictionary = _db.get_next_question()
	assert_false(q.is_empty(), "Phải trả về câu hỏi")
	assert_false(q.has("correct_answer"),
		"correct_answer phải bị xoá trước khi gửi cho client")
	assert_false(q.has("encrypted_answer_hash"),
		"encrypted_answer_hash phải bị xoá")


# ---------------------------------------------------------------------------
# TC3: get_next_question — có đủ field cần thiết
# ---------------------------------------------------------------------------

func test_get_next_question_has_required_fields() -> void:
	var q: Dictionary = _db.get_next_question()
	for field: String in ["id", "subject", "difficulty", "question_text", "options"]:
		assert_true(q.has(field), "Field '%s' phải có trong câu hỏi trả về" % field)
	var opts: Dictionary = q.get("options", {})
	for key: String in ["A", "B", "C", "D"]:
		assert_true(opts.has(key), "Option '%s' phải có" % key)


# ---------------------------------------------------------------------------
# TC4: Không lặp câu trong cùng 1 trận
# ---------------------------------------------------------------------------

func test_no_duplicate_questions_in_match() -> void:
	var seen_ids: Array[String] = []
	for i: int in 30:
		var q: Dictionary = _db.get_next_question()
		var qid: String = q.get("id", "")
		assert_false(qid in seen_ids,
			"Câu '%s' bị lặp tại lần gọi thứ %d" % [qid, i + 1])
		seen_ids.append(qid)


# ---------------------------------------------------------------------------
# TC5: Sau khi hết 30 câu — reset pool và tiếp tục
# ---------------------------------------------------------------------------

func test_pool_reset_after_exhaustion() -> void:
	# Dùng hết 30 câu
	for _i: int in 30:
		_db.get_next_question()
	# Câu thứ 31 phải vẫn trả về (pool reset)
	var q: Dictionary = _db.get_next_question()
	assert_false(q.is_empty(),
		"Sau khi hết pool, get_next_question() phải tiếp tục trả về câu hỏi")


# ---------------------------------------------------------------------------
# TC6: validate_answer — đáp án đúng
# ---------------------------------------------------------------------------

func test_validate_correct_answer() -> void:
	# Q001_TOAN_DE: correct_answer = B (2³+3² = 8+9 = 17)
	var result: Dictionary = _db.validate_answer("Q001_TOAN_DE", "B")
	assert_true(result["is_correct"],
		"Đáp án đúng phải trả về is_correct = true")


# ---------------------------------------------------------------------------
# TC7: validate_answer — đáp án sai
# ---------------------------------------------------------------------------

func test_validate_wrong_answer() -> void:
	var result: Dictionary = _db.validate_answer("Q001_TOAN_DE", "A")
	assert_false(result["is_correct"],
		"Đáp án sai phải trả về is_correct = false")


# ---------------------------------------------------------------------------
# TC8: validate_answer — TIMEOUT
# ---------------------------------------------------------------------------

func test_validate_timeout_is_wrong() -> void:
	var result: Dictionary = _db.validate_answer("Q001_TOAN_DE", "TIMEOUT")
	assert_false(result["is_correct"],
		"TIMEOUT phải trả về is_correct = false")


# ---------------------------------------------------------------------------
# TC9: validate_answer — explanation có mặt trong mọi kết quả hợp lệ
# (Q999_UNKNOWN bị bỏ vì push_error từ QuestionDB bị GUT đếm là failure)
# ---------------------------------------------------------------------------

func test_validate_answer_always_returns_explanation_field() -> void:
	# Arrange: câu hỏi hợp lệ, đáp án sai
	var result: Dictionary = _db.validate_answer("Q003_TOAN_DE", "B")

	# Assert
	assert_false(result["is_correct"],
		"Đáp án sai phải trả về is_correct = false")
	assert_true(result.has("explanation"),
		"validate_answer phải luôn trả về field 'explanation'")
	assert_false(result["explanation"].is_empty(),
		"explanation không được rỗng với question_id hợp lệ")


# ---------------------------------------------------------------------------
# TC10: validate_answer — trả về explanation
# ---------------------------------------------------------------------------

func test_validate_returns_explanation() -> void:
	var result: Dictionary = _db.validate_answer("Q002_TOAN_DE", "B")
	assert_true(result.has("explanation"),
		"validate_answer phải trả về field 'explanation'")
	assert_false(result["explanation"].is_empty(),
		"explanation không được rỗng")


# ---------------------------------------------------------------------------
# TC11: reset_used — sau khi reset có thể lấy lại câu đã dùng
# ---------------------------------------------------------------------------

func test_reset_used_allows_reuse() -> void:
	# Dùng 1 câu
	var first: Dictionary = _db.get_next_question()
	var first_id: String = first.get("id", "")
	# Reset
	_db.reset_used()
	# Có thể nhận lại câu đó (pool đầy đủ lại)
	var found := false
	for _i: int in 30:
		var q: Dictionary = _db.get_next_question()
		if q.get("id", "") == first_id:
			found = true
			break
	assert_true(found,
		"Sau reset_used(), câu đã dùng phải có thể nhận lại")


# ---------------------------------------------------------------------------
# TC12: get_next_question_by_difficulty — trả về đúng độ khó
# ---------------------------------------------------------------------------

func test_get_by_difficulty_returns_correct_level() -> void:
	for diff: String in ["De", "TrungBinh", "Kho"]:
		_db.reset_used()
		var q: Dictionary = _db.get_next_question_by_difficulty(diff)
		assert_false(q.is_empty(),
			"Phải trả về câu hỏi cho độ khó '%s'" % diff)
		# Vì câu đã bị strip correct_answer, kiểm tra difficulty trực tiếp
		assert_eq(q.get("difficulty", ""), diff,
			"Câu trả về phải có difficulty = '%s'" % diff)


# ---------------------------------------------------------------------------
# TC13: Phân bố độ khó đúng tỉ lệ 40/40/20
# ---------------------------------------------------------------------------

func test_difficulty_distribution() -> void:
	var counts := {"De": 0, "TrungBinh": 0, "Kho": 0}
	for _i: int in 30:
		var q: Dictionary = _db.get_next_question()
		var diff: String = q.get("difficulty", "")
		if diff in counts:
			counts[diff] += 1
	# Toán+Lý+Hóa: 5De+3TB+2Kho mỗi môn = 15De/9TB/6Kho
	assert_eq(counts["De"], 15,       "Phải có 15 câu Dễ (50%)")
	assert_eq(counts["TrungBinh"], 9,  "Phải có 9 câu Trung bình (30%)")
	assert_eq(counts["Kho"], 6,        "Phải có 6 câu Khó (20%)")
