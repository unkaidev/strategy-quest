## CharacterModal — Modal xem thông tin nhân vật và thống kê match.
## Phải được add vào CanvasLayer layer=10 trong Game scene (không phải con của PlayerAvatarHUD).
## Read-only: không modify GameState. Caller truyền dữ liệu qua open().
## Hỗ trợ keyboard/mouse và gamepad. Focus trap ngăn Tab thoát ra ngoài modal.
class_name CharacterModal
extends Control

# ---------------------------------------------------------------------------
# Constants — Tuning Knobs
# ---------------------------------------------------------------------------

const MODAL_WIDTH:  float = 680.0
const MODAL_HEIGHT: float = 520.0

const ANIM_OPEN_DURATION:  float = 0.22
const ANIM_CLOSE_DURATION: float = 0.16

## Delay trước khi stat bars bắt đầu animate sau khi modal mở xong.
const STAT_BAR_DELAY: float = 0.18

const PORTRAIT_WIDTH:  float = 160.0
const PORTRAIT_HEIGHT: float = 220.0

const COLOR_BACKDROP:     Color = Color(0.0,  0.0,  0.0,  0.60)
const COLOR_MODAL_BG:     Color = Color(0.08, 0.07, 0.12, 0.97)
const COLOR_MODAL_BORDER: Color = Color(0.35, 0.32, 0.50, 0.80)
const COLOR_SECTION_BG:   Color = Color(0.12, 0.10, 0.18, 0.90)
const COLOR_STAT_BAR_BG:  Color = Color(0.20, 0.18, 0.28, 1.0)
const COLOR_STAT_BAR_FG:  Color = Color(0.40, 0.80, 0.55, 1.0)
const COLOR_LORE_TEXT:    Color = Color(0.80, 0.78, 0.85, 0.90)
const COLOR_HEADER_TEXT:  Color = Color(0.95, 0.95, 1.00, 1.0)
const COLOR_LABEL_DIM:    Color = Color(0.60, 0.58, 0.68, 0.90)
const COLOR_BTN_CLOSE_BG: Color = Color(0.55, 0.15, 0.15, 0.90)
const COLOR_BTN_QUIZ_BG:  Color = Color(0.18, 0.38, 0.62, 0.90)

const _TEXTS: Dictionary = {
	"VI": {
		"close":        "Đóng",
		"view_quiz":    "Xem Quiz",
		"role_label":   "VAI TRÒ",
		"stats_header": "THỐNG KÊ",
		"lore_header":  "TIỂU SỬ",
		"accuracy":     "Độ chính xác",
		"answered":     "Câu đã TL",
		"avg_speed":    "Tốc độ TB",
		"resources":    "TN đóng góp",
		"streak":       "Chuỗi dài nhất",
		"badge_fast":   "NHANH",
		"badge_streak": "CHUỖI",
		"pct_fmt":      "%.0f%%",
		"speed_fmt":    "%d ms",
	},
	"EN": {
		"close":        "Close",
		"view_quiz":    "View Quiz",
		"role_label":   "ROLE",
		"stats_header": "STATISTICS",
		"lore_header":  "LORE",
		"accuracy":     "Accuracy",
		"answered":     "Answered",
		"avg_speed":    "Avg Speed",
		"resources":    "Resources",
		"streak":       "Best Streak",
		"badge_fast":   "FAST",
		"badge_streak": "STREAK",
		"pct_fmt":      "%.0f%%",
		"speed_fmt":    "%d ms",
	},
}

# ---------------------------------------------------------------------------
# Signals
# ---------------------------------------------------------------------------

## Phát khi modal đóng xong (sau animation).
signal modal_closed(player_id: String)

## Phát khi player nhấn "Xem Quiz". Caller chịu trách nhiệm mở quiz overlay.
signal view_quiz_requested(player_id: String)

# ---------------------------------------------------------------------------
# State Machine
# ---------------------------------------------------------------------------

enum State { CLOSED, LOADING, OPEN, CLOSING }
var _state: State = State.CLOSED

# ---------------------------------------------------------------------------
# Node references
# ---------------------------------------------------------------------------

var _backdrop:        ColorRect   = null
var _modal_panel:     Panel       = null
var _portrait_rect:   TextureRect = null
var _player_name_lbl: Label       = null
var _role_lbl:        Label       = null
var _team_badge:      Panel       = null
var _team_badge_lbl:  Label       = null
var _speed_badge:     Panel       = null
var _speed_badge_lbl: Label       = null
var _accuracy_bar:    Panel       = null
var _accuracy_val:    Label       = null
var _answered_val:    Label       = null
var _speed_val:       Label       = null
var _resources_val:   Label       = null
var _streak_val:      Label       = null
var _lore_lbl:        Label       = null
var _btn_close:       Button      = null
var _btn_quiz:        Button      = null

# ---------------------------------------------------------------------------
# Internal state
# ---------------------------------------------------------------------------

var _current_player_id: String  = ""
var _focus_before_open: Control = null
var _anim_tween:        Tween   = null
var _bar_tweens:        Dictionary = {}
var _portrait_bg:       Panel   = null
var _portrait_role_lbl: Label   = null

# ---------------------------------------------------------------------------
# Lifecycle
# ---------------------------------------------------------------------------

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	_build_layout()
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _exit_tree() -> void:
	if _anim_tween != null:
		_anim_tween.kill()
		_anim_tween = null
	for key: String in _bar_tweens:
		var tw := _bar_tweens[key] as Tween
		if tw != null:
			tw.kill()
	_bar_tweens.clear()

	if _btn_close != null and _btn_close.pressed.is_connected(_on_close_pressed):
		_btn_close.pressed.disconnect(_on_close_pressed)
	if _btn_quiz != null and _btn_quiz.pressed.is_connected(_on_quiz_pressed):
		_btn_quiz.pressed.disconnect(_on_quiz_pressed)
	if _backdrop != null and _backdrop.gui_input.is_connected(_on_backdrop_input):
		_backdrop.gui_input.disconnect(_on_backdrop_input)


## Xử lý ESC và gamepad B (ui_cancel) để đóng modal.
## Dùng _input (không _unhandled_input) để block event khi modal OPEN.
func _input(event: InputEvent) -> void:
	if _state != State.OPEN:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()

# ---------------------------------------------------------------------------
# Public API
# ---------------------------------------------------------------------------

## Mở modal cho player chỉ định với stats đã được caller build từ GameState.
func open(
	player_id: String,
	player_name: String,
	team_id: String,
	role_id: String,
	stats: PlayerMatchStats
) -> void:
	if _state == State.OPEN or _state == State.LOADING or _state == State.CLOSING:
		return

	move_to_front()
	_state = State.LOADING
	_current_player_id = player_id
	_focus_before_open = get_viewport().gui_get_focus_owner()

	_update_content(player_id, player_name, team_id, role_id, stats)
	visible = true
	_state = State.OPEN
	_open_animation()
	_setup_focus_trap()
	AudioManager.play_sfx("ui_open")


## Đóng modal. An toàn khi gọi nhiều lần.
func close() -> void:
	if _state != State.OPEN:
		return
	_state = State.CLOSING
	AudioManager.play_sfx("ui_close")
	_close_animation()


## Kiểm tra modal có đang mở không.
func is_open() -> bool:
	return _state == State.OPEN

# ---------------------------------------------------------------------------
# Layout builder
# ---------------------------------------------------------------------------

func _build_layout() -> void:
	# Backdrop: phủ toàn màn hình, block click xuống game
	_backdrop = ColorRect.new()
	_backdrop.color = COLOR_BACKDROP
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = MOUSE_FILTER_STOP
	add_child(_backdrop)
	_backdrop.gui_input.connect(_on_backdrop_input)

	# Modal Panel: căn giữa màn hình với kích thước cố định
	_modal_panel = Panel.new()
	_modal_panel.custom_minimum_size = Vector2(MODAL_WIDTH, MODAL_HEIGHT)
	_modal_panel.anchor_left   = 0.5
	_modal_panel.anchor_right  = 0.5
	_modal_panel.anchor_top    = 0.5
	_modal_panel.anchor_bottom = 0.5
	_modal_panel.offset_left   = -MODAL_WIDTH  * 0.5
	_modal_panel.offset_right  =  MODAL_WIDTH  * 0.5
	_modal_panel.offset_top    = -MODAL_HEIGHT * 0.5
	_modal_panel.offset_bottom =  MODAL_HEIGHT * 0.5

	var modal_style := StyleBoxFlat.new()
	modal_style.bg_color                   = COLOR_MODAL_BG
	modal_style.border_color               = COLOR_MODAL_BORDER
	modal_style.border_width_left          = 1
	modal_style.border_width_right         = 1
	modal_style.border_width_top           = 1
	modal_style.border_width_bottom        = 1
	modal_style.corner_radius_top_left     = 10
	modal_style.corner_radius_top_right    = 10
	modal_style.corner_radius_bottom_left  = 10
	modal_style.corner_radius_bottom_right = 10
	_modal_panel.add_theme_stylebox_override("panel", modal_style)
	add_child(_modal_panel)

	var root_margin := MarginContainer.new()
	root_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_margin.add_theme_constant_override("margin_left",   16)
	root_margin.add_theme_constant_override("margin_right",  16)
	root_margin.add_theme_constant_override("margin_top",    12)
	root_margin.add_theme_constant_override("margin_bottom", 12)
	_modal_panel.add_child(root_margin)

	var outer_vbox := VBoxContainer.new()
	outer_vbox.add_theme_constant_override("separation", 10)
	root_margin.add_child(outer_vbox)

	# ---- HEADER ROW: Portrait + Info ----
	var header_hbox := HBoxContainer.new()
	header_hbox.add_theme_constant_override("separation", 14)
	outer_vbox.add_child(header_hbox)

	# Portrait background — màu team, luôn hiển thị ngay cả khi chưa có asset
	_portrait_bg = Panel.new()
	_portrait_bg.custom_minimum_size = Vector2(PORTRAIT_WIDTH, PORTRAIT_HEIGHT)
	_portrait_bg.mouse_filter = MOUSE_FILTER_IGNORE
	var portrait_bg_style := StyleBoxFlat.new()
	portrait_bg_style.bg_color                   = Color(0.15, 0.12, 0.20, 0.90)
	portrait_bg_style.border_color               = Color(0.35, 0.32, 0.50, 0.70)
	portrait_bg_style.border_width_left          = 1
	portrait_bg_style.border_width_right         = 1
	portrait_bg_style.border_width_top           = 1
	portrait_bg_style.border_width_bottom        = 1
	portrait_bg_style.corner_radius_top_left     = 8
	portrait_bg_style.corner_radius_top_right    = 8
	portrait_bg_style.corner_radius_bottom_left  = 8
	portrait_bg_style.corner_radius_bottom_right = 8
	_portrait_bg.add_theme_stylebox_override("panel", portrait_bg_style)
	header_hbox.add_child(_portrait_bg)

	# Label tên role — hiện khi không có texture, ẩn khi có
	_portrait_role_lbl = Label.new()
	_portrait_role_lbl.mouse_filter         = MOUSE_FILTER_IGNORE
	_portrait_role_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_portrait_role_lbl.vertical_alignment   = VERTICAL_ALIGNMENT_CENTER
	_portrait_role_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_portrait_role_lbl.add_theme_font_size_override("font_size", SettingsManager.get_font_size(10))
	_portrait_role_lbl.add_theme_color_override("font_color", Color(0.50, 0.48, 0.60, 0.55))
	_portrait_bg.add_child(_portrait_role_lbl)

	# TextureRect portrait — đè lên background, PRESET_FULL_RECT để fill panel
	_portrait_rect = TextureRect.new()
	_portrait_rect.expand_mode  = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
	_portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait_rect.mouse_filter = MOUSE_FILTER_IGNORE
	_portrait_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_portrait_bg.add_child(_portrait_rect)

	var info_vbox := VBoxContainer.new()
	info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_vbox.add_theme_constant_override("separation", 6)
	header_hbox.add_child(info_vbox)

	_player_name_lbl = Label.new()
	_player_name_lbl.add_theme_font_size_override("font_size", SettingsManager.get_font_size(18))
	_player_name_lbl.add_theme_color_override("font_color", COLOR_HEADER_TEXT)
	_player_name_lbl.clip_text = true
	_player_name_lbl.mouse_filter = MOUSE_FILTER_IGNORE
	info_vbox.add_child(_player_name_lbl)

	_role_lbl = Label.new()
	_role_lbl.add_theme_font_size_override("font_size", SettingsManager.get_font_size(12))
	_role_lbl.add_theme_color_override("font_color", COLOR_LABEL_DIM)
	_role_lbl.mouse_filter = MOUSE_FILTER_IGNORE
	info_vbox.add_child(_role_lbl)

	# Badge row: team badge + speed badge
	var badge_row := HBoxContainer.new()
	badge_row.add_theme_constant_override("separation", 6)
	info_vbox.add_child(badge_row)

	_team_badge = _make_badge_panel(Color.WHITE)
	_team_badge_lbl = _team_badge.get_child(0) as Label
	badge_row.add_child(_team_badge)

	_speed_badge = _make_badge_panel(Color(0.90, 0.75, 0.10, 0.95))
	_speed_badge_lbl = _speed_badge.get_child(0) as Label
	_speed_badge.visible = false
	badge_row.add_child(_speed_badge)

	# Accuracy bar row
	var acc_row := HBoxContainer.new()
	acc_row.add_theme_constant_override("separation", 8)
	info_vbox.add_child(acc_row)

	var acc_label := Label.new()
	acc_label.text = _t("accuracy")
	acc_label.add_theme_font_size_override("font_size", SettingsManager.get_font_size(11))
	acc_label.add_theme_color_override("font_color", COLOR_LABEL_DIM)
	acc_label.custom_minimum_size.x = 100.0
	acc_label.mouse_filter = MOUSE_FILTER_IGNORE
	acc_row.add_child(acc_label)

	var bar_container := Panel.new()
	bar_container.custom_minimum_size = Vector2(80.0, 10.0)
	bar_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar_container.mouse_filter = MOUSE_FILTER_IGNORE
	var bar_bg_style := StyleBoxFlat.new()
	bar_bg_style.bg_color                   = COLOR_STAT_BAR_BG
	bar_bg_style.corner_radius_top_left     = 5
	bar_bg_style.corner_radius_top_right    = 5
	bar_bg_style.corner_radius_bottom_left  = 5
	bar_bg_style.corner_radius_bottom_right = 5
	bar_container.add_theme_stylebox_override("panel", bar_bg_style)
	acc_row.add_child(bar_container)

	_accuracy_bar = Panel.new()
	_accuracy_bar.custom_minimum_size = Vector2(0.0, 10.0)
	_accuracy_bar.mouse_filter = MOUSE_FILTER_IGNORE
	var bar_fg_style := StyleBoxFlat.new()
	bar_fg_style.bg_color                   = COLOR_STAT_BAR_FG
	bar_fg_style.corner_radius_top_left     = 5
	bar_fg_style.corner_radius_top_right    = 5
	bar_fg_style.corner_radius_bottom_left  = 5
	bar_fg_style.corner_radius_bottom_right = 5
	_accuracy_bar.add_theme_stylebox_override("panel", bar_fg_style)
	bar_container.add_child(_accuracy_bar)

	_accuracy_val = Label.new()
	_accuracy_val.add_theme_font_size_override("font_size", SettingsManager.get_font_size(11))
	_accuracy_val.add_theme_color_override("font_color", COLOR_HEADER_TEXT)
	_accuracy_val.mouse_filter = MOUSE_FILTER_IGNORE
	acc_row.add_child(_accuracy_val)

	# ---- STATS SECTION ----
	var stats_section := _make_section_panel()
	outer_vbox.add_child(stats_section)

	var stats_vbox := stats_section.get_child(0).get_child(0) as VBoxContainer

	var stats_header := Label.new()
	stats_header.text = _t("stats_header")
	stats_header.add_theme_font_size_override("font_size", SettingsManager.get_font_size(9))
	stats_header.add_theme_color_override("font_color", COLOR_LABEL_DIM)
	stats_header.mouse_filter = MOUSE_FILTER_IGNORE
	stats_vbox.add_child(stats_header)

	var stats_grid := GridContainer.new()
	stats_grid.columns = 4
	stats_grid.add_theme_constant_override("h_separation", 14)
	stats_grid.add_theme_constant_override("v_separation", 4)
	stats_vbox.add_child(stats_grid)

	_answered_val  = _add_stat_pair(stats_grid, _t("answered"))
	_speed_val     = _add_stat_pair(stats_grid, _t("avg_speed"))
	_resources_val = _add_stat_pair(stats_grid, _t("resources"))
	_streak_val    = _add_stat_pair(stats_grid, _t("streak"))

	# ---- LORE SECTION ----
	var lore_section := _make_section_panel()
	outer_vbox.add_child(lore_section)

	var lore_vbox := lore_section.get_child(0).get_child(0) as VBoxContainer

	var lore_header := Label.new()
	lore_header.text = _t("lore_header")
	lore_header.add_theme_font_size_override("font_size", SettingsManager.get_font_size(9))
	lore_header.add_theme_color_override("font_color", COLOR_LABEL_DIM)
	lore_header.mouse_filter = MOUSE_FILTER_IGNORE
	lore_vbox.add_child(lore_header)

	_lore_lbl = Label.new()
	_lore_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lore_lbl.add_theme_font_size_override("font_size", SettingsManager.get_font_size(12))
	_lore_lbl.add_theme_color_override("font_color", COLOR_LORE_TEXT)
	_lore_lbl.mouse_filter = MOUSE_FILTER_IGNORE
	lore_vbox.add_child(_lore_lbl)

	# ---- BUTTON ROW ----
	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 10)
	btn_row.alignment = BoxContainer.ALIGNMENT_END
	outer_vbox.add_child(btn_row)

	_btn_quiz  = _make_action_button(_t("view_quiz"), COLOR_BTN_QUIZ_BG)
	_btn_close = _make_action_button(_t("close"),     COLOR_BTN_CLOSE_BG)
	btn_row.add_child(_btn_quiz)
	btn_row.add_child(_btn_close)

	_btn_close.pressed.connect(_on_close_pressed)
	_btn_quiz.pressed.connect(_on_quiz_pressed)

# ---------------------------------------------------------------------------
# Content population
# ---------------------------------------------------------------------------

func _update_content(
	player_id: String,
	player_name: String,
	team_id: String,
	role_id: String,
	stats: PlayerMatchStats
) -> void:
	var lang: String = SettingsManager.current_language
	var gstate_team_id: GameState.TeamID = _resolve_team_id(team_id)
	var tc: Color = SettingsManager.get_team_color(gstate_team_id)

	# Portrait background — cập nhật màu team mỗi lần mở
	var portrait_bg_style := _portrait_bg.get_theme_stylebox("panel") as StyleBoxFlat
	if portrait_bg_style != null:
		portrait_bg_style.bg_color     = Color(tc.r * 0.50, tc.g * 0.50, tc.b * 0.50, 0.90)
		portrait_bg_style.border_color = Color(tc.r, tc.g, tc.b, 0.70)
	_portrait_role_lbl.add_theme_color_override("font_color", Color(
		minf(tc.r * 1.6 + 0.25, 1.0),
		minf(tc.g * 1.6 + 0.25, 1.0),
		minf(tc.b * 1.6 + 0.25, 1.0), 0.80))
	_portrait_role_lbl.text = CharacterProfile.get_role_display_name(role_id, lang).to_upper()

	# Portrait texture — ẩn label khi có texture, hiện label khi không có
	var portrait_path := CharacterProfile.get_portrait_path(role_id, gstate_team_id)
	if ResourceLoader.exists(portrait_path):
		_portrait_rect.texture     = load(portrait_path) as Texture2D
		_portrait_role_lbl.visible = false
	else:
		_portrait_rect.texture     = null
		_portrait_role_lbl.visible = true

	# Name & role
	_player_name_lbl.text = player_name
	_role_lbl.text = _t("role_label") + ": " + CharacterProfile.get_role_display_name(role_id, lang)

	# Team badge + apply team color to stat bar FG
	_update_badge_color(_team_badge, Color(tc.r, tc.g, tc.b, 0.85))
	_team_badge_lbl.text = team_id
	var bar_style := _accuracy_bar.get_theme_stylebox("panel") as StyleBoxFlat
	if bar_style != null:
		bar_style.bg_color = Color(tc.r, tc.g, tc.b, 1.0)

	# Speed badge
	var badge_key := stats.get_speed_badge()
	if badge_key != "none":
		_speed_badge.visible = true
		_speed_badge_lbl.text = _t("badge_" + badge_key)
	else:
		_speed_badge.visible = false

	# Accuracy bar — reset về 0, animate sau khi open animation xong
	_accuracy_bar.custom_minimum_size.x = 0.0
	var acc_pct := stats.get_accuracy_percent()
	_accuracy_val.text = _t("pct_fmt") % acc_pct
	_accuracy_bar.set_meta("target_pct", acc_pct)

	# Stat values
	_answered_val.text  = "%d / %d" % [stats.quiz_correct, stats.quiz_total]
	_speed_val.text     = (_t("speed_fmt") % stats.avg_response_ms) if stats.avg_response_ms > 0 else "---"
	_resources_val.text = "%d" % stats.resource_contributed
	_streak_val.text    = "%d" % stats.correct_streak_max

	# Lore
	_lore_lbl.text = CharacterProfile.get_role_lore(role_id, lang)

# ---------------------------------------------------------------------------
# Animations
# ---------------------------------------------------------------------------

func _open_animation() -> void:
	if _anim_tween != null:
		_anim_tween.kill()

	if _reduce_motion():
		_modal_panel.scale    = Vector2(1.0, 1.0)
		_modal_panel.modulate = Color(1.0, 1.0, 1.0, 1.0)
		_backdrop.modulate    = Color(1.0, 1.0, 1.0, 1.0)
		_animate_stat_bars()
		return

	_modal_panel.scale    = Vector2(0.88, 0.88)
	_modal_panel.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_backdrop.modulate    = Color(1.0, 1.0, 1.0, 0.0)

	_anim_tween = create_tween().set_parallel(true)
	_anim_tween.tween_property(_modal_panel, "scale",
		Vector2(1.0, 1.0), ANIM_OPEN_DURATION) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_anim_tween.tween_property(_modal_panel, "modulate",
		Color(1.0, 1.0, 1.0, 1.0), ANIM_OPEN_DURATION) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_anim_tween.tween_property(_backdrop, "modulate",
		Color(1.0, 1.0, 1.0, 1.0), ANIM_OPEN_DURATION) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	# Stat bars sau delay khi modal đã hiện
	_anim_tween.chain().tween_callback(_animate_stat_bars) \
		.set_delay(STAT_BAR_DELAY)


func _close_animation() -> void:
	if _anim_tween != null:
		_anim_tween.kill()

	for key: String in _bar_tweens:
		(_bar_tweens[key] as Tween).kill()
	_bar_tweens.clear()

	if _reduce_motion():
		_on_close_animation_finished()
		return

	_anim_tween = create_tween().set_parallel(true)
	_anim_tween.tween_property(_modal_panel, "scale",
		Vector2(0.90, 0.90), ANIM_CLOSE_DURATION) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_anim_tween.tween_property(_modal_panel, "modulate",
		Color(1.0, 1.0, 1.0, 0.0), ANIM_CLOSE_DURATION) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_anim_tween.tween_property(_backdrop, "modulate",
		Color(1.0, 1.0, 1.0, 0.0), ANIM_CLOSE_DURATION) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)

	_anim_tween.chain().tween_callback(_on_close_animation_finished)


## Animate accuracy bar từ 0 đến giá trị thực sau khi modal xuất hiện.
func _animate_stat_bars() -> void:
	await get_tree().process_frame
	if _state != State.OPEN:
		return
	if _accuracy_bar == null or not is_instance_valid(_accuracy_bar):
		return
	var target_pct: float = _accuracy_bar.get_meta("target_pct", 0.0) as float
	var bar_container := _accuracy_bar.get_parent() as Control
	if bar_container == null:
		return
	var max_width: float = bar_container.size.x
	if max_width <= 0.0:
		return
	var target_width: float = (target_pct / 100.0) * max_width

	if _reduce_motion():
		_accuracy_bar.custom_minimum_size.x = target_width
		return

	var key := "accuracy_bar"
	if _bar_tweens.has(key):
		(_bar_tweens[key] as Tween).kill()
	var tween := create_tween()
	tween.tween_property(_accuracy_bar, "custom_minimum_size:x",
		target_width, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_bar_tweens[key] = tween

# ---------------------------------------------------------------------------
# Focus trap
# ---------------------------------------------------------------------------

func _setup_focus_trap() -> void:
	if _btn_close == null or _btn_quiz == null:
		return
	_btn_close.grab_focus()
	# Tab loop giữa 2 nút — không bao giờ thoát ra ngoài modal
	_btn_close.focus_neighbor_bottom = _btn_close.get_path_to(_btn_quiz)
	_btn_close.focus_neighbor_top    = _btn_close.get_path_to(_btn_quiz)
	_btn_close.focus_neighbor_left   = _btn_close.get_path_to(_btn_quiz)
	_btn_close.focus_neighbor_right  = _btn_close.get_path_to(_btn_quiz)
	_btn_quiz.focus_neighbor_bottom  = _btn_quiz.get_path_to(_btn_close)
	_btn_quiz.focus_neighbor_top     = _btn_quiz.get_path_to(_btn_close)
	_btn_quiz.focus_neighbor_left    = _btn_quiz.get_path_to(_btn_close)
	_btn_quiz.focus_neighbor_right   = _btn_quiz.get_path_to(_btn_close)


func _restore_focus() -> void:
	if _focus_before_open != null and is_instance_valid(_focus_before_open):
		_focus_before_open.grab_focus()
	_focus_before_open = null

# ---------------------------------------------------------------------------
# Localization
# ---------------------------------------------------------------------------

func _t(key: String) -> String:
	var lang: String = SettingsManager.current_language
	return ((_TEXTS.get(lang, _TEXTS["VI"]) as Dictionary).get(key, key)) as String


## Trả về true nếu player đã bật reduce motion trong Settings.
## Dùng has_method để tương thích khi SettingsManager chưa có API này.
func _reduce_motion() -> bool:
	if SettingsManager.has_method("get_reduce_motion"):
		return SettingsManager.get_reduce_motion() as bool
	return false

# ---------------------------------------------------------------------------
# Signal handlers
# ---------------------------------------------------------------------------

func _on_close_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	close()


func _on_quiz_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	view_quiz_requested.emit(_current_player_id)


func _on_backdrop_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			close()


func _on_close_animation_finished() -> void:
	visible = false
	_state = State.CLOSED
	_restore_focus()
	modal_closed.emit(_current_player_id)
	_current_player_id = ""

# ---------------------------------------------------------------------------
# Private builders
# ---------------------------------------------------------------------------

## Tạo section panel với MarginContainer + VBoxContainer bên trong.
## Caller lấy VBoxContainer qua: section.get_child(0).get_child(0)
func _make_section_panel() -> Panel:
	var section := Panel.new()
	section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := StyleBoxFlat.new()
	style.bg_color                   = COLOR_SECTION_BG
	style.corner_radius_top_left     = 6
	style.corner_radius_top_right    = 6
	style.corner_radius_bottom_left  = 6
	style.corner_radius_bottom_right = 6
	section.add_theme_stylebox_override("panel", style)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left",   10)
	margin.add_theme_constant_override("margin_right",  10)
	margin.add_theme_constant_override("margin_top",     8)
	margin.add_theme_constant_override("margin_bottom",  8)
	section.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	margin.add_child(vbox)
	return section


## Tạo badge Panel với Label bên trong. Trả về Panel (Label ở get_child(0)).
func _make_badge_panel(bg_color: Color) -> Panel:
	var badge := Panel.new()
	badge.custom_minimum_size = Vector2(52.0, 18.0)
	badge.mouse_filter = MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color                   = bg_color
	style.corner_radius_top_left     = 9
	style.corner_radius_top_right    = 9
	style.corner_radius_bottom_left  = 9
	style.corner_radius_bottom_right = 9
	badge.add_theme_stylebox_override("panel", style)

	var lbl := Label.new()
	lbl.add_theme_font_size_override("font_size", SettingsManager.get_font_size(9))
	lbl.add_theme_color_override("font_color", Color.WHITE)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment   = VERTICAL_ALIGNMENT_CENTER
	lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lbl.mouse_filter = MOUSE_FILTER_IGNORE
	badge.add_child(lbl)
	return badge


## Tạo action Button với StyleBox pixel bevel.
func _make_action_button(label_text: String, bg_color: Color) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.custom_minimum_size = Vector2(100.0, 32.0)
	btn.add_theme_font_size_override("font_size", SettingsManager.get_font_size(12))

	var style_normal := StyleBoxFlat.new()
	style_normal.bg_color                   = bg_color
	style_normal.corner_radius_top_left     = 6
	style_normal.corner_radius_top_right    = 6
	style_normal.corner_radius_bottom_left  = 6
	style_normal.corner_radius_bottom_right = 6
	style_normal.border_width_left          = 1
	style_normal.border_width_right         = 1
	style_normal.border_width_top           = 1
	style_normal.border_width_bottom        = 1
	style_normal.border_color = Color(
		minf(bg_color.r + 0.15, 1.0),
		minf(bg_color.g + 0.15, 1.0),
		minf(bg_color.b + 0.15, 1.0), 1.0)
	btn.add_theme_stylebox_override("normal", style_normal)

	var style_hover := style_normal.duplicate() as StyleBoxFlat
	style_hover.bg_color = Color(
		minf(bg_color.r + 0.10, 1.0),
		minf(bg_color.g + 0.10, 1.0),
		minf(bg_color.b + 0.10, 1.0), bg_color.a)
	btn.add_theme_stylebox_override("hover", style_hover)

	# Focus outline sáng để gamepad navigation rõ ràng
	var style_focus := style_normal.duplicate() as StyleBoxFlat
	style_focus.border_color   = Color(1.0, 1.0, 0.60, 1.0)
	style_focus.border_width_left   = 2
	style_focus.border_width_right  = 2
	style_focus.border_width_top    = 2
	style_focus.border_width_bottom = 2
	btn.add_theme_stylebox_override("focus", style_focus)

	return btn


## Thêm label-value pair vào GridContainer. Trả về Label value để caller update.
func _add_stat_pair(grid: GridContainer, label_text: String) -> Label:
	var key_lbl := Label.new()
	key_lbl.text = label_text + ":"
	key_lbl.add_theme_font_size_override("font_size", SettingsManager.get_font_size(11))
	key_lbl.add_theme_color_override("font_color", COLOR_LABEL_DIM)
	key_lbl.mouse_filter = MOUSE_FILTER_IGNORE
	grid.add_child(key_lbl)

	var val_lbl := Label.new()
	val_lbl.add_theme_font_size_override("font_size", SettingsManager.get_font_size(11))
	val_lbl.add_theme_color_override("font_color", COLOR_HEADER_TEXT)
	val_lbl.mouse_filter = MOUSE_FILTER_IGNORE
	grid.add_child(val_lbl)
	return val_lbl


## Chuyển team_id String → GameState.TeamID.
func _resolve_team_id(team_id_str: String) -> GameState.TeamID:
	match team_id_str.to_upper():
		"RED":    return GameState.TeamID.RED
		"BLUE":   return GameState.TeamID.BLUE
		"YELLOW": return GameState.TeamID.YELLOW
		_:
			if team_id_str.is_valid_int():
				return team_id_str.to_int() as GameState.TeamID
			return GameState.TeamID.NONE


## Cập nhật màu nền badge panel.
func _update_badge_color(badge: Panel, new_color: Color) -> void:
	var style := badge.get_theme_stylebox("panel") as StyleBoxFlat
	if style != null:
		style.bg_color = new_color
