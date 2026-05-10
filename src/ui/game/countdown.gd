## Countdown — 10-second pre-match countdown screen.
## Server drives the countdown and syncs to clients every 0.5s (unreliable).
## Clients also count locally between syncs to avoid display stutter on packet loss.
## At 0: server broadcasts rpc_match_started → all peers transition to PLAYING.
## See: design/gdd/match-state-machine.md Rule 2
class_name Countdown
extends Control

# ---------------------------------------------------------------------------
# Constants
# ---------------------------------------------------------------------------

const COUNTDOWN_DURATION: float = 10.0
const SYNC_INTERVAL: float      = 0.5   # How often server syncs remaining time

const _TEXTS := {
	"VI": {
		"preparing": "Chuẩn Bị...",
		"starting":  "Trận đấu sắp bắt đầu!",
		"cancel":    "Hủy Countdown",
	},
	"EN": {
		"preparing": "Get Ready...",
		"starting":  "Match is starting!",
		"cancel":    "Cancel",
	},
}

# ---------------------------------------------------------------------------
# Node references
# ---------------------------------------------------------------------------

@onready var _preparing_label: Label  = $Background/VBox/PreparingLabel
@onready var _countdown_label: Label  = $Background/VBox/CountdownLabel
@onready var _starting_label:  Label  = $Background/VBox/StartingLabel
@onready var _cancel_button:   Button = $Background/VBox/CancelButton

# ---------------------------------------------------------------------------
# State
# ---------------------------------------------------------------------------

var _time_remaining: float   = COUNTDOWN_DURATION
var _sync_accumulator: float = 0.0
var _finished: bool          = false

# ---------------------------------------------------------------------------
# Lifecycle
# ---------------------------------------------------------------------------

func _ready() -> void:
	assert(_preparing_label != null, "Missing: Background/VBox/PreparingLabel")
	assert(_countdown_label != null, "Missing: Background/VBox/CountdownLabel")
	assert(_starting_label  != null, "Missing: Background/VBox/StartingLabel")
	assert(_cancel_button   != null, "Missing: Background/VBox/CancelButton")

	_time_remaining = COUNTDOWN_DURATION
	_finished = false
	_sync_accumulator = 0.0

	# Cancel button — host only
	_cancel_button.visible = GameState.host_mode
	_cancel_button.pressed.connect(_on_cancel_pressed)

	# Connect to NetworkManager signals — MUST be disconnected in _exit_tree
	NetworkManager.countdown_tick.connect(_on_countdown_tick)
	NetworkManager.countdown_cancelled.connect(_on_countdown_cancelled)
	NetworkManager.match_started.connect(_on_match_started)
	SettingsManager.text_preset_changed.connect(_on_text_preset_changed)

	_update_ui_text()
	_refresh_display()
	_apply_text_preset()
	_wire_ui_click_sfx()


func _wire_ui_click_sfx() -> void:
	for btn: Button in find_children("*", "Button", true, false):
		btn.pressed.connect(func() -> void: AudioManager.play_sfx("ui_click"))


func _exit_tree() -> void:
	# Disconnect from singleton signals to prevent dangling callbacks after scene change
	if NetworkManager.countdown_tick.is_connected(_on_countdown_tick):
		NetworkManager.countdown_tick.disconnect(_on_countdown_tick)
	if NetworkManager.countdown_cancelled.is_connected(_on_countdown_cancelled):
		NetworkManager.countdown_cancelled.disconnect(_on_countdown_cancelled)
	if NetworkManager.match_started.is_connected(_on_match_started):
		NetworkManager.match_started.disconnect(_on_match_started)
	if SettingsManager.text_preset_changed.is_connected(_on_text_preset_changed):
		SettingsManager.text_preset_changed.disconnect(_on_text_preset_changed)


func _on_text_preset_changed(_preset: String) -> void:
	_apply_text_preset()


func _apply_text_preset() -> void:
	_preparing_label.add_theme_font_size_override("font_size", SettingsManager.get_font_size(22))
	_countdown_label.add_theme_font_size_override("font_size", SettingsManager.get_font_size(96))
	_starting_label.add_theme_font_size_override("font_size", SettingsManager.get_font_size(16))


func _process(delta: float) -> void:
	if _finished:
		return

	if multiplayer.is_server():
		# Server: authoritative countdown
		_time_remaining -= delta
		_refresh_display()

		# Sync to clients periodically
		_sync_accumulator += delta
		if _sync_accumulator >= SYNC_INTERVAL:
			_sync_accumulator = 0.0
			NetworkManager.rpc_countdown_tick.rpc(_time_remaining)

		# Trigger match start when countdown hits zero
		if _time_remaining <= 0.0:
			_finished = true
			_time_remaining = 0.0
			_refresh_display()
			NetworkManager.rpc_match_started.rpc()
	else:
		# Client: count down locally between server syncs to avoid display stutter
		# Server sync via _on_countdown_tick will correct any drift
		if _time_remaining > 0.0:
			_time_remaining -= delta
			if _time_remaining < 0.0:
				_time_remaining = 0.0
			_refresh_display()

# ---------------------------------------------------------------------------
# Network callbacks (clients)
# ---------------------------------------------------------------------------

func _on_countdown_tick(seconds_remaining: float) -> void:
	_time_remaining = seconds_remaining
	_refresh_display()


func _on_countdown_cancelled() -> void:
	get_tree().change_scene_to_file("res://src/ui/lobby/Lobby.tscn")


func _on_match_started() -> void:
	_finished = true
	visible = false  # Hide countdown UI immediately
	get_tree().change_scene_to_file("res://src/ui/game/GameMap.tscn")

# ---------------------------------------------------------------------------
# Button handlers
# ---------------------------------------------------------------------------

func _on_cancel_pressed() -> void:
	if not multiplayer.is_server():
		return
	_finished = true
	NetworkManager.rpc_countdown_cancelled.rpc()

# ---------------------------------------------------------------------------
# Display
# ---------------------------------------------------------------------------

func _refresh_display() -> void:
	var display := int(ceilf(maxf(_time_remaining, 0.0)))
	_countdown_label.text = str(display)


func _update_ui_text() -> void:
	var lang := SettingsManager.current_language
	var t: Dictionary = _TEXTS.get(lang, _TEXTS["VI"]) as Dictionary
	_preparing_label.text = t["preparing"] as String
	_starting_label.text  = t["starting"] as String
	_cancel_button.text   = t["cancel"] as String
