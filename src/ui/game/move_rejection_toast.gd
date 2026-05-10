## MoveRejectionToast — brief animated toast for movement rejection feedback.
## Fades in, holds, then fades out. Added to GameMap root (not _map_area)
## so it centers across the full viewport regardless of map area size.
## See: design/gdd/ui-hud-system.md
class_name MoveRejectionToast
extends Control

# ---------------------------------------------------------------------------
# Constants — Tuning Knobs
# ---------------------------------------------------------------------------

## Seconds before the toast begins fading out.
const _HOLD_DURATION: float  = 1.8
## Seconds for the fade-in animation.
const _FADE_IN_TIME: float   = 0.15
## Seconds for the fade-out animation.
const _FADE_OUT_TIME: float  = 0.40
## Vertical offset above screen center (px). Negative = above center.
const _CENTER_OFFSET_Y: float = -80.0

# ---------------------------------------------------------------------------
# Child nodes (built procedurally)
# ---------------------------------------------------------------------------

var _panel: PanelContainer  = null
var _label: Label           = null

# ---------------------------------------------------------------------------
# Runtime state
# ---------------------------------------------------------------------------

var _anim_tween: Tween      = null
var _dismiss_timer: SceneTreeTimer = null
var _interrupt_guard: int   = 0

# ---------------------------------------------------------------------------
# Lifecycle
# ---------------------------------------------------------------------------

func _ready() -> void:
	mouse_filter      = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_CENTER)
	z_index           = 200
	visible           = false
	_build_panel()


func _build_panel() -> void:
	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var style := StyleBoxFlat.new()
	style.bg_color              = Color(0.48, 0.07, 0.05, 0.92)
	style.border_color          = Color(0.95, 0.35, 0.28, 0.90)
	style.border_width_left     = 4
	style.border_width_right    = 1
	style.border_width_top      = 1
	style.border_width_bottom   = 1
	style.corner_radius_top_left     = 6
	style.corner_radius_top_right    = 6
	style.corner_radius_bottom_left  = 6
	style.corner_radius_bottom_right = 6
	style.content_margin_left   = 18.0
	style.content_margin_right  = 18.0
	style.content_margin_top    = 8.0
	style.content_margin_bottom = 8.0
	_panel.add_theme_stylebox_override("panel", style)

	_label = Label.new()
	_label.mouse_filter         = Control.MOUSE_FILTER_IGNORE
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override(
		"font_size", SettingsManager.get_font_size(12)
	)
	_label.add_theme_color_override("font_color", Color(0.96, 0.88, 0.82, 1.0))
	_panel.add_child(_label)

	add_child(_panel)

	SettingsManager.text_preset_changed.connect(_on_text_preset_changed)


func _exit_tree() -> void:
	if _anim_tween != null and _anim_tween.is_running():
		_anim_tween.kill()
	_anim_tween   = null
	_dismiss_timer = null
	if SettingsManager.text_preset_changed.is_connected(_on_text_preset_changed):
		SettingsManager.text_preset_changed.disconnect(_on_text_preset_changed)

# ---------------------------------------------------------------------------
# Public API
# ---------------------------------------------------------------------------

## Display a rejection message. Interrupts any in-progress toast.
func show_rejection(message: String) -> void:
	if _label == null:
		return
	_label.text = message
	_interrupt_guard += 1
	var guard := _interrupt_guard

	# Kill any running animation so we can restart cleanly.
	if _anim_tween != null and _anim_tween.is_running():
		_anim_tween.kill()
	_anim_tween = null

	_center_panel()
	modulate.a = 0.0
	visible    = true

	# Respect reduced-motion preference — skip animation, just show/hide.
	if SettingsManager.reduce_motion:
		modulate.a = 1.0
		_schedule_dismiss(_HOLD_DURATION, guard)
		return

	_anim_tween = create_tween()
	_anim_tween.tween_property(self, "modulate:a", 1.0, _FADE_IN_TIME) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_anim_tween.tween_callback(_schedule_dismiss.bind(_HOLD_DURATION, guard))

# ---------------------------------------------------------------------------
# Internal
# ---------------------------------------------------------------------------

func _center_panel() -> void:
	if _panel == null:
		return
	# Wait one frame for _panel to compute its minimum size after text change.
	await get_tree().process_frame
	if not is_inside_tree():
		return
	var vp_size: Vector2  = get_viewport_rect().size
	var tip_size: Vector2 = _panel.get_combined_minimum_size()
	_panel.position = Vector2(
		(vp_size.x - tip_size.x) * 0.5,
		(vp_size.y - tip_size.y) * 0.5 + _CENTER_OFFSET_Y
	)


func _schedule_dismiss(delay: float, guard: int) -> void:
	_dismiss_timer = get_tree().create_timer(delay, false)
	_dismiss_timer.timeout.connect(_begin_fade_out.bind(guard))


func _begin_fade_out(guard: int) -> void:
	if guard != _interrupt_guard:
		return
	_dismiss_timer = null
	if SettingsManager.reduce_motion:
		visible = false
		return
	if _anim_tween != null and _anim_tween.is_running():
		_anim_tween.kill()
	_anim_tween = create_tween()
	_anim_tween.tween_property(self, "modulate:a", 0.0, _FADE_OUT_TIME) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_anim_tween.tween_callback(func() -> void: visible = false)


func _on_text_preset_changed(_preset: String) -> void:
	if _label != null:
		_label.add_theme_font_size_override(
			"font_size", SettingsManager.get_font_size(12)
		)
