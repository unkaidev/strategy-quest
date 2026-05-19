## SpawnPlacement — Dice-based spawn region assignment at match start.
## Server rolls 1d6 per team, assigns regions by rank, broadcasts to all clients.
## Map layout (locations, terrain) lives in MapManager; this system owns spawn points only.
## See: design/gdd/spawn-placement.md
extends Node

# ---------------------------------------------------------------------------
# Enums & Constants
# ---------------------------------------------------------------------------

enum Region { A = 0, B = 1, C = 2 }

## Fixed spawn positions on the 12×12 grid (GDD §3 Rule 5).
## Region A: NW near Wood resource — best resources nearby.
## Region B: NE near Wood resource — medium.
## Region C: South near vault — medium.
const REGION_POSITIONS: Dictionary = {
	Region.A: Vector2i(2, 4),
	Region.B: Vector2i(10, 4),
	Region.C: Vector2i(6, 10),
}

const REGION_DISPLAY_NAMES: Dictionary = {
	Region.A: "Vùng Tây Bắc",
	Region.B: "Vùng Đông Bắc",
	Region.C: "Vùng Nam",
}

## Ordered assignment: rank 0 (highest roll) → Region A, rank 1 → B, rank 2 → C.
const _REGION_BY_RANK: Array[Region] = [Region.A, Region.B, Region.C]

## Safe bounding box for random camp anchor per region.
## All positions guaranteed ≥2 Manhattan tiles from any MapManager.LOCATIONS entry.
const REGION_BOUNDS: Dictionary = {
	Region.A: { "min_x": 0, "max_x": 2, "min_y": 2, "max_y": 4 },
	Region.B: { "min_x": 9, "max_x": 11, "min_y": 2, "max_y": 4 },
	Region.C: { "min_x": 4, "max_x": 8, "min_y": 9, "max_y": 10 },
}

# ---------------------------------------------------------------------------
# Signals
# ---------------------------------------------------------------------------

## Emitted on all peers once dice rolls are resolved and spawn points assigned.
## spawn_assignments: Dictionary mapping int(TeamID) → int(Region)
signal placement_complete(spawn_assignments: Dictionary)

# ---------------------------------------------------------------------------
# State (replicated — server writes via RPC, clients read)
# ---------------------------------------------------------------------------

## int(TeamID) → int(Region). Populated after initialize().
var spawn_assignments: Dictionary = {}

## int(TeamID) → int (1–6 dice roll). Populated after initialize(); used for display.
var dice_rolls: Dictionary = {}

## int(TeamID) → Array[String] with one shared loc_id. All players on the same team spawn here.
var _team_tent_ids: Dictionary = {}

# ---------------------------------------------------------------------------
# Public API — server only for mutations
# ---------------------------------------------------------------------------

## Roll dice and assign spawn regions to the three active teams.
## active_teams must contain exactly 3 TeamID values.
## Usage: SpawnPlacement.initialize([GameState.TeamID.RED, .BLUE, .YELLOW])
func initialize(active_teams: Array) -> void:
	if not multiplayer.is_server():
		push_error("[SpawnPlacement] initialize() must be called on server")
		return
	if active_teams.size() != 3:
		push_error("[SpawnPlacement] Expected 3 teams, got %d" % active_teams.size())
		return

	var rolls: Dictionary = {}
	for team_id in active_teams:
		rolls[int(team_id)] = randi_range(1, 6)

	var assignments: Dictionary = compute_assignments(active_teams, rolls)
	var tent_data: Dictionary = {}
	for team_id: Variant in active_teams:
		var region_int: int = assignments[int(team_id)] as int
		_generate_tent_data(team_id as GameState.TeamID, region_int as Region, tent_data)
	rpc_apply_placement.rpc(rolls, assignments, tent_data)


## Pure function: given teams + known rolls, return int(TeamID) → int(Region) assignments.
## Highest roll → Region A; tiebreak: lower team_id wins (deterministic).
## Exposed for unit testing without multiplayer dependency.
func compute_assignments(active_teams: Array, rolls: Dictionary) -> Dictionary:
	var sorted_teams: Array = active_teams.duplicate()
	sorted_teams.sort_custom(func(a: Variant, b: Variant) -> bool:
		var ra: int = rolls[int(a)]
		var rb: int = rolls[int(b)]
		if ra != rb:
			return ra > rb
		return int(a) < int(b)
	)

	var assignments: Dictionary = {}
	for i: int in sorted_teams.size():
		assignments[int(sorted_teams[i])] = int(_REGION_BY_RANK[i])
	return assignments


## Returns the grid position for a team's spawn point.
## Returns Vector2i(-1, -1) if team has no assignment.
## Usage: var pos := SpawnPlacement.get_spawn_position(GameState.TeamID.RED)
func get_spawn_position(team_id: GameState.TeamID) -> Vector2i:
	var region_int: int = spawn_assignments.get(int(team_id), -1)
	if region_int == -1:
		return Vector2i(-1, -1)
	return REGION_POSITIONS[region_int as Region]


## Returns the assigned Region enum for a team, or -1 if not assigned.
## Usage: var region := SpawnPlacement.get_spawn_region(GameState.TeamID.BLUE)
func get_spawn_region(team_id: GameState.TeamID) -> int:
	return spawn_assignments.get(int(team_id), -1)


## Returns the display name of a team's assigned region (e.g. "Vùng Tây Bắc").
## Usage: var name := SpawnPlacement.get_region_display_name(GameState.TeamID.YELLOW)
func get_region_display_name(team_id: GameState.TeamID) -> String:
	var region_int: int = spawn_assignments.get(int(team_id), -1)
	if region_int == -1:
		return ""
	return REGION_DISPLAY_NAMES.get(region_int as Region, "")


## Returns the shared tent location_id for the given team.
## player_slot is ignored — all 3 players on a team share the same tent (slot 0).
## Returns "" if team has no assignment yet.
## Usage: var loc := SpawnPlacement.get_player_spawn_location_id(GameState.TeamID.RED, 0)
func get_player_spawn_location_id(team_id: GameState.TeamID, _player_slot: int) -> String:
	var slots: Array = _team_tent_ids.get(int(team_id), []) as Array
	if slots.is_empty():
		return ""
	return slots[0] as String


## Clears all state. Called by server at match end before next match.
## Usage: SpawnPlacement.reset()
func reset() -> void:
	spawn_assignments.clear()
	dice_rolls.clear()
	_team_tent_ids.clear()

# ---------------------------------------------------------------------------
# Private — tent generation
# ---------------------------------------------------------------------------

## Generate one shared tent position randomly within the region's bounding box.
## All 3 players on the team spawn at this single location.
## Writes one loc_id → data entry into out_tent_data. Falls back to (min_x, min_y) if
## all 10 random attempts fail validation.
func _generate_tent_data(
		team_id: GameState.TeamID, region: Region, out_tent_data: Dictionary) -> void:
	var bounds: Dictionary = REGION_BOUNDS[region] as Dictionary
	var team_key: String   = _team_color_key(team_id)
	var min_x: int = bounds["min_x"] as int
	var max_x: int = bounds["max_x"] as int
	var min_y: int = bounds["min_y"] as int
	var max_y: int = bounds["max_y"] as int
	var loc_id: String = "tent_%s_0" % team_key

	var no_placed: Array[Vector2i] = []
	for _retry: int in range(10):
		var ax: int = randi_range(min_x, max_x)
		var ay: int = randi_range(min_y, max_y)
		var pos    := Vector2i(ax, ay)
		if not _is_valid_tent_pos(pos, no_placed):
			continue
		out_tent_data[loc_id] = {
			"type":         int(MapManager.LocationType.SPAWN_TENT),
			"grid_x":       pos.x,
			"grid_y":       pos.y,
			"terrain":      int(MapManager.TerrainType.PLAIN),
			"display_name": _tent_display_name(team_id),
			"team_id":      int(team_id),
			"camp_index":   0,
		}
		return

	# Fallback: anchor at region minimum corner
	push_warning("[SpawnPlacement] Tent generation failed for team %d after 10 retries" % int(team_id))
	out_tent_data[loc_id] = {
		"type":         int(MapManager.LocationType.SPAWN_TENT),
		"grid_x":       min_x,
		"grid_y":       min_y,
		"terrain":      int(MapManager.TerrainType.PLAIN),
		"display_name": _tent_display_name(team_id),
		"team_id":      int(team_id),
		"camp_index":   0,
	}


## Returns true if pos is within grid bounds, ≥2 tiles from all named LOCATIONS,
## and not already occupied by a tent in the same camp (placed).
func _is_valid_tent_pos(pos: Vector2i, placed: Array[Vector2i]) -> bool:
	if pos.x < 0 or pos.x > 11 or pos.y < 0 or pos.y > 11:
		return false
	for loc_id: String in MapManager.LOCATIONS:
		var d: Dictionary = MapManager.LOCATIONS[loc_id] as Dictionary
		var dist: int = abs(pos.x - (d["grid_x"] as int)) + abs(pos.y - (d["grid_y"] as int))
		if dist < 2:
			return false
	for other: Vector2i in placed:
		if pos == other:
			return false
	return true


func _team_color_key(team_id: GameState.TeamID) -> String:
	match team_id:
		GameState.TeamID.RED:    return "red"
		GameState.TeamID.BLUE:   return "blue"
		GameState.TeamID.YELLOW: return "yellow"
		_:                       return "none"


func _tent_display_name(team_id: GameState.TeamID) -> String:
	var team_name: String
	match team_id:
		GameState.TeamID.RED:    team_name = "Đỏ"
		GameState.TeamID.BLUE:   team_name = "Xanh"
		GameState.TeamID.YELLOW: team_name = "Vàng"
		_:                       team_name = "?"
	return "Lều %s" % team_name


# ---------------------------------------------------------------------------
# RPC: server → all clients (call_local updates server state too)
# ---------------------------------------------------------------------------

@rpc("authority", "call_local", "reliable")
func rpc_apply_placement(rolls: Dictionary, assignments: Dictionary, tent_data: Dictionary) -> void:
	dice_rolls = rolls
	spawn_assignments = assignments
	_team_tent_ids.clear()
	for loc_id: String in tent_data:
		var data: Dictionary = tent_data[loc_id] as Dictionary
		var team_key: int = data.get("team_id", 0) as int
		_team_tent_ids[team_key] = [loc_id]
		# Populate MapManager on every peer (already inside call_local RPC — no extra RPC needed).
		MapManager.dynamic_locations[loc_id] = data
		MapManager.dynamic_location_registered.emit(loc_id, data)
	placement_complete.emit(assignments)
