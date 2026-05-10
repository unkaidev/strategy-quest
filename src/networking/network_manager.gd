## NetworkManager — ENet server/client skeleton.
## Server-authoritative: clients send proposals, server validates and broadcasts.
## See: design/gdd/networking-layer.md
extends Node

# ---------------------------------------------------------------------------
# Constants
# ---------------------------------------------------------------------------

const DEFAULT_PORT: int = 7777
## ENet max_clients counts remote peers only — the host is not counted.
## 9 remote + 1 host = 10 nodes total, matching GDD §7 (MAX_CLIENTS = 10).
const MAX_CLIENTS: int = 9
const TEAM_SWITCH_COOLDOWN: float = 3.0  # seconds — prevents rapid team-switching spam
const DISCOVERY_PORT: int = 7778          # UDP port for LAN host discovery
const DISCOVERY_INTERVAL: float = 2.0    # seconds between broadcast packets
const DISCOVERY_APP_ID: String = "strategyquest_v1"
const RECONNECT_INTERVAL_SEC: float = 2.0   # seconds between retry attempts
const RECONNECT_TIMEOUT_SEC: float  = 30.0  # total retry window before giving up

# ---------------------------------------------------------------------------
# Signals
# ---------------------------------------------------------------------------

signal server_started(port: int)
signal server_start_failed(error: String)
signal client_connected_to_server()
signal client_connection_failed()
signal client_disconnected_from_server()
signal peer_joined(peer_id: int)
signal peer_left(peer_id: int)
signal match_config_received(khoi_id: String)
signal player_ready_changed(session_id: String, is_ready: bool)
signal player_kicked(session_id: String)
signal match_starting()
signal countdown_tick(seconds_remaining: float)
signal countdown_cancelled()
signal match_started()
signal host_discovered(ip: String, port: int)  # Emitted on client when a LAN host is found
signal quiz_question_received(question_data: Dictionary, quiz_id: String, location_type: int)
signal quiz_result_received(quiz_id: String, is_correct: bool, correct_answer: String, explanation: String, wood: int, stone: int, iron: int)
signal quiz_active_changed(session_id: String, is_active: bool)
signal match_ended()
signal results_dismissed()
## Client-side reconnect lifecycle signals
signal reconnect_started()
signal reconnecting(attempt: int, max_attempts: int)
signal reconnect_failed()
signal snapshot_applied(new_match_state: int)

# ---------------------------------------------------------------------------
# State
# ---------------------------------------------------------------------------

## Maps peer_id → player_session_id for reconnect tracking.
var _peer_to_session: Dictionary = {}
## Maps player_session_id → peer_id.
var _session_to_peer: Dictionary = {}
## Persists display_names across GameState.reset() so subsequent matches can
## restore player data without requiring a new connection/rpc_register_player.
var _player_names: Dictionary = {}
## Server-side cooldown: session_id → unix timestamp of last team action.
var _team_switch_timestamps: Dictionary = {}

## UDP socket used by server to broadcast presence packets.
var _discovery_broadcaster: PacketPeerUDP = null
## UDP socket used by client to listen for presence packets.
var _discovery_scanner: PacketPeerUDP = null
var _discovery_broadcast_timer: float = 0.0
## Tracks IPs already reported this scan to avoid duplicate signals.
var _discovered_ips: Dictionary = {}

## Reconnect state (client-side only)
var _reconnect_address: String = ""
var _reconnect_port: int = DEFAULT_PORT
var _reconnect_timer: float = 0.0
var _reconnect_attempts: int = 0
var _reconnect_max_attempts: int = 0
## True after a successful connection — allows auto-retry on unexpected disconnect.
## Set to false on manual disconnect_from_server().
var _reconnect_enabled: bool = false

## Match ID shared between AntiCheat log and MatchLogger log for correlation.
var _current_match_id: String = ""
## Actual port the server is listening on — used by discovery broadcast.
## Stored here because host_game() accepts a custom port; DEFAULT_PORT must not be assumed.
var _active_port: int = DEFAULT_PORT

# ---------------------------------------------------------------------------
# Lifecycle
# ---------------------------------------------------------------------------

func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


func _process(delta: float) -> void:
	# Client: reconnect retry countdown
	if _reconnect_enabled and not multiplayer.is_server() and not multiplayer.has_multiplayer_peer():
		_reconnect_timer -= delta
		if _reconnect_timer <= 0.0:
			_do_reconnect_attempt()

	# Server: broadcast presence every DISCOVERY_INTERVAL seconds
	if _discovery_broadcaster != null:
		_discovery_broadcast_timer -= delta
		if _discovery_broadcast_timer <= 0.0:
			_discovery_broadcast_timer = DISCOVERY_INTERVAL
			_send_discovery_broadcast()

	# Client: poll for host presence packets
	if _discovery_scanner != null:
		while _discovery_scanner.get_available_packet_count() > 0:
			var packet := _discovery_scanner.get_packet()
			var sender_ip := _discovery_scanner.get_packet_ip()
			_handle_discovery_packet(packet, sender_ip)

# ---------------------------------------------------------------------------
# Public API — Host
# ---------------------------------------------------------------------------

## Start an ENet server. Returns OK or error code.
func host_game(port: int = DEFAULT_PORT, max_clients: int = MAX_CLIENTS) -> Error:
	_active_port = port
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, max_clients)
	if err != OK:
		server_start_failed.emit("Không thể mở port %d (lỗi %d)" % [port, err])
		return err
	multiplayer.multiplayer_peer = peer
	print("[NetworkManager] Server started on port %d" % port)
	start_host_discovery_broadcast()
	server_started.emit(port)
	return OK


## Gracefully stop the server and disconnect all clients.
func stop_server() -> void:
	if multiplayer.is_server():
		stop_host_discovery_broadcast()
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null
		_peer_to_session.clear()
		_session_to_peer.clear()
		_player_names.clear()

# ---------------------------------------------------------------------------
# Public API — Client
# ---------------------------------------------------------------------------

## Connect to a server. Returns OK or error code.
func join_game(address: String, port: int = DEFAULT_PORT) -> Error:
	_reconnect_address = address
	_reconnect_port    = port
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address, port)
	if err != OK:
		client_connection_failed.emit()
		return err
	multiplayer.multiplayer_peer = peer
	return OK


## Broadcast match config (khối thi) to all clients. Host calls from Pre-match Setup.
func broadcast_match_config(khoi_id: String) -> void:
	rpc_match_config_received.rpc(khoi_id)


## Disconnect from server (manual — disables auto-reconnect).
func disconnect_from_server() -> void:
	_reconnect_enabled = false
	if not multiplayer.is_server() and multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null

# ---------------------------------------------------------------------------
# Session mapping helpers
# ---------------------------------------------------------------------------

## Register peer → session mapping (called when player sends their session_id).
func register_session(peer_id: int, session_id: String) -> void:
	_peer_to_session[peer_id] = session_id
	_session_to_peer[session_id] = peer_id


func get_session_id(peer_id: int) -> String:
	return _peer_to_session.get(peer_id, "")


func get_peer_id(session_id: String) -> int:
	return _session_to_peer.get(session_id, -1)


func is_reconnect(session_id: String) -> bool:
	return session_id in _session_to_peer and GameState.players.has(session_id)


func _make_match_id() -> String:
	var dt := Time.get_datetime_dict_from_system()
	return "%04d%02d%02d_%02d%02d%02d" % [
		dt.get("year",   2026) as int,
		dt.get("month",  1)    as int,
		dt.get("day",    1)    as int,
		dt.get("hour",   0)    as int,
		dt.get("minute", 0)    as int,
		dt.get("second", 0)    as int,
	]


## Re-adds still-connected players to GameState.players after GameState.reset().
## GameState.reset() clears players but connections remain — _player_names persists
## display_names so subsequent matches have correct data without re-registration.
func _restore_players_after_reset() -> void:
	for session_id: String in _session_to_peer:
		if not GameState.players.has(session_id):
			var peer_id: int = _session_to_peer[session_id] as int
			var display_name: String = _player_names.get(session_id, session_id) as String
			GameState.add_player(session_id, display_name, peer_id)

# ---------------------------------------------------------------------------
# RPC: Client → Server (proposals — server validates before applying)
# ---------------------------------------------------------------------------

## Client sends their session_id immediately on connect.
@rpc("any_peer", "reliable")
func rpc_register_player(session_id: String, display_name: String) -> void:
	if not multiplayer.is_server():
		return
	var peer_id := multiplayer.get_remote_sender_id()
	if not AntiCheat.check_rpc(peer_id):
		return

	if is_reconnect(session_id):
		# Reconnect flow: restore existing player slot
		GameState.reconnect_player(session_id, peer_id)
		register_session(peer_id, session_id)
		rpc_receive_state_snapshot.rpc_id(peer_id, _build_snapshot())
		print("[NetworkManager] Player reconnected: %s" % session_id)
	else:
		# GDD Rule 3: reject new joins when match is no longer in LOBBY state.
		if GameState.match_state != GameState.MatchState.LOBBY:
			rpc_you_are_kicked.rpc_id(peer_id)
			return
		# New player
		register_session(peer_id, session_id)
		GameState.add_player(session_id, display_name, peer_id)
		_player_names[session_id] = display_name
		rpc_player_joined.rpc(session_id, display_name)


## Client proposes joining a team.
@rpc("any_peer", "reliable")
func rpc_request_join_team(team_id: int) -> void:
	if not multiplayer.is_server():
		return
	var peer_id := multiplayer.get_remote_sender_id()
	if not AntiCheat.check_rpc(peer_id):
		return
	var session_id := get_session_id(peer_id)
	if session_id.is_empty():
		return
	if _is_on_team_cooldown(session_id):
		return  # Silently drop — client-side cooldown prevents UI spam
	var old_team := (GameState.players.get(session_id, {}) as Dictionary).get(
		"team_id", GameState.TeamID.NONE) as GameState.TeamID
	var success := GameState.assign_team(session_id, team_id as GameState.TeamID)
	if success:
		_record_team_action(session_id)
		rpc_team_updated.rpc(team_id, GameState.teams[team_id as GameState.TeamID]["members"])
		if old_team != GameState.TeamID.NONE:
			rpc_team_updated.rpc(int(old_team), GameState.teams[old_team]["members"])


## Client proposes leaving their current team.
@rpc("any_peer", "reliable")
func rpc_request_leave_team() -> void:
	if not multiplayer.is_server():
		return
	var peer_id := multiplayer.get_remote_sender_id()
	if not AntiCheat.check_rpc(peer_id):
		return
	var session_id := get_session_id(peer_id)
	if session_id.is_empty():
		return
	if _is_on_team_cooldown(session_id):
		return
	var left_team := (GameState.players.get(session_id, {}) as Dictionary).get(
		"team_id", GameState.TeamID.NONE) as GameState.TeamID
	var success := GameState.leave_team(session_id)
	if success:
		_record_team_action(session_id)
		rpc_team_updated.rpc(int(left_team), GameState.teams[left_team]["members"])


## Client sets ready status.
@rpc("any_peer", "reliable")
func rpc_set_ready(is_ready: bool) -> void:
	if not multiplayer.is_server():
		return
	var peer_id := multiplayer.get_remote_sender_id()
	if not AntiCheat.check_rpc(peer_id):
		return
	var session_id := get_session_id(peer_id)
	if session_id.is_empty():
		return
	# Không set GameState trực tiếp — rpc_player_ready_updated (call_local) sẽ xử lý
	rpc_player_ready_updated.rpc(session_id, is_ready)


## Host kicks a player from lobby.
func kick_player(session_id: String) -> void:
	if not multiplayer.is_server():
		return
	var peer_id := get_peer_id(session_id)
	if peer_id == -1:
		return
	# Tell the kicked client first (so they can navigate away cleanly)
	rpc_you_are_kicked.rpc_id(peer_id)
	# Broadcast removal to all (call_local handles server-side GameState.remove_player)
	rpc_player_kicked_broadcast.rpc(session_id)
	# Clean up session mapping on server
	_peer_to_session.erase(peer_id)
	_session_to_peer.erase(session_id)


## Host starts the match — broadcast countdown to all clients.
func start_match() -> void:
	if not multiplayer.is_server():
		return
	QuestionDatabase.load_for_match(GameState.selected_khoi)
	# Re-populate GameState.players from _player_names after GameState.reset() (multi-match).
	_restore_players_after_reset()
	# Broadcast full players snapshot so clients have display_names before any action RPCs fire.
	rpc_sync_players_snapshot.rpc(GameState.players.duplicate(true))
	# Không set match_state trực tiếp — rpc_match_starting_broadcast (call_local) xử lý
	rpc_match_starting_broadcast.rpc()

# ---------------------------------------------------------------------------
# RPC: Server → Clients (authoritative state broadcasts)
# ---------------------------------------------------------------------------

## Broadcast to all clients that a player joined — clients add to their local GameState.
@rpc("authority", "reliable")
func rpc_player_joined(session_id: String, display_name: String) -> void:
	if not multiplayer.is_server():
		GameState.add_player(session_id, display_name, -1)  # peer_id unknown on clients


## Broadcast full players snapshot to all clients before match starts.
## Restores display_names cleared by GameState.reset() between matches so the
## event log never falls back to showing raw session_ids.
@rpc("authority", "reliable")
func rpc_sync_players_snapshot(players_snapshot: Dictionary) -> void:
	if multiplayer.is_server():
		return
	for session_id: String in players_snapshot:
		if not GameState.players.has(session_id):
			var p: Dictionary = players_snapshot[session_id] as Dictionary
			GameState.add_player(
				session_id,
				p.get("display_name", session_id) as String,
				-1
			)


## Broadcast team membership update — clients update state AND emit signal to refresh UI.
@rpc("authority", "reliable")
func rpc_team_updated(team_id: int, members: Array) -> void:
	if not multiplayer.is_server():
		GameState.teams[team_id as GameState.TeamID]["members"] = members
		GameState.team_updated.emit(team_id as GameState.TeamID)


## Send full state snapshot to a specific client (used on connect/reconnect).
@rpc("authority", "reliable")
func rpc_receive_state_snapshot(snapshot: Dictionary) -> void:
	if multiplayer.is_server():
		return
	_apply_snapshot(snapshot)
	snapshot_applied.emit(GameState.match_state)


## Broadcast match state change.
@rpc("authority", "reliable")
func rpc_match_state_changed(new_state: int) -> void:
	GameState.match_state = new_state as GameState.MatchState


## Broadcast match config from Pre-match Setup → all peers navigate to Lobby.
@rpc("authority", "call_local", "reliable")
func rpc_match_config_received(khoi_id: String) -> void:
	GameState.selected_khoi = khoi_id
	match_config_received.emit(khoi_id)


## Broadcast ready state change.
@rpc("authority", "call_local", "reliable")
func rpc_player_ready_updated(session_id: String, is_ready: bool) -> void:
	GameState.set_player_ready(session_id, is_ready)
	player_ready_changed.emit(session_id, is_ready)


## Tell a specific client they were kicked.
@rpc("authority", "reliable")
func rpc_you_are_kicked() -> void:
	# Client-side: navigate back to Startup
	player_kicked.emit("")


## Broadcast to all peers that a player was kicked.
@rpc("authority", "call_local", "reliable")
func rpc_player_kicked_broadcast(session_id: String) -> void:
	# Kicked client already handled navigation via rpc_you_are_kicked — skip to avoid
	# emitting player_kicked twice (once with "" and once with session_id).
	if not multiplayer.is_server() and GameState.my_session_id == session_id:
		return
	GameState.remove_player(session_id)
	player_kicked.emit(session_id)


## Broadcast match starting — all clients load questions and go to Countdown.
@rpc("authority", "call_local", "reliable")
func rpc_match_starting_broadcast() -> void:
	GameState.match_state = GameState.MatchState.COUNTDOWN
	match_starting.emit()


## Server → clients: countdown tick (unreliable — display sync only).
## Intentionally no call_local: server drives its own countdown in Countdown._process(),
## not through this RPC. Only remote clients need the sync.
@rpc("authority", "unreliable")
func rpc_countdown_tick(seconds_remaining: float) -> void:
	if multiplayer.is_server():
		return
	countdown_tick.emit(seconds_remaining)


## Server → all: countdown was cancelled by host — return to Lobby.
@rpc("authority", "call_local", "reliable")
func rpc_countdown_cancelled() -> void:
	GameState.match_state = GameState.MatchState.LOBBY
	countdown_cancelled.emit()


## Server → all: countdown finished — transition to PLAYING and start match timer.
@rpc("authority", "call_local", "reliable")
func rpc_match_started() -> void:
	if multiplayer.is_server():
		TimerManager.start_match_timer()
		MapManager.reset()
		ResourceManager.reset()
		CombatSystem.reset()
		WeaponDefenseSystem.initialize_match()  # distributes tokens + clears inventories
		OccupancySystem.initialize_match()      # reset per-castle tick timers
		SpawnPlacement.initialize([GameState.TeamID.RED, GameState.TeamID.BLUE, GameState.TeamID.YELLOW])
		_current_match_id = _make_match_id()
		AntiCheat.initialize_match(_current_match_id)
		MatchLogger.initialize_match(_current_match_id)
	# SpawnPlacement.initialize() must complete before match_state → PLAYING fires
	# match_state_changed signal triggers MovementSystem._reset_all_players() synchronously
	GameState.match_state = GameState.MatchState.PLAYING
	match_started.emit()


## Host: pause match — broadcast to all clients.
func pause_match() -> void:
	if not multiplayer.is_server():
		return
	rpc_match_paused_broadcast.rpc()


## Host: resume match — broadcast to all clients.
func resume_match() -> void:
	if not multiplayer.is_server():
		return
	rpc_match_resumed_broadcast.rpc()


@rpc("authority", "call_local", "reliable")
func rpc_match_paused_broadcast() -> void:
	GameState.match_state = GameState.MatchState.PAUSED
	TimerManager.pause_timers()


@rpc("authority", "call_local", "reliable")
func rpc_match_resumed_broadcast() -> void:
	GameState.match_state = GameState.MatchState.PLAYING
	TimerManager.resume_timers()


## Host: end match — stops timer and transitions all clients to RESULTS state.
func end_match() -> void:
	if not multiplayer.is_server():
		return
	TimerManager.stop_match_timer()
	OccupancySystem.finalize_match()  # partial gold for elapsed tick at match end
	AntiCheat.finalize_match()        # flush cheat log to disk
	MatchLogger.finalize_match()      # write match_YYYYMMDD_HHMMSS.json
	ScoringRanking.broadcast_results()  # compute final ranking + emit results_ready on all clients
	AnimationManager.cancel_all()       # clear all in-flight animations before RESULTS screen
	rpc_match_ended_broadcast.rpc()


@rpc("authority", "call_local", "reliable")
func rpc_match_ended_broadcast() -> void:
	GameState.match_state = GameState.MatchState.RESULTS
	match_ended.emit()


## Host: dismiss RESULTS screen — resets state and returns all clients to Lobby.
func dismiss_results() -> void:
	if not multiplayer.is_server():
		return
	rpc_results_dismissed_broadcast.rpc()


@rpc("authority", "call_local", "reliable")
func rpc_results_dismissed_broadcast() -> void:
	GameState.reset()
	TimerManager.reset()
	results_dismissed.emit()

# ---------------------------------------------------------------------------
# Snapshot build / apply
# ---------------------------------------------------------------------------

func _build_snapshot() -> Dictionary:
	return {
		"match_state":    GameState.match_state,
		"selected_khoi":  GameState.selected_khoi,
		"players":        GameState.players.duplicate(true),
		"teams":          _serialize_teams(),
		"gold": {
			GameState.TeamID.RED:    GameState.gold[GameState.TeamID.RED],
			GameState.TeamID.BLUE:   GameState.gold[GameState.TeamID.BLUE],
			GameState.TeamID.YELLOW: GameState.gold[GameState.TeamID.YELLOW],
		},
		"resources": {
			"wood":  ResourceManager.wood.duplicate(),
			"stone": ResourceManager.stone.duplicate(),
			"iron":  ResourceManager.iron.duplicate(),
		},
		"weapon_defense": WeaponDefenseSystem.serialize_for_snapshot(),
		"castle_owners":  MapManager.castle_owners.duplicate(),
		# Timer state — allows reconnected client to display correct time immediately
		# instead of waiting up to SYNC_INTERVAL (2s) for next rpc_sync_match_timer.
		# GDD EC1: "Reconnect khi PLAYING → nhận snapshot với match_elapsed đúng"
		"timer": {
			"match_time_remaining": TimerManager.match_time_remaining,
			"match_timer_state":    int(TimerManager.match_timer_state),
		},
	}


func _serialize_teams() -> Dictionary:
	var result: Dictionary = {}
	for team_id: GameState.TeamID in GameState.teams:
		result[team_id] = GameState.teams[team_id].duplicate(true)
	return result


func _apply_snapshot(snapshot: Dictionary) -> void:
	GameState.match_state   = snapshot.get("match_state", GameState.MatchState.LOBBY)
	GameState.selected_khoi = snapshot.get("selected_khoi", "")
	GameState.players       = snapshot.get("players", {})
	GameState.gold          = snapshot.get("gold", {
		GameState.TeamID.RED:    0,
		GameState.TeamID.BLUE:   0,
		GameState.TeamID.YELLOW: 0,
	})
	var teams_data: Dictionary = snapshot.get("teams", {})
	for team_id: int in teams_data:
		GameState.teams[team_id as GameState.TeamID] = teams_data[team_id]

	# Restore resource pools
	var res: Dictionary = snapshot.get("resources", {}) as Dictionary
	if not res.is_empty():
		ResourceManager.wood  = res.get("wood",  ResourceManager.wood)  as Dictionary
		ResourceManager.stone = res.get("stone", ResourceManager.stone) as Dictionary
		ResourceManager.iron  = res.get("iron",  ResourceManager.iron)  as Dictionary

	# Restore castle owners — emit signal so MapRenderer refreshes castle colours on reconnect.
	var owners: Dictionary = snapshot.get("castle_owners", {}) as Dictionary
	for castle_id: String in owners:
		var owner := owners[castle_id] as GameState.TeamID
		MapManager.castle_owners[castle_id] = owner
		MapManager.castle_ownership_changed.emit(castle_id, owner)

	# Restore weapon/defense/token state
	var wd: Dictionary = snapshot.get("weapon_defense", {}) as Dictionary
	if not wd.is_empty():
		WeaponDefenseSystem.apply_snapshot(wd)

	# Restore timer state — GDD EC1: client displays correct time immediately on reconnect.
	# Client sets match_time_remaining + timer state directly (no server check needed).
	# rpc_sync_match_timer will correct any drift within SYNC_INTERVAL (2s).
	var timer_data: Dictionary = snapshot.get("timer", {}) as Dictionary
	if not timer_data.is_empty():
		TimerManager.match_time_remaining = timer_data.get(
			"match_time_remaining", TimerManager.MATCH_DURATION) as float
		TimerManager.match_timer_state = timer_data.get(
			"match_timer_state", TimerManager.TimerState.IDLE) as TimerManager.TimerState
		TimerManager.match_timer_updated.emit(TimerManager.match_time_remaining)

# ---------------------------------------------------------------------------
# Peer event handlers
# ---------------------------------------------------------------------------

func _on_peer_connected(peer_id: int) -> void:
	print("[NetworkManager] Peer connected: %d" % peer_id)
	peer_joined.emit(peer_id)


func _on_peer_disconnected(peer_id: int) -> void:
	push_warning("[NetworkManager] Peer disconnected: %d" % peer_id)
	var session_id := get_session_id(peer_id)
	if not session_id.is_empty():
		GameState.mark_player_disconnected(session_id)
		_peer_to_session.erase(peer_id)
		# _session_to_peer[session_id] is intentionally NOT erased here.
		# is_reconnect() uses it to match a returning player to their slot (GDD EC5).
	peer_left.emit(peer_id)


func _on_connected_to_server() -> void:
	print("[NetworkManager] Connected to server")
	_reconnect_enabled  = true
	_reconnect_attempts = 0
	_reconnect_timer    = 0.0
	client_connected_to_server.emit()


func _on_connection_failed() -> void:
	push_warning("[NetworkManager] Connection failed")
	multiplayer.multiplayer_peer = null
	if _reconnect_enabled and not _reconnect_address.is_empty():
		# Part of a retry sequence — schedule next attempt
		_reconnect_timer = RECONNECT_INTERVAL_SEC
	else:
		client_connection_failed.emit()


func _on_server_disconnected() -> void:
	push_warning("[NetworkManager] Server disconnected")
	multiplayer.multiplayer_peer = null
	if _reconnect_enabled and not _reconnect_address.is_empty():
		_reconnect_max_attempts = int(RECONNECT_TIMEOUT_SEC / RECONNECT_INTERVAL_SEC)
		_reconnect_attempts     = 0
		_reconnect_timer        = 0.0  # first attempt immediately
		reconnect_started.emit()
	else:
		client_disconnected_from_server.emit()

## Execute one reconnect attempt. Called by _process when timer fires.
func _do_reconnect_attempt() -> void:
	_reconnect_attempts += 1
	if _reconnect_attempts > _reconnect_max_attempts:
		_reconnect_enabled = false
		reconnect_failed.emit()
		client_disconnected_from_server.emit()
		return
	reconnecting.emit(_reconnect_attempts, _reconnect_max_attempts)
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(_reconnect_address, _reconnect_port)
	if err != OK:
		multiplayer.multiplayer_peer = null
		_reconnect_timer = RECONNECT_INTERVAL_SEC
	else:
		multiplayer.multiplayer_peer = peer
		# Wait for _on_connected_to_server or _on_connection_failed

# ---------------------------------------------------------------------------
# LAN Discovery — server broadcasts, client scans
# ---------------------------------------------------------------------------

## Server: start broadcasting presence on LAN so clients can auto-discover.
func start_host_discovery_broadcast() -> void:
	if _discovery_broadcaster != null:
		return
	_discovery_broadcaster = PacketPeerUDP.new()
	_discovery_broadcaster.set_broadcast_enabled(true)
	var err := _discovery_broadcaster.bind(0)  # any ephemeral port
	if err != OK:
		push_warning("[NetworkManager] Discovery broadcast bind failed: %d" % err)
		_discovery_broadcaster = null
		return
	var conn_err := _discovery_broadcaster.connect_to_host("255.255.255.255", DISCOVERY_PORT)
	if conn_err != OK:
		push_warning("[NetworkManager] Discovery connect_to_host failed: %d" % conn_err)
	_discovery_broadcast_timer = 0.0  # broadcast immediately on first _process


## Server: stop broadcasting.
func stop_host_discovery_broadcast() -> void:
	if _discovery_broadcaster != null:
		_discovery_broadcaster.close()
		_discovery_broadcaster = null


## Client: start listening for host presence packets. Emits host_discovered signal.
func start_discovery_scan() -> void:
	stop_discovery_scan()
	_discovered_ips.clear()
	_discovery_scanner = PacketPeerUDP.new()
	var err := _discovery_scanner.bind(DISCOVERY_PORT)
	if err != OK:
		push_warning("[NetworkManager] Discovery scan bind failed on port %d: %d" % [DISCOVERY_PORT, err])
		_discovery_scanner = null


## Client: stop listening for host presence packets.
func stop_discovery_scan() -> void:
	if _discovery_scanner != null:
		_discovery_scanner.close()
		_discovery_scanner = null


func _send_discovery_broadcast() -> void:
	if _discovery_broadcaster == null:
		return
	var payload := JSON.stringify({
		"app": DISCOVERY_APP_ID,
		"port": _active_port,
	})
	_discovery_broadcaster.put_packet(payload.to_utf8_buffer())


func _handle_discovery_packet(packet: PackedByteArray, sender_ip: String) -> void:
	var text := packet.get_string_from_utf8()
	var parsed: Variant = JSON.parse_string(text)
	if not parsed is Dictionary:
		return
	if (parsed as Dictionary).get("app", "") != DISCOVERY_APP_ID:
		return
	if sender_ip in _discovered_ips:
		return  # already reported this host
	_discovered_ips[sender_ip] = true
	var port: int = (parsed as Dictionary).get("port", DEFAULT_PORT)
	host_discovered.emit(sender_ip, port)

# ---------------------------------------------------------------------------
# Team-switch cooldown helpers (server-only)
# ---------------------------------------------------------------------------

func _is_on_team_cooldown(session_id: String) -> bool:
	if not session_id in _team_switch_timestamps:
		return false
	var elapsed := Time.get_unix_time_from_system() - (_team_switch_timestamps[session_id] as float)
	return elapsed < TEAM_SWITCH_COOLDOWN


func _record_team_action(session_id: String) -> void:
	_team_switch_timestamps[session_id] = Time.get_unix_time_from_system()
