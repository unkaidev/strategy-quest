## InputSystem — Nhận action proposals từ client, validate server-side, broadcast kết quả.
## Sprint 2 scope: MOVE_TO_LOCATION (chọn location → trigger quiz).
## Sprint 3+: Purchase requests, veto window, path visualization.
## See: design/gdd/input-system.md
extends Node

# ---------------------------------------------------------------------------
# Constants — Tuning knobs (input-system.md §7)
# ---------------------------------------------------------------------------

## Input deduplication window — GDD Formula 1.
const SPAM_WINDOW_MS: int = 100

## Quiz difficulty theo location type — GDD §3 Rule 3.
const LOCATION_DIFFICULTY: Dictionary = {
	MapManager.LocationType.CASTLE:          "TrungBinh",
	MapManager.LocationType.RESOURCE_WOOD:   "De",
	MapManager.LocationType.RESOURCE_STONE:  "TrungBinh",
	MapManager.LocationType.RESOURCE_IRON:   "Kho",
	MapManager.LocationType.KNOWLEDGE_VAULT: "Kho",
}

# ---------------------------------------------------------------------------
# Signals
# ---------------------------------------------------------------------------

## Emitted trên TẤT CẢ PEERS khi một move được approved (call_local via RPC).
signal action_approved(session_id: String, action_type: String, location_id: String)
## Emitted trên CLIENT khi action bị reject (kèm lý do).
signal action_rejected(reason: String)

# ---------------------------------------------------------------------------
# State (server-only) — spam deduplication + pending quiz moves
# ---------------------------------------------------------------------------

## session_id → timestamp (ms) của lần input cuối cùng.
var _last_action_time: Dictionary = {}

## quiz_id → { session_id, location_id } — moves awaiting quiz result before commit.
var _pending_quiz_moves: Dictionary = {}

# ---------------------------------------------------------------------------
# Public API
# ---------------------------------------------------------------------------

func _ready() -> void:
	if multiplayer.is_server():
		QuizSystem.quiz_completed.connect(_on_quiz_completed)


## Reset spam cooldowns. Gọi khi match bắt đầu hoặc reset.
func reset() -> void:
	_last_action_time.clear()
	_pending_quiz_moves.clear()


## Server-side move proposal, bypass RPC — dùng khi server là player (test mode).
## Pattern giống QuizSystem.submit_answer_local().
##
## Ví dụ:
##   InputSystem.propose_move_local(GameState.my_session_id, "resource_wood1")
func propose_move_local(session_id: String, location_id: String) -> void:
	if not multiplayer.is_server():
		push_error("[InputSystem] propose_move_local must be called on server")
		return
	_validate_and_process(session_id, location_id, 1)

# ---------------------------------------------------------------------------
# RPC: Client → Server
# ---------------------------------------------------------------------------

## Client đề xuất di chuyển đến một location. Server validate và approve/reject.
## Called từ GameMap location buttons với rpc_id(1, location_id).
@rpc("any_peer", "reliable")
func rpc_propose_move(location_id: String) -> void:
	if not multiplayer.is_server():
		return
	var peer_id := multiplayer.get_remote_sender_id()
	if not AntiCheat.check_rpc(peer_id):
		return
	var session_id := NetworkManager.get_session_id(peer_id)
	if session_id.is_empty():
		push_warning("[InputSystem] rpc_propose_move từ peer chưa đăng ký: %d" % peer_id)
		return
	_validate_and_process(session_id, location_id, peer_id)

# ---------------------------------------------------------------------------
# RPC: Server → Clients
# ---------------------------------------------------------------------------

## Server broadcast action đã được approve đến tất cả peers.
## call_local để server cũng nhận signal (cập nhật event log).
@rpc("authority", "call_local", "reliable")
func rpc_approve_action(session_id: String, action_type: String, location_id: String) -> void:
	action_approved.emit(session_id, action_type, location_id)


## Server → client cụ thể: action bị reject (gửi lý do để hiển thị feedback).
@rpc("authority", "reliable")
func rpc_reject_action(reason: String) -> void:
	if multiplayer.is_server():
		return
	action_rejected.emit(reason)

# ---------------------------------------------------------------------------
# Private — Validation pipeline
# ---------------------------------------------------------------------------

func _validate_and_process(session_id: String, location_id: String, peer_id: int) -> void:
	# Guard: match phải đang PLAYING
	if GameState.match_state != GameState.MatchState.PLAYING:
		_reject(peer_id, "match_not_playing")
		return

	# Guard: player phải ở trong một team
	var player_data: Dictionary = GameState.players.get(session_id, {}) as Dictionary
	var team_id := player_data.get("team_id", GameState.TeamID.NONE) as GameState.TeamID
	if team_id == GameState.TeamID.NONE:
		_reject(peer_id, "not_on_team")
		return

	# Guard: location phải tồn tại (static hoặc dynamic — tents)
	if not MapManager.all_locations().has(location_id):
		_reject(peer_id, "invalid_location")
		return

	# Guard: spam deduplication — GDD Formula 1 (100ms window)
	var now_ms := Time.get_ticks_msec()
	if _last_action_time.has(session_id):
		if now_ms - (_last_action_time[session_id] as int) < SPAM_WINDOW_MS:
			return  # Silent drop — GDD §3 Rule 2
	_last_action_time[session_id] = now_ms

	_process_move(session_id, team_id, location_id, peer_id)


func _process_move(
	session_id: String,
	_team_id: GameState.TeamID,
	location_id: String,
	_peer_id: int
) -> void:
	var loc_data: Dictionary = MapManager.LOCATIONS[location_id] as Dictionary
	var loc_type: MapManager.LocationType = loc_data["type"] as MapManager.LocationType

	if loc_type == MapManager.LocationType.CASTLE:
		# Castle: validate+commit immediately, then CombatSystem handles veto + resolution.
		# QuizSystem is invoked by CombatSystem only on QUIZ_TIEBREAKER — no quiz gate here.
		if not MovementSystem.validate_move(session_id, location_id):
			return
		rpc_approve_action.rpc(session_id, "move", location_id)
		CombatSystem.request_attack(session_id, location_id)
	else:
		# Resource / Vault: validate WITHOUT committing — quiz result gates the move.
		# BUG FIX: commit_move() is deferred to _on_quiz_completed() after correct answer.
		if not MovementSystem.check_move_valid(session_id, location_id):
			return
		var quiz_type    := _to_quiz_location_type(loc_type)
		var difficulty: String = LOCATION_DIFFICULTY.get(loc_type, "De") as String
		var quiz_id := QuizSystem.start_for_player(session_id, difficulty, quiz_type, location_id)
		if quiz_id.is_empty():
			push_warning("[InputSystem] Quiz không thể start cho %s tại %s" % [session_id, location_id])
			return
		_pending_quiz_moves[quiz_id] = { "session_id": session_id, "location_id": location_id }


func _on_quiz_completed(quiz_id: String, session_id: String, is_correct: bool) -> void:
	if not _pending_quiz_moves.has(quiz_id):
		return
	var pending: Dictionary = _pending_quiz_moves[quiz_id] as Dictionary
	_pending_quiz_moves.erase(quiz_id)
	if is_correct:
		var location_id: String = pending["location_id"] as String
		MovementSystem.commit_move(session_id, location_id)
		rpc_approve_action.rpc(session_id, "move", location_id)


## Gửi rejection đến peer (peer_id 1 = server-as-player → emit local signal).
func _reject(peer_id: int, reason: String) -> void:
	if peer_id == 1 and multiplayer.is_server():
		action_rejected.emit(reason)
	else:
		rpc_reject_action.rpc_id(peer_id, reason)


func _to_quiz_location_type(loc_type: MapManager.LocationType) -> QuizSystem.LocationType:
	match loc_type:
		MapManager.LocationType.CASTLE:
			return QuizSystem.LocationType.CASTLE
		MapManager.LocationType.KNOWLEDGE_VAULT:
			return QuizSystem.LocationType.VAULT
		_:  # RESOURCE_WOOD, RESOURCE_STONE, RESOURCE_IRON
			return QuizSystem.LocationType.RESOURCE
