## MapManager — Location data, castle ownership tracking. Server-authoritative.
## Clients receive ownership updates via RPC from server.
## See: design/gdd/map-system.md
extends Node

# ---------------------------------------------------------------------------
# Enums
# ---------------------------------------------------------------------------

enum LocationType { CASTLE, RESOURCE_WOOD, RESOURCE_STONE, RESOURCE_IRON, KNOWLEDGE_VAULT, SPAWN_TENT }
enum TerrainType  { PLAIN, FOREST, MOUNTAIN }
enum ResourceState { AVAILABLE, DEPLETED }

# ---------------------------------------------------------------------------
# Constants — Fixed layout on a 12×12 isometric grid
# 3 castles form a triangle; 6 resource sites surround them; 1 Knowledge Vault centre
# ---------------------------------------------------------------------------

## Grid 20×20. Costs: edge_cost = manhattan_distance × terrain_mult(destination).
## Terrain multipliers: Plain=1.0, Forest=1.2, Mountain=1.3 (see MovementSystem).
## Vault (10,11) is 9 tiles from castle_gold — unreachable in turn 1 with ENERGY_PER_TURN=8.
## Gold reaches vault via wood (turn 1 → wood, turn 2 → vault, 7 EP).
## Red/Blue reach vault via iron (turn 1 → iron 7 EP, turn 2 → vault 8 EP).
const LOCATIONS: Dictionary = {
	"castle_gold":     { "type": LocationType.CASTLE,          "grid_x": 10, "grid_y": 2,  "terrain": TerrainType.PLAIN,    "display_name": "Thành Cổ Loa",     "short_name": "Cổ Loa"        },
	"castle_red":      { "type": LocationType.CASTLE,          "grid_x": 2,  "grid_y": 18, "terrain": TerrainType.PLAIN,    "display_name": "Thành Thăng Long", "short_name": "Thăng Long"    },
	"castle_blue":     { "type": LocationType.CASTLE,          "grid_x": 18, "grid_y": 18, "terrain": TerrainType.PLAIN,    "display_name": "Kinh Thành Huế",   "short_name": "Kinh Huế"      },
	"resource_wood1":  { "type": LocationType.RESOURCE_WOOD,   "grid_x": 8,  "grid_y": 6,  "terrain": TerrainType.FOREST,   "display_name": "Rừng Gỗ A",        "short_name": "Rừng Gỗ A"    },
	"resource_wood2":  { "type": LocationType.RESOURCE_WOOD,   "grid_x": 12, "grid_y": 6,  "terrain": TerrainType.FOREST,   "display_name": "Rừng Gỗ B",        "short_name": "Rừng Gỗ B"    },
	"resource_stone1": { "type": LocationType.RESOURCE_STONE,  "grid_x": 4,  "grid_y": 15, "terrain": TerrainType.MOUNTAIN, "display_name": "Núi Đá A",         "short_name": "Núi Đá A"     },
	"resource_stone2": { "type": LocationType.RESOURCE_STONE,  "grid_x": 16, "grid_y": 15, "terrain": TerrainType.MOUNTAIN, "display_name": "Núi Đá B",         "short_name": "Núi Đá B"     },
	"resource_iron1":  { "type": LocationType.RESOURCE_IRON,   "grid_x": 6,  "grid_y": 15, "terrain": TerrainType.PLAIN,    "display_name": "Mỏ Sắt A",         "short_name": "Mỏ Sắt A"     },
	"resource_iron2":  { "type": LocationType.RESOURCE_IRON,   "grid_x": 14, "grid_y": 15, "terrain": TerrainType.PLAIN,    "display_name": "Mỏ Sắt B",         "short_name": "Mỏ Sắt B"     },
	"vault":           { "type": LocationType.KNOWLEDGE_VAULT, "grid_x": 10, "grid_y": 11, "terrain": TerrainType.PLAIN,    "display_name": "Kho Tri Thức",     "short_name": "Kho Tri Thức" },
}

## Terrain movement energy cost per tile (see map-system.md §4).
const TERRAIN_COST: Dictionary = {
	TerrainType.PLAIN:    1.0,
	TerrainType.FOREST:   2.0,
	TerrainType.MOUNTAIN: 3.0,
}

# ---------------------------------------------------------------------------
# Signals
# ---------------------------------------------------------------------------

signal castle_ownership_changed(castle_id: String, new_owner: GameState.TeamID)
signal resource_depleted(resource_id: String)
signal map_reset()
signal dynamic_location_registered(loc_id: String, data: Dictionary)
signal dynamic_locations_cleared()

# ---------------------------------------------------------------------------
# Server-authoritative state
# ---------------------------------------------------------------------------

## Maps castle_id → GameState.TeamID (NONE = neutral).
var castle_owners: Dictionary = {
	"castle_gold":  GameState.TeamID.NONE,
	"castle_red":   GameState.TeamID.NONE,
	"castle_blue":  GameState.TeamID.NONE,
}

## Maps resource_id → ResourceState.
var resource_states: Dictionary = {
	"resource_wood1":  ResourceState.AVAILABLE,
	"resource_wood2":  ResourceState.AVAILABLE,
	"resource_stone1": ResourceState.AVAILABLE,
	"resource_stone2": ResourceState.AVAILABLE,
	"resource_iron1":  ResourceState.AVAILABLE,
	"resource_iron2":  ResourceState.AVAILABLE,
}

## Runtime-populated locations (spawn tents). Cleared each match. Server populates via
## SpawnPlacement.initialize(); all peers receive updates through rpc_apply_placement.
var dynamic_locations: Dictionary = {}

# ---------------------------------------------------------------------------
# Public API — Server only for mutations
# ---------------------------------------------------------------------------

## Returns merged LOCATIONS + dynamic_locations. Use this anywhere you need all map nodes.
func all_locations() -> Dictionary:
	var merged: Dictionary = LOCATIONS.duplicate()
	merged.merge(dynamic_locations)
	return merged


## Reset all ownership to NONE and all resources to AVAILABLE. Server calls at match start.
func reset() -> void:
	for castle_id: String in castle_owners:
		castle_owners[castle_id] = GameState.TeamID.NONE
	for res_id: String in resource_states:
		resource_states[res_id] = ResourceState.AVAILABLE
	dynamic_locations.clear()
	dynamic_locations_cleared.emit()
	map_reset.emit()


## Server: set castle ownership and broadcast to all clients.
func set_castle_owner(castle_id: String, team_id: GameState.TeamID) -> void:
	if not multiplayer.is_server():
		push_error("[MapManager] set_castle_owner must be called on server")
		return
	if not castle_id in castle_owners:
		push_error("[MapManager] Unknown castle_id: %s" % castle_id)
		return
	rpc_castle_ownership_changed.rpc(castle_id, int(team_id))


## Returns current owner of a castle (NONE = neutral).
func get_castle_owner(castle_id: String) -> GameState.TeamID:
	return castle_owners.get(castle_id, GameState.TeamID.NONE) as GameState.TeamID


## Server: mark a resource site as depleted and broadcast to all clients.
func set_resource_depleted(resource_id: String) -> void:
	if not multiplayer.is_server():
		push_error("[MapManager] set_resource_depleted must be called on server")
		return
	if not resource_id in resource_states:
		push_error("[MapManager] Unknown resource_id: %s" % resource_id)
		return
	rpc_resource_depleted_broadcast.rpc(resource_id)


## Returns all castle IDs currently owned by the given team.
func get_castles_owned_by(team_id: GameState.TeamID) -> Array[String]:
	var result: Array[String] = []
	for castle_id: String in castle_owners:
		if (castle_owners[castle_id] as GameState.TeamID) == team_id:
			result.append(castle_id)
	return result


## Returns true if the resource site is still available (not depleted).
func is_resource_available(resource_id: String) -> bool:
	return (resource_states.get(resource_id, ResourceState.DEPLETED) as ResourceState) == ResourceState.AVAILABLE


## Manhattan distance between two locations on the grid. Returns -1 if either ID is invalid.
func manhattan_distance(loc_a: String, loc_b: String) -> int:
	if not (loc_a in LOCATIONS and loc_b in LOCATIONS):
		return -1
	var a: Dictionary = LOCATIONS[loc_a] as Dictionary
	var b: Dictionary = LOCATIONS[loc_b] as Dictionary
	return abs((a["grid_x"] as int) - (b["grid_x"] as int)) \
		 + abs((a["grid_y"] as int) - (b["grid_y"] as int))


## Movement energy cost from loc_a to loc_b (Manhattan distance × terrain cost of destination).
## Full pathfinding is Sprint 2+; this is a conservative estimate for Sprint 1.
func movement_cost(loc_a: String, loc_b: String) -> float:
	if not (loc_a in LOCATIONS and loc_b in LOCATIONS):
		return -1.0
	var dist := manhattan_distance(loc_a, loc_b)
	var dest_terrain: TerrainType = (LOCATIONS[loc_b] as Dictionary)["terrain"] as TerrainType
	return dist * (TERRAIN_COST.get(dest_terrain, 1.0) as float)

# ---------------------------------------------------------------------------
# RPC: Server → all clients (call_local so server-side state also updates)
# ---------------------------------------------------------------------------

@rpc("authority", "call_local", "reliable")
func rpc_castle_ownership_changed(castle_id: String, team_id: int) -> void:
	castle_owners[castle_id] = team_id as GameState.TeamID
	castle_ownership_changed.emit(castle_id, team_id as GameState.TeamID)


@rpc("authority", "call_local", "reliable")
func rpc_resource_depleted_broadcast(resource_id: String) -> void:
	resource_states[resource_id] = ResourceState.DEPLETED
	resource_depleted.emit(resource_id)
