## PathCostTooltip — hover tooltip hiển thị chi phí năng lượng di chuyển.
## Gắn vào GameMap root, follow chuột qua _reposition().
## Hiển thị cost + trạng thái đủ/không đủ năng lượng, hoặc "Không có đường đi".
## See: design/gdd/ui-hud-system.md
class_name PathCostTooltip
extends Control

# ---------------------------------------------------------------------------
# Constants
# ---------------------------------------------------------------------------

const _TEXTS := {
	"VI": {
		"cost_fmt":   "Chi phí: %d EP",
		"enough":     "Đủ năng lượng",
		"not_enough": "Không đủ năng lượng",
		"no_path":    "Không có đường đi",
	},
	"EN": {
		"cost_fmt":   "Cost: %d EP",
		"enough":     "Enough energy",
		"not_enough": "Not enough energy",
		"no_path":    "No path available",
	},
}

## Padding between tooltip panel edges and labels (px).
const _PADDING: float     = 6.0
## Horizontal offset from cursor so tooltip doesn't obscure the tile (px).
const _CURSOR_OFFSET_X: float = 16.0
## Vertical offset from cursor (px).
const _CURSOR_OFFSET_Y: float = -8.0

# ---------------------------------------------------------------------------
# Child nodes (built procedurally)
# ---------------------------------------------------------------------------

var _panel: PanelContainer = null
var _cost_lbl: Label       = null
var _status_lbl: Label     = null

# ---------------------------------------------------------------------------
# Lifecycle
# ---------------------------------------------------------------------------

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index      = 100
	visible      = false
	_build_panel()


func _build_panel() -> void:
	# Shadow panel (z_index = -1) — matches player_avatar_hud.gd shadow pattern.
	var shadow := Panel.new()
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shadow.z_index = -1
	var shadow_style := StyleBoxFlat.new()
	shadow_style.bg_color                  = Color(0.0, 0.0, 0.0, 0.40)
	shadow_style.corner_radius_top_left    = 6
	shadow_style.corner_radius_top_right   = 6
	shadow_style.corner_radius_bottom_left = 6
	shadow_style.corner_radius_bottom_right = 6
	shadow.add_theme_stylebox_override("panel", shadow_style)
	add_child(shadow)

	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var style := StyleBoxFlat.new()
	style.bg_color              = Color(0.08, 0.08, 0.10, 0.88)
	style.border_color          = Color(0.40, 0.38, 0.45, 0.80)
	style.border_width_left     = 1
	style.border_width_right    = 1
	style.border_width_top      = 1
	style.border_width_bottom   = 1
	style.corner_radius_top_left     = 6
	style.corner_radius_top_right    = 6
	style.corner_radius_bottom_left  = 6
	style.corner_radius_bottom_right = 6
	style.content_margin_left   = _PADDING
	style.content_margin_right  = _PADDING
	style.content_margin_top    = _PADDING - 2.0
	style.content_margin_bottom = _PADDING - 2.0
	_panel.add_theme_stylebox_override("panel", style)

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 1)
	_panel.add_child(vbox)

	_cost_lbl = Label.new()
	_cost_lbl.mouse_filter              = Control.MOUSE_FILTER_IGNORE
	_cost_lbl.horizontal_alignment      = HORIZONTAL_ALIGNMENT_CENTER
	_cost_lbl.add_theme_font_size_override(
		"font_size", SettingsManager.get_font_size(11)
	)
	_cost_lbl.add_theme_color_override("font_color", Color(0.95, 0.92, 0.85, 1.0))
	vbox.add_child(_cost_lbl)

	_status_lbl = Label.new()
	_status_lbl.mouse_filter         = Control.MOUSE_FILTER_IGNORE
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_lbl.add_theme_font_size_override(
		"font_size", SettingsManager.get_font_size(9)
	)
	vbox.add_child(_status_lbl)

	add_child(_panel)

	# Re-apply font sizes when text preset changes.
	SettingsManager.text_preset_changed.connect(_on_text_preset_changed)


func _exit_tree() -> void:
	if SettingsManager.text_preset_changed.is_connected(_on_text_preset_changed):
		SettingsManager.text_preset_changed.disconnect(_on_text_preset_changed)

# ---------------------------------------------------------------------------
# Public API
# ---------------------------------------------------------------------------

## Show tooltip with a numeric energy cost and affordability status.
func show_cost(cost: int, can_afford: bool) -> void:
	var lang := SettingsManager.current_language
	var t: Dictionary = _TEXTS.get(lang, _TEXTS["VI"]) as Dictionary
	_cost_lbl.text = t["cost_fmt"] % cost
	if can_afford:
		_status_lbl.text = t["enough"] as String
		_status_lbl.add_theme_color_override("font_color", Color(0.40, 0.85, 0.50, 0.95))
	else:
		_status_lbl.text = t["not_enough"] as String
		_status_lbl.add_theme_color_override("font_color", Color(0.90, 0.35, 0.30, 0.95))
	visible = true
	_reposition()


## Show tooltip indicating no path exists to the hovered location.
func show_no_path() -> void:
	var lang := SettingsManager.current_language
	var t: Dictionary = _TEXTS.get(lang, _TEXTS["VI"]) as Dictionary
	_cost_lbl.text   = t["no_path"] as String
	_status_lbl.text = ""
	_status_lbl.add_theme_color_override("font_color", Color(0.75, 0.73, 0.78, 0.95))
	visible = true
	_reposition()


## Hide the tooltip (called on hover_cleared).
func hide_tooltip() -> void:
	visible = false

# ---------------------------------------------------------------------------
# Internal
# ---------------------------------------------------------------------------

## Reposition panel relative to current mouse position, clamped to viewport.
func _reposition() -> void:
	if _panel == null:
		return
	var mouse: Vector2 = get_global_mouse_position()
	var tip_size: Vector2 = _panel.get_combined_minimum_size()
	var vp_size: Vector2  = get_viewport_rect().size

	var pos := Vector2(
		mouse.x + _CURSOR_OFFSET_X,
		mouse.y + _CURSOR_OFFSET_Y - tip_size.y
	)
	# Clamp so the tooltip doesn't overflow the viewport edges.
	pos.x = clampf(pos.x, 0.0, vp_size.x - tip_size.x)
	pos.y = clampf(pos.y, 0.0, vp_size.y - tip_size.y)
	_panel.position = pos


## Called every frame while visible to keep tooltip following the cursor.
func _process(_delta: float) -> void:
	if visible:
		_reposition()


func _on_text_preset_changed(_preset: String) -> void:
	if _cost_lbl != null:
		_cost_lbl.add_theme_font_size_override(
			"font_size", SettingsManager.get_font_size(11)
		)
	if _status_lbl != null:
		_status_lbl.add_theme_font_size_override(
			"font_size", SettingsManager.get_font_size(9)
		)
