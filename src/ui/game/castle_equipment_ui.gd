## CastleEquipmentUI — Equip and purchase defense for a specific castle.
## open(castle_id) shows current defense + 4 upgrade options.
## Emit defense_purchase_requested(castle_id, defense_type_key) to request purchase.
## Build layout programmatically — no .tscn dependency.
## See: design/gdd/weapon-defense.md §3 Rule 3
class_name CastleEquipmentUI
extends Control

# ---------------------------------------------------------------------------
# Constants — Tuning Knobs
# ---------------------------------------------------------------------------

const MODAL_WIDTH:  float = 560.0
const MODAL_HEIGHT: float = 400.0

const ANIM_OPEN_DURATION:  float = 0.18
const ANIM_CLOSE_DURATION: float = 0.13

const _BASE_FONT: Dictionary = {
	"header_title":    15,
	"castle_name":     13,
	"current_label":   11,
	"current_name":    13,
	"current_def":     12,
	"none_label":      11,
	"card_name":       12,
	"card_def":        11,
	"card_cost":       10,
	"buy_btn":         12,
	"warning":         11,
	"close_btn":       12,
}

## Defense type ordering by ascending DEF value (Fence=200 → Legend Wall=8000).
const _DEFENSE_ORDER: Array = [
	WeaponDefense.DefenseType.FENCE,
	WeaponDefense.DefenseType.WOOD_WALL,
	WeaponDefense.DefenseType.STONE_WALL,
	WeaponDefense.DefenseType.LEGEND_WALL,
]

const COLOR_BACKDROP:       Color = Color(0.0,  0.0,  0.0,  0.65)
const COLOR_MODAL_BG:       Color = Color(0.07, 0.06, 0.10, 0.97)
const COLOR_MODAL_BORDER:   Color = Color(0.32, 0.28, 0.45, 0.80)
const COLOR_SECTION_BG:     Color = Color(0.10, 0.08, 0.15, 0.92)
const COLOR_CARD_BG:        Color = Color(0.12, 0.10, 0.18, 0.95)
const COLOR_CARD_BORDER:    Color = Color(0.28, 0.25, 0.40, 0.70)
const COLOR_CARD_EQUIPPED:  Color = Color(0.12, 0.30, 0.18, 0.95)
const COLOR_CARD_WEAKER:    Color = Color(0.28, 0.18, 0.12, 0.95)
const COLOR_HEADER_TEXT:    Color = Color(0.95, 0.95, 1.00, 1.0)
const COLOR_DIM:            Color = Color(0.60, 0.58, 0.68, 0.90)
const COLOR_WARN:           Color = Color(0.95, 0.65, 0.20, 1.0)
const COLOR_DEF_STAT:       Color = Color(0.50, 0.80, 0.95, 1.0)
const COLOR_WOOD:           Color = Color(0.60, 0.85, 0.45, 1.0)
const COLOR_STONE:          Color = Color(0.75, 0.75, 0.80, 1.0)
const COLOR_IRON:           Color = Color(0.50, 0.70, 0.95, 1.0)
const COLOR_BTN_BUY:        Color = Color(0.15, 0.40, 0.20, 0.92)
const COLOR_BTN_DISABLED:   Color = Color(0.18, 0.18, 0.22, 0.70)
const COLOR_BTN_CLOSE:      Color = Color(0.30, 0.12, 0.12, 0.90)
const COLOR_EQUIPPED_BADGE: Color = Color(0.20, 0.50, 0.28, 0.90)

const _TEXTS: Dictionary = {
	"VI": {
		"title":          "TRANG BỊ LÂU ĐÀI",
		"current_label":  "Phòng thủ hiện tại:",
		"none_label":     "Chưa có phòng thủ",
		"def_fmt":        "DEF %d",
		"cost_wood":      "Gỗ %d",
		"cost_stone":     "Đá %d",
		"cost_iron":      "Sắt %d",
		"btn_buy":        "MUA",
		"btn_equipped":   "ĐANG TRANG BỊ",
		"btn_disabled":   "KHÔNG ĐỦ TÀI NGUYÊN",
		"btn_weaker":     "YẾU HƠN",
		"warning_replace": "⚠ Thay thế sẽ phá hủy phòng thủ hiện tại",
		"close":          "Đóng",
	},
	"EN": {
		"title":          "CASTLE EQUIPMENT",
		"current_label":  "Current defense:",
		"none_label":     "No defense equipped",
		"def_fmt":        "DEF %d",
		"cost_wood":      "Wood %d",
		"cost_stone":     "Stone %d",
		"cost_iron":      "Iron %d",
		"btn_buy":        "BUY",
		"btn_equipped":   "EQUIPPED",
		"btn_disabled":   "INSUFFICIENT",
		"btn_weaker":     "WEAKER",
		"warning_replace": "⚠ Replacing will destroy current defense",
		"close":          "Close",
	},
}

# ---------------------------------------------------------------------------
# Inner class — Defense card
# ---------------------------------------------------------------------------

class _DefenseCard:
	enum CardState { NORMAL, ACTIVE_EQUIPPED, WEAKER_WARNING, INSUFFICIENT }

	var root_panel:  PanelContainer = null
	var icon_rect:   Control        = null
	var name_lbl:    Label          = null
	var def_lbl:     Label          = null
	var cost_hbox:   HBoxContainer  = null
	var buy_btn:     Button         = null
	var defense_key: int            = 0   # WeaponDefense.DefenseType int value
	var state:       CardState      = CardState.NORMAL

# ---------------------------------------------------------------------------
# Inner class — Procedural defense icon painter (placeholder until real assets land)
# ---------------------------------------------------------------------------

## Draws defense item icons via Godot draw calls.
## Replace with TextureRect + ImageTexture once pixel art assets are ready.
class _DefenseIconPainter extends Control:
	## WeaponDefense.DefenseType int value, or -1 for "no defense" placeholder.
	var defense_key: int = -1

	func _draw() -> void:
		var s: float = min(size.x, size.y) / 64.0
		match defense_key:
			WeaponDefense.DefenseType.FENCE:       _draw_fence(s)
			WeaponDefense.DefenseType.WOOD_WALL:   _draw_wood_wall(s)
			WeaponDefense.DefenseType.STONE_WALL:  _draw_stone_wall(s)
			WeaponDefense.DefenseType.LEGEND_WALL: _draw_legend_wall(s)
			_:
				draw_rect(Rect2(8*s, 8*s, 48*s, 48*s), Color(0.18, 0.18, 0.22, 1.0))

	func _r(x: float, y: float, w: float, h: float, s: float) -> Rect2:
		return Rect2(x * s, y * s, w * s, h * s)

	func _draw_fence(s: float) -> void:
		var post := Color(0.77, 0.55, 0.24)
		var rail := Color(0.60, 0.42, 0.16)
		var hi   := Color(0.92, 0.74, 0.42)
		for i in 4:
			var x := (8.0 + i * 14.0) * s
			draw_rect(Rect2(x,       12*s, 6*s, 44*s), post)
			draw_rect(Rect2(x,       12*s, 6*s,  2*s), hi)
			draw_rect(Rect2(x + 2*s,  8*s, 2*s,  6*s), hi)
		draw_rect(_r( 4, 22, 56, 6, s), rail)
		draw_rect(_r( 4, 38, 56, 6, s), rail)
		draw_rect(_r( 4, 22, 56, 2, s), hi)
		draw_rect(_r( 4, 38, 56, 2, s), hi)

	func _draw_wood_wall(s: float) -> void:
		var p_a  := Color(0.48, 0.28, 0.13)
		var p_b  := Color(0.38, 0.21, 0.09)
		var hi   := Color(0.65, 0.45, 0.22)
		var dark := Color(0.20, 0.10, 0.03)
		for i in 4:
			var y   := (8.0 + i * 13.0) * s
			var col := p_a if i % 2 == 0 else p_b
			draw_rect(Rect2(4*s, y,         56*s, 12*s), col)
			draw_rect(Rect2(4*s, y,         56*s,  2*s), hi)
			draw_rect(Rect2(4*s, y + 11*s,  56*s,  1*s), dark)
		for row in 4:
			for col in 3:
				draw_circle(
					Vector2((14.0 + col * 18.0) * s, (13.0 + row * 13.0) * s),
					maxf(1.5, 2.0*s), dark)

	func _draw_stone_wall(s: float) -> void:
		var stone  := Color(0.47, 0.47, 0.47)
		var mortar := Color(0.28, 0.28, 0.28)
		var hi     := Color(0.68, 0.68, 0.68)
		draw_rect(_r(4, 8, 56, 48, s), mortar)
		var layout: Array = [
			[[4,10,24,12],[30,10,26,12]],
			[[4,24,12,12],[18,24,24,12],[44,24,16,12]],
			[[4,38,24,12],[30,38,26,12]],
		]
		for row: Array in layout:
			for b: Array in row:
				draw_rect(_r(b[0], b[1], b[2], b[3], s), stone)
				draw_rect(_r(b[0], b[1], b[2],    2, s), hi)

	func _draw_legend_wall(s: float) -> void:
		var stone  := Color(0.42, 0.36, 0.55)
		var mortar := Color(0.22, 0.18, 0.32)
		var hi     := Color(0.65, 0.56, 0.78)
		var glow   := Color(0.49, 1.00, 0.83, 0.75)
		var rune   := Color(0.95, 0.85, 0.30)
		draw_rect(_r(4, 8, 56, 48, s), mortar)
		var layout: Array = [
			[[4,10,24,12],[30,10,26,12]],
			[[4,24,12,12],[18,24,24,12],[44,24,16,12]],
			[[4,38,24,12],[30,38,26,12]],
		]
		for row: Array in layout:
			for b: Array in row:
				draw_rect(_r(b[0], b[1], b[2], b[3], s), stone)
				draw_rect(_r(b[0], b[1], b[2],    2, s), hi)
		for cx: float in [8.0, 56.0]:
			for cy: float in [12.0, 52.0]:
				draw_circle(Vector2(cx * s, cy * s), 5.0*s, glow)
		draw_rect(_r(29, 16,  6, 32, s), rune)
		draw_rect(_r(17, 28, 30,  8, s), rune)
		draw_circle(Vector2(32*s, 32*s), 4.0*s, Color.WHITE)

# ---------------------------------------------------------------------------
# Signals
# ---------------------------------------------------------------------------

## Emitted when player presses BUY on a defense card.
## Caller (GameMap) forwards to WeaponDefenseSystem.request_purchase().
signal defense_purchase_requested(castle_id: String, defense_type_key: int)

# ---------------------------------------------------------------------------
# State Machine
# ---------------------------------------------------------------------------

enum _State { CLOSED, OPEN, CLOSING }
var _state: _State = _State.CLOSED

# ---------------------------------------------------------------------------
# Node references
# ---------------------------------------------------------------------------

var _backdrop:           ColorRect      = null
var _modal_panel:        Panel          = null
var _header_title_lbl:   Label          = null
var _castle_name_lbl:    Label          = null
var _current_icon_rect:  Control        = null
var _current_name_lbl:   Label          = null
var _current_def_lbl:    Label          = null
var _warning_lbl:        Label          = null
var _defense_grid:       GridContainer  = null
var _close_btn:          Button         = null

# ---------------------------------------------------------------------------
# Internal state
# ---------------------------------------------------------------------------

var _current_castle_id:  String           = ""
var _current_team_id:    GameState.TeamID = GameState.TeamID.NONE
var _defense_cards:      Array            = []   # Array[_DefenseCard]
var _focus_before_open:  Control          = null
var _anim_tween:         Tween            = null

# ---------------------------------------------------------------------------
# Lifecycle
# ---------------------------------------------------------------------------

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	_build_layout()
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _exit_tree() -> void:
	_kill_tween()
	_disconnect_signals()
	if _close_btn != null and _close_btn.pressed.is_connected(_on_close_pressed):
		_close_btn.pressed.disconnect(_on_close_pressed)
	if _backdrop != null and _backdrop.gui_input.is_connected(_on_backdrop_input):
		_backdrop.gui_input.disconnect(_on_backdrop_input)


## Handle ESC / gamepad B to close.
func _input(event: InputEvent) -> void:
	if _state != _State.OPEN:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()

# ---------------------------------------------------------------------------
# Public API
# ---------------------------------------------------------------------------

## Open the equipment UI for a specific castle.
## castle_id must be one of: "castle_gold", "castle_red", "castle_blue".
## The team is read from MapManager — caller must ensure the player owns this castle.
func open(castle_id: String) -> void:
	if _state == _State.OPEN or _state == _State.CLOSING:
		return
	_current_castle_id = castle_id
	_current_team_id   = MapManager.get_castle_owner(castle_id)
	_focus_before_open = get_viewport().gui_get_focus_owner()

	_refresh_castle_header()
	_refresh_current_section()
	_refresh_defense_cards()
	_refresh_warning()

	visible = true
	move_to_front()
	_state = _State.OPEN
	_open_animation()
	_setup_focus_trap()
	AudioManager.play_sfx("ui_open")
	_connect_signals()


## Close the UI. Safe to call multiple times.
func close() -> void:
	if _state != _State.OPEN:
		return
	_state = _State.CLOSING
	_disconnect_signals()
	AudioManager.play_sfx("ui_close")
	_close_animation()


func is_open() -> bool:
	return _state == _State.OPEN

# ---------------------------------------------------------------------------
# Layout builder
# ---------------------------------------------------------------------------

func _build_layout() -> void:
	# --- Backdrop ---
	_backdrop = ColorRect.new()
	_backdrop.color = COLOR_BACKDROP
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = MOUSE_FILTER_STOP
	add_child(_backdrop)
	_backdrop.gui_input.connect(_on_backdrop_input)

	# --- Modal Panel ---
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
	root_margin.add_theme_constant_override("margin_left",   18)
	root_margin.add_theme_constant_override("margin_right",  18)
	root_margin.add_theme_constant_override("margin_top",    14)
	root_margin.add_theme_constant_override("margin_bottom", 14)
	_modal_panel.add_child(root_margin)

	var outer_vbox := VBoxContainer.new()
	outer_vbox.add_theme_constant_override("separation", 10)
	root_margin.add_child(outer_vbox)

	# --- Header ---
	_build_header(outer_vbox)

	# --- Current defense section ---
	_build_current_section(outer_vbox)

	# --- Warning label ---
	_warning_lbl = Label.new()
	_warning_lbl.add_theme_font_size_override("font_size", SettingsManager.get_font_size(_BASE_FONT["warning"]))
	_warning_lbl.add_theme_color_override("font_color", COLOR_WARN)
	_warning_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_warning_lbl.mouse_filter = MOUSE_FILTER_IGNORE
	_warning_lbl.visible = false
	outer_vbox.add_child(_warning_lbl)

	# --- Defense grid ---
	_build_defense_grid(outer_vbox)

	# --- Close button ---
	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_END
	outer_vbox.add_child(btn_row)

	_close_btn = _make_action_button(_t("close"), COLOR_BTN_CLOSE)
	_close_btn.pressed.connect(_on_close_pressed)
	btn_row.add_child(_close_btn)


func _build_header(parent: VBoxContainer) -> void:
	var header_bg := Panel.new()
	header_bg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var header_style := StyleBoxFlat.new()
	header_style.bg_color                   = COLOR_SECTION_BG
	header_style.corner_radius_top_left     = 8
	header_style.corner_radius_top_right    = 8
	header_style.corner_radius_bottom_left  = 8
	header_style.corner_radius_bottom_right = 8
	header_bg.add_theme_stylebox_override("panel", header_style)
	parent.add_child(header_bg)

	var hm := MarginContainer.new()
	hm.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hm.add_theme_constant_override("margin_left",   12)
	hm.add_theme_constant_override("margin_right",  12)
	hm.add_theme_constant_override("margin_top",     8)
	hm.add_theme_constant_override("margin_bottom",  8)
	header_bg.add_child(hm)

	var hrow := HBoxContainer.new()
	hrow.add_theme_constant_override("separation", 10)
	hm.add_child(hrow)

	_header_title_lbl = Label.new()
	_header_title_lbl.add_theme_font_size_override("font_size", SettingsManager.get_font_size(_BASE_FONT["header_title"]))
	_header_title_lbl.add_theme_color_override("font_color", COLOR_HEADER_TEXT)
	_header_title_lbl.mouse_filter = MOUSE_FILTER_IGNORE
	hrow.add_child(_header_title_lbl)

	var sep := Label.new()
	sep.text = "—"
	sep.add_theme_color_override("font_color", COLOR_DIM)
	sep.add_theme_font_size_override("font_size", SettingsManager.get_font_size(_BASE_FONT["header_title"]))
	sep.mouse_filter = MOUSE_FILTER_IGNORE
	hrow.add_child(sep)

	_castle_name_lbl = Label.new()
	_castle_name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_castle_name_lbl.add_theme_font_size_override("font_size", SettingsManager.get_font_size(_BASE_FONT["castle_name"]))
	_castle_name_lbl.add_theme_color_override("font_color", COLOR_DIM)
	_castle_name_lbl.clip_text = true
	_castle_name_lbl.mouse_filter = MOUSE_FILTER_IGNORE
	hrow.add_child(_castle_name_lbl)


func _build_current_section(parent: VBoxContainer) -> void:
	var section_bg := Panel.new()
	section_bg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var section_style := StyleBoxFlat.new()
	section_style.bg_color                   = COLOR_SECTION_BG
	section_style.corner_radius_top_left     = 6
	section_style.corner_radius_top_right    = 6
	section_style.corner_radius_bottom_left  = 6
	section_style.corner_radius_bottom_right = 6
	section_bg.add_theme_stylebox_override("panel", section_style)
	parent.add_child(section_bg)

	var sm := MarginContainer.new()
	sm.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sm.add_theme_constant_override("margin_left",   12)
	sm.add_theme_constant_override("margin_right",  12)
	sm.add_theme_constant_override("margin_top",     8)
	sm.add_theme_constant_override("margin_bottom",  8)
	section_bg.add_child(sm)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	sm.add_child(row)

	# Current defense icon painter (48×48)
	var _cur_painter := _DefenseIconPainter.new()
	_cur_painter.defense_key = -1
	_cur_painter.custom_minimum_size = Vector2(48.0, 48.0)
	_cur_painter.mouse_filter = MOUSE_FILTER_IGNORE
	_current_icon_rect = _cur_painter
	row.add_child(_current_icon_rect)

	var info_vbox := VBoxContainer.new()
	info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_vbox.add_theme_constant_override("separation", 3)
	row.add_child(info_vbox)

	var cur_label := Label.new()
	cur_label.text = _t("current_label")
	cur_label.add_theme_font_size_override("font_size", SettingsManager.get_font_size(_BASE_FONT["current_label"]))
	cur_label.add_theme_color_override("font_color", COLOR_DIM)
	cur_label.mouse_filter = MOUSE_FILTER_IGNORE
	info_vbox.add_child(cur_label)

	_current_name_lbl = Label.new()
	_current_name_lbl.add_theme_font_size_override("font_size", SettingsManager.get_font_size(_BASE_FONT["current_name"]))
	_current_name_lbl.add_theme_color_override("font_color", COLOR_HEADER_TEXT)
	_current_name_lbl.mouse_filter = MOUSE_FILTER_IGNORE
	info_vbox.add_child(_current_name_lbl)

	_current_def_lbl = Label.new()
	_current_def_lbl.add_theme_font_size_override("font_size", SettingsManager.get_font_size(_BASE_FONT["current_def"]))
	_current_def_lbl.add_theme_color_override("font_color", COLOR_DEF_STAT)
	_current_def_lbl.mouse_filter = MOUSE_FILTER_IGNORE
	info_vbox.add_child(_current_def_lbl)


func _build_defense_grid(parent: VBoxContainer) -> void:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical   = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(scroll)

	_defense_grid = GridContainer.new()
	_defense_grid.columns = 4
	_defense_grid.add_theme_constant_override("h_separation", 10)
	_defense_grid.add_theme_constant_override("v_separation", 10)
	_defense_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_defense_grid)

	for dt: WeaponDefense.DefenseType in _DEFENSE_ORDER:
		var card := _build_defense_card(int(dt))
		_defense_grid.add_child(card.root_panel)
		_defense_cards.append(card)


func _build_defense_card(defense_key: int) -> _DefenseCard:
	var card := _DefenseCard.new()
	card.defense_key = defense_key

	var root := PanelContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var card_style := StyleBoxFlat.new()
	card_style.bg_color                   = COLOR_CARD_BG
	card_style.border_color               = COLOR_CARD_BORDER
	card_style.border_width_left          = 1
	card_style.border_width_right         = 1
	card_style.border_width_top           = 1
	card_style.border_width_bottom        = 1
	card_style.corner_radius_top_left     = 8
	card_style.corner_radius_top_right    = 8
	card_style.corner_radius_bottom_left  = 8
	card_style.corner_radius_bottom_right = 8
	card_style.content_margin_left   = 8.0
	card_style.content_margin_right  = 8.0
	card_style.content_margin_top    = 8.0
	card_style.content_margin_bottom = 8.0
	root.add_theme_stylebox_override("panel", card_style)
	card.root_panel = root

	var inner_vbox := VBoxContainer.new()
	inner_vbox.add_theme_constant_override("separation", 5)
	root.add_child(inner_vbox)

	# Icon painter — procedural draw calls, no asset dependency
	var icon_rect := _DefenseIconPainter.new()
	icon_rect.defense_key = defense_key
	icon_rect.custom_minimum_size = Vector2(48.0, 48.0)
	icon_rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon_rect.mouse_filter = MOUSE_FILTER_IGNORE
	inner_vbox.add_child(icon_rect)
	card.icon_rect = icon_rect

	# Name label
	var name_lbl := Label.new()
	name_lbl.add_theme_font_size_override("font_size", SettingsManager.get_font_size(_BASE_FONT["card_name"]))
	name_lbl.add_theme_color_override("font_color", COLOR_HEADER_TEXT)
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.clip_text = true
	name_lbl.mouse_filter = MOUSE_FILTER_IGNORE
	inner_vbox.add_child(name_lbl)
	card.name_lbl = name_lbl

	# DEF value
	var def_lbl := Label.new()
	def_lbl.add_theme_font_size_override("font_size", SettingsManager.get_font_size(_BASE_FONT["card_def"]))
	def_lbl.add_theme_color_override("font_color", COLOR_DEF_STAT)
	def_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	def_lbl.mouse_filter = MOUSE_FILTER_IGNORE
	inner_vbox.add_child(def_lbl)
	card.def_lbl = def_lbl

	# Cost row
	var cost_hbox := HBoxContainer.new()
	cost_hbox.add_theme_constant_override("separation", 4)
	cost_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	inner_vbox.add_child(cost_hbox)
	card.cost_hbox = cost_hbox

	# Buy button
	var buy_btn := _make_buy_button(_t("btn_buy"))
	buy_btn.pressed.connect(_on_defense_buy_pressed.bind(card))
	inner_vbox.add_child(buy_btn)
	card.buy_btn = buy_btn

	return card

# ---------------------------------------------------------------------------
# Refresh logic
# ---------------------------------------------------------------------------

func _refresh_castle_header() -> void:
	_header_title_lbl.text = _t("title")
	var loc_data: Dictionary = MapManager.LOCATIONS.get(_current_castle_id, {}) as Dictionary
	var lang: String = SettingsManager.current_language
	if not loc_data.is_empty():
		var short_name: String = loc_data.get("short_name", _current_castle_id) as String
		_castle_name_lbl.text = short_name
	else:
		_castle_name_lbl.text = _current_castle_id

	# Tint castle name with team color
	var team_color: Color = SettingsManager.get_team_color(_current_team_id)
	_castle_name_lbl.add_theme_color_override("font_color", team_color)
	# Unused variable suppression — lang used for future display_name localization
	var _lang_ref: String = lang


func _refresh_current_section() -> void:
	var t := _get_texts()
	var lang := SettingsManager.current_language
	var current_dt: WeaponDefense.DefenseType = WeaponDefenseSystem.get_castle_defense_type(_current_castle_id)

	if current_dt == WeaponDefense.DefenseType.NONE:
		(_current_icon_rect as _DefenseIconPainter).defense_key = -1
		_current_icon_rect.queue_redraw()
		_current_name_lbl.text  = t["none_label"] as String
		_current_name_lbl.add_theme_color_override("font_color", COLOR_DIM)
		_current_def_lbl.text   = ""
	else:
		var ddata: Dictionary = WeaponDefense.DEFENSE_DATA.get(current_dt, {}) as Dictionary
		(_current_icon_rect as _DefenseIconPainter).defense_key = int(current_dt)
		_current_icon_rect.queue_redraw()

		if lang == "VI":
			_current_name_lbl.text = ddata.get("name_vi", "?") as String
		else:
			_current_name_lbl.text = ddata.get("name_en", "?") as String
		_current_name_lbl.add_theme_color_override("font_color", COLOR_HEADER_TEXT)
		_current_def_lbl.text = t["def_fmt"] % (ddata.get("def", 0) as int)


func _refresh_defense_cards() -> void:
	var lang := SettingsManager.current_language
	var t    := _get_texts()
	var res: Dictionary = ResourceManager.get_resources(_current_team_id)
	var current_dt: WeaponDefense.DefenseType = WeaponDefenseSystem.get_castle_defense_type(_current_castle_id)
	var current_def_value: int = 0
	if current_dt != WeaponDefense.DefenseType.NONE:
		current_def_value = (WeaponDefense.DEFENSE_DATA.get(current_dt, {}) as Dictionary).get("def", 0) as int

	for card: _DefenseCard in _defense_cards:
		var dt: WeaponDefense.DefenseType = card.defense_key as WeaponDefense.DefenseType
		var ddata: Dictionary = WeaponDefense.DEFENSE_DATA.get(dt, {}) as Dictionary

		# Name
		if lang == "VI":
			card.name_lbl.text = ddata.get("name_vi", "?") as String
		else:
			card.name_lbl.text = ddata.get("name_en", "?") as String

		# DEF stat
		var def_value: int = ddata.get("def", 0) as int
		card.def_lbl.text = t["def_fmt"] % def_value

		# Cost row
		_rebuild_cost_row(card.cost_hbox, ddata, t)

		# Determine card state
		var is_equipped:    bool = (dt == current_dt)
		var is_weaker:      bool = (def_value < current_def_value) and not is_equipped
		var can_afford:     bool = _can_afford(res, ddata)

		if is_equipped:
			card.state = _DefenseCard.CardState.ACTIVE_EQUIPPED
		elif is_weaker:
			card.state = _DefenseCard.CardState.WEAKER_WARNING
		elif not can_afford:
			card.state = _DefenseCard.CardState.INSUFFICIENT
		else:
			card.state = _DefenseCard.CardState.NORMAL

		_apply_card_visual(card, t)


func _rebuild_cost_row(hbox: HBoxContainer, item_data: Dictionary, t: Dictionary) -> void:
	for child: Node in hbox.get_children():
		child.queue_free()

	var wood_cost:  int = item_data.get("wood",  0) as int
	var stone_cost: int = item_data.get("stone", 0) as int
	var iron_cost:  int = item_data.get("iron",  0) as int

	if wood_cost > 0:
		hbox.add_child(_make_cost_label(t["cost_wood"] % wood_cost, COLOR_WOOD))
	if stone_cost > 0:
		if hbox.get_child_count() > 0:
			hbox.add_child(_make_sep_label())
		hbox.add_child(_make_cost_label(t["cost_stone"] % stone_cost, COLOR_STONE))
	if iron_cost > 0:
		if hbox.get_child_count() > 0:
			hbox.add_child(_make_sep_label())
		hbox.add_child(_make_cost_label(t["cost_iron"] % iron_cost, COLOR_IRON))


func _apply_card_visual(card: _DefenseCard, t: Dictionary) -> void:
	var card_style := card.root_panel.get_theme_stylebox("panel") as StyleBoxFlat
	match card.state:
		_DefenseCard.CardState.ACTIVE_EQUIPPED:
			if card_style != null:
				card_style.bg_color = COLOR_CARD_EQUIPPED
				card_style.border_color = Color(0.40, 0.80, 0.50, 0.85)
			card.buy_btn.text     = t["btn_equipped"] as String
			card.buy_btn.disabled = true
			_set_btn_style(card.buy_btn, COLOR_EQUIPPED_BADGE)
			card.root_panel.modulate = Color(1.0, 1.0, 1.0, 1.0)

		_DefenseCard.CardState.WEAKER_WARNING:
			if card_style != null:
				card_style.bg_color = COLOR_CARD_WEAKER
				card_style.border_color = Color(0.65, 0.40, 0.20, 0.70)
			card.buy_btn.text     = t["btn_weaker"] as String
			card.buy_btn.disabled = true
			_set_btn_style(card.buy_btn, COLOR_BTN_DISABLED)
			card.root_panel.modulate = Color(1.0, 1.0, 1.0, 0.70)

		_DefenseCard.CardState.INSUFFICIENT:
			if card_style != null:
				card_style.bg_color = COLOR_CARD_BG
				card_style.border_color = COLOR_CARD_BORDER
			card.buy_btn.text     = t["btn_disabled"] as String
			card.buy_btn.disabled = true
			_set_btn_style(card.buy_btn, COLOR_BTN_DISABLED)
			card.root_panel.modulate = Color(1.0, 1.0, 1.0, 0.72)

		_:
			if card_style != null:
				card_style.bg_color = COLOR_CARD_BG
				card_style.border_color = COLOR_CARD_BORDER
			card.buy_btn.text     = t["btn_buy"] as String
			card.buy_btn.disabled = false
			_set_btn_style(card.buy_btn, COLOR_BTN_BUY)
			card.root_panel.modulate = Color(1.0, 1.0, 1.0, 1.0)


func _refresh_warning() -> void:
	var t := _get_texts()
	var current_dt: WeaponDefense.DefenseType = WeaponDefenseSystem.get_castle_defense_type(_current_castle_id)
	# Show warning only when a current defense exists (replacing will destroy it)
	if current_dt != WeaponDefense.DefenseType.NONE:
		_warning_lbl.text    = t["warning_replace"] as String
		_warning_lbl.visible = true
	else:
		_warning_lbl.visible = false

# ---------------------------------------------------------------------------
# Animations
# ---------------------------------------------------------------------------

func _open_animation() -> void:
	_kill_tween()
	if _reduce_motion():
		_modal_panel.scale    = Vector2(1.0, 1.0)
		_modal_panel.modulate = Color(1.0, 1.0, 1.0, 1.0)
		_backdrop.modulate    = Color(1.0, 1.0, 1.0, 1.0)
		return
	_modal_panel.scale    = Vector2(0.91, 0.91)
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


func _close_animation() -> void:
	_kill_tween()
	if _reduce_motion():
		_on_close_finished()
		return
	_anim_tween = create_tween().set_parallel(true)
	_anim_tween.tween_property(_modal_panel, "scale",
		Vector2(0.93, 0.93), ANIM_CLOSE_DURATION) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_anim_tween.tween_property(_modal_panel, "modulate",
		Color(1.0, 1.0, 1.0, 0.0), ANIM_CLOSE_DURATION) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_anim_tween.tween_property(_backdrop, "modulate",
		Color(1.0, 1.0, 1.0, 0.0), ANIM_CLOSE_DURATION) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_anim_tween.chain().tween_callback(_on_close_finished)

# ---------------------------------------------------------------------------
# Focus trap
# ---------------------------------------------------------------------------

func _setup_focus_trap() -> void:
	# Focus first buyable card; fall back to close button
	for card: _DefenseCard in _defense_cards:
		if card.buy_btn != null and not card.buy_btn.disabled:
			card.buy_btn.grab_focus()
			return
	if _close_btn != null:
		_close_btn.grab_focus()


func _restore_focus() -> void:
	if _focus_before_open != null and is_instance_valid(_focus_before_open):
		_focus_before_open.grab_focus()
	_focus_before_open = null

# ---------------------------------------------------------------------------
# Signal connection / disconnection
# ---------------------------------------------------------------------------

func _connect_signals() -> void:
	if not ResourceManager.resources_changed.is_connected(_on_resources_changed):
		ResourceManager.resources_changed.connect(_on_resources_changed)
	if not WeaponDefenseSystem.castle_defense_updated.is_connected(_on_castle_defense_updated):
		WeaponDefenseSystem.castle_defense_updated.connect(_on_castle_defense_updated)
	if not SettingsManager.text_preset_changed.is_connected(_on_text_preset_changed):
		SettingsManager.text_preset_changed.connect(_on_text_preset_changed)


func _disconnect_signals() -> void:
	if ResourceManager.resources_changed.is_connected(_on_resources_changed):
		ResourceManager.resources_changed.disconnect(_on_resources_changed)
	if WeaponDefenseSystem.castle_defense_updated.is_connected(_on_castle_defense_updated):
		WeaponDefenseSystem.castle_defense_updated.disconnect(_on_castle_defense_updated)
	if SettingsManager.text_preset_changed.is_connected(_on_text_preset_changed):
		SettingsManager.text_preset_changed.disconnect(_on_text_preset_changed)

# ---------------------------------------------------------------------------
# Signal handlers
# ---------------------------------------------------------------------------

func _on_resources_changed(team_id: GameState.TeamID, _w: int, _s: int, _i: int) -> void:
	if team_id != _current_team_id:
		return
	_refresh_defense_cards()


func _on_castle_defense_updated(castle_id: String, _defense_type: WeaponDefense.DefenseType) -> void:
	if castle_id != _current_castle_id:
		return
	_refresh_current_section()
	_refresh_defense_cards()
	_refresh_warning()


func _on_text_preset_changed(_preset: String) -> void:
	_apply_font_sizes()


func _on_defense_buy_pressed(card: _DefenseCard) -> void:
	AudioManager.play_sfx("ui_click")
	defense_purchase_requested.emit(_current_castle_id, card.defense_key)


func _on_close_pressed() -> void:
	AudioManager.play_sfx("ui_click")
	close()


func _on_backdrop_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			close()


func _on_close_finished() -> void:
	visible = false
	_state  = _State.CLOSED
	_restore_focus()

# ---------------------------------------------------------------------------
# Helpers — localization
# ---------------------------------------------------------------------------

func _t(key: String) -> String:
	return ((_get_texts()).get(key, key)) as String


func _get_texts() -> Dictionary:
	var lang: String = SettingsManager.current_language
	return _TEXTS.get(lang, _TEXTS["VI"]) as Dictionary

# ---------------------------------------------------------------------------
# Helpers — affordability
# ---------------------------------------------------------------------------

func _can_afford(res: Dictionary, item_data: Dictionary) -> bool:
	return (res["wood"]  as int) >= (item_data.get("wood",  0) as int) \
		and (res["stone"] as int) >= (item_data.get("stone", 0) as int) \
		and (res["iron"]  as int) >= (item_data.get("iron",  0) as int)

# ---------------------------------------------------------------------------
# Helpers — reduce motion
# ---------------------------------------------------------------------------

func _reduce_motion() -> bool:
	if SettingsManager.has_method("get_reduce_motion"):
		return SettingsManager.get_reduce_motion() as bool
	return false

# ---------------------------------------------------------------------------
# Helpers — tween cleanup
# ---------------------------------------------------------------------------

func _kill_tween() -> void:
	if _anim_tween != null:
		_anim_tween.kill()
		_anim_tween = null

# ---------------------------------------------------------------------------
# Helpers — font size application
# ---------------------------------------------------------------------------

func _apply_font_sizes() -> void:
	if _header_title_lbl != null:
		_header_title_lbl.add_theme_font_size_override(
			"font_size", SettingsManager.get_font_size(_BASE_FONT["header_title"]))
	if _castle_name_lbl != null:
		_castle_name_lbl.add_theme_font_size_override(
			"font_size", SettingsManager.get_font_size(_BASE_FONT["castle_name"]))
	if _current_name_lbl != null:
		_current_name_lbl.add_theme_font_size_override(
			"font_size", SettingsManager.get_font_size(_BASE_FONT["current_name"]))
	if _current_def_lbl != null:
		_current_def_lbl.add_theme_font_size_override(
			"font_size", SettingsManager.get_font_size(_BASE_FONT["current_def"]))
	if _warning_lbl != null:
		_warning_lbl.add_theme_font_size_override(
			"font_size", SettingsManager.get_font_size(_BASE_FONT["warning"]))
	if _close_btn != null:
		_close_btn.add_theme_font_size_override(
			"font_size", SettingsManager.get_font_size(_BASE_FONT["close_btn"]))
	for card: _DefenseCard in _defense_cards:
		if card.name_lbl != null:
			card.name_lbl.add_theme_font_size_override(
				"font_size", SettingsManager.get_font_size(_BASE_FONT["card_name"]))
		if card.def_lbl != null:
			card.def_lbl.add_theme_font_size_override(
				"font_size", SettingsManager.get_font_size(_BASE_FONT["card_def"]))
		if card.buy_btn != null:
			card.buy_btn.add_theme_font_size_override(
				"font_size", SettingsManager.get_font_size(_BASE_FONT["buy_btn"]))

# ---------------------------------------------------------------------------
# Widget factories
# ---------------------------------------------------------------------------

func _make_cost_label(text: String, color: Color) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_font_size_override("font_size", SettingsManager.get_font_size(_BASE_FONT["card_cost"]))
	lbl.mouse_filter = MOUSE_FILTER_IGNORE
	return lbl


func _make_sep_label() -> Label:
	var lbl := Label.new()
	lbl.text = "·"
	lbl.add_theme_color_override("font_color", COLOR_DIM)
	lbl.add_theme_font_size_override("font_size", SettingsManager.get_font_size(_BASE_FONT["card_cost"]))
	lbl.mouse_filter = MOUSE_FILTER_IGNORE
	return lbl


func _make_buy_button(label_text: String) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.custom_minimum_size = Vector2(0.0, 26.0)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.add_theme_font_size_override("font_size", SettingsManager.get_font_size(_BASE_FONT["buy_btn"]))

	_set_btn_style(btn, COLOR_BTN_BUY)

	var style_focus := StyleBoxFlat.new()
	style_focus.bg_color = COLOR_BTN_BUY
	style_focus.border_color = Color(1.0, 1.0, 0.60, 1.0)
	style_focus.border_width_left   = 2
	style_focus.border_width_right  = 2
	style_focus.border_width_top    = 2
	style_focus.border_width_bottom = 2
	style_focus.corner_radius_top_left     = 5
	style_focus.corner_radius_top_right    = 5
	style_focus.corner_radius_bottom_left  = 5
	style_focus.corner_radius_bottom_right = 5
	btn.add_theme_stylebox_override("focus", style_focus)
	return btn


func _make_action_button(label_text: String, bg_color: Color) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.custom_minimum_size = Vector2(90.0, 30.0)
	btn.add_theme_font_size_override("font_size", SettingsManager.get_font_size(_BASE_FONT["close_btn"]))

	_set_btn_style(btn, bg_color)

	var style_focus := StyleBoxFlat.new()
	style_focus.bg_color = bg_color
	style_focus.border_color = Color(1.0, 1.0, 0.60, 1.0)
	style_focus.border_width_left   = 2
	style_focus.border_width_right  = 2
	style_focus.border_width_top    = 2
	style_focus.border_width_bottom = 2
	style_focus.corner_radius_top_left     = 6
	style_focus.corner_radius_top_right    = 6
	style_focus.corner_radius_bottom_left  = 6
	style_focus.corner_radius_bottom_right = 6
	btn.add_theme_stylebox_override("focus", style_focus)
	return btn


func _set_btn_style(btn: Button, bg_color: Color) -> void:
	var style_normal := StyleBoxFlat.new()
	style_normal.bg_color = bg_color
	style_normal.corner_radius_top_left     = 5
	style_normal.corner_radius_top_right    = 5
	style_normal.corner_radius_bottom_left  = 5
	style_normal.corner_radius_bottom_right = 5
	style_normal.border_width_left          = 1
	style_normal.border_width_right         = 1
	style_normal.border_width_top           = 1
	style_normal.border_width_bottom        = 1
	style_normal.border_color = Color(
		minf(bg_color.r + 0.12, 1.0),
		minf(bg_color.g + 0.12, 1.0),
		minf(bg_color.b + 0.12, 1.0), 1.0)
	btn.add_theme_stylebox_override("normal", style_normal)

	var style_hover := style_normal.duplicate() as StyleBoxFlat
	style_hover.bg_color = Color(
		minf(bg_color.r + 0.08, 1.0),
		minf(bg_color.g + 0.08, 1.0),
		minf(bg_color.b + 0.08, 1.0), bg_color.a)
	btn.add_theme_stylebox_override("hover", style_hover)

	var style_disabled := style_normal.duplicate() as StyleBoxFlat
	style_disabled.bg_color = Color(bg_color.r, bg_color.g, bg_color.b, 0.50)
	btn.add_theme_stylebox_override("disabled", style_disabled)
