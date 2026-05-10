## AudioManager — Music + SFX management for StrategyQuest.
## 5 music tracks with 0.5s fade transitions. 9 SFX events.
## All audio global (not spatial). Controlled by Settings System.
## See: design/gdd/audio-system.md
extends Node

# ---------------------------------------------------------------------------
# Constants — Tuning Knobs (audio-system.md §7)
# ---------------------------------------------------------------------------

const MUSIC_FADE_DURATION: float    = 0.5
const INTENSE_MUSIC_THRESHOLD: float = 120.0
const COUNTDOWN_BEEP_THRESHOLD: int  = 5
const ENABLE_MUSIC: bool = true
const ENABLE_SFX: bool   = true

## Music resource paths — add OGG files to assets/audio/music/ to activate.
const MUSIC_PATHS: Dictionary = {
	"lobby":           "res://assets/audio/music/music_lobby.ogg",
	"countdown":       "res://assets/audio/music/music_countdown.ogg",
	"playing_normal":  "res://assets/audio/music/music_playing_normal.ogg",
	"playing_intense": "res://assets/audio/music/music_playing_intense.ogg",
	"results":         "res://assets/audio/music/music_results.ogg",
}

## SFX resource paths — add OGG/WAV files to assets/audio/sfx/ to activate.
const SFX_PATHS: Dictionary = {
	"quiz_correct":     "res://assets/audio/sfx/sfx_quiz_correct.ogg",
	"quiz_wrong":       "res://assets/audio/sfx/sfx_quiz_wrong.ogg",
	"castle_capture":   "res://assets/audio/sfx/sfx_castle_capture.ogg",
	"combat_hit":       "res://assets/audio/sfx/sfx_combat_hit.ogg",
	"gold_tick":        "res://assets/audio/sfx/sfx_gold_tick.ogg",
	"ui_click":         "res://assets/audio/sfx/sfx_ui_click.ogg",
	"purchase_confirm": "res://assets/audio/sfx/sfx_purchase_confirm.ogg",
	"unit_move":        "res://assets/audio/sfx/sfx_unit_move.ogg",
	"countdown_beep":   "res://assets/audio/sfx/sfx_countdown_beep.ogg",
}

# ---------------------------------------------------------------------------
# State
# ---------------------------------------------------------------------------

var _music_player: AudioStreamPlayer
var _fade_tween: Tween       = null
var _current_track: String   = ""
var _intense_triggered: bool = false
## Tracks last beep second to avoid firing multiple times per second crossing.
var _last_match_beep_second: int = -1
var _last_quiz_beep_second: int  = -1

# ---------------------------------------------------------------------------
# Lifecycle
# ---------------------------------------------------------------------------

func _ready() -> void:
	_music_player      = AudioStreamPlayer.new()
	_music_player.bus  = "Music"
	add_child(_music_player)

	_apply_volumes()
	SettingsManager.music_volume_changed.connect(_on_music_volume_changed)
	SettingsManager.sfx_volume_changed.connect(_on_sfx_volume_changed)

	GameState.match_state_changed.connect(_on_match_state_changed)
	TimerManager.match_timer_updated.connect(_on_match_timer_updated)
	TimerManager.quiz_timer_updated.connect(_on_quiz_timer_updated)
	TimerManager.timers_paused.connect(pause_audio)
	TimerManager.timers_resumed.connect(resume_audio)
	QuizSystem.quiz_completed.connect(_on_quiz_completed)
	MapManager.castle_ownership_changed.connect(_on_castle_ownership_changed)
	CombatSystem.combat_resolved.connect(_on_combat_resolved)
	ResourceManager.gold_tick_fired.connect(_on_gold_tick_fired)
	InputSystem.action_approved.connect(_on_action_approved)
	WeaponDefenseSystem.purchase_result.connect(_on_purchase_result)

	# Play music for the current state on startup (after all autoloads are ready).
	call_deferred("_play_initial_music")


func _play_initial_music() -> void:
	_on_match_state_changed(GameState.match_state)

# ---------------------------------------------------------------------------
# Public API — Music
# ---------------------------------------------------------------------------

## Play a named music track with fade transition.
## Gracefully skips if the audio file is missing (placeholder-safe).
func play_music(track_name: String) -> void:
	if not ENABLE_MUSIC or track_name == _current_track:
		return
	var path: String = MUSIC_PATHS.get(track_name, "") as String
	if path.is_empty():
		return

	_current_track = track_name
	var should_loop: bool = (track_name != "results")

	if _fade_tween:
		_fade_tween.kill()
	_fade_tween = create_tween()

	if _music_player.playing:
		# Fade out old track, then load and fade in new one.
		_fade_tween.tween_property(_music_player, "volume_db", -80.0, MUSIC_FADE_DURATION)
		_fade_tween.tween_callback(func() -> void:
			_music_player.stop()
			_load_and_play(path, should_loop)
		)
	else:
		_fade_tween.tween_callback(func() -> void:
			_load_and_play(path, should_loop)
		)
	# Fade in: starts from -80 set by _load_and_play.
	_fade_tween.tween_property(_music_player, "volume_db", 0.0, MUSIC_FADE_DURATION)


## Fade out and stop the current music track.
func stop_music() -> void:
	if _fade_tween:
		_fade_tween.kill()
	_fade_tween = create_tween()
	_fade_tween.tween_property(_music_player, "volume_db", -80.0, MUSIC_FADE_DURATION)
	_fade_tween.tween_callback(_music_player.stop)
	_current_track = ""

# ---------------------------------------------------------------------------
# Public API — SFX
# ---------------------------------------------------------------------------

## Play a named SFX. Concurrent SFX play simultaneously — no queue or blocking (EC1).
## Gracefully skips if the audio file is missing (placeholder-safe).
func play_sfx(sfx_name: String) -> void:
	if not ENABLE_SFX:
		return
	var path: String = SFX_PATHS.get(sfx_name, "") as String
	if path.is_empty() or not ResourceLoader.exists(path):
		return
	var stream: AudioStream = load(path) as AudioStream
	if stream == null:
		return
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.bus    = "SFX"
	player.finished.connect(player.queue_free)
	add_child(player)
	player.play()

# ---------------------------------------------------------------------------
# Public API — Pause / Resume (audio-system.md Rule 6)
# ---------------------------------------------------------------------------

## Pause music at current position. Short SFX self-finish before pause takes effect.
func pause_audio() -> void:
	_music_player.stream_paused = true


## Resume music from the exact paused position.
func resume_audio() -> void:
	_music_player.stream_paused = false

# ---------------------------------------------------------------------------
# Volume — wired to Settings System (audio-system.md Formula 1)
# ---------------------------------------------------------------------------

func _apply_volumes() -> void:
	_on_music_volume_changed(SettingsManager.current_music_volume)
	_on_sfx_volume_changed(SettingsManager.current_sfx_volume)


func _on_music_volume_changed(value: int) -> void:
	var bus := AudioServer.get_bus_index("Music")
	if bus == -1:
		return
	if value == 0:
		AudioServer.set_bus_mute(bus, true)
	else:
		AudioServer.set_bus_mute(bus, false)
		AudioServer.set_bus_volume_db(bus, linear_to_db(value / 100.0))


func _on_sfx_volume_changed(value: int) -> void:
	var bus := AudioServer.get_bus_index("SFX")
	if bus == -1:
		return
	if value == 0:
		AudioServer.set_bus_mute(bus, true)
	else:
		AudioServer.set_bus_mute(bus, false)
		AudioServer.set_bus_volume_db(bus, linear_to_db(value / 100.0))

# ---------------------------------------------------------------------------
# Match state → music transitions (audio-system.md Rule 2)
# ---------------------------------------------------------------------------

func _on_match_state_changed(new_state: GameState.MatchState) -> void:
	match new_state:
		GameState.MatchState.LOBBY:
			_intense_triggered       = false
			_last_match_beep_second  = -1
			_last_quiz_beep_second   = -1
			play_music("lobby")
		GameState.MatchState.COUNTDOWN:
			_last_match_beep_second = -1
			play_music("countdown")
		GameState.MatchState.PLAYING:
			_intense_triggered      = false
			_last_match_beep_second = -1
			play_music("playing_normal")
		GameState.MatchState.RESULTS:
			# EC5: RESULTS always wins — lock intense flag to prevent race condition.
			_intense_triggered = true
			play_music("results")

# ---------------------------------------------------------------------------
# Timer callbacks — countdown beep + PLAYING_INTENSE (audio-system.md Rule 3, 5)
# ---------------------------------------------------------------------------

func _on_match_timer_updated(seconds_remaining: float) -> void:
	# PLAYING_INTENSE: switch music when ≤ INTENSE_MUSIC_THRESHOLD seconds remain (Formula 3).
	if GameState.match_state == GameState.MatchState.PLAYING and not _intense_triggered:
		if seconds_remaining <= INTENSE_MUSIC_THRESHOLD:
			_intense_triggered = true
			play_music("playing_intense")

	# Countdown beep: once per whole-second crossing when ≤ COUNTDOWN_BEEP_THRESHOLD (Rule 5).
	# ceili(4.9) = 5, ceili(4.0) = 4 — detects each second boundary exactly once.
	if seconds_remaining > 0.0:
		var second := ceili(seconds_remaining)
		if second <= COUNTDOWN_BEEP_THRESHOLD and second != _last_match_beep_second:
			_last_match_beep_second = second
			play_sfx("countdown_beep")


func _on_quiz_timer_updated(seconds_remaining: float) -> void:
	if seconds_remaining > 0.0:
		var second := ceili(seconds_remaining)
		if second <= COUNTDOWN_BEEP_THRESHOLD and second != _last_quiz_beep_second:
			_last_quiz_beep_second = second
			play_sfx("countdown_beep")

# ---------------------------------------------------------------------------
# SFX event callbacks
# ---------------------------------------------------------------------------

func _on_quiz_completed(_quiz_id: String, _session_id: String, is_correct: bool) -> void:
	_last_quiz_beep_second = -1  # Reset for next quiz
	play_sfx("quiz_correct" if is_correct else "quiz_wrong")


func _on_castle_ownership_changed(_castle_id: String, _new_owner: GameState.TeamID) -> void:
	play_sfx("castle_capture")


func _on_combat_resolved(_castle_id: String, _attacker_team: GameState.TeamID, _result: CombatSystem.CombatResult) -> void:
	play_sfx("combat_hit")


func _on_gold_tick_fired() -> void:
	play_sfx("gold_tick")


func _on_action_approved(_session_id: String, _action_type: String, _location_id: String) -> void:
	play_sfx("unit_move")


func _on_purchase_result(_team_id: GameState.TeamID, approved: bool, _item_type_key: int, _is_weapon: bool, _reason: String) -> void:
	if approved:
		play_sfx("purchase_confirm")

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

## Load and begin playing a stream at -80 dB (fade-in handled by caller's tween).
func _load_and_play(path: String, should_loop: bool) -> void:
	if not ResourceLoader.exists(path):
		return
	var stream: AudioStream = load(path) as AudioStream
	if stream == null:
		return
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = should_loop
	_music_player.stream     = stream
	_music_player.volume_db  = -80.0
	_music_player.play()
