## Unit tests cho SpawnPlacement — dice roll, region assignment, spawn positions.
## Chạy với GUT: https://github.com/bitwes/Gut
## See: design/gdd/spawn-placement.md — Acceptance Criteria
## Sprint: S2-4
extends GutTest

# ---------------------------------------------------------------------------
# Constants
# ---------------------------------------------------------------------------

const RED    := GameState.TeamID.RED
const BLUE   := GameState.TeamID.BLUE
const YELLOW := GameState.TeamID.YELLOW

# ---------------------------------------------------------------------------
# Setup / Teardown
# ---------------------------------------------------------------------------

func before_each() -> void:
	SpawnPlacement.reset()


func after_each() -> void:
	SpawnPlacement.reset()

# ---------------------------------------------------------------------------
# TC1: Highest roll nhận Region A
# ---------------------------------------------------------------------------

func test_spawn_placement_highest_roll_gets_region_a() -> void:
	# Arrange
	var teams := [RED, BLUE, YELLOW]
	var rolls := { int(RED): 6, int(BLUE): 3, int(YELLOW): 1 }

	# Act
	var assignments := SpawnPlacement.compute_assignments(teams, rolls)

	# Assert
	assert_eq(assignments[int(RED)], SpawnPlacement.Region.A,
		"Team có roll cao nhất (6) phải nhận Region A")

# ---------------------------------------------------------------------------
# TC2: Thứ hạng đầy đủ — A, B, C theo thứ tự roll giảm dần
# ---------------------------------------------------------------------------

func test_spawn_placement_rank_order_assigns_abc_correctly() -> void:
	# Arrange
	var teams := [RED, BLUE, YELLOW]
	var rolls := { int(RED): 2, int(BLUE): 5, int(YELLOW): 4 }

	# Act
	var assignments := SpawnPlacement.compute_assignments(teams, rolls)

	# Assert
	assert_eq(assignments[int(BLUE)],   SpawnPlacement.Region.A, "BLUE (5) → Region A")
	assert_eq(assignments[int(YELLOW)], SpawnPlacement.Region.B, "YELLOW (4) → Region B")
	assert_eq(assignments[int(RED)],    SpawnPlacement.Region.C, "RED (2) → Region C")

# ---------------------------------------------------------------------------
# TC3: Tie → tiebreak bằng team_id nhỏ hơn thắng
# ---------------------------------------------------------------------------

func test_spawn_placement_tie_broken_by_lower_team_id() -> void:
	# Arrange — RED (1) và BLUE (2) cùng roll 5; YELLOW (3) roll 3
	var teams := [RED, BLUE, YELLOW]
	var rolls := { int(RED): 5, int(BLUE): 5, int(YELLOW): 3 }

	# Act
	var assignments := SpawnPlacement.compute_assignments(teams, rolls)

	# Assert — RED (team_id=1) thắng tiebreak với BLUE (team_id=2)
	assert_eq(assignments[int(RED)],    SpawnPlacement.Region.A, "RED thắng tiebreak → Region A")
	assert_eq(assignments[int(BLUE)],   SpawnPlacement.Region.B, "BLUE thua tiebreak → Region B")
	assert_eq(assignments[int(YELLOW)], SpawnPlacement.Region.C, "YELLOW roll thấp → Region C")

# ---------------------------------------------------------------------------
# TC4: rpc_apply_placement cập nhật spawn_assignments và dice_rolls
# ---------------------------------------------------------------------------

func test_spawn_placement_rpc_apply_updates_state() -> void:
	# Arrange
	var rolls := { int(RED): 4, int(BLUE): 2, int(YELLOW): 6 }
	var assignments := { int(RED): SpawnPlacement.Region.B,
						 int(BLUE): SpawnPlacement.Region.C,
						 int(YELLOW): SpawnPlacement.Region.A }

	# Act — gọi trực tiếp RPC receiver
	SpawnPlacement.rpc_apply_placement(rolls, assignments)

	# Assert
	assert_eq(SpawnPlacement.spawn_assignments, assignments, "spawn_assignments phải match")
	assert_eq(SpawnPlacement.dice_rolls, rolls, "dice_rolls phải match")

# ---------------------------------------------------------------------------
# TC5: get_spawn_position trả về đúng Vector2i cho từng region
# ---------------------------------------------------------------------------

func test_spawn_placement_get_spawn_position_region_a() -> void:
	# Arrange
	SpawnPlacement.rpc_apply_placement(
		{ int(RED): 6, int(BLUE): 1, int(YELLOW): 1 },
		{ int(RED): SpawnPlacement.Region.A,
		  int(BLUE): SpawnPlacement.Region.B,
		  int(YELLOW): SpawnPlacement.Region.C }
	)

	# Act & Assert
	assert_eq(SpawnPlacement.get_spawn_position(RED),    Vector2i(2, 4),  "Region A → (2,4)")
	assert_eq(SpawnPlacement.get_spawn_position(BLUE),   Vector2i(10, 4), "Region B → (10,4)")
	assert_eq(SpawnPlacement.get_spawn_position(YELLOW), Vector2i(6, 10), "Region C → (6,10)")

# ---------------------------------------------------------------------------
# TC6: get_spawn_position trả về (-1,-1) khi team chưa được assign
# ---------------------------------------------------------------------------

func test_spawn_placement_get_spawn_position_unassigned_returns_invalid() -> void:
	# Arrange — reset() đã gọi trong before_each, không có assignment

	# Act & Assert
	assert_eq(SpawnPlacement.get_spawn_position(RED), Vector2i(-1, -1),
		"Team chưa assign phải trả về (-1,-1)")

# ---------------------------------------------------------------------------
# TC7: placement_complete signal được emit khi rpc_apply_placement chạy
# ---------------------------------------------------------------------------

func test_spawn_placement_emits_placement_complete_signal() -> void:
	# Arrange
	watch_signals(SpawnPlacement)
	var assignments := { int(RED): SpawnPlacement.Region.A }

	# Act
	SpawnPlacement.rpc_apply_placement({int(RED): 6}, assignments)

	# Assert
	assert_signal_emitted(SpawnPlacement, "placement_complete",
		"placement_complete phải được emit sau rpc_apply_placement")

# ---------------------------------------------------------------------------
# TC8: reset() xóa toàn bộ state
# ---------------------------------------------------------------------------

func test_spawn_placement_reset_clears_all_state() -> void:
	# Arrange — populate state trước
	SpawnPlacement.rpc_apply_placement(
		{ int(RED): 3 },
		{ int(RED): SpawnPlacement.Region.A }
	)

	# Act
	SpawnPlacement.reset()

	# Assert
	assert_eq(SpawnPlacement.spawn_assignments.size(), 0, "spawn_assignments phải rỗng sau reset")
	assert_eq(SpawnPlacement.dice_rolls.size(), 0, "dice_rolls phải rỗng sau reset")

# ---------------------------------------------------------------------------
# TC9: compute_assignments luôn assign đúng 3 regions (không có duplicate)
# ---------------------------------------------------------------------------

func test_spawn_placement_compute_assignments_no_duplicate_regions() -> void:
	# Arrange
	var teams := [RED, BLUE, YELLOW]
	var rolls := { int(RED): 3, int(BLUE): 3, int(YELLOW): 3 }

	# Act — tất cả roll bằng nhau, tiebreak theo team_id
	var assignments := SpawnPlacement.compute_assignments(teams, rolls)

	# Assert — 3 region values phải unique
	var region_values := assignments.values()
	var unique_regions := {}
	for v in region_values:
		unique_regions[v] = true
	assert_eq(unique_regions.size(), 3, "3 teams phải nhận 3 regions khác nhau")

# ---------------------------------------------------------------------------
# TC10: get_region_display_name trả về tên đúng
# ---------------------------------------------------------------------------

func test_spawn_placement_get_region_display_name_correct() -> void:
	# Arrange
	SpawnPlacement.rpc_apply_placement(
		{ int(RED): 6, int(BLUE): 4, int(YELLOW): 2 },
		{ int(RED):    SpawnPlacement.Region.A,
		  int(BLUE):   SpawnPlacement.Region.B,
		  int(YELLOW): SpawnPlacement.Region.C }
	)

	# Act & Assert
	assert_eq(SpawnPlacement.get_region_display_name(RED),    "Vùng Tây Bắc", "Region A display name")
	assert_eq(SpawnPlacement.get_region_display_name(BLUE),   "Vùng Đông Bắc", "Region B display name")
	assert_eq(SpawnPlacement.get_region_display_name(YELLOW), "Vùng Nam",      "Region C display name")
