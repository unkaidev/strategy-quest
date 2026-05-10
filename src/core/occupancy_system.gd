## OccupancySystem — Partial gold credit on castle capture and match end.
## Tracks per-castle elapsed time since last gold tick so income is fair across
## ownership changes. Full 30s tick gold is handled by ResourceManager; this
## system fills the two gaps not covered there:
##   1. Partial gold to new owner when castle captured mid-tick (GDD Formula 2)
##   2. Partial gold to all owners when match ends mid-tick (GDD Edge Case 3)
##   3. Final score query with tie-break data for Results screen
## Server-authoritative: all gold mutations on server, synced via RPC (absolute).
## See: design/gdd/occupancy-system.md
extends Node

# ---------------------------------------------------------------------------
# Constants — must match ResourceManager values
# ---------------------------------------------------------------------------

const GOLD_PER_CASTLE: int      = 5     ## Gold per castle per tick — mirrors ResourceManager
const GOLD_TICK_INTERVAL: float = 30.0  ## Tick interval in seconds — mirrors ResourceManager

# ---------------------------------------------------------------------------
# Signals
# ---------------------------------------------------------------------------

## Emitted on all peers when partial gold is awarded (capture or match end).
## UI can subscribe to display a "+N gold" feedback flash.
signal partial_gold_awarded(team_id: GameState.TeamID, amount: int, reason: String)

# ---------------------------------------------------------------------------
# State — server-only
# ---------------------------------------------------------------------------

## Seconds elapsed since last gold tick per castle.
## Reset on ResourceManager.gold_tick_fired and when a castle is captured.
## { castle_id: float }
var _elapsed_since_tick: Dictionary = {}

# ---------------------------------------------------------------------------
# Lifecycle
# ---------------------------------------------------------------------------

func _ready() -> void:
	_reset_tick_timers()
	ResourceManager.gold_tick_fired.connect(_on_gold_tick_fired)
	CombatSystem.castle_captured.connect(_on_castle_captured)


## Accumulate elapsed time per castle (server only, while PLAYING).
## Zero allocations — iterates pre-allocated _elapsed_since_tick dictionary.
func _process(delta: float) -> void:
	if not multiplayer.is_server():
		return
	if GameState.match_state != GameState.MatchState.PLAYING:
		return
	for castle_id: String in _elapsed_since_tick:
		_elapsed_since_tick[castle_id] = (_elapsed_since_tick[castle_id] as float) + delta

# ---------------------------------------------------------------------------
# Match Init / Reset
# ---------------------------------------------------------------------------

## Called by NetworkManager at match start (server only).
## Resets per-castle tick timers — all castles start fresh.
func initialize_match() -> void:
	if not multiplayer.is_server():
		return
	_reset_tick_timers()


## Called at match reset (RESULTS → LOBBY).
func reset() -> void:
	_reset_tick_timers()


func _reset_tick_timers() -> void:
	_elapsed_since_tick.clear()
	for castle_id: String in MapManager.castle_owners:
		_elapsed_since_tick[castle_id] = 0.0

# ---------------------------------------------------------------------------
# Public API
# ---------------------------------------------------------------------------

## Award partial gold to all castle owners for elapsed time since last tick.
## Call this on server immediately before transitioning to RESULTS state.
## See: occupancy-system.md §5 EC3
##
## Example:
##   OccupancySystem.finalize_match()
func finalize_match() -> void:
	if not multiplayer.is_server():
		push_error("[OccupancySystem] finalize_match must be called on server")
		return
	for castle_id: String in MapManager.castle_owners:
		var castle_owner: GameState.TeamID = MapManager.get_castle_owner(castle_id)
		if castle_owner == GameState.TeamID.NONE:
			continue
		var elapsed: float = minf(_elapsed_since_tick.get(castle_id, 0.0) as float, GOLD_TICK_INTERVAL)
		var partial: int = int(float(GOLD_PER_CASTLE) * (elapsed / GOLD_TICK_INTERVAL))
		if partial <= 0:
			continue
		GameState.add_gold(castle_owner, partial)
		var new_total: int = GameState.gold.get(castle_owner, 0) as int
		rpc_sync_partial_gold.rpc(int(castle_owner), new_total, partial, "match_end")
		partial_gold_awarded.emit(castle_owner, partial, "match_end")
		push_warning("[OccupancySystem] Match-end partial gold: team=%d +%d (elapsed=%.1fs) castle=%s" % [
			int(castle_owner), partial, elapsed, castle_id
		])


## Returns final scores for all 3 teams, sorted descending with tie-break applied.
## Each entry: { "team_id", "gold", "castle_count", "token_count", "rank" }
## Tie-break order: gold desc → castle_count desc → token_count desc (GDD §4 Formula 4).
##
## Example:
##   var scores := OccupancySystem.get_final_scores()
##   for entry in scores:
##       print("Rank %d — team %d — %d gold" % [entry.rank, int(entry.team_id), entry.gold])
func get_final_scores() -> Array[Dictionary]:
	var scores: Array[Dictionary] = []
	for team_id: GameState.TeamID in [GameState.TeamID.RED, GameState.TeamID.BLUE, GameState.TeamID.YELLOW]:
		scores.append({
			"team_id":      team_id,
			"gold":         GameState.gold.get(team_id, 0) as int,
			"castle_count": MapManager.get_castles_owned_by(team_id).size(),
			"token_count":  _count_tokens(team_id),
			"rank":         1,
		})

	# Sort: gold desc, then castle_count desc, then token_count desc
	scores.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if (a["gold"] as int) != (b["gold"] as int):
			return (a["gold"] as int) > (b["gold"] as int)
		if (a["castle_count"] as int) != (b["castle_count"] as int):
			return (a["castle_count"] as int) > (b["castle_count"] as int)
		return (a["token_count"] as int) > (b["token_count"] as int)
	)

	# Assign ranks — tied entries share the same rank
	for i: int in range(1, scores.size()):
		var prev: Dictionary = scores[i - 1] as Dictionary
		var curr: Dictionary = scores[i] as Dictionary
		var same_gold:   bool = (curr["gold"]         as int) == (prev["gold"]         as int)
		var same_castle: bool = (curr["castle_count"] as int) == (prev["castle_count"] as int)
		var same_token:  bool = (curr["token_count"]  as int) == (prev["token_count"]  as int)
		if same_gold and same_castle and same_token:
			curr["rank"] = prev["rank"] as int
		else:
			curr["rank"] = i + 1

	return scores

# ---------------------------------------------------------------------------
# Private — Signal handlers (server-only)
# ---------------------------------------------------------------------------

## After each full 30s gold tick, reset elapsed timers for all castles.
## New period starts immediately after the tick.
func _on_gold_tick_fired() -> void:
	for castle_id: String in _elapsed_since_tick:
		_elapsed_since_tick[castle_id] = 0.0


## On castle captured: award partial gold to new owner for elapsed time since
## last tick, then reset that castle's elapsed timer (new owner starts fresh).
## See: occupancy-system.md §4 Formula 2
func _on_castle_captured(
	castle_id: String,
	new_owner: GameState.TeamID,
	_old_owner: GameState.TeamID
) -> void:
	if not multiplayer.is_server():
		return
	if new_owner == GameState.TeamID.NONE:
		return
	if not _elapsed_since_tick.has(castle_id):
		return

	var elapsed: float = minf(_elapsed_since_tick[castle_id] as float, GOLD_TICK_INTERVAL)
	# Reset immediately — new owner starts a fresh tick period
	_elapsed_since_tick[castle_id] = 0.0

	var partial: int = int(float(GOLD_PER_CASTLE) * (elapsed / GOLD_TICK_INTERVAL))
	if partial <= 0:
		return

	GameState.add_gold(new_owner, partial)
	var new_total: int = GameState.gold.get(new_owner, 0) as int
	rpc_sync_partial_gold.rpc(int(new_owner), new_total, partial, castle_id)
	partial_gold_awarded.emit(new_owner, partial, castle_id)
	push_warning("[OccupancySystem] Partial gold on capture: team=%d +%d (elapsed=%.1fs) castle=%s" % [
		int(new_owner), partial, elapsed, castle_id
	])


func _count_tokens(team_id: GameState.TeamID) -> int:
	var count: int = 0
	for tok: WeaponDefenseSystem.TokenType in [
		WeaponDefenseSystem.TokenType.MONG_THAN,
		WeaponDefenseSystem.TokenType.CHIEU_ROI_DO,
		WeaponDefenseSystem.TokenType.BAT_QUAI,
	]:
		if WeaponDefenseSystem.get_team_token(team_id, tok):
			count += 1
	return count

# ---------------------------------------------------------------------------
# RPC: Server → all clients — sync absolute gold after partial award
# ---------------------------------------------------------------------------

## Sync absolute gold value to clients after a partial award.
## Uses set_gold (not add_gold) to prevent drift — server value is authoritative.
## Also emits partial_gold_awarded so UI can display "+N gold" flash.
@rpc("authority", "reliable")
func rpc_sync_partial_gold(
	team_id_int: int,
	new_total: int,
	partial_amount: int,
	reason: String
) -> void:
	if multiplayer.is_server():
		return
	GameState.set_gold(team_id_int as GameState.TeamID, new_total)
	partial_gold_awarded.emit(team_id_int as GameState.TeamID, partial_amount, reason)
