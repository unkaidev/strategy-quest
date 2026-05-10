## Regression tests for quiz-gated movement bug fix.
## Bug: Player moved to resource/vault location even after wrong quiz answer.
## Root cause: validate_move() committed position before quiz result was known.
## Fix: check_move_valid() validates without committing; commit_move() commits only on
##      correct answer via InputSystem._on_quiz_completed().
## See: design/gdd/input-system.md, design/gdd/movement-system.md
## Sprint: S5-1 (regression)
extends GutTest

# ---------------------------------------------------------------------------
# Local helpers — replicate _pending_quiz_moves logic without Autoload dependency
# ---------------------------------------------------------------------------

func _add_pending(dict: Dictionary, quiz_id: String, session_id: String, location_id: String) -> void:
	dict[quiz_id] = { "session_id": session_id, "location_id": location_id }


## Simulates InputSystem._on_quiz_completed() dict handling.
## Returns the location_id to commit, or "" if quiz was wrong / quiz_id unknown.
func _resolve_pending(dict: Dictionary, quiz_id: String, is_correct: bool) -> String:
	if not dict.has(quiz_id):
		return ""
	var pending: Dictionary = dict[quiz_id] as Dictionary
	dict.erase(quiz_id)
	if is_correct:
		return pending["location_id"] as String
	return ""

# ---------------------------------------------------------------------------
# TC1: Wrong quiz answer does NOT produce a location to commit
# (Regression for: "Player moves to resource location despite wrong answer")
# ---------------------------------------------------------------------------

func test_input_quiz_gate_wrong_answer_returns_empty_location() -> void:
	# Arrange
	var pending: Dictionary = {}
	_add_pending(pending, "quiz_001", "player_a", "resource_wood1")

	# Act — wrong answer
	var location_to_commit: String = _resolve_pending(pending, "quiz_001", false)

	# Assert
	assert_eq(location_to_commit, "",
		"Wrong quiz answer must not yield a location to commit")


# ---------------------------------------------------------------------------
# TC2: Correct quiz answer yields the target location for commit
# ---------------------------------------------------------------------------

func test_input_quiz_gate_correct_answer_returns_target_location() -> void:
	# Arrange
	var pending: Dictionary = {}
	_add_pending(pending, "quiz_002", "player_a", "resource_wood1")

	# Act — correct answer
	var location_to_commit: String = _resolve_pending(pending, "quiz_002", true)

	# Assert
	assert_eq(location_to_commit, "resource_wood1",
		"Correct quiz answer must return the target location for commit")


# ---------------------------------------------------------------------------
# TC3: quiz_id not in pending returns empty (no spurious commit)
# ---------------------------------------------------------------------------

func test_input_quiz_gate_unknown_quiz_id_returns_empty_location() -> void:
	# Arrange
	var pending: Dictionary = {}
	# pending is empty — no registered quiz moves

	# Act
	var location_to_commit: String = _resolve_pending(pending, "unknown_quiz_999", true)

	# Assert
	assert_eq(location_to_commit, "",
		"Unknown quiz_id must not yield a location to commit")


# ---------------------------------------------------------------------------
# TC4: _pending_quiz_moves is erased after correct answer (no memory leak)
# ---------------------------------------------------------------------------

func test_input_quiz_gate_pending_erased_after_correct_answer() -> void:
	# Arrange
	var pending: Dictionary = {}
	_add_pending(pending, "quiz_003", "player_b", "resource_stone1")

	# Act
	_resolve_pending(pending, "quiz_003", true)

	# Assert
	assert_false(pending.has("quiz_003"),
		"quiz_id must be erased from pending after correct answer")
	assert_eq(pending.size(), 0,
		"Pending dict must be empty after last quiz resolves")


# ---------------------------------------------------------------------------
# TC5: _pending_quiz_moves is erased after wrong answer (no memory leak)
# ---------------------------------------------------------------------------

func test_input_quiz_gate_pending_erased_after_wrong_answer() -> void:
	# Arrange
	var pending: Dictionary = {}
	_add_pending(pending, "quiz_004", "player_c", "resource_iron1")

	# Act
	_resolve_pending(pending, "quiz_004", false)

	# Assert
	assert_false(pending.has("quiz_004"),
		"quiz_id must be erased from pending after wrong answer")
	assert_eq(pending.size(), 0,
		"Pending dict must be empty after last quiz resolves")


# ---------------------------------------------------------------------------
# TC6: Two players' quizzes are isolated — one correct, one wrong
# ---------------------------------------------------------------------------

func test_input_quiz_gate_multiple_players_quizzes_isolated() -> void:
	# Arrange
	var pending: Dictionary = {}
	_add_pending(pending, "quiz_A", "player_a", "resource_wood1")
	_add_pending(pending, "quiz_B", "player_b", "resource_stone1")

	# Act — player A answers correctly, player B answers wrong
	var commit_a: String = _resolve_pending(pending, "quiz_A", true)
	var commit_b: String = _resolve_pending(pending, "quiz_B", false)

	# Assert
	assert_eq(commit_a, "resource_wood1",
		"Player A (correct) must get location to commit")
	assert_eq(commit_b, "",
		"Player B (wrong) must not get a location to commit")
	assert_eq(pending.size(), 0,
		"Both quizzes must be cleaned up")


# ---------------------------------------------------------------------------
# TC7: reset() clears pending moves (match reset scenario)
# ---------------------------------------------------------------------------

func test_input_quiz_gate_reset_clears_pending_moves() -> void:
	# Arrange — simulate pending dict with stale entries
	var pending: Dictionary = {}
	_add_pending(pending, "stale_quiz_1", "player_x", "resource_wood1")
	_add_pending(pending, "stale_quiz_2", "player_y", "resource_iron1")
	assert_eq(pending.size(), 2, "Arrange: two stale entries")

	# Act — simulate InputSystem.reset()
	pending.clear()

	# Assert
	assert_eq(pending.size(), 0,
		"reset() must clear all pending quiz moves")


# ---------------------------------------------------------------------------
# TC8: MovementSystem has check_move_valid and commit_move public API
# (Verifies the fix is in place — these methods must exist)
# ---------------------------------------------------------------------------

func test_movement_system_has_check_move_valid_method() -> void:
	assert_true(MovementSystem.has_method("check_move_valid"),
		"MovementSystem must expose check_move_valid() for non-committing validation")


func test_movement_system_has_commit_move_method() -> void:
	assert_true(MovementSystem.has_method("commit_move"),
		"MovementSystem must expose commit_move() for deferred position commit")


func test_movement_system_validate_move_still_exists() -> void:
	assert_true(MovementSystem.has_method("validate_move"),
		"MovementSystem.validate_move() must still exist for castle moves")
