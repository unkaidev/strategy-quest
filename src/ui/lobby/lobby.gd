## Lobby Screen — Player chọn team, ấn Ready, host start match.
## See: design/gdd/team-management.md, design/gdd/match-state-machine.md
class_name Lobby
extends Control

# ---------------------------------------------------------------------------
# Constants
# ---------------------------------------------------------------------------

const MAX_TEAM_SIZE: int = 3

const TEAM_COLORS: Dictionary = {
	GameState.TeamID.RED:    Color(0.9, 0.2, 0.2),
	GameState.TeamID.BLUE:   Color(0.2, 0.5, 0.9),
	GameState.TeamID.YELLOW: Color(0.9, 0.8, 0.1),
}

const _TEXTS: Dictionary = {
	"VI": {
		"title":          "Phòng Chờ",
		"khoi_label":     "Khối thi: %s",
		"ready":          "Sẵn Sàng",
		"unready":        "Chờ",
		"start":          "Bắt Đầu Trận",
		"back":           "Rời Phòng",
		"team_red":       "Đỏ",
		"team_blue":      "Xanh",
		"team_yellow":    "Vàng",
		"join":           "Vào",
		"full":           "Đầy",
		"kick":           "Kick",
		"leave":           "Rời",
		"cooldown":        "Chờ %.0fs...",
		"waiting_label":   "Chưa chọn team:",
		"waiting_none":    "— (tất cả đã vào team)",
		"self_host":       "👨‍🏫 Giáo viên (Host)",
		"self_no_team":    "Bạn: %s  |  Chưa chọn team",
		"self_in_team":    "Bạn: %s  |  Đội %s",
		"status_waiting": "Chờ người chơi...",
		"status_ready":   "Tất cả sẵn sàng!",
		"status_not_all": "%d/%d người sẵn sàng",
		"status_team_empty": "Cần ít nhất 1 người/team",
		"connecting":     "Đang kết nối...",
		"players_title":  "Học sinh kết nối (%d)",
		"ping_ms":        "%d ms",
		"ping_unknown":   "--",
		"no_players":     "Chưa có học sinh nào kết nối",
		"leave_confirm_body":   "Rời phòng sẽ kết thúc session và văng tất cả học sinh.",
		"leave_confirm_ok":     "Xác Nhận Rời Phòng",
		"leave_confirm_cancel": "Hủy",
		"kicked_title": "Đã bị rời khỏi phòng",
		"kicked_body":  "Giáo viên đã xóa bạn khỏi phòng chờ.\nBạn sẽ được đưa về màn hình chính.",
		"kicked_ok":    "Đã hiểu",
		"badge_ready":        "Sẵn sàng",
		"badge_not_ready":    "Chưa sẵn sàng",
		"badge_disconnected": "Mất kết nối",
		"toast_disconnect_fmt": "%s mất kết nối",
		"toast_reconnecting":   "Đang thử kết nối lại...",
	},
	"EN": {
		"title":          "Lobby",
		"khoi_label":     "Exam block: %s",
		"ready":          "Ready",
		"unready":        "Not Ready",
		"start":          "Start Match",
		"back":           "Leave",
		"team_red":       "Red",
		"team_blue":      "Blue",
		"team_yellow":    "Yellow",
		"join":           "Join",
		"full":           "Full",
		"kick":           "Kick",
		"leave":          "Leave",
		"cooldown":       "Wait %.0fs...",
		"waiting_label":  "Not in a team:",
		"waiting_none":   "— (everyone has joined a team)",
		"self_host":      "👨‍🏫 Teacher (Host)",
		"self_no_team":   "You: %s  |  No team yet",
		"self_in_team":   "You: %s  |  Team %s",
		"status_waiting": "Waiting for players...",
		"status_ready":   "All players ready!",
		"status_not_all": "%d/%d players ready",
		"status_team_empty": "Need at least 1 player per team",
		"connecting":     "Connecting...",
		"players_title":  "Connected students (%d)",
		"ping_ms":        "%d ms",
		"ping_unknown":   "--",
		"no_players":     "No students connected yet",
		"leave_confirm_body":   "Leaving will end the session and remove all students.",
		"leave_confirm_ok":     "Confirm Leave",
		"leave_confirm_cancel": "Cancel",
		"kicked_title": "Removed from room",
		"kicked_body":  "The teacher has removed you from the waiting room.\nYou will be returned to the main screen.",
		"kicked_ok":    "Got it",
		"badge_ready":        "Ready",
		"badge_not_ready":    "Not ready",
		"badge_disconnected": "Disconnected",
		"toast_disconnect_fmt": "%s disconnected",
		"toast_reconnecting":   "Attempting to reconnect...",
	},
}

# ---------------------------------------------------------------------------
# Node references
# ---------------------------------------------------------------------------

@onready var _title_label:       Label         = $Main/TitleLabel
@onready var _khoi_label:        Label         = $Main/KhoiLabel
@onready var _self_info_label:   Label         = $Main/SelfInfoBar/SelfInfoLabel
@onready var _players_panel:     PanelContainer= $Main/PlayersPanel
@onready var _players_panel_title: Label       = $Main/PlayersPanel/PlayersContent/PlayersPanelTitle
@onready var _players_list:      VBoxContainer = $Main/PlayersPanel/PlayersContent/PlayersList
@onready var _waiting_label:     Label         = $Main/WaitingSection/WaitingLabel
@onready var _waiting_names:     Label         = $Main/WaitingSection/WaitingNames
@onready var _teams_row:      HBoxContainer = $Main/TeamsRow
@onready var _status_label:   Label         = $Main/BottomBar/StatusLabel
@onready var _ready_button:   Button        = $Main/BottomBar/ReadyButton
@onready var _start_button:   Button        = $Main/BottomBar/StartButton
@onready var _back_button:    Button        = $Main/BottomBar/BackButton

# Team columns (built dynamically in _build_team_columns)
var _team_columns: Dictionary = {}   # TeamID → VBoxContainer
var _join_buttons: Dictionary = {}   # TeamID → Button
var _member_lists: Dictionary = {}   # TeamID → VBoxContainer
## Toast container — tái sử dụng để stack nhiều thông báo disconnect.
var _toast_container: VBoxContainer = null

# ---------------------------------------------------------------------------
# State
# ---------------------------------------------------------------------------

var _my_session_id: String = ""
var _is_ready: bool = false
## Client-side cooldown mirror — prevents rapid team-switch UI spam.
var _team_action_cooldown: float = 0.0
## Host-only ping refresh timer.
var _ping_poll_timer: float = 0.0

# ---------------------------------------------------------------------------
# Lifecycle
# ---------------------------------------------------------------------------

func _ready() -> void:
	assert(_title_label         != null, "Missing: Main/TitleLabel")
	assert(_khoi_label          != null, "Missing: Main/KhoiLabel")
	assert(_self_info_label     != null, "Missing: Main/SelfInfoBar/SelfInfoLabel")
	assert(_players_panel       != null, "Missing: Main/PlayersPanel")
	assert(_players_panel_title != null, "Missing: Main/PlayersPanel/PlayersContent/PlayersPanelTitle")
	assert(_players_list        != null, "Missing: Main/PlayersPanel/PlayersContent/PlayersList")
	assert(_waiting_label       != null, "Missing: Main/WaitingSection/WaitingLabel")
	assert(_waiting_names       != null, "Missing: Main/WaitingSection/WaitingNames")
	assert(_teams_row     != null, "Missing: Main/TeamsRow")
	assert(_status_label != null, "Missing: Main/BottomBar/StatusLabel")
	assert(_ready_button != null, "Missing: Main/BottomBar/ReadyButton")
	assert(_start_button != null, "Missing: Main/BottomBar/StartButton")
	assert(_back_button  != null, "Missing: Main/BottomBar/BackButton")

	_my_session_id = _get_my_session_id()

	_build_team_columns()
	_update_ui_text()
	_refresh_all_teams()
	_update_bottom_bar()

	# Host-only: Start button + players panel
	_start_button.visible = GameState.host_mode
	_players_panel.visible = GameState.host_mode
	# Students: Ready button
	_ready_button.visible = not GameState.host_mode

	# Connect signals
	_ready_button.pressed.connect(_on_ready_pressed)
	_start_button.pressed.connect(_on_start_pressed)
	_back_button.pressed.connect(_on_back_pressed)

	NetworkManager.player_ready_changed.connect(_on_player_ready_changed)
	NetworkManager.player_kicked.connect(_on_player_kicked)
	NetworkManager.match_starting.connect(_on_match_starting)
	NetworkManager.peer_joined.connect(_on_peer_joined)
	NetworkManager.peer_left.connect(_on_peer_left)
	GameState.team_updated.connect(_on_team_updated)
	GameState.player_joined.connect(_on_player_joined)
	GameState.player_left.connect(_on_player_left)
	if not GameState.host_mode:
		NetworkManager.reconnect_started.connect(_on_reconnect_started)

	# Settings button — accessible from Lobby (accessibility.md Rule 5)
	var settings_btn := Button.new()
	settings_btn.text = "⚙ " + ("Cài Đặt" if SettingsManager.current_language == "VI" else "Settings")
	settings_btn.pressed.connect(_on_settings_pressed)
	$Main/BottomBar.add_child(settings_btn)

	_wire_ui_click_sfx()


func _exit_tree() -> void:
	if NetworkManager.player_ready_changed.is_connected(_on_player_ready_changed):
		NetworkManager.player_ready_changed.disconnect(_on_player_ready_changed)
	if NetworkManager.player_kicked.is_connected(_on_player_kicked):
		NetworkManager.player_kicked.disconnect(_on_player_kicked)
	if NetworkManager.match_starting.is_connected(_on_match_starting):
		NetworkManager.match_starting.disconnect(_on_match_starting)
	if NetworkManager.peer_joined.is_connected(_on_peer_joined):
		NetworkManager.peer_joined.disconnect(_on_peer_joined)
	if NetworkManager.peer_left.is_connected(_on_peer_left):
		NetworkManager.peer_left.disconnect(_on_peer_left)
	if GameState.team_updated.is_connected(_on_team_updated):
		GameState.team_updated.disconnect(_on_team_updated)
	if GameState.player_joined.is_connected(_on_player_joined):
		GameState.player_joined.disconnect(_on_player_joined)
	if GameState.player_left.is_connected(_on_player_left):
		GameState.player_left.disconnect(_on_player_left)
	if not GameState.host_mode:
		if NetworkManager.reconnect_started.is_connected(_on_reconnect_started):
			NetworkManager.reconnect_started.disconnect(_on_reconnect_started)

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

func _wire_ui_click_sfx() -> void:
	for btn: Button in find_children("*", "Button", true, false):
		btn.pressed.connect(func() -> void: AudioManager.play_sfx("ui_click"))


func _on_settings_pressed() -> void:
	SettingsScreen.return_path = "res://src/ui/lobby/Lobby.tscn"
	get_tree().change_scene_to_file("res://src/ui/settings/Settings.tscn")

# ---------------------------------------------------------------------------
# Cooldown tick
# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	if _team_action_cooldown > 0.0:
		_team_action_cooldown -= delta
		if _team_action_cooldown <= 0.0:
			_team_action_cooldown = 0.0
		_update_bottom_bar()  # refreshes cooldown status text + button states

	if GameState.host_mode:
		_ping_poll_timer -= delta
		if _ping_poll_timer <= 0.0:
			_ping_poll_timer = 2.0
			_refresh_players_panel()

# ---------------------------------------------------------------------------
# Build static UI
# ---------------------------------------------------------------------------

func _build_team_columns() -> void:
	for child in _teams_row.get_children():
		child.queue_free()

	var t := _t_dict()
	var team_names := {
		GameState.TeamID.RED:    t["team_red"],
		GameState.TeamID.BLUE:   t["team_blue"],
		GameState.TeamID.YELLOW: t["team_yellow"],
	}

	for team_id: GameState.TeamID in [GameState.TeamID.RED, GameState.TeamID.BLUE, GameState.TeamID.YELLOW]:
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 8)

		# Team header
		var header := Label.new()
		header.text = team_names[team_id]
		header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		header.modulate = TEAM_COLORS[team_id]
		header.add_theme_font_size_override("font_size", 18)
		col.add_child(header)

		# Member list
		var member_list := VBoxContainer.new()
		member_list.add_theme_constant_override("separation", 4)
		col.add_child(member_list)
		_member_lists[team_id] = member_list

		# Join button — hidden for host (teacher doesn't join a team)
		var join_btn := Button.new()
		join_btn.text = t["join"]
		join_btn.custom_minimum_size = Vector2(0, 40)
		join_btn.visible = not GameState.host_mode
		join_btn.pressed.connect(_on_join_team_pressed.bind(team_id))
		col.add_child(join_btn)
		_join_buttons[team_id] = join_btn

		_teams_row.add_child(col)
		_team_columns[team_id] = col

# ---------------------------------------------------------------------------
# Refresh UI from GameState
# ---------------------------------------------------------------------------

func _refresh_all_teams() -> void:
	for team_id: GameState.TeamID in [GameState.TeamID.RED, GameState.TeamID.BLUE, GameState.TeamID.YELLOW]:
		_refresh_team(team_id)
	_refresh_waiting_section()
	_refresh_self_info()
	if GameState.host_mode:
		_refresh_players_panel()


## Update the self-info bar with own name and current team.
func _refresh_self_info() -> void:
	var t := _t_dict()
	if GameState.host_mode:
		_self_info_label.text = t["self_host"]
		_self_info_label.modulate = Color(0.9, 0.85, 0.5)  # warm gold for teacher
		return

	var my_data: Dictionary = GameState.players.get(_my_session_id, {}) as Dictionary
	var my_name: String = my_data.get("display_name", "?") as String
	var my_team: GameState.TeamID = my_data.get("team_id", GameState.TeamID.NONE) as GameState.TeamID

	if my_team == GameState.TeamID.NONE:
		_self_info_label.text = t["self_no_team"] % my_name
		_self_info_label.modulate = Color(0.75, 0.75, 0.75)  # gray — no team
	else:
		var team_name: String = t.get("team_" + _team_key(my_team), "?") as String
		_self_info_label.text = t["self_in_team"] % [my_name, team_name]
		_self_info_label.modulate = TEAM_COLORS.get(my_team, Color.WHITE) as Color


## Maps TeamID to the localization key suffix (e.g. RED → "red").
func _team_key(team_id: GameState.TeamID) -> String:
	match team_id:
		GameState.TeamID.RED:    return "red"
		GameState.TeamID.BLUE:   return "blue"
		GameState.TeamID.YELLOW: return "yellow"
		_: return ""


## Host-only: rebuild the connected-students panel with name + ping.
func _refresh_players_panel() -> void:
	var t := _t_dict()
	for child in _players_list.get_children():
		child.queue_free()

	var student_count := 0
	for session_id: String in GameState.players:
		var p: Dictionary = GameState.players[session_id] as Dictionary
		var peer_id: int   = p.get("peer_id", -1) as int
		var disp_name: String      = p.get("display_name", session_id.left(8)) as String
		var team_id: GameState.TeamID = p.get("team_id", GameState.TeamID.NONE) as GameState.TeamID

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)

		# Team colour dot
		var dot := Label.new()
		dot.text = "●"
		dot.modulate = TEAM_COLORS.get(team_id, Color(0.45, 0.45, 0.45)) as Color
		dot.custom_minimum_size = Vector2(16, 0)
		row.add_child(dot)

		# Name
		var name_lbl := Label.new()
		name_lbl.text = disp_name
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_lbl)

		# Ping
		var ping_ms := _get_peer_ping(peer_id)
		var ping_lbl := Label.new()
		ping_lbl.custom_minimum_size = Vector2(56, 0)
		ping_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		if ping_ms < 0:
			ping_lbl.text    = t["ping_unknown"]
			ping_lbl.modulate = Color(0.5, 0.5, 0.5)
		else:
			ping_lbl.text = t["ping_ms"] % ping_ms
			if ping_ms < 50:
				ping_lbl.modulate = Color(0.2, 0.9, 0.3)   # green
			elif ping_ms < 120:
				ping_lbl.modulate = Color(0.9, 0.8, 0.2)   # yellow
			else:
				ping_lbl.modulate = Color(0.9, 0.3, 0.2)   # red
		row.add_child(ping_lbl)

		_players_list.add_child(row)
		student_count += 1

	if student_count == 0:
		var empty_lbl := Label.new()
		empty_lbl.text = t["no_players"]
		empty_lbl.modulate = Color(0.5, 0.5, 0.5)
		_players_list.add_child(empty_lbl)

	_players_panel_title.text = t["players_title"] % student_count


## Returns RTT in ms for a connected peer; -1 if unavailable (host or unknown).
func _get_peer_ping(peer_id: int) -> int:
	if peer_id <= 1:
		return -1  # peer_id 1 = server itself; no RTT
	var enet_peer := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if enet_peer == null:
		return -1
	var packet_peer: ENetPacketPeer = enet_peer.get_peer(peer_id)
	if packet_peer == null:
		return -1
	return int(packet_peer.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME))


## Show players who are connected but haven't joined any team yet.
func _refresh_waiting_section() -> void:
	var t := _t_dict()
	_waiting_label.text = t["waiting_label"]
	var waiting_names: Array[String] = []
	for session_id: String in GameState.players:
		var p: Dictionary = GameState.players[session_id] as Dictionary
		if (p.get("team_id", GameState.TeamID.NONE) as GameState.TeamID) == GameState.TeamID.NONE:
			var disp_name: String = p.get("display_name", session_id.left(8)) as String
			waiting_names.append(disp_name)
	if waiting_names.is_empty():
		_waiting_names.text = t["waiting_none"]
	else:
		_waiting_names.text = ", ".join(PackedStringArray(waiting_names))


func _refresh_team(team_id: GameState.TeamID) -> void:
	if not team_id in _member_lists:
		return
	var member_list: VBoxContainer = _member_lists[team_id]
	for child in member_list.get_children():
		child.queue_free()

	var members: Array = GameState.teams[team_id]["members"]
	for session_id: String in members:
		_add_member_row(member_list, session_id, team_id)

	# Pad empty slots visually
	for _i: int in (MAX_TEAM_SIZE - members.size()):
		var slot := Label.new()
		slot.text = "—"
		slot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		slot.modulate = Color(0.4, 0.4, 0.4)
		member_list.add_child(slot)

	# Update join button
	var join_btn: Button = _join_buttons[team_id]
	var is_full := members.size() >= MAX_TEAM_SIZE
	var on_cooldown := _team_action_cooldown > 0.0
	join_btn.disabled = is_full or on_cooldown
	if is_full:
		join_btn.text = _t_dict()["full"]
	elif on_cooldown:
		join_btn.text = _t_dict()["cooldown"] % _team_action_cooldown
	else:
		join_btn.text = _t_dict()["join"]


func _add_member_row(parent: VBoxContainer, session_id: String, _team_id: GameState.TeamID) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)

	var player_data: Dictionary = GameState.players.get(session_id, {}) as Dictionary
	var display_name: String = player_data.get("display_name", session_id.left(8)) as String
	var is_ready: bool = player_data.get("is_ready", false) as bool
	var player_connected: bool = (player_data.get("connection_status", "DISCONNECTED") as String) == "CONNECTED"

	# Ready indicator (colorblind-safe: shape + text + tooltip)
	var badge := _make_ready_badge(is_ready, player_connected)
	row.add_child(badge)

	# Player name
	var name_lbl := Label.new()
	name_lbl.text = display_name
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.modulate = Color(1, 1, 1) if player_connected else Color(0.5, 0.5, 0.5)
	row.add_child(name_lbl)

	# Kick button (host only, not self)
	if GameState.host_mode and session_id != _my_session_id:
		var kick_btn := Button.new()
		kick_btn.text = _t_dict()["kick"]
		kick_btn.custom_minimum_size = Vector2(50, 28)
		kick_btn.pressed.connect(_on_kick_pressed.bind(session_id))
		row.add_child(kick_btn)

	# Leave button (own row, student only, not on cooldown)
	if not GameState.host_mode and session_id == _my_session_id:
		var leave_btn := Button.new()
		leave_btn.text = _t_dict()["leave"]
		leave_btn.custom_minimum_size = Vector2(50, 28)
		leave_btn.disabled = _team_action_cooldown > 0.0
		leave_btn.pressed.connect(_on_leave_team_pressed)
		row.add_child(leave_btn)

	parent.add_child(row)

# ---------------------------------------------------------------------------
# Bottom bar
# ---------------------------------------------------------------------------

func _update_bottom_bar() -> void:
	var t := _t_dict()
	var total_players := GameState.players.size()
	var ready_count := 0
	for pid: String in GameState.players:
		if GameState.players[pid].get("is_ready", false):
			ready_count += 1

	# Check team coverage
	var any_team_empty := false
	for team_id: GameState.TeamID in [GameState.TeamID.RED, GameState.TeamID.BLUE, GameState.TeamID.YELLOW]:
		if GameState.teams[team_id]["members"].size() == 0:
			any_team_empty = true
			break

	if total_players == 0:
		_status_label.text = t["status_waiting"]
		_start_button.disabled = true
		return

	if any_team_empty:
		_status_label.text = t["status_team_empty"]
		_start_button.disabled = true
		return

	if ready_count == total_players:
		_status_label.text = t["status_ready"]
		_start_button.disabled = false
	else:
		_status_label.text = t["status_not_all"] % [ready_count, total_players]
		_start_button.disabled = true

	# Ready button text reflects current state
	_ready_button.text = t["unready"] if _is_ready else t["ready"]

# ---------------------------------------------------------------------------
# Button handlers
# ---------------------------------------------------------------------------

func _on_join_team_pressed(team_id: GameState.TeamID) -> void:
	if _team_action_cooldown > 0.0:
		return
	NetworkManager.rpc_request_join_team.rpc_id(1, int(team_id))
	_start_cooldown()


func _on_leave_team_pressed() -> void:
	if _team_action_cooldown > 0.0:
		return
	NetworkManager.rpc_request_leave_team.rpc_id(1)
	_start_cooldown()


func _start_cooldown() -> void:
	_team_action_cooldown = NetworkManager.TEAM_SWITCH_COOLDOWN
	_refresh_all_teams()
	_update_bottom_bar()


func _on_ready_pressed() -> void:
	_is_ready = not _is_ready
	NetworkManager.rpc_set_ready.rpc_id(1, _is_ready)
	_ready_button.text = _t_dict()["unready"] if _is_ready else _t_dict()["ready"]


func _on_start_pressed() -> void:
	if not GameState.all_players_ready():
		return
	for team_id: GameState.TeamID in [GameState.TeamID.RED, GameState.TeamID.BLUE, GameState.TeamID.YELLOW]:
		if GameState.teams[team_id]["members"].size() == 0:
			return
	NetworkManager.start_match()


func _on_kick_pressed(session_id: String) -> void:
	NetworkManager.kick_player(session_id)


func _on_back_pressed() -> void:
	if multiplayer.is_server():
		_show_leave_confirmation()
	else:
		NetworkManager.disconnect_from_server()
		SceneTransition.go_to("res://src/ui/startup/Startup.tscn")

# ---------------------------------------------------------------------------
# Network callbacks
# ---------------------------------------------------------------------------

func _on_player_ready_changed(_session_id: String, _is_rdy: bool) -> void:
	_refresh_all_teams()
	_update_bottom_bar()


func _on_player_kicked(session_id: String) -> void:
	if session_id.is_empty():
		_show_kicked_modal()
		return
	_refresh_all_teams()
	_update_bottom_bar()


func _on_match_starting() -> void:
	get_tree().change_scene_to_file("res://src/ui/game/Countdown.tscn")


func _on_peer_joined(_peer_id: int) -> void:
	_refresh_all_teams()
	_update_bottom_bar()


func _on_peer_left(peer_id: int) -> void:
	var player_name := _find_player_name_by_peer(peer_id)
	_refresh_all_teams()
	_update_bottom_bar()
	if not player_name.is_empty():
		_show_disconnect_toast(player_name)


func _on_team_updated(_team_id: GameState.TeamID) -> void:
	_refresh_all_teams()
	_update_bottom_bar()


func _on_player_joined(_session_id: String) -> void:
	_refresh_all_teams()
	_update_bottom_bar()


func _on_player_left(_session_id: String) -> void:
	_refresh_all_teams()
	_update_bottom_bar()


func _on_reconnect_started() -> void:
	SceneTransition.go_to("res://src/ui/startup/Startup.tscn")

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

func _update_ui_text() -> void:
	var t := _t_dict()
	_title_label.text   = t["title"]
	_khoi_label.text    = t["khoi_label"] % GameState.selected_khoi
	_waiting_label.text = t["waiting_label"]
	_back_button.text   = t["back"]
	_start_button.text  = t["start"]
	_ready_button.text  = t["ready"]


func _get_my_session_id() -> String:
	return GameState.my_session_id


func _t_dict() -> Dictionary:
	var lang := SettingsManager.current_language
	return _TEXTS.get(lang, _TEXTS["VI"]) as Dictionary


## Colorblind-safe ready badge: shape (text char) + tooltip. No color-only encoding.
func _make_ready_badge(is_ready: bool, is_connected: bool) -> Button:
	var badge := Button.new()
	badge.custom_minimum_size = Vector2(24, 24)
	badge.flat = true
	badge.focus_mode = Control.FOCUS_NONE
	badge.mouse_filter = Control.MOUSE_FILTER_STOP
	if not is_connected:
		badge.text = "!"
		badge.tooltip_text = _t_dict()["badge_disconnected"]
		badge.modulate = Color(1.0, 0.435, 0.0)
	elif is_ready:
		badge.text = "✓"
		badge.tooltip_text = _t_dict()["badge_ready"]
		badge.modulate = Color(0.180, 0.490, 0.196)
	else:
		badge.text = "−"
		badge.tooltip_text = _t_dict()["badge_not_ready"]
		badge.modulate = Color(0.620, 0.620, 0.620)
	return badge


## Fix C-2: Confirmation dialog trước khi host rời phòng (destructive action).
func _show_leave_confirmation() -> void:
	var dialog := ConfirmationDialog.new()
	dialog.dialog_text = _t_dict()["leave_confirm_body"]
	dialog.ok_button_text = _t_dict()["leave_confirm_ok"]
	dialog.cancel_button_text = _t_dict()["leave_confirm_cancel"]
	dialog.get_ok_button().focus_mode = Control.FOCUS_ALL
	dialog.get_cancel_button().focus_mode = Control.FOCUS_ALL
	dialog.confirmed.connect(func() -> void:
		NetworkManager.stop_server()
		SceneTransition.go_to("res://src/ui/startup/Startup.tscn")
	)
	dialog.canceled.connect(func() -> void: dialog.queue_free())
	add_child(dialog)
	dialog.popup_centered(Vector2(440, 200))
	AudioManager.play_sfx("ui_click")


## Fix C-3: Modal thông báo bị kick trước khi chuyển về Startup.
func _show_kicked_modal() -> void:
	var dialog := AcceptDialog.new()
	dialog.title = _t_dict()["kicked_title"]
	dialog.dialog_text = _t_dict()["kicked_body"]
	dialog.ok_button_text = _t_dict()["kicked_ok"]
	dialog.get_ok_button().focus_mode = Control.FOCUS_ALL
	dialog.confirmed.connect(func() -> void:
		SceneTransition.go_to("res://src/ui/startup/Startup.tscn")
	)
	add_child(dialog)
	dialog.popup_centered(Vector2(400, 220))


## Fix M-6: Tìm tên player theo peer_id trước khi GameState.players bị refresh.
func _find_player_name_by_peer(peer_id: int) -> String:
	for sid: String in GameState.players:
		var p: Dictionary = GameState.players[sid] as Dictionary
		if (p.get("peer_id", -1) as int) == peer_id:
			return p.get("display_name", sid.left(8)) as String
	return ""


## Fix M-6: Trả về (hoặc tạo mới) container stack toast ở góc trên phải.
func _get_or_create_toast_container() -> VBoxContainer:
	if _toast_container != null and is_instance_valid(_toast_container):
		return _toast_container
	var layer := CanvasLayer.new()
	layer.layer = 10
	_toast_container = VBoxContainer.new()
	_toast_container.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_toast_container.offset_right = -16
	_toast_container.offset_top = 16
	_toast_container.add_theme_constant_override("separation", 8)
	layer.add_child(_toast_container)
	add_child(layer)
	return _toast_container


## Fix M-6: Toast thông báo player mất kết nối, auto-dismiss sau 4 giây.
func _show_disconnect_toast(player_name: String) -> void:
	var container := _get_or_create_toast_container()
	if container.get_child_count() >= 3:
		container.get_child(0).queue_free()

	var toast := PanelContainer.new()
	toast.custom_minimum_size = Vector2(320, 0)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 8)
	toast.add_child(hbox)

	var icon_lbl := Label.new()
	icon_lbl.text = "✕"
	icon_lbl.modulate = Color(1.0, 0.435, 0.0)
	hbox.add_child(icon_lbl)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(vbox)

	var main_lbl := Label.new()
	main_lbl.text = _t_dict()["toast_disconnect_fmt"] % player_name
	vbox.add_child(main_lbl)

	var sub_lbl := Label.new()
	sub_lbl.text = _t_dict()["toast_reconnecting"]
	sub_lbl.modulate = Color(0.7, 0.7, 0.7)
	sub_lbl.add_theme_font_size_override("font_size", 12)
	vbox.add_child(sub_lbl)

	container.add_child(toast)

	toast.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(toast, "modulate:a", 1.0, 0.3)

	await get_tree().create_timer(4.0).timeout
	if is_instance_valid(toast):
		var out_tween := create_tween()
		out_tween.tween_property(toast, "modulate:a", 0.0, 0.3)
		out_tween.tween_callback(toast.queue_free)
