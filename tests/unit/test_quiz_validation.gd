## Unit tests cho QuizSystem — validate đáp án đúng/sai/timeout.
## Chạy với GUT: https://github.com/bitwes/Gut
## See: design/gdd/quiz-system.md — Acceptance Criteria
## Sprint: S2-8
extends GutTest

# ---------------------------------------------------------------------------
# Constants
# ---------------------------------------------------------------------------

const SESSION_ID := "quiz_test_player"
const QUIZ_ID    := "test_quiz_s2_8"

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

var _correct_answer: String = ""
var _wrong_answer:   String = ""
var _question_id:    String = ""


## Inject một quiz vào QuizSystem._active với question_id đã biết.
func _inject_quiz(quiz_id: String, loc_type: QuizSystem.LocationType = QuizSystem.LocationType.RESOURCE) -> void:
	QuizSystem._active[quiz_id] = {
		"session_id":    SESSION_ID,
		"question_id":   _question_id,
		"team_id":       GameState.TeamID.RED,
		"location_type": loc_type,
		"location_id":   "",
	}


## Trả về đáp án SAI (khác với _correct_answer).
func _pick_wrong_answer() -> String:
	for opt: String in ["A", "B", "C", "D"]:
		if opt != _correct_answer:
			return opt
	return "B"

# ---------------------------------------------------------------------------
# Setup / Teardown
# ---------------------------------------------------------------------------

func before_each() -> void:
	GameState.reset()
	QuizSystem.reset()
	ResourceManager.reset()

	# Load câu hỏi thực từ file (A00 = Toan+Ly+Hoa, 30 câu)
	QuestionDatabase.load_for_match("A00")
	if QuestionDatabase.get_question_count() == 0:
		gut.p("SKIP: QuestionDatabase trống — không thể chạy quiz tests")
		return

	# Truy cập trực tiếp _questions (server-side, có correct_answer) để lấy fixture đáng tin cậy.
	# get_next_question_by_difficulty() trả về dict đã strip correct_answer — không dùng ở đây.
	var q_internal: Dictionary = QuestionDatabase._questions[0] as Dictionary
	_question_id    = q_internal.get("id", "") as String
	_correct_answer = q_internal.get("correct_answer", "") as String
	_wrong_answer   = _pick_wrong_answer()

	# Đăng ký player (add_player cũng khởi tạo quiz_correct_count)
	GameState.add_player(SESSION_ID, "Test Player", -1)
	GameState.assign_team(SESSION_ID, GameState.TeamID.RED)


func after_each() -> void:
	QuizSystem.reset()
	ResourceManager.reset()
	GameState.reset()

# ---------------------------------------------------------------------------
# TC1: Đáp án đúng → quiz_correct_count tăng
# ---------------------------------------------------------------------------

func test_quiz_correct_answer_increments_quiz_correct_count() -> void:
	# Arrange
	var count_before: int = GameState.quiz_correct_count.get(SESSION_ID, 0) as int
	_inject_quiz(QUIZ_ID)

	# Act
	QuizSystem.submit_answer_local(QUIZ_ID, _correct_answer)

	# Assert
	var count_after: int = GameState.quiz_correct_count.get(SESSION_ID, 0) as int
	assert_eq(count_after, count_before + 1,
		"Đáp án đúng phải tăng quiz_correct_count thêm 1 (dùng cho Top Contributor)")

# ---------------------------------------------------------------------------
# TC2: Đáp án đúng → quiz_completed phát với is_correct = true
# ---------------------------------------------------------------------------

func test_quiz_correct_answer_emits_completed_signal_with_true() -> void:
	# Arrange
	watch_signals(QuizSystem)
	_inject_quiz(QUIZ_ID)

	# Act
	QuizSystem.submit_answer_local(QUIZ_ID, _correct_answer)

	# Assert
	assert_signal_emitted(QuizSystem, "quiz_completed",
		"Đáp án đúng phải emit quiz_completed")
	var args: Array = get_signal_parameters(QuizSystem, "quiz_completed", 0)
	assert_true(args[2] as bool,
		"quiz_completed phải được emit với is_correct = true khi đáp án đúng")

# ---------------------------------------------------------------------------
# TC3: Đáp án sai → quiz_correct_count KHÔNG tăng
# ---------------------------------------------------------------------------

func test_quiz_wrong_answer_does_not_increment_correct_count() -> void:
	# Arrange
	var count_before: int = GameState.quiz_correct_count.get(SESSION_ID, 0) as int
	_inject_quiz(QUIZ_ID)

	# Act
	QuizSystem.submit_answer_local(QUIZ_ID, _wrong_answer)

	# Assert
	var count_after: int = GameState.quiz_correct_count.get(SESSION_ID, 0) as int
	assert_eq(count_after, count_before,
		"Đáp án sai không được tăng quiz_correct_count")

# ---------------------------------------------------------------------------
# TC4: Đáp án sai → quiz_completed phát với is_correct = false
# ---------------------------------------------------------------------------

func test_quiz_wrong_answer_emits_completed_signal_with_false() -> void:
	# Arrange
	watch_signals(QuizSystem)
	_inject_quiz(QUIZ_ID)

	# Act
	QuizSystem.submit_answer_local(QUIZ_ID, _wrong_answer)

	# Assert
	assert_signal_emitted(QuizSystem, "quiz_completed",
		"Đáp án sai phải emit quiz_completed")
	var args: Array = get_signal_parameters(QuizSystem, "quiz_completed", 0)
	assert_false(args[2] as bool,
		"quiz_completed phải được emit với is_correct = false khi đáp án sai")

# ---------------------------------------------------------------------------
# TC5: TIMEOUT → quiz_correct_count KHÔNG tăng
# ---------------------------------------------------------------------------

func test_quiz_timeout_does_not_increment_correct_count() -> void:
	# Arrange
	var count_before: int = GameState.quiz_correct_count.get(SESSION_ID, 0) as int
	_inject_quiz(QUIZ_ID)

	# Act
	QuizSystem.submit_answer_local(QUIZ_ID, "TIMEOUT")

	# Assert
	var count_after: int = GameState.quiz_correct_count.get(SESSION_ID, 0) as int
	assert_eq(count_after, count_before,
		"TIMEOUT không được tăng quiz_correct_count")

# ---------------------------------------------------------------------------
# TC6: TIMEOUT → quiz_completed phát với is_correct = false
# ---------------------------------------------------------------------------

func test_quiz_timeout_emits_completed_with_false() -> void:
	# Arrange
	watch_signals(QuizSystem)
	_inject_quiz(QUIZ_ID)

	# Act
	QuizSystem.submit_answer_local(QUIZ_ID, "TIMEOUT")

	# Assert
	assert_signal_emitted(QuizSystem, "quiz_completed",
		"TIMEOUT phải emit quiz_completed")
	var args: Array = get_signal_parameters(QuizSystem, "quiz_completed", 0)
	assert_false(args[2] as bool,
		"quiz_completed phải emit với is_correct = false khi TIMEOUT")

# ---------------------------------------------------------------------------
# TC7: Đáp án không hợp lệ → _active không bị xoá (quiz vẫn còn hiệu lực)
# ---------------------------------------------------------------------------

func test_quiz_invalid_answer_does_not_resolve_quiz() -> void:
	# Arrange
	_inject_quiz(QUIZ_ID)

	# Act — "X" không phải A/B/C/D/TIMEOUT
	QuizSystem.submit_answer_local(QUIZ_ID, "X")

	# Assert: quiz vẫn còn trong _active (chưa bị resolve)
	assert_true(QuizSystem._active.has(QUIZ_ID),
		"Đáp án không hợp lệ không được resolve quiz — phải giữ trong _active")

# ---------------------------------------------------------------------------
# TC8: Đáp án đúng → quiz bị xoá khỏi _active sau khi resolve
# ---------------------------------------------------------------------------

func test_quiz_correct_answer_removes_quiz_from_active() -> void:
	# Arrange
	_inject_quiz(QUIZ_ID)

	# Act
	QuizSystem.submit_answer_local(QUIZ_ID, _correct_answer)

	# Assert
	assert_false(QuizSystem._active.has(QUIZ_ID),
		"Sau khi resolve, quiz_id phải bị xoá khỏi _active để tránh double-resolve")

# ---------------------------------------------------------------------------
# TC9: Đáp án đúng tại RESOURCE location → resources được thêm cho team
# ---------------------------------------------------------------------------

func test_quiz_correct_at_resource_awards_wood_stone_iron() -> void:
	# Arrange
	var wood_before: int  = ResourceManager.wood.get(GameState.TeamID.RED, 0) as int
	_inject_quiz(QUIZ_ID, QuizSystem.LocationType.RESOURCE)

	# Act
	QuizSystem.submit_answer_local(QUIZ_ID, _correct_answer)

	# Assert
	var wood_after: int = ResourceManager.wood.get(GameState.TeamID.RED, 0) as int
	assert_gt(wood_after, wood_before,
		"Đáp án đúng tại RESOURCE location phải thêm wood cho team")

# ---------------------------------------------------------------------------
# TC10: Đáp án sai tại RESOURCE location → resources KHÔNG thay đổi
# ---------------------------------------------------------------------------

func test_quiz_wrong_at_resource_awards_no_resources() -> void:
	# Arrange
	var wood_before: int = ResourceManager.wood.get(GameState.TeamID.RED, 0) as int
	_inject_quiz(QUIZ_ID, QuizSystem.LocationType.RESOURCE)

	# Act
	QuizSystem.submit_answer_local(QUIZ_ID, _wrong_answer)

	# Assert
	var wood_after: int = ResourceManager.wood.get(GameState.TeamID.RED, 0) as int
	assert_eq(wood_after, wood_before,
		"Đáp án sai không được thêm resources cho team")
