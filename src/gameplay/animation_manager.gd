## AnimationManager — priority queue for visual feedback animations.
## Priority 1/2 (Combat/Capture) are blocking — others queue behind them.
## Priority 3 (UI Feedback) is non-blocking — runs in parallel immediately.
## on_match_end() → cancel_all() must be called to clear mid-animation state.
## See: design/gdd/animation-feedback.md
extends Node

# ---------------------------------------------------------------------------
# Enums & Constants
# ---------------------------------------------------------------------------

enum Priority {
	COMBAT   = 1,  # Screen shake + combat flash — blocking
	CAPTURE  = 2,  # Castle badge color change + flag raise — blocking
	UI       = 3,  # Quiz bounce/flash, gold pop-up — non-blocking
}

## GDD §4: durations in seconds.
const CASTLE_CAPTURE_DURATION := 1.2
const COMBAT_FLASH_DURATION    := 0.6
const QUIZ_CORRECT_DURATION    := 0.3
const QUIZ_WRONG_DURATION      := 0.5
const GOLD_POPUP_DURATION      := 0.8

# ---------------------------------------------------------------------------
# Signals
# ---------------------------------------------------------------------------

signal queue_empty()

# ---------------------------------------------------------------------------
# State
# ---------------------------------------------------------------------------

## Sorted descending by priority (lower int = higher priority).
## Each entry: { "priority": int, "callable": Callable, "duration": float }
var _queue: Array[Dictionary] = []
var _is_blocking_active: bool = false

## Keep tween refs for cancel_all().
var _active_tweens: Array[Tween] = []

# ---------------------------------------------------------------------------
# Public API — enqueue
# ---------------------------------------------------------------------------

## Enqueue a blocking animation (Priority.COMBAT or CAPTURE).
## callable: called immediately when this event reaches the front of the queue.
## duration_sec: how long to block before processing the next item.
## Usage: AnimationManager.enqueue_blocking(AnimationManager.Priority.CAPTURE, my_func, 1.2)
func enqueue_blocking(priority: Priority, callable: Callable, duration_sec: float) -> void:
	_queue.append({ "priority": int(priority), "callable": callable, "duration": duration_sec })
	_queue.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return (a["priority"] as int) < (b["priority"] as int)
	)
	_try_process_queue()


## Fire a non-blocking animation immediately (Priority.UI).
## callable is called right away; does NOT enter the queue.
## Usage: AnimationManager.play_immediate(my_ui_func)
func play_immediate(callable: Callable) -> void:
	callable.call()

# ---------------------------------------------------------------------------
# Built-in animation helpers — call these from scene scripts
# ---------------------------------------------------------------------------

## Castle badge flash: modulate badge_node from current color to new_color in 0.3s,
## hold 0.6s, then keep new_color. Enqueued as Priority.CAPTURE (blocking).
## Usage: AnimationManager.play_castle_capture(badge_node, SettingsManager.get_team_color(team_id))
func play_castle_capture(badge_node: CanvasItem, new_color: Color) -> void:
	enqueue_blocking(Priority.CAPTURE, func() -> void:
		var tween := create_tween()
		_active_tweens.append(tween)
		tween.tween_property(badge_node, "modulate", Color.WHITE, 0.1)
		tween.tween_property(badge_node, "modulate", new_color, 0.2)
		tween.finished.connect(func() -> void: _active_tweens.erase(tween))
	, CASTLE_CAPTURE_DURATION)


## Screen shake: offset viewport or a shake_node by ±4px three times in 0.3s.
## Enqueued as Priority.COMBAT (blocking).
## Usage: AnimationManager.play_combat_flash(game_root_node)
func play_combat_flash(shake_node: Node2D) -> void:
	enqueue_blocking(Priority.COMBAT, func() -> void:
		var origin: Vector2 = shake_node.position
		var tween := create_tween()
		_active_tweens.append(tween)
		tween.tween_property(shake_node, "position", origin + Vector2(4, 0), 0.05)
		tween.tween_property(shake_node, "position", origin + Vector2(-4, 0), 0.05)
		tween.tween_property(shake_node, "position", origin + Vector2(4, 0), 0.05)
		tween.tween_property(shake_node, "position", origin, 0.05)
		tween.finished.connect(func() -> void: _active_tweens.erase(tween))
	, COMBAT_FLASH_DURATION)


## Quiz correct: scale resource_label 1.0→1.3→1.0 + green flash. Non-blocking.
## Usage: AnimationManager.play_quiz_correct(resource_label_node)
func play_quiz_correct(resource_label: Control) -> void:
	play_immediate(func() -> void:
		var orig_color := resource_label.modulate
		var tween := create_tween()
		_active_tweens.append(tween)
		tween.set_parallel(true)
		tween.tween_property(resource_label, "scale", Vector2(1.3, 1.3), 0.15)
		tween.tween_property(resource_label, "modulate", Color.GREEN, 0.1)
		tween.chain().set_parallel(true)
		tween.tween_property(resource_label, "scale", Vector2(1.0, 1.0), 0.15)
		tween.tween_property(resource_label, "modulate", orig_color, 0.15)
		tween.finished.connect(func() -> void: _active_tweens.erase(tween))
	)


## Quiz wrong: shake quiz_panel horizontally 3× + red tint for 0.5s. Non-blocking.
## Usage: AnimationManager.play_quiz_wrong(quiz_panel_node)
func play_quiz_wrong(quiz_panel: Control) -> void:
	play_immediate(func() -> void:
		var orig_pos := quiz_panel.position
		var orig_color := quiz_panel.modulate
		var tween := create_tween()
		_active_tweens.append(tween)
		tween.tween_property(quiz_panel, "position", orig_pos + Vector2(6, 0), 0.07)
		tween.tween_property(quiz_panel, "position", orig_pos + Vector2(-6, 0), 0.07)
		tween.tween_property(quiz_panel, "position", orig_pos + Vector2(4, 0), 0.06)
		tween.tween_property(quiz_panel, "position", orig_pos, 0.06)
		tween.parallel().tween_property(quiz_panel, "modulate", Color(1.0, 0.4, 0.4, 1.0), 0.1)
		tween.tween_property(quiz_panel, "modulate", orig_color, 0.4)
		tween.finished.connect(func() -> void: _active_tweens.erase(tween))
	)


## Gold tick popup: create a "+Ng" label that floats up and fades over 0.8s. Non-blocking.
## popup_anchor: the Control whose global position is used as origin.
## Usage: AnimationManager.play_gold_popup(gold_label_node, 5)
func play_gold_popup(popup_anchor: Control, amount: int) -> void:
	play_immediate(func() -> void:
		var lbl := Label.new()
		lbl.text = "+%dG" % amount
		lbl.add_theme_font_size_override("font_size", 18)
		lbl.modulate = Color.YELLOW
		lbl.position = popup_anchor.global_position + Vector2(0, -8)
		var scene_root: Node = get_tree().current_scene
		if scene_root == null:
			return
		scene_root.add_child(lbl)

		var tween := create_tween()
		_active_tweens.append(tween)
		tween.set_parallel(true)
		tween.tween_property(lbl, "position:y", lbl.position.y - 40.0, GOLD_POPUP_DURATION)
		tween.tween_property(lbl, "modulate:a", 0.0, GOLD_POPUP_DURATION)
		tween.finished.connect(func() -> void:
			_active_tweens.erase(tween)
			lbl.queue_free()
		)
	)


## Cancel all queued and active animations (call on match end).
## Usage: AnimationManager.cancel_all()
func cancel_all() -> void:
	_queue.clear()
	_is_blocking_active = false
	for tween: Tween in _active_tweens:
		if is_instance_valid(tween):
			tween.kill()
	_active_tweens.clear()

# ---------------------------------------------------------------------------
# Queue processing
# ---------------------------------------------------------------------------

func _try_process_queue() -> void:
	if _is_blocking_active or _queue.is_empty():
		return
	var entry: Dictionary = _queue.pop_front() as Dictionary
	_is_blocking_active = true
	(entry["callable"] as Callable).call()
	var timer := get_tree().create_timer(entry["duration"] as float)
	timer.timeout.connect(_on_blocking_done)


func _on_blocking_done() -> void:
	_is_blocking_active = false
	if _queue.is_empty():
		queue_empty.emit()
	else:
		_try_process_queue()
