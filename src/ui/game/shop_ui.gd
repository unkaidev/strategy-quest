## ShopUI — Team shop for purchasing weapons.
## Defense tab is browse-only; purchase defenses via CastleEquipmentUI from map.
## Caller opens with open(), listens to purchase_requested signal.
## Build layout programmatically — no .tscn dependency.
## See: design/gdd/weapon-defense.md
class_name ShopUI
extends Control

# ---------------------------------------------------------------------------
# Constants — Tuning Knobs
# ---------------------------------------------------------------------------

const MODAL_WIDTH:  float = 860.0
const MODAL_HEIGHT: float = 600.0

const ANIM_OPEN_DURATION:  float = 0.20
const ANIM_CLOSE_DURATION: float = 0.14

const _BASE_FONT: Dictionary = {
	"header_title": 16,
	"header_res":   12,
	"tab":          13,
	"card_name":    13,
	"card_stat":    11,
	"card_cost":    11,
	"buy_btn":      12,
	"initiator":    11,
	"browse_hint":  11,
}

const COLOR_BACKDROP:       Color = Color(0.0,  0.0,  0.0,  0.65)
const COLOR_MODAL_BG:       Color = Color(0.07, 0.06, 0.10, 0.97)
const COLOR_MODAL_BORDER:   Color = Color(0.32, 0.28, 0.45, 0.80)
const COLOR_SECTION_BG:     Color = Color(0.10, 0.08, 0.15, 0.92)
const COLOR_TAB_ACTIVE:     Color = Color(0.22, 0.18, 0.35, 1.00)
const COLOR_TAB_INACTIVE:   Color = Color(0.11, 0.09, 0.17, 0.80)
const COLOR_CARD_BG:        Color = Color(0.12, 0.10, 0.18, 0.95)
const COLOR_CARD_BORDER:    Color = Color(0.28, 0.25, 0.40, 0.70)
const COLOR_BTN_BUY:        Color = Color(0.15, 0.40, 0.20, 0.92)
const COLOR_BTN_DISABLED:   Color = Color(0.18, 0.18, 0.22, 0.70)
const COLOR_OWNED_BADGE:    Color = Color(0.20, 0.50, 0.28, 0.90)
const COLOR_GOLD:           Color = Color(0.95, 0.85, 0.30, 1.0)
const COLOR_WOOD:           Color = Color(0.60, 0.85, 0.45, 1.0)
const COLOR_STONE:          Color = Color(0.75, 0.75, 0.80, 1.0)
const COLOR_IRON:           Color = Color(0.50, 0.70, 0.95, 1.0)
const COLOR_HEADER_TEXT:    Color = Color(0.95, 0.95, 1.00, 1.0)
const COLOR_DIM:            Color = Color(0.60, 0.58, 0.68, 0.90)
const COLOR_BROWSE_HINT:    Color = Color(0.70, 0.65, 0.50, 0.90)
const COLOR_WARN:           Color = Color(0.95, 0.65, 0.20, 1.0)
const COLOR_DEF_STAT:       Color = Color(0.50, 0.80, 0.95, 1.0)

const _TEXTS: Dictionary = {
	"VI": {
		"title":            "CỬA HÀNG ĐỘI",
		"tab_weapon":       "VŨ KHÍ",
		"tab_defense":      "PHÒNG THỦ",
		"wood_fmt":         "Gỗ: %d",
		"stone_fmt":        "Đá: %d",
		"iron_fmt":         "Sắt: %d",
		"atk_fmt":          "ATK %d",
		"def_fmt":          "DEF %d",
		"cost_wood":        "Gỗ %d",
		"cost_stone":       "Đá %d",
		"cost_iron":        "Sắt %d",
		"btn_buy":          "MUA",
		"btn_owned":        "ĐÃ CÓ",
		"btn_destroyed":    "ĐÃ MẤT",
		"initiator_fmt":    "Người mua: %s",
		"initiator_none":   "Người mua: —",
		"browse_hint":      "Mua phòng thủ tại lâu đài trên bản đồ",
		"close_hint":       "[ESC / B] Đóng",
		"idle_needed":      "Cần rảnh để mua",
	},
	"EN": {
		"title":            "TEAM SHOP",
		"tab_weapon":       "WEAPONS",
		"tab_defense":      "DEFENSE",
		"wood_fmt":         "Wood: %d",
		"stone_fmt":        "Stone: %d",
		"iron_fmt":         "Iron: %d",
		"atk_fmt":          "ATK %d",
		"def_fmt":          "DEF %d",
		"cost_wood":        "Wood %d",
		"cost_stone":       "Stone %d",
		"cost_iron":        "Iron %d",
		"btn_buy":          "BUY",
		"btn_owned":        "OWNED",
		"btn_destroyed":    "LOST",
		"initiator_fmt":    "Buyer: %s",
		"initiator_none":   "Buyer: —",
		"browse_hint":      "Purchase defense at a castle on the map",
		"close_hint":       "[ESC / B] Close",
		"idle_needed":      "Must be idle to buy",
	},
}

# ---------------------------------------------------------------------------
# Inner class — Procedural icon painter (placeholder until real assets land)
# ---------------------------------------------------------------------------

## Draws recognizable item icons via Godot draw calls.
## Replace with TextureRect + ImageTexture once pixel art assets are ready.
class _ItemIconPainter extends Control:
	var item_key: int   = 0
	var is_weapon: bool = true

	func _draw() -> void:
		var s: float = min(size.x, size.y) / 64.0
		if is_weapon:
			match item_key:
				WeaponDefense.WeaponType.BALLISTA: _draw_ballista(s)
				WeaponDefense.WeaponType.CATAPULT: _draw_catapult(s)
				WeaponDefense.WeaponType.CANNON:   _draw_cannon(s)
		else:
			match item_key:
				WeaponDefense.DefenseType.FENCE:       _draw_fence(s)
				WeaponDefense.DefenseType.WOOD_WALL:   _draw_wood_wall(s)
				WeaponDefense.DefenseType.STONE_WALL:  _draw_stone_wall(s)
				WeaponDefense.DefenseType.LEGEND_WALL: _draw_legend_wall(s)

	func _r(x: float, y: float, w: float, h: float, s: float) -> Rect2:
		return Rect2(x * s, y * s, w * s, h * s)

	func _draw_ballista(s: float) -> void:
		var wood  := Color(0.55, 0.37, 0.10)
		var hi    := Color(0.77, 0.60, 0.28)
		var dark  := Color(0.28, 0.16, 0.04)
		var str_c := Color(0.84, 0.70, 0.45)
		draw_rect(_r( 6, 28, 52,  8, s), wood)
		draw_rect(_r( 6, 28, 52,  2, s), hi)
		draw_rect(_r( 4,  8,  6, 24, s), hi)
		draw_rect(_r( 4, 28, 12,  6, s), hi)
		draw_rect(_r(54,  8,  6, 24, s), hi)
		draw_rect(_r(48, 28, 12,  6, s), hi)
		draw_rect(_r(26, 24, 12, 16, s), dark)
		draw_line(Vector2(32*s, 8*s), Vector2(32*s, 56*s), str_c, maxf(1.5, 2.0*s))

	func _draw_catapult(s: float) -> void:
		var wood  := Color(0.42, 0.24, 0.12)
		var hi    := Color(0.65, 0.42, 0.22)
		var wheel := Color(0.32, 0.18, 0.06)
		var dark  := Color(0.20, 0.10, 0.03)
		draw_rect(_r(8, 44, 48, 8, s), wood)
		draw_circle(Vector2(16*s, 50*s), 8*s, wheel)
		draw_circle(Vector2(16*s, 50*s), 3*s, dark)
		draw_circle(Vector2(48*s, 50*s), 8*s, wheel)
		draw_circle(Vector2(48*s, 50*s), 3*s, dark)
		draw_line(Vector2(28*s, 44*s), Vector2(50*s, 10*s), dark, maxf(3.0, 7.0*s))
		draw_line(Vector2(28*s, 44*s), Vector2(50*s, 10*s), hi,   maxf(1.0, 3.0*s))
		draw_rect(_r(44,  4, 14, 12, s), dark)
		draw_rect(_r(46,  6, 10,  8, s), wood)
		draw_rect(_r(26, 34,  8, 12, s), dark)

	func _draw_cannon(s: float) -> void:
		var metal := Color(0.29, 0.29, 0.42)
		var hi    := Color(0.55, 0.55, 0.70)
		var wheel := Color(0.35, 0.22, 0.10)
		var dark  := Color(0.14, 0.14, 0.22)
		draw_rect(_r(10, 22, 44, 20, s), metal)
		draw_rect(_r(10, 22, 44,  4, s), hi)
		draw_rect(_r(10, 22,  4, 20, s), dark)
		draw_rect(_r(50, 18,  8, 28, s), metal)
		draw_circle(Vector2(54*s, 32*s), 6*s, hi)
		draw_circle(Vector2(16*s, 48*s), 12*s, wheel)
		draw_circle(Vector2(16*s, 48*s),  5*s, dark)
		draw_circle(Vector2(48*s, 48*s), 12*s, wheel)
		draw_circle(Vector2(48*s, 48*s),  5*s, dark)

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
# Inner class — Item card
# ---------------------------------------------------------------------------

class _ItemCard:
	enum CardState { NORMAL, OWNED, DESTROYED, INSUFFICIENT, BROWSE_ONLY }

	var root_panel: PanelContainer = null
	var icon_rect:  Control        = null
	var name_lbl:   Label          = null
	var stat_lbl:   Label          = null
	var cost_hbox:  HBoxContainer  = null
	var buy_btn:    Button         = null
	## Int key: WeaponType or DefenseType
	var item_key:   int            = 0
	var is_weapon:  bool           = true
	var state:      CardState      = CardState.NORMAL

# ---------------------------------------------------------------------------
# Signals
# ---------------------------------------------------------------------------

## Emitted when initiator presses BUY on a weapon card.
## Caller (GameMap) forwards to WeaponDefenseSystem.request_purchase().
signal purchase_requested(item_key: int, is_weapon: bool)

# ---------------------------------------------------------------------------
# State Machine
# ---------------------------------------------------------------------------

enum _State { CLOSED, OPEN, CLOSING }
var _state: _State = _State.CLOSED

# ---------------------------------------------------------------------------
# Node references
# ---------------------------------------------------------------------------

var _backdrop:         ColorRect       = null
var _modal_panel:      Panel           = null
var _header_title_lbl: Label           = null
var _res_wood_lbl:     Label           = null
var _res_stone_lbl:    Label           = null
var _res_iron_lbl:     Label           = null
var _tab_weapon_btn:   Button          = null
var _tab_defense_btn:  Button          = null
var _weapon_grid:      GridContainer   = null
var _defense_grid:     GridContainer   = null
var _weapon_scroll:    ScrollContainer = null
var _defense_scroll:   ScrollContainer = null
var _initiator_lbl:    Label           = null
var _browse_hint_lbl:  Label           = null

# ---------------------------------------------------------------------------
# Internal state
# ---------------------------------------------------------------------------

var _my_team_id:       GameState.TeamID = GameState.TeamID.NONE
var _initiator_id:     String           = ""
var _active_tab:       int              = 0   # 0 = weapon, 1 = defense
var _weapon_cards:     Array            = []  # Array[_ItemCard]
var _defense_cards:    Array            = []  # Array[_ItemCard]
var _focus_before_open: Control         = null
var _anim_tween:       Tween            = null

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


## Block ui_cancel (ESC / gamepad B) and arrow/tab navigation when open.
func _input(event: InputEvent) -> void:
	if _state != _State.OPEN:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
		return
	# Tab switching: LB/RB (ui_focus_prev / ui_focus_next) or Q/W keys
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo:
			if ke.keycode == KEY_Q:
				get_viewport().set_input_as_handled()
				_switch_tab(0)
			elif ke.keycode == KEY_W:
				get_viewport().set_input_as_handled()
				_switch_tab(1)
	if event.is_action_pressed("ui_focus_prev"):
		get_viewport().set_input_as_handled()
		_switch_tab(0)
	elif event.is_action_pressed("ui_focus_next"):
		get_viewport().set_input_as_handled()
		_switch_tab(1)

# ---------------------------------------------------------------------------
# Public API
# ---------------------------------------------------------------------------

## Open shop for the local player's team.
## team_id: caller provides the player's current team.
## initiator_id: session_id of the highest contributor (may be "" if none yet).
func open(team_id: GameState.TeamID, initiator_id: String) -> void:
	if _state == _State.OPEN or _state == _State.CLOSING:
		return
	_my_team_id   = team_id
	_initiator_id = initiator_id
	_focus_before_open = get_viewport().gui_get_focus_owner()

	_refresh_header()
	_refresh_cards()
	_refresh_initiator()
	_switch_tab(0)

	visible = true
	move_to_front()
	_state = _State.OPEN
	_open_animation()
	_setup_focus_trap()
	AudioManager.play_sfx("ui_open")
	_connect_signals()


## Close the shop. Safe to call multiple times.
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

	# --- Tab buttons ---
	_build_tab_bar(outer_vbox)

	# --- Item grids (stacked, only one visible at a time) ---
	_build_item_area(outer_vbox)

	# --- Footer: initiator + browse hint ---
	_build_footer(outer_vbox)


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
	hrow.add_theme_constant_override("separation", 12)
	hm.add_child(hrow)

	_header_title_lbl = Label.new()
	_header_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_header_title_lbl.add_theme_font_size_override("font_size", SettingsManager.get_font_size(_BASE_FONT["header_title"]))
	_header_title_lbl.add_theme_color_override("font_color", COLOR_HEADER_TEXT)
	_header_title_lbl.mouse_filter = MOUSE_FILTER_IGNORE
	hrow.add_child(_header_title_lbl)

	# Resources strip
	var res_hbox := HBoxContainer.new()
	res_hbox.add_theme_constant_override("separation", 10)
	res_hbox.alignment = BoxContainer.ALIGNMENT_END
	hrow.add_child(res_hbox)

	_res_wood_lbl = _make_res_label("", COLOR_WOOD)
	res_hbox.add_child(_res_wood_lbl)

	var sep1 := Label.new()
	sep1.text = "|"
	sep1.add_theme_color_override("font_color", COLOR_DIM)
	sep1.add_theme_font_size_override("font_size", SettingsManager.get_font_size(_BASE_FONT["header_res"]))
	sep1.mouse_filter = MOUSE_FILTER_IGNORE
	res_hbox.add_child(sep1)

	_res_stone_lbl = _make_res_label("", COLOR_STONE)
	res_hbox.add_child(_res_stone_lbl)

	var sep2 := Label.new()
	sep2.text = "|"
	sep2.add_theme_color_override("font_color", COLOR_DIM)
	sep2.add_theme_font_size_override("font_size", SettingsManager.get_font_size(_BASE_FONT["header_res"]))
	sep2.mouse_filter = MOUSE_FILTER_IGNORE
	res_hbox.add_child(sep2)

	_res_iron_lbl = _make_res_label("", COLOR_IRON)
	res_hbox.add_child(_res_iron_lbl)


func _build_tab_bar(parent: VBoxContainer) -> void:
	var tab_hbox := HBoxContainer.new()
	tab_hbox.add_theme_constant_override("separation", 4)
	parent.add_child(tab_hbox)

	_tab_weapon_btn  = _make_tab_button(_t("tab_weapon"))
	_tab_defense_btn = _make_tab_button(_t("tab_defense"))
	tab_hbox.add_child(_tab_weapon_btn)
	tab_hbox.add_child(_tab_defense_btn)

	_tab_weapon_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		_switch_tab(0))
	_tab_defense_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		_switch_tab(1))


func _build_item_area(parent: VBoxContainer) -> void:
	# Weapon scroll + grid
	_weapon_scroll = ScrollContainer.new()
	_weapon_scroll.size_flags_vertical   = Control.SIZE_EXPAND_FILL
	_weapon_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_weapon_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(_weapon_scroll)

	_weapon_grid = GridContainer.new()
	_weapon_grid.columns = 3
	_weapon_grid.add_theme_constant_override("h_separation", 12)
	_weapon_grid.add_theme_constant_override("v_separation", 12)
	_weapon_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_weapon_scroll.add_child(_weapon_grid)

	# Defense scroll + grid
	_defense_scroll = ScrollContainer.new()
	_defense_scroll.size_flags_vertical   = Control.SIZE_EXPAND_FILL
	_defense_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_defense_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(_defense_scroll)

	_defense_grid = GridContainer.new()
	_defense_grid.columns = 4
	_defense_grid.add_theme_constant_override("h_separation", 12)
	_defense_grid.add_theme_constant_override("v_separation", 12)
	_defense_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_defense_scroll.add_child(_defense_grid)

	# Build weapon cards
	for wt: WeaponDefense.WeaponType in [
		WeaponDefense.WeaponType.BALLISTA,
		WeaponDefense.WeaponType.CATAPULT,
		WeaponDefense.WeaponType.CANNON,
	]:
		var card := _build_item_card(int(wt), true)
		_weapon_grid.add_child(card.root_panel)
		_weapon_cards.append(card)

	# Build defense cards (browse-only — no buy button)
	for dt: WeaponDefense.DefenseType in [
		WeaponDefense.DefenseType.FENCE,
		WeaponDefense.DefenseType.WOOD_WALL,
		WeaponDefense.DefenseType.STONE_WALL,
		WeaponDefense.DefenseType.LEGEND_WALL,
	]:
		var card := _build_item_card(int(dt), false)
		_defense_grid.add_child(card.root_panel)
		_defense_cards.append(card)


func _build_footer(parent: VBoxContainer) -> void:
	var footer_bg := Panel.new()
	footer_bg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var footer_style := StyleBoxFlat.new()
	footer_style.bg_color                   = COLOR_SECTION_BG
	footer_style.corner_radius_top_left     = 6
	footer_style.corner_radius_top_right    = 6
	footer_style.corner_radius_bottom_left  = 6
	footer_style.corner_radius_bottom_right = 6
	footer_bg.add_theme_stylebox_override("panel", footer_style)
	parent.add_child(footer_bg)

	var fm := MarginContainer.new()
	fm.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fm.add_theme_constant_override("margin_left",   10)
	fm.add_theme_constant_override("margin_right",  10)
	fm.add_theme_constant_override("margin_top",     6)
	fm.add_theme_constant_override("margin_bottom",  6)
	footer_bg.add_child(fm)

	var footer_hbox := HBoxContainer.new()
	footer_hbox.add_theme_constant_override("separation", 14)
	fm.add_child(footer_hbox)

	_initiator_lbl = Label.new()
	_initiator_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_initiator_lbl.add_theme_font_size_override("font_size", SettingsManager.get_font_size(_BASE_FONT["initiator"]))
	_initiator_lbl.add_theme_color_override("font_color", COLOR_DIM)
	_initiator_lbl.mouse_filter = MOUSE_FILTER_IGNORE
	footer_hbox.add_child(_initiator_lbl)

	_browse_hint_lbl = Label.new()
	_browse_hint_lbl.text = _t("browse_hint")
	_browse_hint_lbl.add_theme_font_size_override("font_size", SettingsManager.get_font_size(_BASE_FONT["browse_hint"]))
	_browse_hint_lbl.add_theme_color_override("font_color", COLOR_BROWSE_HINT)
	_browse_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_browse_hint_lbl.mouse_filter = MOUSE_FILTER_IGNORE
	_browse_hint_lbl.visible = false  # shown only on defense tab
	footer_hbox.add_child(_browse_hint_lbl)


func _build_item_card(item_key: int, is_weapon: bool) -> _ItemCard:
	var card := _ItemCard.new()
	card.item_key  = item_key
	card.is_weapon = is_weapon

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
	card_style.content_margin_left   = 10.0
	card_style.content_margin_right  = 10.0
	card_style.content_margin_top    = 10.0
	card_style.content_margin_bottom = 10.0
	root.add_theme_stylebox_override("panel", card_style)
	card.root_panel = root

	var inner_vbox := VBoxContainer.new()
	inner_vbox.add_theme_constant_override("separation", 6)
	root.add_child(inner_vbox)

	# Icon painter — procedural draw calls, no asset dependency
	var icon_rect := _ItemIconPainter.new()
	icon_rect.item_key  = item_key
	icon_rect.is_weapon = is_weapon
	icon_rect.custom_minimum_size = Vector2(64.0, 64.0)
	icon_rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon_rect.mouse_filter = MOUSE_FILTER_IGNORE
	inner_vbox.add_child(icon_rect)
	card.icon_rect = icon_rect

	# Item name
	var name_lbl := Label.new()
	name_lbl.add_theme_font_size_override("font_size", SettingsManager.get_font_size(_BASE_FONT["card_name"]))
	name_lbl.add_theme_color_override("font_color", COLOR_HEADER_TEXT)
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.clip_text = true
	name_lbl.mouse_filter = MOUSE_FILTER_IGNORE
	inner_vbox.add_child(name_lbl)
	card.name_lbl = name_lbl

	# Stat (ATK / DEF)
	var stat_lbl := Label.new()
	stat_lbl.add_theme_font_size_override("font_size", SettingsManager.get_font_size(_BASE_FONT["card_stat"]))
	stat_lbl.add_theme_color_override("font_color", COLOR_WARN)
	stat_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stat_lbl.mouse_filter = MOUSE_FILTER_IGNORE
	inner_vbox.add_child(stat_lbl)
	card.stat_lbl = stat_lbl

	# Cost row (wood / stone / iron labels)
	var cost_hbox := HBoxContainer.new()
	cost_hbox.add_theme_constant_override("separation", 6)
	cost_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	inner_vbox.add_child(cost_hbox)
	card.cost_hbox = cost_hbox

	# Buy button — only on weapon cards; defense cards get no button
	if is_weapon:
		var buy_btn := _make_buy_button(_t("btn_buy"))
		buy_btn.pressed.connect(_on_buy_pressed.bind(card))
		inner_vbox.add_child(buy_btn)
		card.buy_btn = buy_btn

	return card

# ---------------------------------------------------------------------------
# Refresh logic
# ---------------------------------------------------------------------------

func _refresh_header() -> void:
	var t := _get_texts()
	_header_title_lbl.text = t["title"] as String
	_refresh_resources()


func _refresh_resources() -> void:
	var t := _get_texts()
	var res: Dictionary = ResourceManager.get_resources(_my_team_id)
	_res_wood_lbl.text  = t["wood_fmt"]  % (res["wood"]  as int)
	_res_stone_lbl.text = t["stone_fmt"] % (res["stone"] as int)
	_res_iron_lbl.text  = t["iron_fmt"]  % (res["iron"]  as int)


func _refresh_cards() -> void:
	var lang := SettingsManager.current_language
	var t    := _get_texts()
	var res: Dictionary = ResourceManager.get_resources(_my_team_id)

	for card: _ItemCard in _weapon_cards:
		var wt: WeaponDefense.WeaponType = card.item_key as WeaponDefense.WeaponType
		var wdata: Dictionary = WeaponDefense.WEAPON_DATA.get(wt, {}) as Dictionary

		# Name
		if lang == "VI":
			card.name_lbl.text = wdata.get("name_vi", "?") as String
		else:
			card.name_lbl.text = wdata.get("name_en", "?") as String

		# Stat
		card.stat_lbl.text = t["atk_fmt"] % (wdata.get("atk", 0) as int)

		# Cost labels
		_rebuild_cost_row(card.cost_hbox, wdata, t)

		# Determine card state
		var wstate: WeaponDefense.ItemState = WeaponDefenseSystem.get_weapon_state(_my_team_id, wt)
		var can_afford: bool = _can_afford(res, wdata)

		var is_idle: bool = QuizSystem.is_team_idle(_my_team_id)

		if wstate == WeaponDefense.ItemState.IN_INVENTORY \
				or wstate == WeaponDefense.ItemState.ATTACKING:
			card.state = _ItemCard.CardState.OWNED
		elif wstate == WeaponDefense.ItemState.DESTROYED:
			# Destroyed weapon can be repurchased if team is ready
			card.state = _ItemCard.CardState.NORMAL if (can_afford and is_idle) \
					else _ItemCard.CardState.DESTROYED
		else:
			# NONE — never purchased
			card.state = _ItemCard.CardState.NORMAL if (can_afford and is_idle) \
					else _ItemCard.CardState.INSUFFICIENT

		_apply_weapon_card_state(card, t)

	for card: _ItemCard in _defense_cards:
		var dt: WeaponDefense.DefenseType = card.item_key as WeaponDefense.DefenseType
		var ddata: Dictionary = WeaponDefense.DEFENSE_DATA.get(dt, {}) as Dictionary

		if lang == "VI":
			card.name_lbl.text = ddata.get("name_vi", "?") as String
		else:
			card.name_lbl.text = ddata.get("name_en", "?") as String

		card.stat_lbl.text = t["def_fmt"] % (ddata.get("def", 0) as int)
		card.stat_lbl.add_theme_color_override("font_color", COLOR_DEF_STAT)
		card.state = _ItemCard.CardState.BROWSE_ONLY
		_rebuild_cost_row(card.cost_hbox, ddata, t)
		_apply_defense_card_state(card)

	_rewire_focus()


func _rebuild_cost_row(hbox: HBoxContainer, item_data: Dictionary, t: Dictionary) -> void:
	for child: Node in hbox.get_children():
		child.queue_free()

	var wood_cost:  int = item_data.get("wood",  0) as int
	var stone_cost: int = item_data.get("stone", 0) as int
	var iron_cost:  int = item_data.get("iron",  0) as int

	if wood_cost > 0:
		var lbl := _make_cost_label(t["cost_wood"] % wood_cost, COLOR_WOOD)
		hbox.add_child(lbl)
	if stone_cost > 0:
		if hbox.get_child_count() > 0:
			hbox.add_child(_make_sep_label())
		var lbl := _make_cost_label(t["cost_stone"] % stone_cost, COLOR_STONE)
		hbox.add_child(lbl)
	if iron_cost > 0:
		if hbox.get_child_count() > 0:
			hbox.add_child(_make_sep_label())
		var lbl := _make_cost_label(t["cost_iron"] % iron_cost, COLOR_IRON)
		hbox.add_child(lbl)


func _apply_weapon_card_state(card: _ItemCard, t: Dictionary) -> void:
	if card.buy_btn == null:
		return
	match card.state:
		_ItemCard.CardState.OWNED:
			card.buy_btn.text     = t["btn_owned"] as String
			card.buy_btn.disabled = true
			_set_btn_style(card.buy_btn, COLOR_OWNED_BADGE)
			card.root_panel.modulate = Color(0.80, 0.80, 0.80, 0.90)
		_ItemCard.CardState.DESTROYED:
			card.buy_btn.text     = t["btn_destroyed"] as String
			card.buy_btn.disabled = true
			_set_btn_style(card.buy_btn, COLOR_BTN_DISABLED)
			card.root_panel.modulate = Color(0.55, 0.55, 0.55, 0.80)
		_ItemCard.CardState.INSUFFICIENT:
			card.buy_btn.text     = t["btn_buy"] as String
			card.buy_btn.disabled = true
			_set_btn_style(card.buy_btn, COLOR_BTN_DISABLED)
			card.root_panel.modulate = Color(1.0, 1.0, 1.0, 0.75)
		_:
			card.buy_btn.text     = t["btn_buy"] as String
			card.buy_btn.disabled = false
			_set_btn_style(card.buy_btn, COLOR_BTN_BUY)
			card.root_panel.modulate = Color(1.0, 1.0, 1.0, 1.0)


func _apply_defense_card_state(card: _ItemCard) -> void:
	# Defense cards are always browse-only — dim slightly, no button
	card.root_panel.modulate = Color(1.0, 1.0, 1.0, 0.88)


func _refresh_initiator() -> void:
	var t := _get_texts()
	if _initiator_id.is_empty():
		_initiator_lbl.text = t["initiator_none"] as String
		return
	var pdata: Dictionary = GameState.players.get(_initiator_id, {}) as Dictionary
	var display_name: String = pdata.get("display_name", _initiator_id) as String
	_initiator_lbl.text = t["initiator_fmt"] % display_name

# ---------------------------------------------------------------------------
# Tab switching
# ---------------------------------------------------------------------------

func _switch_tab(idx: int) -> void:
	_active_tab = idx
	_weapon_scroll.visible  = (idx == 0)
	_defense_scroll.visible = (idx == 1)
	_browse_hint_lbl.visible = (idx == 1)

	_apply_tab_style(_tab_weapon_btn,  idx == 0)
	_apply_tab_style(_tab_defense_btn, idx == 1)

	# Focus first focusable card button on weapon tab
	if idx == 0:
		for card: _ItemCard in _weapon_cards:
			if card.buy_btn != null and not card.buy_btn.disabled:
				card.buy_btn.grab_focus()
				return
		# All disabled — focus first anyway
		if not _weapon_cards.is_empty():
			var first_card: _ItemCard = _weapon_cards[0] as _ItemCard
			if first_card.buy_btn != null:
				first_card.buy_btn.grab_focus()
	else:
		# Defense tab — focus tab button itself (no buy buttons)
		_tab_defense_btn.grab_focus()


func _apply_tab_style(btn: Button, is_active: bool) -> void:
	var bg := COLOR_TAB_ACTIVE if is_active else COLOR_TAB_INACTIVE
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.corner_radius_top_left     = 6
	style.corner_radius_top_right    = 6
	style.corner_radius_bottom_left  = 0
	style.corner_radius_bottom_right = 0
	style.border_width_top    = 2
	style.border_width_left   = 1
	style.border_width_right  = 1
	style.border_width_bottom = 0
	style.border_color = COLOR_MODAL_BORDER if not is_active else Color(0.60, 0.50, 0.85, 0.90)
	btn.add_theme_stylebox_override("normal", style)
	btn.add_theme_stylebox_override("hover",  style)
	btn.add_theme_stylebox_override("pressed", style)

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
	_modal_panel.scale    = Vector2(0.90, 0.90)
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
		Vector2(0.92, 0.92), ANIM_CLOSE_DURATION) \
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
	_switch_tab(0)
	_rewire_focus()


## Wire focus_next / focus_previous so Tab never escapes the modal.
## Must be called after _switch_tab() or _refresh_cards() changes button state.
func _rewire_focus() -> void:
	var nodes: Array = []
	if _tab_weapon_btn != null:
		nodes.append(_tab_weapon_btn)
	if _tab_defense_btn != null:
		nodes.append(_tab_defense_btn)
	var active_cards: Array = _weapon_cards if _active_tab == 0 else []
	for c: _ItemCard in active_cards:
		if c.buy_btn != null and not c.buy_btn.disabled and c.buy_btn.visible:
			nodes.append(c.buy_btn)
	if nodes.size() < 2:
		return
	for i: int in range(nodes.size()):
		var cur: Control = nodes[i] as Control
		var nxt: Control = nodes[(i + 1) % nodes.size()] as Control
		var prv: Control = nodes[(i - 1 + nodes.size()) % nodes.size()] as Control
		cur.focus_next     = cur.get_path_to(nxt)
		cur.focus_previous = cur.get_path_to(prv)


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
	if not WeaponDefenseSystem.inventory_updated.is_connected(_on_inventory_updated):
		WeaponDefenseSystem.inventory_updated.connect(_on_inventory_updated)
	if not SettingsManager.text_preset_changed.is_connected(_on_text_preset_changed):
		SettingsManager.text_preset_changed.connect(_on_text_preset_changed)
	if not SettingsManager.colorblind_mode_changed.is_connected(_on_colorblind_mode_changed):
		SettingsManager.colorblind_mode_changed.connect(_on_colorblind_mode_changed)


func _disconnect_signals() -> void:
	if ResourceManager.resources_changed.is_connected(_on_resources_changed):
		ResourceManager.resources_changed.disconnect(_on_resources_changed)
	if WeaponDefenseSystem.inventory_updated.is_connected(_on_inventory_updated):
		WeaponDefenseSystem.inventory_updated.disconnect(_on_inventory_updated)
	if SettingsManager.text_preset_changed.is_connected(_on_text_preset_changed):
		SettingsManager.text_preset_changed.disconnect(_on_text_preset_changed)
	if SettingsManager.colorblind_mode_changed.is_connected(_on_colorblind_mode_changed):
		SettingsManager.colorblind_mode_changed.disconnect(_on_colorblind_mode_changed)

# ---------------------------------------------------------------------------
# Signal handlers
# ---------------------------------------------------------------------------

func _on_resources_changed(team_id: GameState.TeamID, _w: int, _s: int, _i: int) -> void:
	if team_id != _my_team_id:
		return
	_refresh_resources()
	_refresh_cards()


func _on_inventory_updated(team_id: GameState.TeamID) -> void:
	if team_id != _my_team_id:
		return
	_refresh_cards()


func _on_text_preset_changed(_preset: String) -> void:
	_apply_font_sizes()


func _on_colorblind_mode_changed(_mode: String) -> void:
	# Color changes not needed here (no team-colored elements in shop cards)
	pass


func _on_buy_pressed(card: _ItemCard) -> void:
	AudioManager.play_sfx("ui_click")
	purchase_requested.emit(card.item_key, card.is_weapon)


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
	for lbl: Label in [_res_wood_lbl, _res_stone_lbl, _res_iron_lbl]:
		if lbl != null:
			lbl.add_theme_font_size_override(
				"font_size", SettingsManager.get_font_size(_BASE_FONT["header_res"]))
	for btn: Button in [_tab_weapon_btn, _tab_defense_btn]:
		if btn != null:
			btn.add_theme_font_size_override(
				"font_size", SettingsManager.get_font_size(_BASE_FONT["tab"]))
	for card: _ItemCard in _weapon_cards + _defense_cards:
		if card.name_lbl != null:
			card.name_lbl.add_theme_font_size_override(
				"font_size", SettingsManager.get_font_size(_BASE_FONT["card_name"]))
		if card.stat_lbl != null:
			card.stat_lbl.add_theme_font_size_override(
				"font_size", SettingsManager.get_font_size(_BASE_FONT["card_stat"]))
		if card.buy_btn != null:
			card.buy_btn.add_theme_font_size_override(
				"font_size", SettingsManager.get_font_size(_BASE_FONT["buy_btn"]))
	if _initiator_lbl != null:
		_initiator_lbl.add_theme_font_size_override(
			"font_size", SettingsManager.get_font_size(_BASE_FONT["initiator"]))
	if _browse_hint_lbl != null:
		_browse_hint_lbl.add_theme_font_size_override(
			"font_size", SettingsManager.get_font_size(_BASE_FONT["browse_hint"]))

# ---------------------------------------------------------------------------
# Widget factories
# ---------------------------------------------------------------------------

func _make_res_label(text: String, color: Color) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_font_size_override("font_size", SettingsManager.get_font_size(_BASE_FONT["header_res"]))
	lbl.mouse_filter = MOUSE_FILTER_IGNORE
	return lbl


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


func _make_tab_button(label_text: String) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.custom_minimum_size = Vector2(120.0, 32.0)
	btn.add_theme_font_size_override("font_size", SettingsManager.get_font_size(_BASE_FONT["tab"]))
	btn.add_theme_color_override("font_color", COLOR_HEADER_TEXT)

	var style_focus := StyleBoxFlat.new()
	style_focus.bg_color = COLOR_TAB_ACTIVE
	style_focus.border_color = Color(1.0, 1.0, 0.60, 1.0)
	style_focus.border_width_left   = 2
	style_focus.border_width_right  = 2
	style_focus.border_width_top    = 2
	style_focus.border_width_bottom = 0
	style_focus.corner_radius_top_left     = 6
	style_focus.corner_radius_top_right    = 6
	style_focus.corner_radius_bottom_left  = 0
	style_focus.corner_radius_bottom_right = 0
	btn.add_theme_stylebox_override("focus", style_focus)
	return btn


func _make_buy_button(label_text: String) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.custom_minimum_size = Vector2(0.0, 28.0)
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
