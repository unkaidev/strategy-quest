## QuizSystem — Quản lý phiên quiz: gửi câu hỏi, nhận đáp án, validate, thưởng tài nguyên.
## Server-authoritative: correct_answer chỉ tồn tại trên server.
## Clients nhận câu hỏi và gửi đáp án qua RPC; server validate và broadcast kết quả.
## See: design/gdd/quiz-system.md
extends Node

# ---------------------------------------------------------------------------
# Enums
# ---------------------------------------------------------------------------

enum LocationType { RESOURCE = 0, CASTLE = 1, VAULT = 2 }

# ---------------------------------------------------------------------------
# Constants
# ---------------------------------------------------------------------------

const QUIZ_TIMEOUT_SECONDS: float = 30.0

# ---------------------------------------------------------------------------
# Signals
# ---------------------------------------------------------------------------

## Emitted on CLIENT (via rpc_send_question) khi server gửi câu hỏi cho player này.
signal quiz_question_received(quiz_id: String, question_data: Dictionary, location_type: int)
## Emitted on CLIENT (via rpc_send_result) khi server trả về kết quả quiz.
signal quiz_result_received(quiz_id: String, is_correct: bool, correct_answer: String, explanation: String, wood: int, stone: int, iron: int)
## Emitted on SERVER khi trạng thái quiz active của một player thay đổi (dùng cho host view).
signal quiz_active_changed(session_id: String, is_active: bool)
## Emitted on SERVER khi một phiên quiz hoàn tất (dùng cho logging và chaining).
signal quiz_completed(quiz_id: String, session_id: String, is_correct: bool)
## Emitted on SERVER khi team nhận vault key (dùng cho UI host view và logging).
signal vault_key_awarded(team_id: int, key_type: int)
## Emitted on SERVER when quiz overlay should hide due to match pause (EC11).
signal quiz_paused(quiz_id: String)
## Emitted on SERVER when quiz overlay should reappear after match resume (EC11).
signal quiz_resumed(quiz_id: String)

# ---------------------------------------------------------------------------
# State (server-only) — quiz_id → { session_id, question_id, team_id, location_type }
# ---------------------------------------------------------------------------

var _active: Dictionary = {}

# ---------------------------------------------------------------------------
# Lifecycle
# ---------------------------------------------------------------------------

func _ready() -> void:
	if multiplayer.is_server():
		TimerManager.quiz_timeout.connect(_on_timeout)
		GameState.match_state_changed.connect(_on_match_state_changed)


func _on_match_state_changed(new_state: GameState.MatchState) -> void:
	if not multiplayer.is_server():
		return
	match new_state:
		GameState.MatchState.PAUSED:
			for quiz_id: String in _active:
				quiz_paused.emit(quiz_id)
				_send_overlay_hidden(quiz_id)
		GameState.MatchState.PLAYING:
			for quiz_id: String in _active:
				quiz_resumed.emit(quiz_id)
				_send_overlay_visible(quiz_id)
		GameState.MatchState.RESULTS, GameState.MatchState.LOBBY:
			# Match ended — cancel all quizzes to prevent post-match resource grants
			cancel_all()

# ---------------------------------------------------------------------------
# Public API (server-only)
# ---------------------------------------------------------------------------

## Bắt đầu phiên quiz cho một player. Trả về quiz_id khi thành công, "" khi thất bại.
## Gọi bởi Input System (S2-3) khi player đến location, hoặc test button (S2-2).
## location_id dùng để xác định castle cần capture khi quiz đúng (S2-4).
##
## Ví dụ:
##   var id = QuizSystem.start_for_player("abc123", "De", QuizSystem.LocationType.RESOURCE, "resource_wood1")
func start_for_player(
	session_id: String,
	difficulty: String,
	location_type: LocationType,
	location_id: String = ""
) -> String:
	if not multiplayer.is_server():
		push_error("[QuizSystem] start_for_player must be called on server")
		return ""

	var peer_id := NetworkManager.get_peer_id(session_id)
	if peer_id == -1:
		push_error("[QuizSystem] No peer_id for session: %s" % session_id)
		return ""

	var player_data: Dictionary = GameState.players.get(session_id, {}) as Dictionary
	var team_id := player_data.get("team_id", GameState.TeamID.NONE) as GameState.TeamID
	if team_id == GameState.TeamID.NONE:
		push_error("[QuizSystem] Player '%s' không ở trong team nào" % session_id)
		return ""

	# Guard: không start quiz thứ 2 nếu player đang trong quiz
	for existing_id: String in _active:
		if (_active[existing_id] as Dictionary).get("session_id", "") == session_id:
			push_warning("[QuizSystem] Player %s đang trong quiz %s — bỏ qua" % [session_id, existing_id])
			return ""

	if QuestionDatabase.get_question_count() == 0:
		push_error("[QuizSystem] QuestionDatabase trống — cần load_for_match() trước")
		return ""

	var q := QuestionDatabase.get_next_question_by_difficulty(difficulty)
	if q.is_empty():
		push_error("[QuizSystem] Không có câu hỏi cho độ khó: %s" % difficulty)
		return ""

	var quiz_id := "%s_%d" % [session_id, Time.get_ticks_msec()]

	_active[quiz_id] = {
		"session_id":    session_id,
		"question_id":   q.get("id", ""),
		"team_id":       team_id,
		"location_type": location_type,
		"location_id":   location_id,
	}

	TimerManager.start_quiz_timer_for(quiz_id)
	_send_question_to_peer(peer_id, quiz_id, q, int(location_type))
	quiz_active_changed.emit(session_id, true)
	push_warning("[QuizSystem] Quiz started: %s for player %s (difficulty=%s, type=%d)" % [
		quiz_id, session_id, difficulty, int(location_type)
	])
	return quiz_id


## Returns true if the player currently has an active quiz session (server-side).
## Used by WeaponDefenseSystem to enforce IDLE gate on purchase requests.
##
## Example:
##   if QuizSystem.is_player_in_quiz(session_id): reject()
func is_player_in_quiz(session_id: String) -> bool:
	for quiz_id: String in _active:
		if (_active[quiz_id] as Dictionary).get("session_id", "") == session_id:
			return true
	return false


## Returns true if no player on the team has an active quiz session.
## Use this to gate purchase requests — all 3 players must be idle.
##
## Example:
##   if not QuizSystem.is_team_idle(team_id): reject_purchase()
func is_team_idle(team_id: GameState.TeamID) -> bool:
	for quiz_id: String in _active:
		var info: Dictionary = _active[quiz_id] as Dictionary
		if info.get("team_id", GameState.TeamID.NONE) as GameState.TeamID == team_id:
			return false
	return true


## Huỷ tất cả quiz đang chạy (khi match kết thúc hoặc host pause).
func cancel_all() -> void:
	if not multiplayer.is_server():
		return
	for quiz_id: String in _active.keys():
		var info: Dictionary = _active[quiz_id] as Dictionary
		var sid: String = info.get("session_id", "") as String
		quiz_active_changed.emit(sid, false)
		TimerManager.stop_quiz_timer_for(quiz_id)
	_active.clear()
	push_warning("[QuizSystem] All active quizzes cancelled")


## Reset cho trận đấu mới.
func reset() -> void:
	_active.clear()


## Gửi đáp án trực tiếp (server-side, dùng khi server là player — ví dụ Test Quiz button).
## Bypass RPC vì `get_remote_sender_id()` trả về 0 khi server tự gọi RPC trên mình.
func submit_answer_local(quiz_id: String, answer: String) -> void:
	if not multiplayer.is_server():
		push_error("[QuizSystem] submit_answer_local must be called on server")
		return
	if not answer in ["A", "B", "C", "D", "TIMEOUT"]:
		push_warning("[QuizSystem] submit_answer_local: invalid answer '%s'" % answer)
		return
	_resolve(quiz_id, answer)

# ---------------------------------------------------------------------------
# RPC: Client → Server
# ---------------------------------------------------------------------------

## Client gửi đáp án. answer phải là A/B/C/D; TIMEOUT được gửi bởi client khi hết giờ (optional).
## Chú ý: TIMEOUT cũng được xử lý tự động server-side bởi SceneTreeTimer.
@rpc("any_peer", "reliable")
func rpc_submit_answer(quiz_id: String, answer: String) -> void:
	if not multiplayer.is_server():
		return
	# Guard: no submit accepted during PAUSED — timer is frozen, answer is held back (EC11)
	if GameState.match_state == GameState.MatchState.PAUSED:
		return
	var peer_id := multiplayer.get_remote_sender_id()
	if not AntiCheat.check_rpc(peer_id):
		return
	var session_id := NetworkManager.get_session_id(peer_id)

	if not _active.has(quiz_id):
		push_warning("[QuizSystem] Unknown quiz_id '%s' from peer %d" % [quiz_id, peer_id])
		return
	var info: Dictionary = _active[quiz_id] as Dictionary
	if info.get("session_id", "") != session_id:
		push_warning("[QuizSystem] Đáp án từ sai player cho quiz '%s' (peer %d)" % [quiz_id, peer_id])
		return
	if not answer in ["A", "B", "C", "D", "TIMEOUT"]:
		push_warning("[QuizSystem] Đáp án không hợp lệ '%s' cho quiz '%s'" % [answer, quiz_id])
		return

	_resolve(quiz_id, answer)

# ---------------------------------------------------------------------------
# RPC: Server → Client
# ---------------------------------------------------------------------------

## Server gửi câu hỏi đến peer cụ thể. Không chứa correct_answer.
@rpc("authority", "reliable")
func rpc_send_question(quiz_id: String, question_data: Dictionary, location_type: int) -> void:
	if multiplayer.is_server():
		return
	quiz_question_received.emit(quiz_id, question_data, location_type)


## Server gửi kết quả về cho peer cụ thể.
@rpc("authority", "reliable")
func rpc_send_result(
	quiz_id: String,
	is_correct: bool,
	correct_answer: String,
	explanation: String,
	wood: int,
	stone: int,
	iron: int
) -> void:
	if multiplayer.is_server():
		return
	quiz_result_received.emit(quiz_id, is_correct, correct_answer, explanation, wood, stone, iron)

# ---------------------------------------------------------------------------
# Private — Resolution
# ---------------------------------------------------------------------------

func _resolve(quiz_id: String, answer: String) -> void:
	if not _active.has(quiz_id):
		return
	var info: Dictionary = (_active[quiz_id] as Dictionary).duplicate()
	_active.erase(quiz_id)  # Erase trước để timer timeout không double-resolve
	TimerManager.stop_quiz_timer_for(quiz_id)

	var session_id: String        = info.get("session_id", "") as String
	var question_id: String       = info.get("question_id", "") as String
	var team_id: GameState.TeamID = info.get("team_id", GameState.TeamID.NONE) as GameState.TeamID
	var loc_type: LocationType    = info.get("location_type", LocationType.RESOURCE) as LocationType
	var location_id: String       = info.get("location_id", "") as String

	var result := QuestionDatabase.validate_answer(question_id, answer)
	var is_correct: bool       = result.get("is_correct", false) as bool
	var correct_answer: String = result.get("correct_answer", "") as String
	var explanation: String    = result.get("explanation", "") as String

	var wood: int  = 0
	var stone: int = 0
	var iron: int  = 0

	if is_correct:
		# Theo dõi số câu đúng per-player
		if GameState.quiz_correct_count.has(session_id):
			GameState.quiz_correct_count[session_id] += 1

		if loc_type == LocationType.RESOURCE:
			wood  = ResourceManager.WOOD_PER_QUIZ
			stone = ResourceManager.STONE_PER_QUIZ
			iron  = ResourceManager.IRON_PER_QUIZ
			ResourceManager.add_resources(team_id, wood, stone, iron)
			ResourceManager.add_contribution(session_id, wood, stone, iron)

		elif loc_type == LocationType.CASTLE and not location_id.is_empty():
			# S3-2: Delegate to CombatSystem for full ATK vs DEF resolution.
			# CombatSystem handles quiz tiebreaker outcome → post-capture chain.
			CombatSystem.resolve_quiz_tiebreaker(location_id, team_id, session_id, true)

		elif loc_type == LocationType.VAULT:
			var token := WeaponDefenseSystem.get_next_unclaimed_token()
			if token != WeaponDefenseSystem.TokenType.NONE:
				WeaponDefenseSystem.transfer_token(GameState.TeamID.NONE, team_id, token)
				vault_key_awarded.emit(int(team_id), int(token))
			# wood/stone/iron remain 0 — Vault awards tokens only, not resources

	var peer_id := NetworkManager.get_peer_id(session_id)
	if peer_id != -1:
		_send_result_to_peer(peer_id, quiz_id, is_correct, correct_answer, explanation, wood, stone, iron)

	quiz_active_changed.emit(session_id, false)
	quiz_completed.emit(quiz_id, session_id, is_correct)
	push_warning("[QuizSystem] Quiz resolved: %s — answer=%s correct=%s" % [quiz_id, answer, str(is_correct)])


func _on_timeout(quiz_id: String) -> void:
	if _active.has(quiz_id):
		push_warning("[QuizSystem] Quiz timeout: %s" % quiz_id)
		_resolve(quiz_id, "TIMEOUT")

# ---------------------------------------------------------------------------
# Private — Peer delivery helpers (xử lý edge case server-as-player)
# ---------------------------------------------------------------------------

## Gửi câu hỏi đến peer. Nếu peer là server (peer_id 1), emit trực tiếp để tránh self-RPC.
func _send_question_to_peer(peer_id: int, quiz_id: String, question_data: Dictionary, location_type: int) -> void:
	if multiplayer.is_server() and peer_id == 1:
		quiz_question_received.emit(quiz_id, question_data, location_type)
	else:
		rpc_send_question.rpc_id(peer_id, quiz_id, question_data, location_type)


## Send overlay-hidden notification to the specific peer doing this quiz (EC11).
## Uses rpc_id to avoid broadcasting pause state to unrelated clients.
func _send_overlay_hidden(quiz_id: String) -> void:
	var info: Dictionary = _active.get(quiz_id, {}) as Dictionary
	var sid: String = info.get("session_id", "") as String
	var peer_id: int = NetworkManager.get_peer_id(sid)
	if peer_id == 1 and multiplayer.is_server():
		quiz_paused.emit(quiz_id)  # Server-as-player
	elif peer_id > 1:
		rpc_quiz_overlay_hidden.rpc_id(peer_id, quiz_id)


## Send overlay-visible notification to the specific peer doing this quiz (EC11).
func _send_overlay_visible(quiz_id: String) -> void:
	var info: Dictionary = _active.get(quiz_id, {}) as Dictionary
	var sid: String = info.get("session_id", "") as String
	var peer_id: int = NetworkManager.get_peer_id(sid)
	if peer_id == 1 and multiplayer.is_server():
		quiz_resumed.emit(quiz_id)  # Server-as-player
	elif peer_id > 1:
		rpc_quiz_overlay_visible.rpc_id(peer_id, quiz_id)


## Notify a specific peer to hide quiz overlay (match paused — EC11).
@rpc("authority", "reliable")
func rpc_quiz_overlay_hidden(quiz_id: String) -> void:
	if multiplayer.is_server():
		return
	quiz_paused.emit(quiz_id)


## Notify a specific peer to show quiz overlay again (match resumed — EC11).
@rpc("authority", "reliable")
func rpc_quiz_overlay_visible(quiz_id: String) -> void:
	if multiplayer.is_server():
		return
	quiz_resumed.emit(quiz_id)


## Gửi kết quả đến peer. Nếu peer là server (peer_id 1), emit trực tiếp.
func _send_result_to_peer(
	peer_id: int,
	quiz_id: String,
	is_correct: bool,
	correct_answer: String,
	explanation: String,
	wood: int,
	stone: int,
	iron: int
) -> void:
	if multiplayer.is_server() and peer_id == 1:
		quiz_result_received.emit(quiz_id, is_correct, correct_answer, explanation, wood, stone, iron)
	else:
		rpc_send_result.rpc_id(peer_id, quiz_id, is_correct, correct_answer, explanation, wood, stone, iron)
