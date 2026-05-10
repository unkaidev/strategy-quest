## ResourceManager — Team resource pools (Wood, Stone, Iron) + Gold tick.
## Gold tick: server fires every GOLD_TICK_INTERVAL seconds while PLAYING,
## adds GOLD_PER_CASTLE × castles_owned to each team's gold (via GameState).
## Wood/Stone/Iron awarded by Quiz System (S2-2) via add_resources().
## All pools are perfect information — all teams see all values (GDD §3 Rule 1).
## See: design/gdd/resource-management.md
extends Node

# ---------------------------------------------------------------------------
# Constants — Tuning Knobs (see resource-management.md §7)
# ---------------------------------------------------------------------------

const GOLD_PER_CASTLE: int      = 5    # Gold awarded per castle per tick
const GOLD_TICK_INTERVAL: float = 30.0 # Seconds between gold ticks
const WOOD_PER_QUIZ: int        = 30   # Wood reward for correct quiz answer
const STONE_PER_QUIZ: int       = 15   # Stone reward for correct quiz answer
const IRON_PER_QUIZ: int        = 5    # Iron reward for correct quiz answer

# ---------------------------------------------------------------------------
# Signals
# ---------------------------------------------------------------------------

## Emitted when wood/stone/iron changes for a team. Clients and UI subscribe.
signal resources_changed(team_id: GameState.TeamID, wood: int, stone: int, iron: int)
## Emitted each time the 30-second gold tick fires (server-side only).
signal gold_tick_fired()

# ---------------------------------------------------------------------------
# State — Wood/Stone/Iron pools per team (Gold lives in GameState)
# ---------------------------------------------------------------------------

var wood: Dictionary = {
	GameState.TeamID.RED:    0,
	GameState.TeamID.BLUE:   0,
	GameState.TeamID.YELLOW: 0,
}

var stone: Dictionary = {
	GameState.TeamID.RED:    0,
	GameState.TeamID.BLUE:   0,
	GameState.TeamID.YELLOW: 0,
}

var iron: Dictionary = {
	GameState.TeamID.RED:    0,
	GameState.TeamID.BLUE:   0,
	GameState.TeamID.YELLOW: 0,
}

var _tick_accumulator: float = 0.0

# ---------------------------------------------------------------------------
# Lifecycle
# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not multiplayer.is_server():
		return
	if GameState.match_state != GameState.MatchState.PLAYING:
		return

	_tick_accumulator += delta
	if _tick_accumulator >= GOLD_TICK_INTERVAL:
		_tick_accumulator -= GOLD_TICK_INTERVAL
		_do_gold_tick()

# ---------------------------------------------------------------------------
# Public API
# ---------------------------------------------------------------------------

## Award wood/stone/iron to a team. Server calls this when quiz answered correctly.
## RPC-syncs the new values to all clients.
func add_resources(team_id: GameState.TeamID, wood_gain: int, stone_gain: int, iron_gain: int) -> void:
	if not multiplayer.is_server():
		push_error("[ResourceManager] add_resources must be called on server")
		return
	if team_id == GameState.TeamID.NONE:
		push_error("[ResourceManager] add_resources called with TeamID.NONE")
		return
	wood[team_id]  += wood_gain
	stone[team_id] += stone_gain
	iron[team_id]  += iron_gain
	# Emit on server immediately — not via call_local to avoid implicit coupling
	resources_changed.emit(team_id, wood[team_id], stone[team_id], iron[team_id])
	rpc_sync_resources.rpc(int(team_id), wood[team_id], stone[team_id], iron[team_id])


## Deduct wood/stone/iron from a team. Called by WeaponDefenseSystem on purchase approval.
## Returns false if insufficient — caller must validate with get_resources() first.
func deduct_resources(team_id: GameState.TeamID, wood_cost: int, stone_cost: int, iron_cost: int) -> bool:
	if not multiplayer.is_server():
		push_error("[ResourceManager] deduct_resources must be called on server")
		return false
	if team_id == GameState.TeamID.NONE:
		push_error("[ResourceManager] deduct_resources called with TeamID.NONE")
		return false
	if wood[team_id] < wood_cost or stone[team_id] < stone_cost or iron[team_id] < iron_cost:
		return false
	wood[team_id]  -= wood_cost
	stone[team_id] -= stone_cost
	iron[team_id]  -= iron_cost
	resources_changed.emit(team_id, wood[team_id], stone[team_id], iron[team_id])
	rpc_sync_resources.rpc(int(team_id), wood[team_id], stone[team_id], iron[team_id])
	return true


## Returns a snapshot of all three resource amounts for a team.
func get_resources(team_id: GameState.TeamID) -> Dictionary:
	return {
		"wood":  wood.get(team_id, 0) as int,
		"stone": stone.get(team_id, 0) as int,
		"iron":  iron.get(team_id, 0) as int,
	}


## Track W+S+I earned by a player for purchase initiator selection.
## Gold is excluded (resource-management.md §Formula 7).
## Server-only — player_contribution is not synced to clients.
##
## Example:
##   ResourceManager.add_contribution(session_id, wood, stone, iron)
func add_contribution(player_id: String, wood_gain: int, stone_gain: int, iron_gain: int) -> void:
	if not multiplayer.is_server():
		push_error("[ResourceManager] add_contribution must be called on server")
		return
	if not GameState.player_contribution.has(player_id):
		GameState.player_contribution[player_id] = 0
	GameState.player_contribution[player_id] = \
		(GameState.player_contribution[player_id] as int) + wood_gain + stone_gain + iron_gain


## Returns the session_id with highest cumulative W+S+I contribution this match.
## Tie-break: lexicographic min(session_id) — deterministic across all server instances.
## Returns "" if no players have contributed yet.
##
## Example:
##   var initiator := ResourceManager.get_highest_contributor()
func get_highest_contributor() -> String:
	var best_id: String = ""
	var best_score: int = -1
	for player_id: String in GameState.player_contribution:
		var score: int = GameState.player_contribution[player_id] as int
		var is_higher: bool = score > best_score
		var is_tie_winner: bool = score == best_score and \
			(best_id.is_empty() or player_id < best_id)
		if is_higher or is_tie_winner:
			best_score = score
			best_id = player_id
	return best_id


## Reset all pools and tick accumulator. Call at match reset (RESULTS → LOBBY).
func reset() -> void:
	for team_id: GameState.TeamID in wood:
		wood[team_id]  = 0
		stone[team_id] = 0
		iron[team_id]  = 0
	_tick_accumulator = 0.0

# ---------------------------------------------------------------------------
# Private — Gold tick
# ---------------------------------------------------------------------------

func _do_gold_tick() -> void:
	var any_gain: bool = false
	for team_id: GameState.TeamID in [GameState.TeamID.RED, GameState.TeamID.BLUE, GameState.TeamID.YELLOW]:
		var castle_count: int = MapManager.get_castles_owned_by(team_id).size()
		if castle_count == 0:
			continue
		any_gain = true
		var gain: int = GOLD_PER_CASTLE * castle_count
		GameState.add_gold(team_id, gain)
		# Sync absolute value to clients — avoids accumulation drift
		rpc_sync_gold.rpc(int(team_id), GameState.gold[team_id] as int)
	if any_gain:
		gold_tick_fired.emit()

# ---------------------------------------------------------------------------
# RPC: Server → all clients
# ---------------------------------------------------------------------------

## Sync gold absolute value from server. Reliable — gold changes at most once
## every 30s so bandwidth cost is negligible; loss would cause 30s display error.
@rpc("authority", "reliable")
func rpc_sync_gold(team_id: int, new_amount: int) -> void:
	if multiplayer.is_server():
		return
	GameState.set_gold(team_id as GameState.TeamID, new_amount)


## Sync wood/stone/iron absolute values from server. Reliable — resource
## changes are infrequent and must not be lost.
## No call_local: server emits resources_changed directly in add_resources().
@rpc("authority", "reliable")
func rpc_sync_resources(team_id: int, new_wood: int, new_stone: int, new_iron: int) -> void:
	if multiplayer.is_server():
		return
	wood[team_id as GameState.TeamID]  = new_wood
	stone[team_id as GameState.TeamID] = new_stone
	iron[team_id as GameState.TeamID]  = new_iron
	resources_changed.emit(team_id as GameState.TeamID, new_wood, new_stone, new_iron)
