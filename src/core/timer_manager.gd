## TimerManager — Match timer (server-authoritative) + Quiz timer (server-authoritative).
## Match timer: server is source of truth, syncs to clients every SYNC_INTERVAL seconds.
## Quiz timer: server tracks per-quiz remaining_ms, broadcasts quiz_timer_tick every second.
##   On pause: server stops ticking, remaining_ms frozen. On resume: continues from frozen value.
##   On reconnect: server returns current remaining_ms via quiz_timer_tick.
## See: design/gdd/timer-system.md, design/gdd/quiz-system.md §Edge Case 11
extends Node

# ---------------------------------------------------------------------------
# Constants — Tuning Knobs (see timer-system.md §7)
# ---------------------------------------------------------------------------

const MATCH_DURATION: float  = 600.0  # 10 minutes in seconds
const QUIZ_DURATION: float   = 30.0   # 30 seconds per question
const MAX_DELTA: float        = 0.05  # 50 ms clamp — prevents timer "jump" on frame drops
const SYNC_INTERVAL: float   = 2.0   # Sync match timer to clients every 2 seconds

# ---------------------------------------------------------------------------
# Enums
# ---------------------------------------------------------------------------

enum TimerState { IDLE, RUNNING, PAUSED, ENDED }

# ---------------------------------------------------------------------------
# Signals
# ---------------------------------------------------------------------------

signal match_timer_updated(seconds_remaining: float)
signal match_timer_ended()
signal quiz_timer_updated(seconds_remaining: float)  # Legacy client-local display
signal quiz_timer_ended()
signal timers_paused()
signal timers_resumed()
## Server-authoritative: emitted on server + broadcast to all clients each second per quiz.
signal quiz_timer_tick(quiz_id: String, remaining_ms: int)
## Server-only: emitted when a quiz's 30s window expires. QuizSystem subscribes.
signal quiz_timeout(quiz_id: String)

# ---------------------------------------------------------------------------
# State
# ---------------------------------------------------------------------------

var match_timer_state: TimerState = TimerState.IDLE
var quiz_timer_state:  TimerState = TimerState.IDLE

var match_time_remaining: float = MATCH_DURATION
var quiz_time_remaining:  float = QUIZ_DURATION

var _sync_accumulator: float = 0.0

## Server-only per-quiz timer state.
## { quiz_id: { remaining_ms_at_resume: int, resumed_at_ms: int, last_broadcast_ms: int } }
var _quiz_timers: Dictionary = {}

# ---------------------------------------------------------------------------
# Lifecycle
# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	var clamped := minf(delta, MAX_DELTA)

	# ----------------------------------------------------------------
	# Match timer — only server advances it
	# ----------------------------------------------------------------
	if match_timer_state == TimerState.RUNNING and multiplayer.is_server():
		match_time_remaining -= clamped
		if match_time_remaining <= 0.0:
			match_time_remaining = 0.0
			match_timer_state = TimerState.ENDED
			# Cancel any running quiz before firing match end (GDD EC3)
			if quiz_timer_state == TimerState.RUNNING:
				quiz_timer_state = TimerState.IDLE
				quiz_time_remaining = QUIZ_DURATION
			match_timer_updated.emit(0.0)
			match_timer_ended.emit()
			return  # Match end takes priority — skip quiz update this frame

		match_timer_updated.emit(match_time_remaining)

		# Periodic sync to clients
		_sync_accumulator += delta
		if _sync_accumulator >= SYNC_INTERVAL:
			_sync_accumulator = 0.0
			rpc_sync_match_timer.rpc(match_time_remaining)

	# ----------------------------------------------------------------
	# Match timer — client locally advances between server syncs
	# Prevents display drift up to SYNC_INTERVAL (prevents ≤0.5s gap)
	# ----------------------------------------------------------------
	elif match_timer_state == TimerState.RUNNING and not multiplayer.is_server():
		match_time_remaining -= clamped
		if match_time_remaining < 0.0:
			match_time_remaining = 0.0
		match_timer_updated.emit(match_time_remaining)

	# ----------------------------------------------------------------
	# Quiz timer — runs locally on every peer (legacy client display)
	# ----------------------------------------------------------------
	if quiz_timer_state == TimerState.RUNNING:
		quiz_time_remaining -= clamped
		if quiz_time_remaining <= 0.0:
			quiz_time_remaining = 0.0
			quiz_timer_state = TimerState.ENDED
			quiz_timer_updated.emit(0.0)
			quiz_timer_ended.emit()
			return
		quiz_timer_updated.emit(quiz_time_remaining)

	# ----------------------------------------------------------------
	# Per-quiz server timer — server-authoritative, broadcasts each second
	# Only ticks when match is actively PLAYING (not PAUSED, not ENDED)
	# ----------------------------------------------------------------
	if multiplayer.is_server() and match_timer_state == TimerState.RUNNING:
		_tick_quiz_timers()

# ---------------------------------------------------------------------------
# Public API — Match timer (server only for start)
# ---------------------------------------------------------------------------

## Start the 10-minute match timer. Must be called on server.
func start_match_timer() -> void:
	if not multiplayer.is_server():
		push_error("[TimerManager] start_match_timer must be called on server")
		return
	match_time_remaining = MATCH_DURATION
	match_timer_state = TimerState.RUNNING
	_sync_accumulator = 0.0
	# Immediate sync so all clients start from the correct value
	rpc_sync_match_timer.rpc(match_time_remaining)


## Pause both timers (host only, enforced by caller).
func pause_timers() -> void:
	if match_timer_state == TimerState.RUNNING:
		match_timer_state = TimerState.PAUSED
	if quiz_timer_state == TimerState.RUNNING:
		quiz_timer_state = TimerState.PAUSED
	# Snapshot each per-quiz timer's remaining time at pause moment
	if multiplayer.is_server():
		var now_ms := Time.get_ticks_msec()
		for quiz_id: String in _quiz_timers:
			var data: Dictionary = _quiz_timers[quiz_id] as Dictionary
			data["remaining_ms_at_resume"] = _calc_remaining_ms(data, now_ms)
			data["resumed_at_ms"] = now_ms  # freeze elapsed at pause point
	timers_paused.emit()


## Resume both timers from where they paused (host only, enforced by caller).
func resume_timers() -> void:
	if match_timer_state == TimerState.PAUSED:
		match_timer_state = TimerState.RUNNING
	if quiz_timer_state == TimerState.PAUSED:
		quiz_timer_state = TimerState.RUNNING
	# Reset resumed_at to now so elapsed restarts from the snapshotted remaining
	if multiplayer.is_server():
		var now_ms := Time.get_ticks_msec()
		for quiz_id: String in _quiz_timers:
			(_quiz_timers[quiz_id] as Dictionary)["resumed_at_ms"] = now_ms
	timers_resumed.emit()


## Stop the match timer immediately (host end_match or early termination).
## Sets state to ENDED so quiz timer and other systems respect the end.
func stop_match_timer() -> void:
	if match_timer_state == TimerState.IDLE or match_timer_state == TimerState.ENDED:
		return
	match_timer_state = TimerState.ENDED
	match_time_remaining = 0.0


## Full reset — called when match resets to LOBBY.
func reset() -> void:
	match_timer_state    = TimerState.IDLE
	quiz_timer_state     = TimerState.IDLE
	match_time_remaining = MATCH_DURATION
	quiz_time_remaining  = QUIZ_DURATION
	_sync_accumulator    = 0.0
	_quiz_timers.clear()

# ---------------------------------------------------------------------------
# Public API — Quiz timer (any peer)
# ---------------------------------------------------------------------------

## Start the 30-second quiz timer locally. Called when a question appears.
func start_quiz_timer() -> void:
	# Block if match timer has already ended (GDD EC4)
	if match_timer_state == TimerState.ENDED:
		push_warning("[TimerManager] start_quiz_timer ignored — match already ended")
		return
	quiz_time_remaining = QUIZ_DURATION
	quiz_timer_state = TimerState.RUNNING


## Stop quiz timer early (e.g. player submitted answer before timeout).
func stop_quiz_timer() -> void:
	quiz_timer_state = TimerState.IDLE
	quiz_time_remaining = QUIZ_DURATION

# ---------------------------------------------------------------------------
# Public API — Per-quiz server timer (S5-7, server-only)
# ---------------------------------------------------------------------------

## Start a server-authoritative 30s timer for a specific quiz.
## Broadcasts quiz_timer_tick immediately and every second thereafter.
## Emits quiz_timeout(quiz_id) when time expires (QuizSystem handles this).
##
## Example:
##   TimerManager.start_quiz_timer_for(quiz_id)
func start_quiz_timer_for(quiz_id: String) -> void:
	if not multiplayer.is_server():
		push_error("[TimerManager] start_quiz_timer_for must be called on server")
		return
	var now_ms := Time.get_ticks_msec()
	_quiz_timers[quiz_id] = {
		"remaining_ms_at_resume": int(QUIZ_DURATION * 1000.0),
		"resumed_at_ms":          now_ms,
		"last_broadcast_ms":      now_ms,
	}
	rpc_quiz_timer_tick.rpc(quiz_id, int(QUIZ_DURATION * 1000.0))
	quiz_timer_tick.emit(quiz_id, int(QUIZ_DURATION * 1000.0))


## Stop a per-quiz server timer early (player answered or quiz cancelled).
##
## Example:
##   TimerManager.stop_quiz_timer_for(quiz_id)
func stop_quiz_timer_for(quiz_id: String) -> void:
	_quiz_timers.erase(quiz_id)


## Returns current remaining_ms for a quiz (0 if not found). Server-only.
func get_quiz_remaining_ms(quiz_id: String) -> int:
	if not _quiz_timers.has(quiz_id):
		return 0
	return _calc_remaining_ms(_quiz_timers[quiz_id] as Dictionary, Time.get_ticks_msec())

# ---------------------------------------------------------------------------
# Private — Per-quiz timer tick (called from _process on server)
# ---------------------------------------------------------------------------

func _tick_quiz_timers() -> void:
	var now_ms := Time.get_ticks_msec()
	for quiz_id: String in _quiz_timers.keys():
		var data: Dictionary = _quiz_timers[quiz_id] as Dictionary
		var remaining: int   = _calc_remaining_ms(data, now_ms)
		if remaining <= 0:
			# IMPORTANT: erase TRƯỚC khi emit quiz_timeout — QuizSystem._on_timeout
			# gọi _resolve → stop_quiz_timer_for (erase lần 2, vô hại). Nếu đảo thứ tự,
			# quiz_timeout signal có thể trigger _resolve trước khi timer được xóa.
			_quiz_timers.erase(quiz_id)
			rpc_quiz_timer_tick.rpc(quiz_id, 0)
			quiz_timer_tick.emit(quiz_id, 0)
			quiz_timeout.emit(quiz_id)
		elif now_ms - (data["last_broadcast_ms"] as int) >= 1000:
			data["last_broadcast_ms"] = now_ms
			rpc_quiz_timer_tick.rpc(quiz_id, remaining)
			quiz_timer_tick.emit(quiz_id, remaining)


func _calc_remaining_ms(data: Dictionary, now_ms: int) -> int:
	var at_resume: int  = data["remaining_ms_at_resume"] as int
	var resumed_at: int = data["resumed_at_ms"] as int
	return maxi(0, at_resume - (now_ms - resumed_at))

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

## Format seconds as "M:SS" string for display. Zero-pads seconds.
func format_time(seconds: float) -> String:
	var s := int(maxf(seconds, 0.0))
	var minutes: int = int(s / 60.0)
	var secs: int    = s % 60
	return "%d:%02d" % [minutes, secs]

# ---------------------------------------------------------------------------
# RPC: Server → all clients
# ---------------------------------------------------------------------------

## Unreliable sync — clients update their local display value.
## Guaranteed to fire at least every SYNC_INTERVAL seconds while match runs.
@rpc("authority", "unreliable")
func rpc_sync_match_timer(seconds_remaining: float) -> void:
	if multiplayer.is_server():
		return
	match_time_remaining = seconds_remaining
	match_timer_updated.emit(match_time_remaining)


## Reliable tick for quiz timer — sent every second by server.
## Clients drive their quiz countdown display from this signal.
## On reconnect: server sends current remaining_ms immediately via start_quiz_timer_for.
@rpc("authority", "reliable")
func rpc_quiz_timer_tick(quiz_id: String, remaining_ms: int) -> void:
	if multiplayer.is_server():
		return
	quiz_timer_tick.emit(quiz_id, remaining_ms)
