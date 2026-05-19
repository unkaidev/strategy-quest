## MovementSystem — Per-player energy pool and server-authoritative move validation.
## Energy: ENERGY_PER_TURN resets to full after each committed move (per-turn model).
## Cost: manhattan_distance(from, to) × terrain_mult(destination).
## Vault (10,11) costs 9 EP from castle_gold — always exceeds ENERGY_PER_TURN=8.
## See: design/gdd/movement-system.md
extends Node

# ---------------------------------------------------------------------------
# Constants — Tuning knobs (movement-system.md §7)
# ---------------------------------------------------------------------------

## EP granted at the start of each turn (resets after every committed move).
const ENERGY_PER_TURN: int = 8
## EP threshold below which the UI shows a low-energy warning.
const ENERGY_WARNING_THRESHOLD: int = 2

## Per-tile cost multipliers (applied to manhattan_distance in _edge_cost).
const TERRAIN_MULT_PLAIN:    float = 1.0
const TERRAIN_MULT_FOREST:   float = 1.2
const TERRAIN_MULT_MOUNTAIN: float = 1.3

# ---------------------------------------------------------------------------
# Signals
# ---------------------------------------------------------------------------

## Emitted on ALL peers when a player's energy changes.
signal energy_updated(player_id: String, energy: float)
## Emitted on ALL peers when a player's position changes.
signal position_updated(player_id: String, location_id: String)
## Server: emitted with session_id. Client: emitted with "" via rpc_move_rejected.
signal move_rejected(player_id: String, reason: String)
## Emitted on ALL peers when a player's turn energy resets (move committed).
signal turn_reset(player_id: String)

# ---------------------------------------------------------------------------
# State — server-authoritative, synced to clients via RPC
# ---------------------------------------------------------------------------

## { player_session_id: float } — energy remaining this match.
var _energy: Dictionary = {}
## { player_session_id: String } — current location_id, "" = pre-match / at spawn.
var _position: Dictionary = {}

# ---------------------------------------------------------------------------
# Lifecycle
# ---------------------------------------------------------------------------

func _ready() -> void:
	GameState.match_state_changed.connect(_on_match_state_changed)
	GameState.player_joined.connect(_on_player_joined)


func _on_player_joined(player_id: String) -> void:
	_energy[player_id] = 0.0  # Energy activates only on PLAYING
	_position[player_id] = ""


func _on_match_state_changed(new_state: GameState.MatchState) -> void:
	if new_state == GameState.MatchState.PLAYING and multiplayer.is_server():
		_reset_all_players()

# ---------------------------------------------------------------------------
# Public API
# ---------------------------------------------------------------------------

## Returns current energy for a player (0.0 if unknown).
##
## Example:
##   var e := MovementSystem.get_energy(session_id)
func get_energy(player_id: String) -> float:
	return _energy.get(player_id, 0.0) as float


## Returns current location_id for a player ("" if not yet positioned).
##
## Example:
##   var loc := MovementSystem.get_position(session_id)
func get_position(player_id: String) -> String:
	return _position.get(player_id, "") as String


## Server-only: validate a move proposal WITHOUT committing.
## Returns true if move is valid (path exists, energy sufficient).
## Does NOT deduct energy or update position — call commit_move() after quiz passes.
##
## Example:
##   if MovementSystem.check_move_valid(session_id, "resource_wood1"):
##       QuizSystem.start_for_player(...)
func check_move_valid(session_id: String, target_id: String) -> bool:
	if not multiplayer.is_server():
		push_error("[MovementSystem] check_move_valid must be called on server")
		return false

	if GameState.match_state != GameState.MatchState.PLAYING:
		_reject(session_id, "match_not_playing")
		return false

	if not MapManager.all_locations().has(target_id):
		_reject(session_id, "invalid_location")
		return false

	var from_id: String = _position.get(session_id, "") as String
	if from_id == target_id:
		_reject(session_id, "already_at_location")
		return false

	var path_cost := _dijkstra_cost(from_id, target_id)
	if path_cost < 0.0:
		_reject(session_id, "no_path")
		return false

	var current_energy: float = _energy.get(session_id, 0.0) as float
	if current_energy < path_cost:
		_reject(session_id, "insufficient_energy")
		return false

	return true


## Server-only: commit a previously validated move (deduct energy, update position,
## then reset energy to ENERGY_PER_TURN for the next turn).
## Must be called only after check_move_valid() returned true for the same session+target.
##
## Example:
##   MovementSystem.commit_move(session_id, "resource_wood1")
func commit_move(session_id: String, target_id: String) -> void:
	if not multiplayer.is_server():
		push_error("[MovementSystem] commit_move must be called on server")
		return
	var from_id: String = _position.get(session_id, "") as String
	var path_cost := _dijkstra_cost(from_id, target_id)
	var current_energy: float = _energy.get(session_id, 0.0) as float
	# Sync the move with post-deduction energy, then immediately reset to full turn energy.
	rpc_sync_move.rpc(session_id, target_id, current_energy - path_cost)
	rpc_reset_turn_energy.rpc(session_id, float(ENERGY_PER_TURN))


## Server-only: validate and execute a move proposal atomically (for castle moves).
## Returns true on approval (energy deducted, position updated, all clients synced).
## Returns false on rejection (move_rejected emitted, peer notified).
## For resource/vault moves, use check_move_valid() + commit_move() to gate on quiz result.
##
## Example:
##   var ok := MovementSystem.validate_move(session_id, "castle_red")
func validate_move(session_id: String, target_id: String) -> bool:
	if not check_move_valid(session_id, target_id):
		return false
	commit_move(session_id, target_id)
	return true


## Preview the Dijkstra path cost between two locations (server or client, read-only).
## Returns -1.0 if no path exists.
##
## Example:
##   var cost := MovementSystem.get_path_cost("castle_red", "resource_wood1")
func get_path_cost(from_id: String, to_id: String) -> float:
	return _dijkstra_cost(from_id, to_id)


## Reset all per-player state. Call at match reset (RESULTS → LOBBY).
func reset() -> void:
	_energy.clear()
	_position.clear()

# ---------------------------------------------------------------------------
# Private — Dijkstra on location graph
# ---------------------------------------------------------------------------
# Graph: 10 named LOCATIONS as nodes, fully connected (complete graph).
# Edge cost A → B = manhattan_distance(A, B) × terrain_mult(B).
# In a complete graph with distance-based costs the triangle inequality guarantees
# the direct hop is always cheapest — Dijkstra effectively returns the direct cost.
# Keeping Dijkstra preserves the API and allows future partial-graph restrictions.

func _dijkstra_cost(from_id: String, to_id: String) -> float:
	if from_id == to_id:
		return 0.0

	var all_locs: Dictionary = MapManager.all_locations()
	# Resolve "" position (pre-match or spawn) to the first plain location as fallback.
	var start_id: String = from_id if all_locs.has(from_id) else _first_plain_location(all_locs)
	if start_id.is_empty() or not all_locs.has(to_id):
		return -1.0

	var dist: Dictionary = {}
	var visited: Dictionary = {}
	for loc_id: String in all_locs:
		dist[loc_id] = INF
	dist[start_id] = 0.0

	for _i: int in range(all_locs.size()):
		var u: String = _pick_min(dist, visited)
		if u.is_empty():
			break
		if u == to_id:
			var d: float = dist[to_id] as float
			return d if d < INF else -1.0
		visited[u] = true

		var u_data: Dictionary = all_locs[u] as Dictionary
		for v: String in all_locs:
			if visited.has(v):
				continue
			var v_data: Dictionary = all_locs[v] as Dictionary
			var new_dist: float = (dist[u] as float) + _edge_cost(u_data, v_data)
			if new_dist < (dist[v] as float):
				dist[v] = new_dist

	var final_dist: float = dist.get(to_id, INF) as float
	return final_dist if final_dist < INF else -1.0


func _pick_min(dist: Dictionary, visited: Dictionary) -> String:
	var best: String = ""
	var best_cost: float = INF
	for loc_id: String in dist:
		if visited.has(loc_id):
			continue
		var cost: float = dist[loc_id] as float
		if cost < best_cost:
			best_cost = cost
			best = loc_id
	return best


func _edge_cost(from_data: Dictionary, to_data: Dictionary) -> float:
	var dx: int = abs((from_data["grid_x"] as int) - (to_data["grid_x"] as int))
	var dy: int = abs((from_data["grid_y"] as int) - (to_data["grid_y"] as int))
	return float(dx + dy) * _terrain_mult(to_data["terrain"] as MapManager.TerrainType)


func _terrain_mult(terrain: MapManager.TerrainType) -> float:
	match terrain:
		MapManager.TerrainType.PLAIN:    return TERRAIN_MULT_PLAIN
		MapManager.TerrainType.FOREST:   return TERRAIN_MULT_FOREST
		MapManager.TerrainType.MOUNTAIN: return TERRAIN_MULT_MOUNTAIN
		_:                               return TERRAIN_MULT_PLAIN


func _first_plain_location(all_locs: Dictionary = {}) -> String:
	var locs: Dictionary = all_locs if not all_locs.is_empty() else MapManager.all_locations()
	for loc_id: String in locs:
		var data: Dictionary = locs[loc_id] as Dictionary
		if (data["terrain"] as MapManager.TerrainType) == MapManager.TerrainType.PLAIN:
			return loc_id
	return ""

# ---------------------------------------------------------------------------
# Private — Reset / initialization
# ---------------------------------------------------------------------------

func _reset_all_players() -> void:
	var team_slot_index: Dictionary = {}  # int(TeamID) → next slot index
	for player_id: String in GameState.players:
		_energy[player_id] = float(ENERGY_PER_TURN)
		var player_data: Dictionary = GameState.players[player_id] as Dictionary
		var team_id: GameState.TeamID = \
			player_data.get("team_id", GameState.TeamID.NONE) as GameState.TeamID
		var slot: int = team_slot_index.get(int(team_id), 0)
		team_slot_index[int(team_id)] = slot + 1
		_position[player_id] = _player_spawn(team_id, slot)
	# Sync full state to all clients; call_local applies it on server too.
	rpc_sync_all.rpc(_energy.duplicate(), _position.duplicate())


func _player_spawn(team_id: GameState.TeamID, slot: int) -> String:
	var loc: String = SpawnPlacement.get_player_spawn_location_id(team_id, slot)
	if not loc.is_empty():
		return loc
	return _first_plain_location()


func _reject(session_id: String, reason: String) -> void:
	move_rejected.emit(session_id, reason)
	var player_data: Dictionary = GameState.players.get(session_id, {}) as Dictionary
	var peer_id: int = player_data.get("peer_id", -1) as int
	if peer_id > 1:
		rpc_move_rejected.rpc_id(peer_id, reason)

# ---------------------------------------------------------------------------
# RPC: Server → all clients
# ---------------------------------------------------------------------------

## Sync a single move result to all peers. call_local updates server state too.
@rpc("authority", "call_local", "reliable")
func rpc_sync_move(player_id: String, location_id: String, new_energy: float) -> void:
	_position[player_id] = location_id
	_energy[player_id] = new_energy
	position_updated.emit(player_id, location_id)
	energy_updated.emit(player_id, new_energy)


## Sync full energy+position snapshot (match start). call_local for server consistency.
@rpc("authority", "call_local", "reliable")
func rpc_sync_all(energies: Dictionary, positions: Dictionary) -> void:
	_energy = energies
	_position = positions
	for player_id: String in positions:
		position_updated.emit(player_id, positions[player_id] as String)
	for player_id: String in energies:
		energy_updated.emit(player_id, energies[player_id] as float)


## Notify a specific peer that their move was rejected.
@rpc("authority", "reliable")
func rpc_move_rejected(reason: String) -> void:
	if multiplayer.is_server():
		return
	move_rejected.emit("", reason)


## Reset a player's energy to full turn budget after their move completes.
## call_local so server state also updates; fires turn_reset signal on all peers.
@rpc("authority", "call_local", "reliable")
func rpc_reset_turn_energy(player_id: String, new_energy: float) -> void:
	_energy[player_id] = new_energy
	energy_updated.emit(player_id, new_energy)
	turn_reset.emit(player_id)
