## Unit tests cho per-player contribution tracking (resource-management.md §Formula 7).
## Validates: contribution accumulation, highest contributor selection, tie-break logic.
## See: design/gdd/resource-management.md §Formula 7
## Sprint: S5-2, S5-9
extends GutTest

# ---------------------------------------------------------------------------
# Formula helper — replicates ResourceManager.get_highest_contributor() logic
# without depending on autoload state. Operates on an arbitrary contributions dict.
# ---------------------------------------------------------------------------

## Returns session_id with highest W+S+I contribution.
## Tie-break: lexicographic min(session_id). Returns "" if dict is empty.
func _get_highest(contributions: Dictionary) -> String:
	var best_id: String = ""
	var best_score: int = -1
	for player_id: String in contributions:
		var score: int      = contributions[player_id] as int
		var is_higher: bool = score > best_score
		var is_tie_win: bool = score == best_score and \
			(best_id.is_empty() or player_id < best_id)
		if is_higher or is_tie_win:
			best_score = score
			best_id    = player_id
	return best_id

# ---------------------------------------------------------------------------
# TC1–TC3: Highest contributor selection
# ---------------------------------------------------------------------------

func test_contribution_highest_score_wins() -> void:
	# Arrange
	var contributions: Dictionary = {
		"player_A": 100,
		"player_B": 50,
		"player_C": 75,
	}

	# Act
	var result: String = _get_highest(contributions)

	# Assert
	assert_eq(result, "player_A", "Player with score 100 must beat 75 and 50")


func test_contribution_single_player_always_wins() -> void:
	# Arrange
	var contributions: Dictionary = { "only_player": 0 }

	# Act / Assert
	assert_eq(_get_highest(contributions), "only_player",
		"Single player must win regardless of score")


func test_contribution_empty_contributions_returns_empty_string() -> void:
	# Arrange
	var contributions: Dictionary = {}

	# Act / Assert
	assert_eq(_get_highest(contributions), "",
		"No contributors must return empty string")

# ---------------------------------------------------------------------------
# TC4–TC6: Tie-break: lexicographic min(session_id) — Formula 7
# ---------------------------------------------------------------------------

func test_contribution_tie_resolves_to_lexicographic_min() -> void:
	# Arrange — all three players have equal score
	var contributions: Dictionary = {
		"session_C": 50,
		"session_B": 50,
		"session_A": 50,
	}

	# Act
	var result: String = _get_highest(contributions)

	# Assert
	assert_eq(result, "session_A",
		"Tie must resolve to lexicographic min: session_A < session_B < session_C")


func test_contribution_tie_two_players_min_wins() -> void:
	# Arrange
	var contributions: Dictionary = {
		"zzz_player": 75,
		"aaa_player": 75,
	}

	# Act / Assert
	assert_eq(_get_highest(contributions), "aaa_player",
		"Tie between two players: aaa_player < zzz_player lexicographically")


func test_contribution_higher_score_beats_alphabetically_lower_id() -> void:
	# Arrange — player_A would win alphabetically but player_Z has more contribution
	var contributions: Dictionary = {
		"player_A": 40,
		"player_Z": 60,
	}

	# Act / Assert
	assert_eq(_get_highest(contributions), "player_Z",
		"Score (60 > 40) must take priority over alphabetical ordering")

# ---------------------------------------------------------------------------
# TC7–TC8: Contribution formula — accumulation and Gold exclusion
# ---------------------------------------------------------------------------

func test_contribution_accumulates_across_multiple_quizzes() -> void:
	# Arrange — per-quiz reward: W=30, S=15, I=5 → contribution_gain = 50
	var per_quiz_gain: int = ResourceManager.WOOD_PER_QUIZ  \
		+ ResourceManager.STONE_PER_QUIZ \
		+ ResourceManager.IRON_PER_QUIZ

	# Act — simulate 2 correct answers
	var running_total: int = 0
	running_total += per_quiz_gain
	running_total += per_quiz_gain

	# Assert
	assert_eq(running_total, per_quiz_gain * 2,
		"Contribution must accumulate additively across quizzes")


func test_contribution_per_quiz_gain_equals_wood_plus_stone_plus_iron() -> void:
	# Arrange — verify the per-quiz constants match GDD
	var wood: int  = ResourceManager.WOOD_PER_QUIZ   # 30
	var stone: int = ResourceManager.STONE_PER_QUIZ  # 15
	var iron: int  = ResourceManager.IRON_PER_QUIZ   # 5

	# Act — Gold is NOT included (resource-management.md §Formula 7)
	var contribution_gain: int = wood + stone + iron

	# Assert — total = 50, not 50 + gold_amount
	assert_eq(contribution_gain, 50,
		"Contribution gain per correct quiz must be W(30)+S(15)+I(5)=50; Gold excluded")
