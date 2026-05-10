## Unit tests cho Lobby UI — ping helper, team key mapping, panel visibility.
## Chạy với GUT: https://github.com/bitwes/Gut
## See: design/gdd/team-management.md — Acceptance Criteria
extends GutTest

# ---------------------------------------------------------------------------
# Setup
# ---------------------------------------------------------------------------

const LOBBY_SCENE := preload("res://src/ui/lobby/Lobby.tscn")

## Instantiate lobby với host_mode được set trước khi _ready() chạy.
func _make_lobby(host: bool) -> Control:
	GameState.reset()
	GameState.host_mode = host
	GameState.my_session_id = "test_session_001"
	var lobby: Control = LOBBY_SCENE.instantiate()
	add_child_autofree(lobby)
	return lobby


func after_each() -> void:
	GameState.reset()
	GameState.host_mode = false
	GameState.my_session_id = ""


# ---------------------------------------------------------------------------
# TC1–TC3: _get_peer_ping — không có ENet peer → trả về -1
# Gọi qua .call() vì lobby typed là Control, method thuộc script layer.
# ---------------------------------------------------------------------------

func test_get_peer_ping_returns_minus_one_for_invalid_peer_id() -> void:
	# Arrange
	var lobby := _make_lobby(true)

	# Act
	var result: int = lobby.call("_get_peer_ping", -1) as int

	# Assert
	assert_eq(result, -1,
		"_get_peer_ping(-1) phải trả về -1 (peer_id không hợp lệ)")


func test_get_peer_ping_returns_minus_one_for_server_peer_id() -> void:
	# Arrange
	var lobby := _make_lobby(true)

	# Act: peer_id = 1 là server, không có RTT
	var result: int = lobby.call("_get_peer_ping", 1) as int

	# Assert
	assert_eq(result, -1,
		"_get_peer_ping(1) phải trả về -1 (peer_id 1 = server, không đo RTT)")


func test_get_peer_ping_returns_minus_one_when_no_enet_peer_connected() -> void:
	# Arrange
	var lobby := _make_lobby(true)

	# Act: peer_id = 2 (client hợp lệ) nhưng không có ENet connection trong test
	var result: int = lobby.call("_get_peer_ping", 2) as int

	# Assert
	assert_eq(result, -1,
		"_get_peer_ping phải trả về -1 khi ENetMultiplayerPeer chưa được khởi tạo")


# ---------------------------------------------------------------------------
# TC4–TC7: _team_key — map TeamID → localization key suffix
# ---------------------------------------------------------------------------

func test_team_key_red_returns_red_string() -> void:
	# Arrange
	var lobby := _make_lobby(false)

	# Act + Assert
	assert_eq(lobby.call("_team_key", GameState.TeamID.RED) as String, "red",
		"_team_key(RED) phải trả về 'red'")


func test_team_key_blue_returns_blue_string() -> void:
	# Arrange
	var lobby := _make_lobby(false)

	# Act + Assert
	assert_eq(lobby.call("_team_key", GameState.TeamID.BLUE) as String, "blue",
		"_team_key(BLUE) phải trả về 'blue'")


func test_team_key_yellow_returns_yellow_string() -> void:
	# Arrange
	var lobby := _make_lobby(false)

	# Act + Assert
	assert_eq(lobby.call("_team_key", GameState.TeamID.YELLOW) as String, "yellow",
		"_team_key(YELLOW) phải trả về 'yellow'")


func test_team_key_none_returns_empty_string() -> void:
	# Arrange
	var lobby := _make_lobby(false)

	# Act + Assert
	assert_eq(lobby.call("_team_key", GameState.TeamID.NONE) as String, "",
		"_team_key(NONE) phải trả về '' (không có tên team)")


# ---------------------------------------------------------------------------
# TC8–TC9: PlayersPanel visibility — chỉ host mới thấy
# ---------------------------------------------------------------------------

func test_players_panel_visible_for_host() -> void:
	# Arrange + Act
	var lobby := _make_lobby(true)

	# Assert
	var panel: PanelContainer = lobby.get_node("Main/PlayersPanel")
	assert_true(panel.visible,
		"PlayersPanel phải visible = true khi host_mode = true")


func test_players_panel_hidden_for_student() -> void:
	# Arrange + Act
	var lobby := _make_lobby(false)

	# Assert
	var panel: PanelContainer = lobby.get_node("Main/PlayersPanel")
	assert_false(panel.visible,
		"PlayersPanel phải visible = false với học sinh (host_mode = false)")


# ---------------------------------------------------------------------------
# TC10–TC11: StartButton / ReadyButton — host vs học sinh
# ---------------------------------------------------------------------------

func test_start_button_visible_only_for_host() -> void:
	# Arrange
	var lobby_host    := _make_lobby(true)
	var lobby_student := _make_lobby(false)

	# Assert
	assert_true(lobby_host.get_node("Main/BottomBar/StartButton").visible,
		"StartButton phải visible với host")
	assert_false(lobby_student.get_node("Main/BottomBar/StartButton").visible,
		"StartButton phải ẩn với học sinh")


func test_ready_button_hidden_for_host() -> void:
	# Arrange
	var lobby_host    := _make_lobby(true)
	var lobby_student := _make_lobby(false)

	# Assert
	assert_false(lobby_host.get_node("Main/BottomBar/ReadyButton").visible,
		"ReadyButton phải ẩn với host (giáo viên không cần sẵn sàng)")
	assert_true(lobby_student.get_node("Main/BottomBar/ReadyButton").visible,
		"ReadyButton phải visible với học sinh")


# ---------------------------------------------------------------------------
# TC12–TC13: Players panel title cập nhật đúng số lượng học sinh
# ---------------------------------------------------------------------------

func test_players_panel_title_shows_zero_when_no_students() -> void:
	# Arrange: không có player nào (GameState.reset() đã clear)
	var lobby := _make_lobby(true)

	# Act: force refresh
	lobby.call("_refresh_players_panel")

	# Assert
	var title: Label = lobby.get_node("Main/PlayersPanel/PlayersContent/PlayersPanelTitle")
	assert_true(title.text.contains("0"),
		"Title panel phải hiển thị '0' khi không có học sinh kết nối")


func test_players_panel_title_shows_correct_count_after_players_join() -> void:
	# Arrange
	var lobby := _make_lobby(true)
	GameState.add_player("s_001", "Học Sinh 1", 2)
	GameState.add_player("s_002", "Học Sinh 2", 3)

	# Act
	lobby.call("_refresh_players_panel")

	# Assert
	var title: Label = lobby.get_node("Main/PlayersPanel/PlayersContent/PlayersPanelTitle")
	assert_true(title.text.contains("2"),
		"Title panel phải hiển thị '2' khi có 2 học sinh kết nối")
