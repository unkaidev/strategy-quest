## SceneTransition — Autoload singleton for smooth fade transitions.
## SETUP: Register in Project → Project Settings → Autoload as "SceneTransition".
## Usage:  SceneTransition.go_to("res://src/ui/game/GameMap.tscn")
extends Node

const FADE_DURATION: float = 0.25

var _overlay: ColorRect = null

func _ready() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 128  # render above all game content
	add_child(layer)

	_overlay = ColorRect.new()
	_overlay.color = Color(0.0, 0.0, 0.0, 0.0)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_overlay)


## Fade to black → change scene → fade back in.
## Awaitable: `await SceneTransition.go_to(path)` blocks until fully faded in.
func go_to(scene_path: String) -> void:
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP

	var fade_out := create_tween()
	fade_out.tween_property(_overlay, "color", Color(0.0, 0.0, 0.0, 1.0), FADE_DURATION)
	await fade_out.finished

	get_tree().change_scene_to_file(scene_path)
	# Wait two frames so the new scene fully initialises before fading back in.
	await get_tree().process_frame
	await get_tree().process_frame

	var fade_in := create_tween()
	fade_in.tween_property(_overlay, "color", Color(0.0, 0.0, 0.0, 0.0), FADE_DURATION)
	await fade_in.finished
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
