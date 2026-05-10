## AntiCheat — Rate limiting, sequence number validation, speed hack detection, cheat log.
## Middleware pattern: server-side RPC handlers call check_rpc() before processing input.
## Returns false → caller must return immediately (drop the RPC).
## Violations logged to cheat_log_YYYYMMDD_HHMMSS.json; no auto-kick.
## All checks are server-only — safe to call on clients (returns true immediately).
##
## Integration example (in any server-side RPC handler):
##   @rpc("any_peer", "reliable")
##   func rpc_propose_action(seq_num: int, client_ts: float, payload: Variant) -> void:
##       if not multiplayer.is_server(): return
##       var peer_id := multiplayer.get_remote_sender_id()
##       if not AntiCheat.check_rpc(peer_id, seq_num, client_ts): return
##       # ... process payload ...
##
## See: design/gdd/anti-cheat.md
extends Node

# ---------------------------------------------------------------------------
# Constants — Tuning Knobs (anti-cheat.md §7)
# ---------------------------------------------------------------------------

## Maximum RPC messages allowed per peer per second (sliding window).
const MAX_RPC_PER_SECOND: int = 10

## Clock drift tolerance in milliseconds before logging a speed-hack warning.
const TIMESTAMP_TOLERANCE_MS: float = 500.0

## Speed-hack violations per peer before escalating log severity to HIGH.
const SPEED_HACK_LOG_THRESHOLD: int = 5

## Directory where cheat log files are written on the host machine.
const CHEAT_LOG_DIRECTORY: String = "user://cheat_logs/"

## Set false in debug/test to skip all checks (anti-cheat.md §7 ANTI_CHEAT_ENABLED).
const ANTI_CHEAT_ENABLED: bool = true

## Create a cheat log file even when no violations occur (confirms system ran).
const LOG_EMPTY_SESSIONS: bool = true

# ---------------------------------------------------------------------------
# Violation type constants
# ---------------------------------------------------------------------------

const VT_RATE_LIMIT:      String = "RATE_LIMIT"
const VT_REPLAY_DUPLICATE: String = "REPLAY_DUPLICATE"
const VT_SPEED_HACK:       String = "SPEED_HACK"
const VT_INVALID_INPUT:    String = "INVALID_INPUT"

const SEV_WARNING: String = "WARNING"
const SEV_HIGH:    String = "HIGH"

# ---------------------------------------------------------------------------
# Signals
# ---------------------------------------------------------------------------

## Emitted on server when any violation is detected.
## UI/host panel can subscribe for real-time feedback (optional).
signal violation_detected(peer_id: int, violation_type: String, severity: String)

# ---------------------------------------------------------------------------
# State — server-only
# ---------------------------------------------------------------------------

## Sliding-window RPC timestamps per peer. { peer_id: Array[float] }
var _rpc_timestamps: Dictionary = {}

## Last accepted sequence number per peer. { peer_id: int } — -1 = no packets seen.
var _last_seq: Dictionary = {}

## Speed-hack violation count per peer. { peer_id: int }
var _speed_hack_count: Dictionary = {}

## In-memory violation buffer — flushed to disk on finalize_match().
var _violations: Array[Dictionary] = []

## Match identifier used in the log file name and header.
var _match_id: String = ""

## Server time at match start (Time.get_unix_time_from_system()).
var _match_start_time: float = 0.0

## Full path of the current cheat log file.
var _log_file_path: String = ""

## True if the last disk-write attempt failed (EC4 — in-memory fallback active).
var _log_write_failed: bool = false

# ---------------------------------------------------------------------------
# Match Init / Reset
# ---------------------------------------------------------------------------

## Call on server when match starts (before PLAYING state).
## Creates the cheat log file and resets all per-peer counters.
##
## Example:
##   AntiCheat.initialize_match("match_20260405_143022")
func initialize_match(match_id: String = "") -> void:
	if not multiplayer.is_server():
		return
	_match_id        = match_id if not match_id.is_empty() else _make_match_id()
	_match_start_time = Time.get_unix_time_from_system()
	_log_file_path   = CHEAT_LOG_DIRECTORY + "cheat_log_%s.json" % _match_id
	_violations.clear()
	_log_write_failed = false
	_rpc_timestamps.clear()
	_last_seq.clear()
	_speed_hack_count.clear()
	_ensure_log_directory()
	push_warning("[AntiCheat] Initialized — match_id=%s log=%s" % [_match_id, _log_file_path])


## Call on server when match ends to flush violation log to disk.
## Safe to call even if initialize_match() was not called (no-op guard).
func finalize_match() -> void:
	if not multiplayer.is_server():
		return
	if not LOG_EMPTY_SESSIONS and _violations.is_empty():
		return
	_flush_to_disk()


## Reset a single peer's rate/seq/speed counters on reconnect (anti-cheat.md §5 EC3).
##
## Example:
##   AntiCheat.reset_peer(peer_id)
func reset_peer(peer_id: int) -> void:
	_rpc_timestamps.erase(peer_id)
	_last_seq[peer_id]       = -1   # seq_num 0 from reconnect is valid
	_speed_hack_count.erase(peer_id)
	push_warning("[AntiCheat] Peer %d counters reset (reconnect)" % peer_id)


## Full reset when returning to lobby. Clears all per-peer state.
func reset() -> void:
	_rpc_timestamps.clear()
	_last_seq.clear()
	_speed_hack_count.clear()
	_violations.clear()
	_match_id         = ""
	_match_start_time = 0.0
	_log_file_path    = ""
	_log_write_failed = false

# ---------------------------------------------------------------------------
# Public API — Middleware check
# ---------------------------------------------------------------------------

## Validate an incoming RPC from peer_id.
## Call at the top of every server-side RPC handler that processes client input.
## Returns true if the RPC should be processed; false if it must be dropped.
##
## seq_num: monotonically increasing sequence number sent by client (-1 = skip check).
## client_timestamp: Time.get_unix_time_from_system() on the client (-1.0 = skip check).
##
## Example:
##   if not AntiCheat.check_rpc(peer_id, seq_num, client_ts): return
func check_rpc(
	peer_id: int,
	seq_num: int = -1,
	client_timestamp: float = -1.0
) -> bool:
	if not ANTI_CHEAT_ENABLED:
		return true
	if not multiplayer.is_server():
		return true

	# Rate limiting (Formula 1) — drop if over limit
	if not _check_rate_limit(peer_id):
		return false

	# Sequence number validation (Formula 2) — drop if replay/duplicate
	if seq_num >= 0 and not _check_seq_num(peer_id, seq_num):
		return false

	# Speed hack detection (Formula 3) — log only, never drop
	if client_timestamp >= 0.0:
		_check_speed_hack(peer_id, client_timestamp)

	return true


## Log an INVALID_INPUT violation explicitly (e.g. server auth reject).
## Call when a server-side validation catches an impossible client request.
##
## Example:
##   AntiCheat.log_invalid_input(peer_id, "submit_answer for non-active quiz")
func log_invalid_input(peer_id: int, details_msg: String) -> void:
	if not ANTI_CHEAT_ENABLED:
		return
	_log_violation(peer_id, VT_INVALID_INPUT, SEV_WARNING, { "message": details_msg })

# ---------------------------------------------------------------------------
# Private — Rate limit (Formula 1)
# ---------------------------------------------------------------------------

func _check_rate_limit(peer_id: int) -> bool:
	var now: float = Time.get_unix_time_from_system()

	# Lazily initialise per-peer buffer
	if not _rpc_timestamps.has(peer_id):
		_rpc_timestamps[peer_id] = []

	var timestamps: Array = _rpc_timestamps[peer_id] as Array

	# Evict stale timestamps FIRST so the check below reflects the live window
	var cutoff: float = now - 1.0
	while not timestamps.is_empty() and (timestamps[0] as float) < cutoff:
		timestamps.pop_front()

	# Add current timestamp
	timestamps.append(now)

	# Check count after eviction
	if timestamps.size() > MAX_RPC_PER_SECOND:
		_log_violation(peer_id, VT_RATE_LIMIT, SEV_WARNING, {
			"rpc_count": timestamps.size(),
			"window_sec": 1,
		})
		return false

	return true

# ---------------------------------------------------------------------------
# Private — Sequence number validation (Formula 2)
# ---------------------------------------------------------------------------

func _check_seq_num(peer_id: int, seq_num: int) -> bool:
	var last: int = _last_seq.get(peer_id, -1) as int
	if seq_num <= last:
		_log_violation(peer_id, VT_REPLAY_DUPLICATE, SEV_WARNING, {
			"seq_received": seq_num,
			"seq_last_accepted": last,
		})
		return false
	_last_seq[peer_id] = seq_num
	return true

# ---------------------------------------------------------------------------
# Private — Speed hack detection (Formula 3)
# ---------------------------------------------------------------------------

func _check_speed_hack(peer_id: int, client_timestamp: float) -> void:
	var server_time: float = Time.get_unix_time_from_system()
	var drift_ms: float = absf(client_timestamp - server_time) * 1000.0
	if drift_ms <= TIMESTAMP_TOLERANCE_MS:
		return

	if not _speed_hack_count.has(peer_id):
		_speed_hack_count[peer_id] = 0
	_speed_hack_count[peer_id] = (_speed_hack_count[peer_id] as int) + 1

	var count: int = _speed_hack_count[peer_id] as int
	var severity: String = SEV_HIGH if count >= SPEED_HACK_LOG_THRESHOLD else SEV_WARNING
	_log_violation(peer_id, VT_SPEED_HACK, severity, {
		"drift_ms":      drift_ms,
		"violation_count": count,
	})

# ---------------------------------------------------------------------------
# Private — Violation logging
# ---------------------------------------------------------------------------

func _log_violation(
	peer_id: int,
	violation_type: String,
	severity: String,
	details: Dictionary
) -> void:
	var now: float = Time.get_unix_time_from_system()
	var elapsed: float = now - _match_start_time if _match_start_time > 0.0 else 0.0

	var peer_info := _get_peer_info(peer_id)
	var entry := {
		"timestamp":         now,
		"match_elapsed_sec": snappedf(elapsed, 0.1),
		"peer_id":           peer_id,
		"player_session_id": peer_info.get("session_id",   "") as String,
		"display_name":      peer_info.get("display_name", "?") as String,
		"team":              peer_info.get("team",         "NONE") as String,
		"violation_type":    violation_type,
		"severity":          severity,
		"details":           details,
	}
	_violations.append(entry)
	violation_detected.emit(peer_id, violation_type, severity)
	push_warning("[AntiCheat] %s peer=%d (%s) %s — %s" % [
		severity, peer_id,
		peer_info.get("display_name", "?") as String,
		violation_type, str(details)
	])


func _get_peer_info(peer_id: int) -> Dictionary:
	# NetworkManager.get_session_id() maps peer_id → player_session_id
	if not is_instance_valid(NetworkManager):
		return { "session_id": "", "display_name": "?", "team": "NONE" }
	var session_id: String = NetworkManager.get_session_id(peer_id)
	if session_id.is_empty():
		return { "session_id": "", "display_name": "?", "team": "NONE" }

	var player_data: Dictionary = GameState.players.get(session_id, {}) as Dictionary
	var team_id: GameState.TeamID = player_data.get("team_id", GameState.TeamID.NONE) as GameState.TeamID
	var team_str: String
	match team_id:
		GameState.TeamID.RED:    team_str = "TEAM_RED"
		GameState.TeamID.BLUE:   team_str = "TEAM_BLUE"
		GameState.TeamID.YELLOW: team_str = "TEAM_YELLOW"
		_:                       team_str = "NONE"

	return {
		"session_id":   session_id,
		"display_name": player_data.get("display_name", "?") as String,
		"team":         team_str,
	}

# ---------------------------------------------------------------------------
# Private — File I/O
# ---------------------------------------------------------------------------

func _ensure_log_directory() -> void:
	# DirAccess.make_dir_recursive_absolute handles user:// paths on all platforms
	var err := DirAccess.make_dir_recursive_absolute(
		ProjectSettings.globalize_path(CHEAT_LOG_DIRECTORY)
	)
	if err != OK:
		push_warning("[AntiCheat] Could not create log directory: %s (err=%d)" % [
			CHEAT_LOG_DIRECTORY, err
		])


func _flush_to_disk() -> void:
	if _log_file_path.is_empty():
		# initialize_match() was never called — use a fallback path
		_log_file_path = CHEAT_LOG_DIRECTORY + "cheat_log_%s.json" % _make_match_id()
		_ensure_log_directory()

	var payload := {
		"match_id":   _match_id,
		"violations": _violations,
	}
	var json_text: String = JSON.stringify(payload, "\t")

	var file := FileAccess.open(_log_file_path, FileAccess.WRITE)
	if file == null:
		# EC4 — disk full or permission error: keep in memory, warn host
		_log_write_failed = true
		push_error("[AntiCheat] Failed to write cheat log '%s' (err=%d). %d violations in memory." % [
			_log_file_path,
			FileAccess.get_open_error(),
			_violations.size(),
		])
		return

	file.store_string(json_text)
	file.close()
	_log_write_failed = false
	push_warning("[AntiCheat] Cheat log written: %s (%d violations)" % [
		_log_file_path, _violations.size()
	])


func _make_match_id() -> String:
	var dt := Time.get_datetime_dict_from_system()
	return "match_%04d%02d%02d_%02d%02d%02d" % [
		dt.get("year",   2026) as int,
		dt.get("month",  1)    as int,
		dt.get("day",    1)    as int,
		dt.get("hour",   0)    as int,
		dt.get("minute", 0)    as int,
		dt.get("second", 0)    as int,
	]
