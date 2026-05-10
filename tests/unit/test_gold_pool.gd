## Unit tests cho GameState gold pool — đảm bảo gold không bao giờ âm.
## Chạy với GUT: https://github.com/bitwes/Gut
## See: design/gdd/resource-management.md — Acceptance Criteria
## Sprint: S2-9
extends GutTest

# ---------------------------------------------------------------------------
# Constants
# ---------------------------------------------------------------------------

const TEAM := GameState.TeamID.RED

# ---------------------------------------------------------------------------
# Setup / Teardown
# ---------------------------------------------------------------------------

func before_each() -> void:
	GameState.reset()


func after_each() -> void:
	GameState.reset()

# ---------------------------------------------------------------------------
# TC1: add_gold → gold tăng đúng lượng
# ---------------------------------------------------------------------------

func test_gold_pool_add_gold_increases_balance() -> void:
	# Arrange
	var before: int = GameState.gold[TEAM] as int

	# Act
	GameState.add_gold(TEAM, 50)

	# Assert
	assert_eq(GameState.gold[TEAM] as int, before + 50,
		"add_gold(50) phải tăng gold đúng 50")

# ---------------------------------------------------------------------------
# TC2: spend_gold đủ tiền → trả về true và gold giảm
# ---------------------------------------------------------------------------

func test_gold_pool_spend_gold_sufficient_returns_true_and_deducts() -> void:
	# Arrange
	GameState.add_gold(TEAM, 100)

	# Act
	var result: bool = GameState.spend_gold(TEAM, 40)

	# Assert
	assert_true(result, "spend_gold với đủ tiền phải trả về true")
	assert_eq(GameState.gold[TEAM] as int, 60,
		"Gold sau spend_gold(40) từ 100 phải là 60")

# ---------------------------------------------------------------------------
# TC3: spend_gold không đủ tiền → trả về false, gold KHÔNG thay đổi
# ---------------------------------------------------------------------------

func test_gold_pool_spend_gold_insufficient_returns_false_and_no_change() -> void:
	# Arrange
	GameState.add_gold(TEAM, 30)
	var before: int = GameState.gold[TEAM] as int

	# Act
	var result: bool = GameState.spend_gold(TEAM, 50)

	# Assert
	assert_false(result, "spend_gold vượt quá số dư phải trả về false")
	assert_eq(GameState.gold[TEAM] as int, before,
		"Gold không được thay đổi khi spend_gold thất bại")

# ---------------------------------------------------------------------------
# TC4: spend_gold không đủ tiền → gold KHÔNG bao giờ âm
# ---------------------------------------------------------------------------

func test_gold_pool_spend_gold_never_goes_negative() -> void:
	# Arrange — bắt đầu ở 0
	assert_eq(GameState.gold[TEAM] as int, 0)

	# Act
	GameState.spend_gold(TEAM, 999)

	# Assert
	assert_gte(GameState.gold[TEAM] as int, 0,
		"Gold không bao giờ được âm — spend_gold phải bị chặn khi không đủ tiền")

# ---------------------------------------------------------------------------
# TC5: spend_gold vừa khít số dư → gold về 0, không âm
# ---------------------------------------------------------------------------

func test_gold_pool_spend_gold_exact_balance_reaches_zero() -> void:
	# Arrange
	GameState.add_gold(TEAM, 75)

	# Act
	var result: bool = GameState.spend_gold(TEAM, 75)

	# Assert
	assert_true(result, "spend_gold vừa khít số dư phải trả về true")
	assert_eq(GameState.gold[TEAM] as int, 0,
		"Gold phải về đúng 0 sau khi tiêu hết")

# ---------------------------------------------------------------------------
# TC6: Nhiều lần spend_gold liên tiếp → gold không bao giờ âm
# ---------------------------------------------------------------------------

func test_gold_pool_repeated_spends_never_go_negative() -> void:
	# Arrange
	GameState.add_gold(TEAM, 100)

	# Act — tiêu 40 + 40 + 40 = 120 > 100; lần thứ 3 phải bị từ chối
	GameState.spend_gold(TEAM, 40)
	GameState.spend_gold(TEAM, 40)
	GameState.spend_gold(TEAM, 40)  # Insufficient — should be rejected

	# Assert
	assert_gte(GameState.gold[TEAM] as int, 0,
		"Sau nhiều lần spend_gold, gold không được âm")

# ---------------------------------------------------------------------------
# TC7: set_gold → gán giá trị tuyệt đối đúng
# ---------------------------------------------------------------------------

func test_gold_pool_set_gold_assigns_exact_value() -> void:
	# Arrange
	GameState.add_gold(TEAM, 200)

	# Act
	GameState.set_gold(TEAM, 55)

	# Assert
	assert_eq(GameState.gold[TEAM] as int, 55,
		"set_gold(55) phải gán gold về đúng 55 bất kể giá trị trước đó")

# ---------------------------------------------------------------------------
# TC8: add_gold → phát signal gold_updated với giá trị mới
# ---------------------------------------------------------------------------

func test_gold_pool_add_gold_emits_gold_updated_signal() -> void:
	# Arrange
	watch_signals(GameState)

	# Act
	GameState.add_gold(TEAM, 20)

	# Assert
	assert_signal_emitted(GameState, "gold_updated",
		"add_gold phải emit signal gold_updated")
	var args: Array = get_signal_parameters(GameState, "gold_updated", 0)
	assert_eq(args[0] as int, TEAM as int,
		"gold_updated phải được emit với đúng team_id")
	assert_eq(args[1] as int, 20,
		"gold_updated phải được emit với giá trị gold mới = 20")

# ---------------------------------------------------------------------------
# TC9: spend_gold thành công → phát signal gold_updated
# ---------------------------------------------------------------------------

func test_gold_pool_spend_gold_success_emits_gold_updated_signal() -> void:
	# Arrange
	GameState.add_gold(TEAM, 100)
	watch_signals(GameState)

	# Act
	GameState.spend_gold(TEAM, 30)

	# Assert
	assert_signal_emitted(GameState, "gold_updated",
		"spend_gold thành công phải emit signal gold_updated")
	var args: Array = get_signal_parameters(GameState, "gold_updated", 0)
	assert_eq(args[1] as int, 70,
		"gold_updated sau spend_gold(30) từ 100 phải emit new_amount = 70")

# ---------------------------------------------------------------------------
# TC10: spend_gold thất bại → KHÔNG phát signal gold_updated
# ---------------------------------------------------------------------------

func test_gold_pool_spend_gold_failure_does_not_emit_signal() -> void:
	# Arrange — gold = 0
	watch_signals(GameState)

	# Act
	GameState.spend_gold(TEAM, 50)  # Phải thất bại

	# Assert
	assert_signal_not_emitted(GameState, "gold_updated",
		"spend_gold thất bại không được emit gold_updated")
