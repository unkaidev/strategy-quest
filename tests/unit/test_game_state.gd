## Unit tests cho GameState — player data, leave_team, team assignment.
## Chạy với GUT: https://github.com/bitwes/Gut
## See: design/gdd/team-management.md — Acceptance Criteria
extends GutTest

# ---------------------------------------------------------------------------
# Setup
# ---------------------------------------------------------------------------

func before_each() -> void:
	GameState.reset()
	GameState.host_mode = false
	GameState.my_session_id = ""


# ---------------------------------------------------------------------------
# TC1–TC2: make_player — cấu trúc PlayerData
# ---------------------------------------------------------------------------

func test_make_player_contains_peer_id_field() -> void:
	# Arrange + Act
	var data: Dictionary = GameState.make_player("sess_001", "Học Sinh A")

	# Assert
	assert_true(data.has("peer_id"),
		"make_player phải trả về dict có field 'peer_id' (dùng bởi ENet ping lookup)")


func test_make_player_peer_id_defaults_to_minus_one() -> void:
	# Arrange + Act
	var data: Dictionary = GameState.make_player("sess_001", "Học Sinh A")

	# Assert
	assert_eq(data["peer_id"], -1,
		"peer_id mặc định phải là -1 (chưa assign ENet peer)")


# ---------------------------------------------------------------------------
# TC3: add_player — lưu peer_id đúng
# ---------------------------------------------------------------------------

func test_add_player_stores_peer_id_correctly() -> void:
	# Arrange
	var session_id := "sess_002"
	var peer_id    := 42

	# Act
	GameState.add_player(session_id, "Học Sinh B", peer_id)

	# Assert
	var stored: int = GameState.players[session_id]["peer_id"] as int
	assert_eq(stored, peer_id,
		"add_player phải lưu peer_id được truyền vào (dùng bởi _get_peer_ping)")


# ---------------------------------------------------------------------------
# TC4–TC5: leave_team — edge cases
# ---------------------------------------------------------------------------

func test_leave_team_returns_false_for_unknown_player() -> void:
	# Arrange: player không tồn tại trong dict

	# Act
	var result: bool = GameState.leave_team("nonexistent_session")

	# Assert
	assert_false(result,
		"leave_team phải trả về false cho player không tồn tại")


func test_leave_team_returns_false_when_player_not_in_team() -> void:
	# Arrange
	GameState.add_player("sess_003", "Học Sinh C", 2)
	# player vừa thêm có team_id = NONE mặc định

	# Act
	var result: bool = GameState.leave_team("sess_003")

	# Assert
	assert_false(result,
		"leave_team phải trả về false khi player chưa vào team nào (TeamID.NONE)")


# ---------------------------------------------------------------------------
# TC6–TC8: leave_team — happy path
# ---------------------------------------------------------------------------

func test_leave_team_returns_true_when_player_is_in_team() -> void:
	# Arrange
	GameState.add_player("sess_004", "Học Sinh D", 3)
	GameState.assign_team("sess_004", GameState.TeamID.RED)

	# Act
	var result: bool = GameState.leave_team("sess_004")

	# Assert
	assert_true(result, "leave_team phải trả về true khi player đang ở trong team")


func test_leave_team_sets_player_team_id_to_none() -> void:
	# Arrange
	GameState.add_player("sess_005", "Học Sinh E", 4)
	GameState.assign_team("sess_005", GameState.TeamID.BLUE)

	# Act
	GameState.leave_team("sess_005")

	# Assert
	var team_id: int = GameState.players["sess_005"]["team_id"] as int
	assert_eq(team_id, GameState.TeamID.NONE,
		"Sau leave_team, player.team_id phải là TeamID.NONE")


func test_leave_team_removes_player_from_team_members_array() -> void:
	# Arrange
	GameState.add_player("sess_006", "Học Sinh F", 5)
	GameState.assign_team("sess_006", GameState.TeamID.YELLOW)
	assert_true("sess_006" in GameState.teams[GameState.TeamID.YELLOW]["members"])

	# Act
	GameState.leave_team("sess_006")

	# Assert
	assert_false("sess_006" in GameState.teams[GameState.TeamID.YELLOW]["members"],
		"Sau leave_team, session_id phải bị xoá khỏi teams[YELLOW].members")


# ---------------------------------------------------------------------------
# TC9: leave_team — signal team_updated được emit
# ---------------------------------------------------------------------------

func test_leave_team_emits_team_updated_signal() -> void:
	# Arrange
	GameState.add_player("sess_007", "Học Sinh G", 6)
	GameState.assign_team("sess_007", GameState.TeamID.RED)
	watch_signals(GameState)

	# Act
	GameState.leave_team("sess_007")

	# Assert
	assert_signal_emitted(GameState, "team_updated",
		"leave_team phải emit team_updated để UI lobby refresh")


# ---------------------------------------------------------------------------
# TC10–TC11: my_session_id — đọc/ghi
# ---------------------------------------------------------------------------

func test_my_session_id_can_be_set_and_read() -> void:
	# Arrange
	var expected := "launch_20260409T120000_123456"

	# Act
	GameState.my_session_id = expected

	# Assert
	assert_eq(GameState.my_session_id, expected,
		"my_session_id phải lưu và trả về đúng giá trị được gán")


func test_my_session_id_is_not_cleared_by_reset() -> void:
	# Arrange: set a value first
	GameState.my_session_id = "some_session"

	# Act: reset() không clear my_session_id (chỉ clear match data)
	GameState.reset()

	# Assert: my_session_id vẫn còn (reset không xoá, per design)
	assert_eq(GameState.my_session_id, "some_session",
		"reset() không được xoá my_session_id (in-memory per-launch identity)")


# ---------------------------------------------------------------------------
# TC12: assign_team — chuyển team tự động rời team cũ
# ---------------------------------------------------------------------------

func test_assign_team_auto_leaves_previous_team() -> void:
	# Arrange
	GameState.add_player("sess_008", "Học Sinh H", 7)
	GameState.assign_team("sess_008", GameState.TeamID.RED)

	# Act: chuyển sang BLUE
	GameState.assign_team("sess_008", GameState.TeamID.BLUE)

	# Assert
	assert_false("sess_008" in GameState.teams[GameState.TeamID.RED]["members"],
		"Khi assign sang team mới, player phải bị xoá khỏi team cũ tự động")
	assert_true("sess_008" in GameState.teams[GameState.TeamID.BLUE]["members"],
		"Player phải có mặt trong team mới sau assign")


# ---------------------------------------------------------------------------
# TC13: assign_team — từ chối khi team đã đầy (3 người)
# ---------------------------------------------------------------------------

func test_assign_team_returns_false_when_team_is_full() -> void:
	# Arrange: 3 player vào cùng team RED
	for i: int in 3:
		var sid := "full_player_%d" % i
		GameState.add_player(sid, "P%d" % i, 10 + i)
		GameState.assign_team(sid, GameState.TeamID.RED)

	# Thêm 1 player thứ 4
	GameState.add_player("overflow_player", "Overflow", 20)

	# Act
	var result: bool = GameState.assign_team("overflow_player", GameState.TeamID.RED)

	# Assert
	assert_false(result,
		"assign_team phải trả về false khi team đã đủ 3 người (MAX_TEAM_SIZE)")
