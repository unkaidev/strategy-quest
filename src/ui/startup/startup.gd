## Startup screen — Host / Join entry point.
## See: design/gdd/ui-hud-system.md, design/gdd/networking-layer.md
class_name Startup
extends Control

# ---------------------------------------------------------------------------
# UI State
# ---------------------------------------------------------------------------

enum UIState { IDLE, CONNECTING, CONNECTED }
var _ui_state: UIState = UIState.IDLE
## Touched flags — field chỉ được tô đỏ sau khi user đã tương tác.
var _name_touched: bool = false
var _ip_touched:   bool = false

# ---------------------------------------------------------------------------
# Spinner state (Label-based character spinner, no animation nodes needed)
# ---------------------------------------------------------------------------

const _SPINNER_CHARS: Array[String] = ["|", "/", "—", "\\"]
var _spinner_index: int   = 0
var _spinner_timer: float = 0.0
var _spinner_active: bool = false
## Reference set in _ready() after node is confirmed present.
var _spinner_label: Label = null
## Waiting overlay shown to students after connecting, before match_config arrives.
var _waiting_overlay: Control = null

# ---------------------------------------------------------------------------
# Node references (set in Startup.tscn)
# ---------------------------------------------------------------------------

@onready var _lang_vi_button: Button    = $VBox/LanguageSection/LangVIButton
@onready var _lang_en_button: Button    = $VBox/LanguageSection/LangENButton
@onready var _host_button: Button       = $VBox/HostButton
@onready var _join_button: Button       = $VBox/JoinButton
@onready var _ip_input: LineEdit        = $VBox/JoinSection/IPInput
@onready var _port_input: LineEdit      = $VBox/JoinSection/PortInput
@onready var _status_label: Label       = $VBox/StatusLabel
@onready var _loading_bar: ProgressBar  = $VBox/LoadingBar
@onready var _disconnect_button: Button = $VBox/DisconnectButton
@onready var _quiz_manager_button: Button    = $VBox/QuizManagerButton
@onready var _setup_button: Button           = $VBox/SetupButton
@onready var _back_button: Button            = $VBox/BackButton
@onready var _change_password_button: Button = $VBox/ChangePasswordButton
@onready var _name_input: LineEdit           = $VBox/JoinSection/NameInput
@onready var _join_section: VBoxContainer    = $VBox/JoinSection
@onready var _scan_button: Button            = $VBox/JoinSection/ScanButton
@onready var _scan_results: VBoxContainer    = $VBox/JoinSection/ScanResults
@onready var _scan_status_label: Label       = $VBox/JoinSection/ScanResults/ScanStatusLabel
@onready var _host_list: VBoxContainer       = $VBox/JoinSection/ScanResults/HostList

# ---------------------------------------------------------------------------
# Localization texts
# ---------------------------------------------------------------------------

const _TEXTS := {
	"VI": {
		"reconnecting_fmt":  "Đang kết nối lại... (lần %d/%d)",
		"reconnect_failed":  "Không thể kết nối — kiểm tra IP và mạng",
		"host":            "Host Trận Đấu",
		"join":            "Tham Gia",
		"connect":         "Kết Nối",
		"disconnect":      "Ngắt Kết Nối",
		"quiz_manager":    "Soạn Câu Hỏi",
		"setup":           "Cài Đặt Trận",
		"back":            "Quay Lại",
		"change_password": "Đổi Mật Khẩu",
		"name_label":      "Tên của bạn:",
		"ip_label":        "Địa chỉ IP của giáo viên:",
		"port_label":      "Port:",
		"scan":            "🔍 Tìm Host Tự Động",
		"scan_searching":  "Đang tìm kiếm trên mạng LAN...",
		"scan_none":       "Không tìm thấy host. Thử lại hoặc nhập IP thủ công.",
		"scan_found":      "Nhấn để kết nối:",
		"error_required":  "Vui lòng điền Tên và Địa chỉ IP.",
		"hosting_fmt":     "Đang mở server trên port %d…",
		"connecting_fmt":  "Đang kết nối tới %s:%d…",
		"connect_error_fmt": "Không thể kết nối (lỗi %d)",
		"waiting_title":    "Đang chờ giáo viên mở phòng...",
		"waiting_subtitle": "Bạn đã kết nối thành công. Vui lòng chờ.",
	},
	"EN": {
		"reconnecting_fmt":  "Reconnecting... (attempt %d/%d)",
		"reconnect_failed":  "Cannot connect — check IP and network",
		"host":            "Host Game",
		"join":            "Join Game",
		"connect":         "Connect",
		"disconnect":      "Disconnect",
		"quiz_manager":    "Quiz Manager",
		"setup":           "Setup Match",
		"back":            "Back",
		"change_password": "Change Password",
		"name_label":      "Your name:",
		"ip_label":        "Teacher's IP address:",
		"port_label":      "Port:",
		"scan":            "🔍 Find Host Automatically",
		"scan_searching":  "Scanning LAN for hosts...",
		"scan_none":       "No host found. Retry or enter IP manually.",
		"scan_found":      "Tap to connect:",
		"error_required":  "Please fill in Name and IP address.",
		"hosting_fmt":     "Opening server on port %d…",
		"connecting_fmt":  "Connecting to %s:%d…",
		"connect_error_fmt": "Cannot connect (error %d)",
		"waiting_title":    "Waiting for teacher to open the room...",
		"waiting_subtitle": "You are connected. Please wait.",
	},
}

# ---------------------------------------------------------------------------
# Lifecycle
# ---------------------------------------------------------------------------

func _ready() -> void:
	assert(_lang_vi_button      != null, "Missing node: VBox/LanguageSection/LangVIButton")
	assert(_lang_en_button      != null, "Missing node: VBox/LanguageSection/LangENButton")
	assert(_host_button         != null, "Missing node: VBox/HostButton")
	assert(_join_button         != null, "Missing node: VBox/JoinButton")
	assert(_ip_input            != null, "Missing node: VBox/JoinSection/IPInput")
	assert(_port_input          != null, "Missing node: VBox/JoinSection/PortInput")
	assert(_status_label        != null, "Missing node: VBox/StatusLabel")
	assert(_loading_bar         != null, "Missing node: VBox/LoadingBar")
	assert(_disconnect_button       != null, "Missing node: VBox/DisconnectButton")
	assert(_quiz_manager_button     != null, "Missing node: VBox/QuizManagerButton")
	assert(_setup_button            != null, "Missing node: VBox/SetupButton")
	assert(_back_button             != null, "Missing node: VBox/BackButton")
	assert(_change_password_button  != null, "Missing node: VBox/ChangePasswordButton")
	assert(_name_input              != null, "Missing node: VBox/JoinSection/NameInput")
	assert(_join_section            != null, "Missing node: VBox/JoinSection")
	assert(_scan_button             != null, "Missing node: VBox/JoinSection/ScanButton")
	assert(_scan_results            != null, "Missing node: VBox/JoinSection/ScanResults")
	assert(_scan_status_label       != null, "Missing node: VBox/JoinSection/ScanResults/ScanStatusLabel")
	assert(_host_list               != null, "Missing node: VBox/JoinSection/ScanResults/HostList")
	_status_label.text = ""

	# Tạo spinner label ngay cạnh status label
	_spinner_label = Label.new()
	_spinner_label.text = _SPINNER_CHARS[0]
	_spinner_label.visible = false
	_spinner_label.add_theme_font_size_override("font_size", 20)
	_spinner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.get_parent().add_child(_spinner_label)
	_status_label.get_parent().move_child(_spinner_label, _status_label.get_index() + 1)

	$VBox/LanguageSection.visible = false  # language locked after RoleSelect

	# Configure UI based on role
	if GameState.host_mode:
		_join_button.visible = false
		_join_section.visible = false
		_back_button.visible = false
		_quiz_manager_button.visible = true
		_change_password_button.visible = true
	else:
		_host_button.visible = false
		_quiz_manager_button.visible = false
		_join_section.visible = true   # auto-expand for students
		_back_button.visible = true    # student can go back to RoleSelect
		_change_password_button.visible = false

	_update_ui_text()

	NetworkManager.server_started.connect(_on_server_started)
	NetworkManager.server_start_failed.connect(_on_server_start_failed)
	NetworkManager.client_connected_to_server.connect(_on_client_connected)
	NetworkManager.client_connection_failed.connect(_on_client_connection_failed)
	NetworkManager.peer_joined.connect(_on_peer_joined)
	NetworkManager.peer_left.connect(_on_peer_left)
	NetworkManager.client_disconnected_from_server.connect(_on_disconnected)
	NetworkManager.match_config_received.connect(_on_match_config_received)
	NetworkManager.host_discovered.connect(_on_host_discovered)
	NetworkManager.reconnecting.connect(_on_reconnecting)
	NetworkManager.reconnect_failed.connect(_on_reconnect_failed)
	NetworkManager.snapshot_applied.connect(_on_snapshot_applied)

	# Pre-fill port from settings
	_port_input.text = str(SettingsManager.current_server_port)

	# Required-field validation — runs whenever Name or IP changes
	if not GameState.host_mode:
		_name_input.text_changed.connect(_on_name_changed)
		_ip_input.text_changed.connect(_on_ip_changed)
		_validate_join_fields()  # Set initial ConnectButton state (no red tint yet)

	# Settings button — accessible from Startup (accessibility.md Rule 5)
	var settings_btn := Button.new()
	settings_btn.text = "⚙ " + ("Cài Đặt" if SettingsManager.current_language == "VI" else "Settings")
	settings_btn.pressed.connect(_on_settings_pressed)
	$VBox.add_child(settings_btn)

	_wire_ui_click_sfx()

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

func _wire_ui_click_sfx() -> void:
	for btn: Button in find_children("*", "Button", true, false):
		btn.pressed.connect(func() -> void: AudioManager.play_sfx("ui_click"))


func _process(delta: float) -> void:
	if not _spinner_active or _spinner_label == null:
		return
	_spinner_timer += delta
	if _spinner_timer >= 0.12:
		_spinner_timer = 0.0
		_spinner_index = (_spinner_index + 1) % _SPINNER_CHARS.size()
		_spinner_label.text = _SPINNER_CHARS[_spinner_index]


## Bật/tắt spinner ký tự quay trên _status_label.
## Khi active=true: hiện spinner_label, ẩn loading_bar.
## Khi active=false: ẩn spinner_label, reset ký tự.
func _set_spinner_active(active: bool) -> void:
	_spinner_active = active
	if _spinner_label == null:
		return
	_spinner_label.visible = active
	_loading_bar.visible   = false   # spinner thay thế hoàn toàn loading_bar
	if not active:
		_spinner_index = 0
		_spinner_timer = 0.0
		_spinner_label.text = _SPINNER_CHARS[0]


func _on_settings_pressed() -> void:
	SettingsScreen.return_path = "res://src/ui/startup/Startup.tscn"
	get_tree().change_scene_to_file("res://src/ui/settings/Settings.tscn")


## Fix C-1: Overlay chờ cho student — xuất hiện sau khi kết nối, trước khi host mở phòng.
func _show_waiting_overlay() -> void:
	if _waiting_overlay != null:
		return
	_waiting_overlay = Control.new()
	_waiting_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_waiting_overlay.mouse_filter = Control.MOUSE_FILTER_STOP

	var bg := ColorRect.new()
	bg.color = Color(0.102, 0.137, 0.494, 0.95)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_waiting_overlay.add_child(bg)

	var center := VBoxContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	center.add_theme_constant_override("separation", 16)
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	_waiting_overlay.add_child(center)

	var spinner := Label.new()
	spinner.text = "|"
	spinner.add_theme_font_size_override("font_size", 48)
	spinner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	spinner.pivot_offset = Vector2(24, 24)
	center.add_child(spinner)
	var spin_tween := create_tween().set_loops()
	spin_tween.tween_property(spinner, "rotation_degrees", 360.0, 1.2).from(0.0)

	var title_lbl := Label.new()
	title_lbl.text = _t_dict()["waiting_title"]
	title_lbl.add_theme_font_size_override("font_size", 24)
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	title_lbl.custom_minimum_size = Vector2(400, 0)
	center.add_child(title_lbl)

	var sub_lbl := Label.new()
	sub_lbl.text = _t_dict()["waiting_subtitle"]
	sub_lbl.add_theme_font_size_override("font_size", 16)
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_lbl.modulate = Color(0.85, 0.85, 0.85)
	sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	sub_lbl.custom_minimum_size = Vector2(400, 0)
	center.add_child(sub_lbl)

	add_child(_waiting_overlay)
	_waiting_overlay.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(_waiting_overlay, "modulate:a", 1.0, 0.3)


## Fix C-1: Fade-out overlay 0.5s rồi chuyển sang Lobby.
func _hide_waiting_overlay_then_go_lobby() -> void:
	if _waiting_overlay == null or not is_instance_valid(_waiting_overlay):
		get_tree().change_scene_to_file("res://src/ui/lobby/Lobby.tscn")
		return
	var tween := create_tween()
	tween.tween_property(_waiting_overlay, "modulate:a", 0.0, 0.5)
	tween.tween_callback(
		func() -> void: get_tree().change_scene_to_file("res://src/ui/lobby/Lobby.tscn")
	)

# ---------------------------------------------------------------------------
# Button handlers
# ---------------------------------------------------------------------------

func _on_lang_vi_pressed() -> void:
	SettingsManager.set_language("VI")
	_update_language_buttons()


func _on_lang_en_pressed() -> void:
	SettingsManager.set_language("EN")
	_update_language_buttons()


func _on_host_button_pressed() -> void:
	var port := SettingsManager.current_server_port
	_set_status(_t_dict()["hosting_fmt"] % port)
	_set_ui_state(UIState.CONNECTING)
	var err := NetworkManager.host_game(port, SettingsManager.current_max_clients)
	if err != OK:
		_set_ui_state(UIState.IDLE)


func _on_join_button_pressed() -> void:
	_join_section.visible = not _join_section.visible


func _on_connect_button_pressed() -> void:
	# Mark both fields touched để hiện lỗi nếu user bypass được button
	_name_touched = true
	_ip_touched   = true
	_validate_join_fields()
	if not _is_join_valid():
		_set_status(_t_dict()["error_required"])
		return

	var address := _ip_input.text.strip_edges()
	var port_text := _port_input.text.strip_edges()
	var port := int(port_text) if port_text.is_valid_int() else SettingsManager.SERVER_PORT_DEFAULT
	_set_status(_t_dict()["connecting_fmt"] % [address, port])
	_set_ui_state(UIState.CONNECTING)
	var err := NetworkManager.join_game(address, port)
	if err != OK:
		_set_status(_t_dict()["connect_error_fmt"] % err)
		_set_ui_state(UIState.IDLE)


func _on_name_changed(_text: String) -> void:
	_name_touched = true
	_validate_join_fields()


func _on_ip_changed(_text: String) -> void:
	_ip_touched = true
	_validate_join_fields()


## Enable ConnectButton only when all required fields are filled.
## Required: Name (non-empty), IP (non-empty).
## Optional: Port (defaults to 7777 if blank).
## Chỉ tô đỏ field nào user đã tương tác (touched) mà vẫn rỗng.
func _validate_join_fields() -> void:
	var connect_btn := $VBox/JoinSection/ConnectButton as Button
	connect_btn.disabled = not _is_join_valid()

	var name_empty := _name_input.text.strip_edges().is_empty()
	var ip_empty   := _ip_input.text.strip_edges().is_empty()
	_name_input.modulate = Color(1.0, 0.6, 0.6) if _name_touched and name_empty else Color.WHITE
	_ip_input.modulate   = Color(1.0, 0.6, 0.6) if _ip_touched   and ip_empty   else Color.WHITE


func _is_join_valid() -> bool:
	return not _name_input.text.strip_edges().is_empty() \
		and not _ip_input.text.strip_edges().is_empty()

# ---------------------------------------------------------------------------
# Network callbacks
# ---------------------------------------------------------------------------

func _on_server_started(port: int) -> void:
	_set_ui_state(UIState.CONNECTED)
	_update_host_status(port)
	GameState.my_session_id = _get_or_create_session_id()
	push_warning("[Startup] Host ready — navigate to Lobby (Sprint 1)")


func _on_server_start_failed(error: String) -> void:
	_set_status("Lỗi: %s" % error)
	_set_ui_state(UIState.IDLE)


func _on_client_connected() -> void:
	NetworkManager.stop_discovery_scan()
	_scan_results.visible = false
	_set_ui_state(UIState.CONNECTED)
	_set_status("Đã kết nối!")
	# Reconnect: reuse existing session_id so server matches the player slot.
	# Fresh join: generate a new session_id.
	var session_id: String
	if not GameState.my_session_id.is_empty():
		session_id = GameState.my_session_id
	else:
		session_id = _get_or_create_session_id()
		GameState.my_session_id = session_id
	var display_name := _get_display_name()
	NetworkManager.rpc_register_player.rpc_id(1, session_id, display_name)
	if not GameState.host_mode:
		_show_waiting_overlay()
	push_warning("[Startup] Client connected — waiting for match_config_received")


func _on_client_connection_failed() -> void:
	_set_status("Kết nối thất bại. Kiểm tra IP và port.")
	_set_ui_state(UIState.IDLE)


func _on_disconnected() -> void:
	_set_status("Đã ngắt kết nối.")
	_set_ui_state(UIState.IDLE)


func _on_peer_joined(_peer_id: int) -> void:
	if multiplayer.is_server():
		_update_host_status(SettingsManager.current_server_port)


func _on_peer_left(_peer_id: int) -> void:
	if multiplayer.is_server():
		_update_host_status(SettingsManager.current_server_port)


func _on_disconnect_pressed() -> void:
	if multiplayer.is_server():
		NetworkManager.stop_server()
	else:
		NetworkManager.disconnect_from_server()
	_set_status("Đã ngắt kết nối.")
	_set_ui_state(UIState.IDLE)

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

func _update_host_status(port: int) -> void:
	# peer_count excludes the server itself (peer_id 1)
	var count := multiplayer.get_peers().size()
	var max_clients := SettingsManager.current_max_clients
	_set_status("Port %d  |  %d / %d học sinh đã join" % [port, count, max_clients])


## Central UI state controller — all UI changes go through here.
func _set_ui_state(state: UIState) -> void:
	_ui_state = state
	match state:
		UIState.IDLE:
			_host_button.disabled = false
			_join_button.disabled = false
			_ip_input.editable = true
			_port_input.editable = true
			_set_spinner_active(false)
			_disconnect_button.visible = false
			_quiz_manager_button.visible = GameState.host_mode
			_setup_button.visible = false
			_change_password_button.visible = GameState.host_mode
			# Back button only for students, only in IDLE
			_back_button.visible = not GameState.host_mode
			_update_language_buttons()
		UIState.CONNECTING:
			_host_button.disabled = true
			_join_button.disabled = true
			_ip_input.editable = false
			_port_input.editable = false
			_set_spinner_active(true)
			_disconnect_button.visible = false
			_quiz_manager_button.visible = false
			_setup_button.visible = false
			_change_password_button.visible = false
			_back_button.visible = false
			_lock_language()
		UIState.CONNECTED:
			_host_button.disabled = true
			_join_button.disabled = true
			_ip_input.editable = false
			_port_input.editable = false
			_set_spinner_active(false)
			_disconnect_button.visible = true
			_quiz_manager_button.visible = false
			# Setup button only for host after server is ready
			_setup_button.visible = GameState.host_mode
			_change_password_button.visible = false
			_back_button.visible = false
			_lock_language()


## Highlight the active language button (disabled = selected).
func _update_language_buttons() -> void:
	var is_vi := SettingsManager.current_language == "VI"
	_lang_vi_button.disabled = is_vi
	_lang_en_button.disabled = not is_vi


## Lock language selection after entering host/join flow (GDD EC4).
func _lock_language() -> void:
	_lang_vi_button.disabled = true
	_lang_en_button.disabled = true


## Apply localized text to all UI elements.
func _update_ui_text() -> void:
	var lang := SettingsManager.current_language
	var t: Dictionary = _TEXTS.get(lang, _TEXTS["VI"]) as Dictionary
	_host_button.text              = t["host"]
	_join_button.text              = t["join"]
	_disconnect_button.text        = t["disconnect"]
	_quiz_manager_button.text      = t["quiz_manager"]
	_setup_button.text             = t["setup"]
	_back_button.text              = t["back"]
	_change_password_button.text   = t["change_password"]
	$VBox/JoinSection/NameLabel.text     = t["name_label"]
	$VBox/JoinSection/ScanButton.text    = t["scan"]
	$VBox/JoinSection/ConnectButton.text = t["connect"]
	$VBox/JoinSection/IPLabel.text       = t["ip_label"]
	$VBox/JoinSection/PortLabel.text     = t["port_label"]


## Student taps "Tìm Host" — start a 5-second LAN scan.
func _on_scan_pressed() -> void:
	# Clear previous results
	for child in _host_list.get_children():
		child.queue_free()
	var t := _t_dict()
	_scan_status_label.text = t["scan_searching"]
	_scan_results.visible = true
	_scan_button.disabled = true

	NetworkManager.start_discovery_scan()

	# Auto-stop after 5 seconds
	await get_tree().create_timer(5.0).timeout
	if not is_inside_tree():
		return
	if _scan_results.visible:
		NetworkManager.stop_discovery_scan()
		_scan_button.disabled = false
		if _host_list.get_child_count() == 0:
			_scan_status_label.text = _t_dict()["scan_none"]


## Called when NetworkManager finds a LAN host — add a clickable button to the list.
func _on_host_discovered(ip: String, port: int) -> void:
	_scan_status_label.text = _t_dict()["scan_found"]

	var btn := Button.new()
	btn.text = "%s : %d" % [ip, port]
	btn.custom_minimum_size = Vector2(280, 40)
	btn.pressed.connect(func() -> void:
		_ip_input.text = ip
		_port_input.text = str(port)
		_ip_touched = true        # programmatic fill — đánh dấu touched
		_validate_join_fields()   # text_changed không fire khi set text bằng code
		NetworkManager.stop_discovery_scan()
		_scan_results.visible = false
		_scan_button.disabled = false
	)
	_host_list.add_child(btn)


func _on_quiz_manager_pressed() -> void:
	get_tree().change_scene_to_file("res://src/ui/quiz/QuizManager.tscn")


func _on_setup_button_pressed() -> void:
	get_tree().change_scene_to_file("res://src/ui/prematch/PreMatchSetup.tscn")


func _on_match_config_received(_khoi_id: String) -> void:
	# Students navigate to Lobby when host broadcasts match config
	if not GameState.host_mode:
		_hide_waiting_overlay_then_go_lobby()


func _on_back_pressed() -> void:
	get_tree().change_scene_to_file("res://src/ui/startup/RoleSelect.tscn")


func _on_change_password_pressed() -> void:
	GameState.change_password_requested = true
	get_tree().change_scene_to_file("res://src/ui/startup/RoleSelect.tscn")


func _set_status(text: String) -> void:
	_status_label.text = text


func _t_dict() -> Dictionary:
	var lang := SettingsManager.current_language
	return _TEXTS.get(lang, _TEXTS["VI"]) as Dictionary


## Generates a unique session_id per launch. Multiple instances on the same
## machine each get a distinct ID. On reconnect, _on_client_connected() reuses
## GameState.my_session_id instead of calling this — so the server can match
## the existing player slot (S2-7).
func _get_or_create_session_id() -> String:
	return "%s-%d" % [
		Time.get_datetime_string_from_system(false, true).replace(":", ""),
		randi()
	]


func _get_display_name() -> String:
	var name_text := _name_input.text.strip_edges()
	if not name_text.is_empty():
		return name_text
	return "Học sinh %d" % randi_range(100, 999)


func _exit_tree() -> void:
	if NetworkManager.server_started.is_connected(_on_server_started):
		NetworkManager.server_started.disconnect(_on_server_started)
	if NetworkManager.server_start_failed.is_connected(_on_server_start_failed):
		NetworkManager.server_start_failed.disconnect(_on_server_start_failed)
	if NetworkManager.client_connected_to_server.is_connected(_on_client_connected):
		NetworkManager.client_connected_to_server.disconnect(_on_client_connected)
	if NetworkManager.client_connection_failed.is_connected(_on_client_connection_failed):
		NetworkManager.client_connection_failed.disconnect(_on_client_connection_failed)
	if NetworkManager.peer_joined.is_connected(_on_peer_joined):
		NetworkManager.peer_joined.disconnect(_on_peer_joined)
	if NetworkManager.peer_left.is_connected(_on_peer_left):
		NetworkManager.peer_left.disconnect(_on_peer_left)
	if NetworkManager.client_disconnected_from_server.is_connected(_on_disconnected):
		NetworkManager.client_disconnected_from_server.disconnect(_on_disconnected)
	if NetworkManager.match_config_received.is_connected(_on_match_config_received):
		NetworkManager.match_config_received.disconnect(_on_match_config_received)
	if NetworkManager.host_discovered.is_connected(_on_host_discovered):
		NetworkManager.host_discovered.disconnect(_on_host_discovered)
	if NetworkManager.reconnecting.is_connected(_on_reconnecting):
		NetworkManager.reconnecting.disconnect(_on_reconnecting)
	if NetworkManager.reconnect_failed.is_connected(_on_reconnect_failed):
		NetworkManager.reconnect_failed.disconnect(_on_reconnect_failed)
	if NetworkManager.snapshot_applied.is_connected(_on_snapshot_applied):
		NetworkManager.snapshot_applied.disconnect(_on_snapshot_applied)

# ---------------------------------------------------------------------------
# Reconnect callbacks
# ---------------------------------------------------------------------------

func _on_reconnecting(attempt: int, max_attempts: int) -> void:
	_set_status(_t_dict()["reconnecting_fmt"] % [attempt, max_attempts])
	_set_ui_state(UIState.CONNECTING)


func _on_reconnect_failed() -> void:
	_set_status(_t_dict()["reconnect_failed"])
	_set_ui_state(UIState.IDLE)


## Navigate to the correct scene after reconnect snapshot is applied.
func _on_snapshot_applied(new_match_state: int) -> void:
	match new_match_state as GameState.MatchState:
		GameState.MatchState.LOBBY:
			get_tree().change_scene_to_file("res://src/ui/lobby/Lobby.tscn")
		GameState.MatchState.COUNTDOWN:
			get_tree().change_scene_to_file("res://src/ui/game/Countdown.tscn")
		GameState.MatchState.PLAYING, GameState.MatchState.PAUSED:
			get_tree().change_scene_to_file("res://src/ui/game/GameMap.tscn")
		GameState.MatchState.RESULTS:
			get_tree().change_scene_to_file("res://src/ui/game/Results.tscn")
