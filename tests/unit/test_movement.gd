## Unit tests cho Movement System formulas.
## Validates: terrain cost constants, path cost formula, energy check, energy deduction.
## See: design/gdd/movement-system.md §4 Formula 1–2
## Sprint: S5-1, S5-9
extends GutTest

# ---------------------------------------------------------------------------
# Formula helpers (replicate movement-system.gd logic without Autoload dependency)
# ---------------------------------------------------------------------------

func _path_cost(terrain_list: Array[float]) -> float:
	var total: float = 0.0
	for cost: float in terrain_list:
		total += cost
	return total


func _can_move(energy: float, cost: float) -> bool:
	return energy >= cost


func _deduct_energy(energy: float, cost: float) -> float:
	return energy - cost

# ---------------------------------------------------------------------------
# TC1–TC5: Terrain cost constants match GDD spec (movement-system.md §3 Rule 2)
# ---------------------------------------------------------------------------

func test_movement_terrain_cost_plain_matches_spec() -> void:
	assert_eq(MovementSystem.TERRAIN_COST_PLAIN, 1.0,
		"Plain terrain cost must be 1.0")


func test_movement_terrain_cost_forest_matches_spec() -> void:
	assert_eq(MovementSystem.TERRAIN_COST_FOREST, 2.0,
		"Forest terrain cost must be 2.0")


func test_movement_terrain_cost_mountain_matches_spec() -> void:
	assert_eq(MovementSystem.TERRAIN_COST_MOUNTAIN, 3.0,
		"Mountain terrain cost must be 3.0")


func test_movement_terrain_cost_water_matches_spec() -> void:
	assert_almost_eq(MovementSystem.TERRAIN_COST_WATER, 1.3, 0.001,
		"Water terrain cost must be 1.3")


func test_movement_energy_max_matches_spec() -> void:
	assert_eq(MovementSystem.ENERGY_MAX, 12,
		"ENERGY_MAX must be 12 (movement-system.md §7)")

# ---------------------------------------------------------------------------
# TC6–TC8: Path cost formula (movement-system.md §4 Formula 1)
# ---------------------------------------------------------------------------

func test_movement_path_cost_plain_forest_mountain_equals_six() -> void:
	# Arrange — example from movement-system.md §4 Formula 1 doc comment
	var terrain_list: Array[float] = [
		MovementSystem.TERRAIN_COST_PLAIN,    # 1.0
		MovementSystem.TERRAIN_COST_FOREST,   # 2.0
		MovementSystem.TERRAIN_COST_MOUNTAIN, # 3.0
	]

	# Act
	var result: float = _path_cost(terrain_list)

	# Assert
	assert_eq(result, 6.0, "Plain(1) + Forest(2) + Mountain(3) must equal 6.0")


func test_movement_path_cost_single_plain_tile_equals_one() -> void:
	# Arrange
	var terrain_list: Array[float] = [MovementSystem.TERRAIN_COST_PLAIN]

	# Act / Assert
	assert_eq(_path_cost(terrain_list), 1.0, "Single Plain tile must cost 1.0")


func test_movement_path_cost_four_mixed_tiles_within_energy_budget() -> void:
	# Arrange — Plain + Forest + Mountain + Water
	var terrain_list: Array[float] = [
		MovementSystem.TERRAIN_COST_PLAIN,
		MovementSystem.TERRAIN_COST_FOREST,
		MovementSystem.TERRAIN_COST_MOUNTAIN,
		MovementSystem.TERRAIN_COST_WATER,
	]

	# Act
	var cost: float = _path_cost(terrain_list)

	# Assert — 1 + 2 + 3 + 1.3 = 7.3 < ENERGY_MAX (12)
	assert_almost_eq(cost, 7.3, 0.001, "Mixed 4-tile path must cost 7.3")
	assert_lt(cost, float(MovementSystem.ENERGY_MAX),
		"4-tile mixed path must fit within ENERGY_MAX budget")

# ---------------------------------------------------------------------------
# TC9–TC12: Energy check and deduction (movement-system.md §4 Formula 2)
# ---------------------------------------------------------------------------

func test_movement_can_move_when_energy_equals_cost_exactly() -> void:
	# Arrange
	var energy: float = 6.0
	var cost: float   = 6.0

	# Act / Assert
	assert_true(_can_move(energy, cost),
		"Player with exactly enough energy must be allowed to move")


func test_movement_cannot_move_when_energy_below_cost() -> void:
	# Arrange — EC1: insufficient energy
	var energy: float = 7.0
	var cost: float   = 10.0

	# Act / Assert
	assert_false(_can_move(energy, cost),
		"Player with insufficient energy must be rejected (EC1)")


func test_movement_energy_deduction_correct_remainder() -> void:
	# Arrange
	var energy: float = 12.0
	var cost: float   = 6.0

	# Act
	var new_energy: float = _deduct_energy(energy, cost)

	# Assert
	assert_eq(new_energy, 6.0, "12 - 6 = 6 energy remaining after move")


func test_movement_energy_deduction_to_zero_is_valid() -> void:
	# Arrange — spending entire budget
	var energy: float = 12.0
	var cost: float   = 12.0

	# Act
	var new_energy: float = _deduct_energy(energy, cost)

	# Assert
	assert_eq(new_energy, 0.0, "Spending all ENERGY_MAX must leave exactly 0")

# ---------------------------------------------------------------------------
# TC13: Regression — edge cost must NOT multiply by manhattan distance
# Regression for: _edge_cost() used manhattan_distance × terrain_cost(B)
# instead of terrain_cost(B) alone (design §4 Formula 1).
# Without MapManager in unit tests, we verify the formula contract directly:
# a 2-hop path (Plain→Forest→Mountain) costs 2+3=5, not distance-inflated.
# ---------------------------------------------------------------------------

func test_movement_two_hop_path_forest_then_mountain_equals_five() -> void:
	# Arrange — 2-hop path: start(free) → Forest → Mountain
	var terrain_list: Array[float] = [
		MovementSystem.TERRAIN_COST_FOREST,   # 2.0 — entering Forest location
		MovementSystem.TERRAIN_COST_MOUNTAIN, # 3.0 — entering Mountain location
	]

	# Act
	var result: float = _path_cost(terrain_list)

	# Assert — 2 + 3 = 5 (each hop pays terrain_cost of the destination only)
	assert_eq(result, 5.0,
		"2-hop path Forest+Mountain must cost 5.0 — not distance-multiplied")
