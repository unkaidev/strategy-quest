## PlayerAvatarHUD — Floating overlay hiển thị thông tin từng người chơi.
## Student View: chỉ team mình (tối đa 4 cards, 56px/card).
## Host View: tất cả players nhóm theo team, scroll nếu vượt max height.
## Display-only: mouse_filter = IGNORE trên panel ngoài để map clicks pass through.
class_name PlayerAvatarHUD
extends Control

# ---------------------------------------------------------------------------
# Constants — Tuning Knobs
# ---------------------------------------------------------------------------

const CARD_HEIGHT_FULL:      float = 56.0
const CARD_HEIGHT_COMPACT:   float = 44.0
const PANEL_WIDTH:           float = 200.0
const PANEL_MAX_HEIGHT:      float = 300.0
const PANEL_MAX_HEIGHT_HOST: float = 400.0
const ENERGY_CELL_SIZE:      float = 8.0
const ENERGY_CELL_GAP:       float = 2.0

const COLOR_PANEL_BG:        Color = Color(0.06, 0.05, 0.10, 0.78)
const COLOR_PANEL_BORDER:    Color = Color(0.30, 0.28, 0.40, 0.70)
const COLOR_CARD_BG:         Color = Color(0.12, 0.10, 0.18, 0.88)
const COLOR_CARD_BG_ME:      Color = Color(0.18, 0.15, 0.26, 0.92)
const COLOR_CARD_BG_COMPACT: Color = Color(0.10, 0.08, 0.16, 0.85)
const COLOR_NAME_ONLINE:     Color = Color(0.95, 0.95, 0.95, 1.0)
const COLOR_NAME_OFFLINE:    Color = Color(0.50, 0.50, 0.50, 0.70)
const COLOR_LOCATION:        Color = Color(0.70, 0.75, 0.80, 0.90)
const COLOR_ENERGY_EMPTY:    Color = Color(0.20, 0.20, 0.25, 0.50)
const COLOR_ONLINE_DOT:      Color = Color(0.20, 0.85, 0.35, 1.0)
const COLOR_OFFLINE_DOT:     Color = Color(0.80, 0.25, 0.20, 1.0)
const COLOR_QUIZ_BADGE:      Color = Color(0.90, 0.75, 0.10, 0.95)
const COLOR_SHADOW:          Color = Color(0.0,  0.0,  0.0,  0.35)

## Bảng văn bản nội địa hoá — thêm ngôn ngữ mới vào đây, không hardcode.
const _TEXTS: Dictionary = {
	"VI": {
		"my_team":    "TEAM MÌNH",
		"all_players":"TẤT CẢ",
		"online":     "ONLINE",
		"offline":    "MẤT KẾT NỐI",
		"quiz":       "QUIZ",
		"me_suffix":  " (Bạn)",
		"energy_fmt": "E: %d/%d",
		"no_pos":     "---",
	},
	"EN": {
		"my_team":    "MY TEAM",
		"all_players":"ALL PLAYERS",
		"online":     "ONLINE",
		"offline":    "OFFLINE",
		"quiz":       "QUIZ",
		"me_suffix":  " (You)",
		"energy_fmt": "E: %d/%d",
		"no_pos":     "---",
	},
}

# ---------------------------------------------------------------------------
# State
# ---------------------------------------------------------------------------

## session_id → { card, name_lbl, loc_lbl, online_dot, quiz_badge,
##                energy_cells (Array[Panel]), energy_lbl, is_compact }
var _player_cards: Dictionary = {}
## key → Tween (entry anim: session_id; quiz pulse: "quiz_"+session_id)
var _entry_tweens: Dictionary = {}
var _cards_container: VBoxContainer = null
var _scroll: ScrollContainer = null
## Cache peer_id → session_id cục bộ vì NetworkManager xóa registry TRƯỚC khi emit peer_left.
var _peer_session_cache: Dictionary = {}
## Tham chiếu tới CharacterModal (CanvasLayer layer=10 trong Game scene).
## Được inject qua set_modal_ref() hoặc tìm qua group "character_modal".
var _character_modal: CharacterModal = null

# ---------------------------------------------------------------------------
# Lifecycle
# ---------------------------------------------------------------------------

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_build_layout()
	_build_cards()
	MovementSystem.energy_updated.connect(_on_energy_updated)
	MovementSystem.position_updated.connect(_on_position_updated)
	GameState.player_joined.connect(_on_player_joined)
	NetworkManager.peer_left.connect(_on_peer_left)
	QuizSystem.quiz_active_changed.connect(_on_quiz_active_changed)
	SettingsManager.text_preset_changed.connect(_on_text_preset_changed)
	SettingsManager.colorblind_mode_changed.connect(_on_colorblind_mode_changed)
	# Tìm CharacterModal qua group — phải được Game scene add vào group "character_modal"
	var modals := get_tree().get_nodes_in_group("character_modal")
	if modals.size() > 0:
		_character_modal = modals[0] as CharacterModal
	if _character_modal != null:
		if not _character_modal.modal_closed.is_connected(_on_modal_closed):
			_character_modal.modal_closed.connect(_on_modal_closed)
	call_deferred("_reposition")


func _exit_tree() -> void:
	# Dừng tất cả tweens trước để tránh callback sau khi node bị giải phóng
	for key: String in _entry_tweens:
		var tw := _entry_tweens[key] as Tween
		if tw != null:
			tw.kill()
	_entry_tweens.clear()

	if MovementSystem.energy_updated.is_connected(_on_energy_updated):
		MovementSystem.energy_updated.disconnect(_on_energy_updated)
	if MovementSystem.position_updated.is_connected(_on_position_updated):
		MovementSystem.position_updated.disconnect(_on_position_updated)
	if GameState.player_joined.is_connected(_on_player_joined):
		GameState.player_joined.disconnect(_on_player_joined)
	if NetworkManager.peer_left.is_connected(_on_peer_left):
		NetworkManager.peer_left.disconnect(_on_peer_left)
	if QuizSystem.quiz_active_changed.is_connected(_on_quiz_active_changed):
		QuizSystem.quiz_active_changed.disconnect(_on_quiz_active_changed)
	if SettingsManager.text_preset_changed.is_connected(_on_text_preset_changed):
		SettingsManager.text_preset_changed.disconnect(_on_text_preset_changed)
	if SettingsManager.colorblind_mode_changed.is_connected(_on_colorblind_mode_changed):
		SettingsManager.colorblind_mode_changed.disconnect(_on_colorblind_mode_changed)
	if _character_modal != null:
		if _character_modal.modal_closed.is_connected(_on_modal_closed):
			_character_modal.modal_closed.disconnect(_on_modal_closed)
	_character_modal = null


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_reposition()


func _unhandled_input(event: InputEvent) -> void:
	if _scroll == null or not visible:
		return
	if event.is_action_pressed("ui_down"):
		_scroll.scroll_vertical += 40
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_up"):
		_scroll.scroll_vertical -= 40
		get_viewport().set_input_as_handled()

# ---------------------------------------------------------------------------
# Layout
# ---------------------------------------------------------------------------

## Xây dựng layout tổng thể: shadow → main panel → header + scroll/vbox.
func _build_layout() -> void:
	# --- Shadow panel (z_index = -1, không nhận input) ---
	var shadow := Panel.new()
	shadow.mouse_filter = MOUSE_FILTER_IGNORE
	shadow.z_index = -1
	var shadow_style := StyleBoxFlat.new()
	shadow_style.bg_color                  = COLOR_SHADOW
	shadow_style.corner_radius_top_left     = 8
	shadow_style.corner_radius_top_right    = 8
	shadow_style.corner_radius_bottom_left  = 8
	shadow_style.corner_radius_bottom_right = 8
	shadow.add_theme_stylebox_override("panel", shadow_style)
	add_child(shadow)

	# --- Main panel container ---
	var main_panel := PanelContainer.new()
	main_panel.mouse_filter = MOUSE_FILTER_IGNORE
	main_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color                   = COLOR_PANEL_BG
	panel_style.border_color               = COLOR_PANEL_BORDER
	panel_style.border_width_left          = 1
	panel_style.border_width_right         = 1
	panel_style.border_width_top           = 1
	panel_style.border_width_bottom        = 1
	panel_style.corner_radius_top_left     = 8
	panel_style.corner_radius_top_right    = 8
	panel_style.corner_radius_bottom_left  = 8
	panel_style.corner_radius_bottom_right = 8
	main_panel.add_theme_stylebox_override("panel", panel_style)
	add_child(main_panel)

	# --- Wrapper VBox bên trong main panel ---
	var wrapper := VBoxContainer.new()
	wrapper.mouse_filter = MOUSE_FILTER_IGNORE
	wrapper.add_theme_constant_override("separation", 2)
	main_panel.add_child(wrapper)

	# --- Header label ---
	var header_lbl := Label.new()
	header_lbl.mouse_filter = MOUSE_FILTER_IGNORE
	header_lbl.text = _t("all_players") if GameState.host_mode else _t("my_team")
	header_lbl.add_theme_font_size_override("font_size", 9)
	header_lbl.add_theme_color_override("font_color", Color(0.65, 0.65, 0.65, 0.90))
	header_lbl.add_theme_constant_override("outline_size", 0)
	wrapper.add_child(header_lbl)

	# --- Cards container: ScrollContainer (Host) hoặc thẳng VBoxContainer (Student) ---
	_cards_container = VBoxContainer.new()
	_cards_container.add_theme_constant_override("separation", 4)

	if GameState.host_mode:
		_scroll = ScrollContainer.new()
		_scroll.mouse_filter = MOUSE_FILTER_STOP
		_scroll.custom_minimum_size.y = 0
		_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_scroll.add_child(_cards_container)
		wrapper.add_child(_scroll)
	else:
		_cards_container.mouse_filter = MOUSE_FILTER_IGNORE
		wrapper.add_child(_cards_container)


## Khởi tạo toàn bộ cards từ dữ liệu GameState hiện tại.
func _build_cards() -> void:
	if GameState.host_mode:
		for team_id: GameState.TeamID in [GameState.TeamID.RED, GameState.TeamID.BLUE, GameState.TeamID.YELLOW]:
			_add_team_header(team_id)
			var members: Array = (GameState.teams.get(team_id, {}) as Dictionary).get("members", []) as Array
			for sid: String in members:
				_add_player_card(sid, true)
	else:
		var my_team := _get_player_team(GameState.my_session_id)
		var members: Array = (GameState.teams.get(my_team, {}) as Dictionary).get("members", []) as Array
		# Card của mình hiển thị đầu tiên
		if members.has(GameState.my_session_id):
			_add_player_card(GameState.my_session_id, false)
		for sid: String in members:
			if sid != GameState.my_session_id:
				_add_player_card(sid, false)


## Thêm header phân cách team trong Host View (chỉ gọi ở host_mode).
func _add_team_header(team_id: GameState.TeamID) -> void:
	var tc: Color = SettingsManager.get_team_color(team_id)

	var header := Panel.new()
	header.mouse_filter = MOUSE_FILTER_IGNORE
	header.custom_minimum_size.y = 20.0
	var style := StyleBoxFlat.new()
	style.bg_color                   = Color(tc.r, tc.g, tc.b, 0.25)
	style.border_color               = Color(tc.r, tc.g, tc.b, 0.60)
	style.border_width_left          = 0
	style.border_width_right         = 0
	style.border_width_top           = 0
	style.border_width_bottom        = 1
	style.corner_radius_top_left     = 4
	style.corner_radius_top_right    = 4
	style.corner_radius_bottom_left  = 0
	style.corner_radius_bottom_right = 0
	header.add_theme_stylebox_override("panel", style)

	var hbox := HBoxContainer.new()
	hbox.mouse_filter = MOUSE_FILTER_IGNORE
	hbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hbox.add_theme_constant_override("separation", 0)
	header.add_child(hbox)

	# Tên team (căn trái, 6px indent)
	var team_lbl := Label.new()
	team_lbl.mouse_filter = MOUSE_FILTER_IGNORE
	team_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	team_lbl.add_theme_constant_override("margin_left", 6)
	var team_name: String = _team_display_name(team_id)
	team_lbl.text = team_name
	team_lbl.add_theme_font_size_override("font_size", 9)
	team_lbl.add_theme_color_override("font_color", tc)
	hbox.add_child(team_lbl)

	# Số lượng thành viên "X/Y"
	var members: Array = (GameState.teams.get(team_id, {}) as Dictionary).get("members", []) as Array
	var count_lbl := Label.new()
	count_lbl.mouse_filter = MOUSE_FILTER_IGNORE
	count_lbl.text = "%d" % members.size()
	count_lbl.add_theme_font_size_override("font_size", 8)
	count_lbl.add_theme_color_override("font_color", Color(0.65, 0.65, 0.65, 0.90))
	count_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hbox.add_child(count_lbl)

	_cards_container.add_child(header)


## Xây dựng và thêm một player card vào container.
## is_compact = true dùng cho Host View (44px, energy dạng label).
## is_compact = false dùng cho Student View (56px, energy dạng 12 cells).
func _add_player_card(session_id: String, is_compact: bool) -> void:
	var is_me: bool = (session_id == GameState.my_session_id)
	var team_id: GameState.TeamID = _get_player_team(session_id)
	var tc: Color = SettingsManager.get_team_color(team_id)
	var player_data: Dictionary = GameState.players.get(session_id, {}) as Dictionary
	var display_name: String = player_data.get("display_name", session_id) as String
	if is_me:
		display_name = display_name + _t("me_suffix")

	# --- Root card PanelContainer ---
	var card := PanelContainer.new()
	card.mouse_filter = MOUSE_FILTER_STOP
	var card_h: float = CARD_HEIGHT_COMPACT if is_compact else CARD_HEIGHT_FULL
	card.custom_minimum_size = Vector2(0.0, card_h)

	var card_style := StyleBoxFlat.new()
	if is_compact:
		card_style.bg_color                   = COLOR_CARD_BG_COMPACT
		card_style.border_color               = Color(tc.r, tc.g, tc.b, 0.70)
		card_style.corner_radius_top_left     = 4
		card_style.corner_radius_top_right    = 4
		card_style.corner_radius_bottom_left  = 4
		card_style.corner_radius_bottom_right = 4
	else:
		card_style.bg_color                   = COLOR_CARD_BG_ME if is_me else COLOR_CARD_BG
		card_style.border_color               = Color(tc.r, tc.g, tc.b, 0.85)
		card_style.corner_radius_top_left     = 6
		card_style.corner_radius_top_right    = 6
		card_style.corner_radius_bottom_left  = 6
		card_style.corner_radius_bottom_right = 6
	card_style.border_width_left   = 3 if (is_me and not is_compact) else 1
	card_style.border_width_right  = 1
	card_style.border_width_top    = 1
	card_style.border_width_bottom = 1
	card.add_theme_stylebox_override("panel", card_style)

	# --- MarginContainer ---
	var margin := MarginContainer.new()
	margin.mouse_filter = MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left",   4)
	margin.add_theme_constant_override("margin_right",  4)
	margin.add_theme_constant_override("margin_top",    4)
	margin.add_theme_constant_override("margin_bottom", 4)
	card.add_child(margin)

	# --- Outer HBox ---
	var outer_hbox := HBoxContainer.new()
	outer_hbox.mouse_filter = MOUSE_FILTER_IGNORE
	outer_hbox.add_theme_constant_override("separation", 4)
	margin.add_child(outer_hbox)

	# --- Thanh màu team (4px width) ---
	var color_strip := Panel.new()
	color_strip.mouse_filter = MOUSE_FILTER_IGNORE
	color_strip.custom_minimum_size = Vector2(4.0, 0.0)
	color_strip.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var strip_style := StyleBoxFlat.new()
	strip_style.bg_color                   = Color(tc.r, tc.g, tc.b, 1.0)
	strip_style.corner_radius_top_left     = 3
	strip_style.corner_radius_top_right    = 0
	strip_style.corner_radius_bottom_left  = 3
	strip_style.corner_radius_bottom_right = 0
	color_strip.add_theme_stylebox_override("panel", strip_style)
	outer_hbox.add_child(color_strip)

	# --- Content VBox ---
	var content_vbox := VBoxContainer.new()
	content_vbox.mouse_filter = MOUSE_FILTER_IGNORE
	content_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_vbox.add_theme_constant_override("separation", 2)
	outer_hbox.add_child(content_vbox)

	# --- Row 1: Tên + Online dot ---
	var name_row := HBoxContainer.new()
	name_row.mouse_filter = MOUSE_FILTER_IGNORE
	name_row.add_theme_constant_override("separation", 4)
	content_vbox.add_child(name_row)

	var name_lbl := Label.new()
	name_lbl.mouse_filter = MOUSE_FILTER_IGNORE
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.text = display_name
	name_lbl.clip_text = true
	name_lbl.add_theme_font_size_override("font_size", 11 if not is_compact else 10)
	name_lbl.add_theme_color_override("font_color", COLOR_NAME_ONLINE)
	name_row.add_child(name_lbl)

	# Online dot (Panel 6×6px, hình tròn)
	var online_dot := Panel.new()
	online_dot.mouse_filter = MOUSE_FILTER_IGNORE
	online_dot.custom_minimum_size = Vector2(6.0, 6.0)
	var dot_style := StyleBoxFlat.new()
	dot_style.bg_color                   = COLOR_ONLINE_DOT
	dot_style.border_color               = Color(COLOR_ONLINE_DOT.r * 0.6, COLOR_ONLINE_DOT.g * 0.6, COLOR_ONLINE_DOT.b * 0.6, 1.0)
	dot_style.border_width_left          = 1
	dot_style.border_width_right         = 1
	dot_style.border_width_top           = 1
	dot_style.border_width_bottom        = 1
	dot_style.corner_radius_top_left     = 3
	dot_style.corner_radius_top_right    = 3
	dot_style.corner_radius_bottom_left  = 3
	dot_style.corner_radius_bottom_right = 3
	online_dot.add_theme_stylebox_override("panel", dot_style)
	name_row.add_child(online_dot)

	# --- Row 2: Vị trí (và energy label nếu compact) ---
	var loc_lbl := Label.new()
	loc_lbl.mouse_filter = MOUSE_FILTER_IGNORE
	loc_lbl.add_theme_font_size_override("font_size", 9)
	loc_lbl.add_theme_color_override("font_color", COLOR_LOCATION)

	var energy_lbl: Label = null

	if is_compact:
		var loc_energy_row := HBoxContainer.new()
		loc_energy_row.mouse_filter = MOUSE_FILTER_IGNORE
		loc_energy_row.add_theme_constant_override("separation", 2)
		content_vbox.add_child(loc_energy_row)

		loc_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		loc_energy_row.add_child(loc_lbl)

		energy_lbl = Label.new()
		energy_lbl.mouse_filter = MOUSE_FILTER_IGNORE
		energy_lbl.add_theme_font_size_override("font_size", 9)
		energy_lbl.add_theme_color_override("font_color", COLOR_LOCATION)
		energy_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		loc_energy_row.add_child(energy_lbl)
	else:
		content_vbox.add_child(loc_lbl)

	# --- Row 3: Energy cells (chỉ full card) ---
	var energy_cells: Array[Panel] = []
	var energy_styles: Array[StyleBoxFlat] = []
	if not is_compact:
		var energy_row := HBoxContainer.new()
		energy_row.mouse_filter = MOUSE_FILTER_IGNORE
		energy_row.alignment = BoxContainer.ALIGNMENT_BEGIN
		energy_row.add_theme_constant_override("separation", int(ENERGY_CELL_GAP))
		content_vbox.add_child(energy_row)

		for i: int in range(MovementSystem.ENERGY_PER_TURN):
			var cell := Panel.new()
			cell.mouse_filter = MOUSE_FILTER_IGNORE
			cell.custom_minimum_size = Vector2(ENERGY_CELL_SIZE, ENERGY_CELL_SIZE)
			var cell_style := StyleBoxFlat.new()
			cell_style.corner_radius_top_left     = 2
			cell_style.corner_radius_top_right    = 2
			cell_style.corner_radius_bottom_left  = 2
			cell_style.corner_radius_bottom_right = 2
			cell_style.border_width_left          = 1
			cell_style.border_width_right         = 1
			cell_style.border_width_top           = 1
			cell_style.border_width_bottom        = 1
			cell_style.bg_color                   = COLOR_ENERGY_EMPTY
			cell_style.border_color               = Color(0.35, 0.35, 0.40, 0.60)
			cell.add_theme_stylebox_override("panel", cell_style)
			energy_row.add_child(cell)
			energy_cells.append(cell)
			energy_styles.append(cell_style)

	# --- Quiz badge (ẩn mặc định) ---
	var quiz_badge := Panel.new()
	quiz_badge.mouse_filter = MOUSE_FILTER_IGNORE
	quiz_badge.custom_minimum_size = Vector2(50.0, 14.0)
	quiz_badge.visible = false
	var badge_style := StyleBoxFlat.new()
	badge_style.bg_color                   = COLOR_QUIZ_BADGE
	badge_style.corner_radius_top_left     = 7
	badge_style.corner_radius_top_right    = 7
	badge_style.corner_radius_bottom_left  = 7
	badge_style.corner_radius_bottom_right = 7
	quiz_badge.add_theme_stylebox_override("panel", badge_style)

	var badge_lbl := Label.new()
	badge_lbl.mouse_filter = MOUSE_FILTER_IGNORE
	badge_lbl.text = _t("quiz")
	badge_lbl.add_theme_font_size_override("font_size", 8)
	badge_lbl.add_theme_color_override("font_color", Color.WHITE)
	badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge_lbl.vertical_alignment   = VERTICAL_ALIGNMENT_CENTER
	badge_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	quiz_badge.add_child(badge_lbl)
	outer_hbox.add_child(quiz_badge)

	# --- Load giá trị ban đầu ---
	var pos_id: String = MovementSystem.get_position(session_id)
	var energy: float  = MovementSystem.get_energy(session_id)
	loc_lbl.text = "> " + _get_short_name(pos_id)
	if not is_compact:
		_update_energy_cells(session_id, energy)
	else:
		if energy_lbl != null:
			energy_lbl.text = _t("energy_fmt") % [roundi(energy), MovementSystem.ENERGY_PER_TURN]

	# --- Lưu data dict ---
	var data: Dictionary = {
		"card":          card,
		"name_lbl":      name_lbl,
		"loc_lbl":       loc_lbl,
		"online_dot":    online_dot,
		"quiz_badge":    quiz_badge,
		"energy_cells":  energy_cells,
		"energy_styles": energy_styles,
		"energy_lbl":    energy_lbl,
		"is_compact":    is_compact,
	}
	_player_cards[session_id] = data
	var pid: int = NetworkManager.get_peer_id(session_id)
	if pid != 0:
		_peer_session_cache[pid] = session_id
	_cards_container.add_child(card)
	card.gui_input.connect(_on_card_gui_input.bind(session_id))

# ---------------------------------------------------------------------------
# Reposition
# ---------------------------------------------------------------------------

## Đặt panel vào góc dưới phải của parent Control.
func _reposition() -> void:
	if get_parent() == null:
		return
	var parent_size: Vector2 = (get_parent() as Control).size
	if parent_size == Vector2.ZERO:
		return
	var max_h := PANEL_MAX_HEIGHT_HOST if GameState.host_mode else PANEL_MAX_HEIGHT
	var content_h := _cards_container.size.y + 32.0  # 32px cho header
	var panel_h := minf(content_h, max_h)
	panel_h = maxf(panel_h, 40.0)
	size = Vector2(PANEL_WIDTH, panel_h)
	position = Vector2(parent_size.x - PANEL_WIDTH - 8.0, parent_size.y - panel_h - 8.0)
	# Cập nhật shadow offset và kích thước
	if get_child_count() > 0:
		var shadow := get_child(0) as Control
		if shadow != null:
			shadow.position = Vector2(3.0, 3.0)
			shadow.size = size

# ---------------------------------------------------------------------------
# Signal handlers
# ---------------------------------------------------------------------------

func _on_energy_updated(player_id: String, energy: float) -> void:
	if not _player_cards.has(player_id):
		return
	var data := _player_cards[player_id] as Dictionary
	if not (data.get("is_compact", false) as bool):
		_update_energy_cells(player_id, energy)
	else:
		var lbl := data.get("energy_lbl") as Label
		if lbl != null:
			lbl.text = _t("energy_fmt") % [roundi(energy), MovementSystem.ENERGY_PER_TURN]


func _on_position_updated(player_id: String, location_id: String) -> void:
	if not _player_cards.has(player_id):
		return
	var data := _player_cards[player_id] as Dictionary
	(data["loc_lbl"] as Label).text = "> " + _get_short_name(location_id)


func _on_player_joined(player_id: String) -> void:
	if _player_cards.has(player_id):
		return
	if not _should_show_player(player_id):
		return
	_add_player_card(player_id, GameState.host_mode)
	_play_entry_animation(player_id)
	call_deferred("_reposition")


func _on_peer_left(peer_id: int) -> void:
	var sid: String = _peer_session_cache.get(peer_id, "") as String
	_peer_session_cache.erase(peer_id)
	if sid.is_empty() or not _player_cards.has(sid):
		return
	_set_card_disconnected(sid)


func _on_quiz_active_changed(session_id: String, is_active: bool) -> void:
	if not _player_cards.has(session_id):
		return
	var data := _player_cards[session_id] as Dictionary
	var badge := data["quiz_badge"] as Panel
	if is_active:
		badge.visible = true
		_start_quiz_pulse(session_id)
	else:
		_stop_quiz_pulse(session_id)
		badge.visible = false


func _on_text_preset_changed(_preset: String) -> void:
	_apply_text_preset()


func _on_colorblind_mode_changed(_mode: String) -> void:
	_rebuild_team_colors()

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

## Cập nhật energy cells theo giá trị energy hiện tại.
## Dùng cached StyleBoxFlat từ data dict — không tạo object mới trong signal handler.
func _update_energy_cells(session_id: String, energy_value: float) -> void:
	var data := _player_cards.get(session_id, {}) as Dictionary
	if data.is_empty():
		return
	var styles: Array = data.get("energy_styles", []) as Array
	if styles.is_empty():
		return
	var filled: int = clampi(roundi(energy_value), 0, MovementSystem.ENERGY_PER_TURN)
	var team_id: GameState.TeamID = _get_player_team(session_id)
	var tc: Color = SettingsManager.get_team_color(team_id)
	for i: int in range(styles.size()):
		var style := styles[i] as StyleBoxFlat
		if style == null:
			continue
		if i < filled:
			style.bg_color     = Color(tc.r, tc.g, tc.b, 0.90)
			style.border_color = Color(tc.r * 0.7, tc.g * 0.7, tc.b * 0.7, 1.0)
		else:
			style.bg_color     = COLOR_ENERGY_EMPTY
			style.border_color = Color(0.35, 0.35, 0.40, 0.60)


## Đánh dấu card ngắt kết nối: mờ dần, đổi màu dot, cập nhật text.
func _set_card_disconnected(session_id: String) -> void:
	var data := _player_cards.get(session_id, {}) as Dictionary
	if data.is_empty():
		return
	# Dừng quiz pulse trước — player offline không thể đang làm quiz
	_stop_quiz_pulse(session_id)
	var quiz_badge := data.get("quiz_badge") as Panel
	if quiz_badge != null:
		quiz_badge.visible = false
	var card := data["card"] as Control
	var tween := create_tween()
	tween.tween_property(card, "modulate", Color(1.0, 0.5, 0.5, 1.0), 0.15)
	tween.tween_property(card, "modulate", Color(1.0, 1.0, 1.0, 0.55), 0.30)

	var dot := data["online_dot"] as Panel
	var style := StyleBoxFlat.new()
	style.bg_color                   = COLOR_OFFLINE_DOT
	style.border_color               = Color(0.55, 0.10, 0.08, 1.0)
	style.border_width_left          = 1
	style.border_width_right         = 1
	style.border_width_top           = 1
	style.border_width_bottom        = 1
	style.corner_radius_top_left     = 0
	style.corner_radius_top_right    = 0
	style.corner_radius_bottom_left  = 0
	style.corner_radius_bottom_right = 0
	dot.add_theme_stylebox_override("panel", style)

	(data["name_lbl"] as Label).add_theme_color_override("font_color", COLOR_NAME_OFFLINE)
	(data["loc_lbl"]  as Label).text = "> " + _t("no_pos")


## Bắt đầu tween pulse cho quiz badge (lặp vô hạn).
func _start_quiz_pulse(session_id: String) -> void:
	var key := "quiz_" + session_id
	if _entry_tweens.has(key):
		(_entry_tweens[key] as Tween).kill()
	var data := _player_cards[session_id] as Dictionary
	var badge := data["quiz_badge"] as Panel
	var tween := create_tween().set_loops()
	tween.tween_property(badge, "modulate:a", 0.65, 0.5).set_trans(Tween.TRANS_SINE)
	tween.tween_property(badge, "modulate:a", 1.0,  0.5).set_trans(Tween.TRANS_SINE)
	_entry_tweens[key] = tween


## Dừng quiz pulse tween và xoá khỏi bảng theo dõi.
func _stop_quiz_pulse(session_id: String) -> void:
	var key := "quiz_" + session_id
	if _entry_tweens.has(key):
		(_entry_tweens[key] as Tween).kill()
		_entry_tweens.erase(key)


## Animation nhập cảnh: slide từ phải vào + fade in.
func _play_entry_animation(session_id: String) -> void:
	if not _player_cards.has(session_id):
		return
	var card := (_player_cards[session_id] as Dictionary).get("card") as Control
	if card == null:
		return
	var target_x := card.position.x
	card.modulate.a = 0.0
	card.position.x = target_x + 20.0
	var tween := create_tween().set_parallel(true)
	tween.tween_property(card, "modulate:a", 1.0, 0.25)
	tween.tween_property(card, "position:x", target_x, 0.25) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_entry_tweens[session_id] = tween


## Lấy short_name từ MapManager, fallback về display_name rồi location_id.
func _get_short_name(location_id: String) -> String:
	if location_id.is_empty():
		return _t("no_pos")
	var loc_data := MapManager.all_locations().get(location_id, {}) as Dictionary
	if loc_data.is_empty():
		return _t("no_pos")
	return loc_data.get("short_name", loc_data.get("display_name", location_id)) as String


## Tra cứu team_id của player từ GameState.
func _get_player_team(session_id: String) -> GameState.TeamID:
	var pd := GameState.players.get(session_id, {}) as Dictionary
	return pd.get("team_id", GameState.TeamID.NONE) as GameState.TeamID


## Kiểm tra xem player có nên hiển thị trong HUD này không.
func _should_show_player(session_id: String) -> bool:
	if GameState.host_mode:
		return true
	return _get_player_team(session_id) == _get_player_team(GameState.my_session_id)


## Tra cứu chuỗi nội địa hoá theo key. Fallback: VI → key gốc.
func _t(key: String) -> String:
	var lang: String = SettingsManager.current_language
	return ((_TEXTS.get(lang, _TEXTS["VI"]) as Dictionary).get(key, key)) as String


## Cập nhật font size cho tất cả cards khi text preset thay đổi.
func _apply_text_preset() -> void:
	for sid: String in _player_cards:
		var data := _player_cards[sid] as Dictionary
		var name_lbl := data.get("name_lbl") as Label
		var loc_lbl  := data.get("loc_lbl")  as Label
		var compact: bool = data.get("is_compact", false) as bool
		if name_lbl != null:
			name_lbl.add_theme_font_size_override("font_size",
				SettingsManager.get_font_size(10 if compact else 11))
		if loc_lbl != null:
			loc_lbl.add_theme_font_size_override("font_size",
				SettingsManager.get_font_size(9))
		var energy_lbl := data.get("energy_lbl") as Label
		if energy_lbl != null:
			energy_lbl.add_theme_font_size_override("font_size",
				SettingsManager.get_font_size(9))
		var quiz_badge := data.get("quiz_badge") as Panel
		if quiz_badge != null and quiz_badge.get_child_count() > 0:
			var badge_lbl := quiz_badge.get_child(0) as Label
			if badge_lbl != null:
				badge_lbl.add_theme_font_size_override("font_size",
					SettingsManager.get_font_size(8))


## Rebuild energy cell colors sau khi colorblind mode thay đổi.
func _rebuild_team_colors() -> void:
	for sid: String in _player_cards:
		var energy: float = MovementSystem.get_energy(sid)
		_update_energy_cells(sid, energy)


## Tên hiển thị của team theo ngôn ngữ hiện tại.
func _team_display_name(team_id: GameState.TeamID) -> String:
	var lang: String = SettingsManager.current_language
	match team_id:
		GameState.TeamID.RED:    return "ĐỎ"    if lang == "VI" else "RED"
		GameState.TeamID.BLUE:   return "XANH"   if lang == "VI" else "BLUE"
		GameState.TeamID.YELLOW: return "VÀNG"   if lang == "VI" else "YELLOW"
		_:                       return "???"

# ---------------------------------------------------------------------------
# Character Modal integration
# ---------------------------------------------------------------------------

## Inject CharacterModal reference từ Game scene (alternative cho group lookup).
func set_modal_ref(modal: CharacterModal) -> void:
	if _character_modal != null:
		if _character_modal.modal_closed.is_connected(_on_modal_closed):
			_character_modal.modal_closed.disconnect(_on_modal_closed)
	_character_modal = modal
	if _character_modal != null:
		if not _character_modal.modal_closed.is_connected(_on_modal_closed):
			_character_modal.modal_closed.connect(_on_modal_closed)


## Handler cho gui_input trên mỗi player card — mở CharacterModal khi click trái.
func _on_card_gui_input(event: InputEvent, session_id: String) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			get_viewport().set_input_as_handled()
			_on_player_card_clicked(session_id)


## Xử lý click card: build stats và mở modal.
func _on_player_card_clicked(player_id: String) -> void:
	if _character_modal == null:
		push_warning("[PlayerAvatarHUD] CharacterModal not found — cannot open profile.")
		return
	if _character_modal.is_open():
		return
	var player_data: Dictionary = GameState.players.get(player_id, {}) as Dictionary
	if player_data.is_empty():
		return
	var player_name: String        = player_data.get("display_name", player_id) as String
	var team_id_enum: GameState.TeamID = player_data.get("team_id", GameState.TeamID.NONE) as GameState.TeamID
	var team_id_str: String        = _team_id_to_string(team_id_enum)
	var role_id: String            = player_data.get("role_id", "scholar") as String
	var stats: PlayerMatchStats    = _build_player_match_stats(player_id, player_data)
	AudioManager.play_sfx("ui_click")
	_character_modal.open(player_id, player_name, team_id_str, role_id, stats)


## Build PlayerMatchStats từ GameState.players dict.
## Stats live trong players[id]["stats"] sub-dict nếu có, fallback về 0.
func _build_player_match_stats(player_id: String, player_data: Dictionary) -> PlayerMatchStats:
	var stats_dict: Dictionary = player_data.get("stats", {}) as Dictionary
	return PlayerMatchStats.from_dict(player_id, stats_dict)


## Handler khi modal đóng — modal tự restore focus, không cần xử lý thêm.
func _on_modal_closed(_player_id: String) -> void:
	pass


## Chuyển GameState.TeamID enum → String cho CharacterModal.open().
func _team_id_to_string(team_id: GameState.TeamID) -> String:
	match team_id:
		GameState.TeamID.RED:    return "RED"
		GameState.TeamID.BLUE:   return "BLUE"
		GameState.TeamID.YELLOW: return "YELLOW"
		_:                       return "NONE"
