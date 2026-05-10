## Unit tests cho công thức chiến đấu ATK vs DEF.
## Validates: ATK > DEF → CAPTURE, ATK < DEF → FAIL, ATK == DEF → QUIZ_TIEBREAKER.
## Dùng dữ liệu catalog từ WeaponDefenseSystem.WEAPON_DATA / DEFENSE_DATA.
## Chạy với GUT: https://github.com/bitwes/Gut
## Sprint: S3-7
extends GutTest

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

## Simulates the ATK vs DEF comparison formula (combat-resolution.md §2 Formula 1).
## Returns: "CAPTURE", "FAIL", or "QUIZ_TIEBREAKER"
func _resolve_combat(atk: int, def_val: int) -> String:
	if atk > def_val:
		return "CAPTURE"
	elif atk < def_val:
		return "FAIL"
	else:
		return "QUIZ_TIEBREAKER"


func _atk(weapon_type: WeaponDefenseSystem.WeaponType) -> int:
	return WeaponDefenseSystem.get_weapon_atk(weapon_type)


func _def(defense_type: WeaponDefenseSystem.DefenseType) -> int:
	return (WeaponDefenseSystem.DEFENSE_DATA.get(defense_type, {}) as Dictionary).get("def", 0) as int

# ---------------------------------------------------------------------------
# TC1: BALLISTA (1000) vs FENCE (200) → CAPTURE
# ---------------------------------------------------------------------------

func test_combat_formula_ballista_vs_fence_results_in_capture() -> void:
	# Arrange
	var atk: int     = _atk(WeaponDefenseSystem.WeaponType.BALLISTA)  # 1000
	var def_val: int = _def(WeaponDefenseSystem.DefenseType.FENCE)    # 200

	# Act
	var result: String = _resolve_combat(atk, def_val)

	# Assert
	assert_eq(result, "CAPTURE", "Ballista (1000) should capture past Fence (200)")

# ---------------------------------------------------------------------------
# TC2: BALLISTA (1000) vs STONE_WALL (3000) → FAIL
# ---------------------------------------------------------------------------

func test_combat_formula_ballista_vs_stone_wall_results_in_fail() -> void:
	# Arrange
	var atk: int     = _atk(WeaponDefenseSystem.WeaponType.BALLISTA)       # 1000
	var def_val: int = _def(WeaponDefenseSystem.DefenseType.STONE_WALL)    # 3000

	# Act
	var result: String = _resolve_combat(atk, def_val)

	# Assert
	assert_eq(result, "FAIL", "Ballista (1000) should fail against Stone Wall (3000)")

# ---------------------------------------------------------------------------
# TC3: CATAPULT (3000) vs STONE_WALL (3000) → QUIZ_TIEBREAKER
# ---------------------------------------------------------------------------

func test_combat_formula_equal_atk_def_results_in_quiz_tiebreaker() -> void:
	# Arrange
	var atk: int     = _atk(WeaponDefenseSystem.WeaponType.CATAPULT)    # 3000
	var def_val: int = _def(WeaponDefenseSystem.DefenseType.STONE_WALL) # 3000

	# Act
	var result: String = _resolve_combat(atk, def_val)

	# Assert
	assert_eq(result, "QUIZ_TIEBREAKER", "Equal ATK (3000) and DEF (3000) must trigger quiz tiebreaker")

# ---------------------------------------------------------------------------
# TC4: CANNON (8000) vs LEGEND_WALL (8000) → QUIZ_TIEBREAKER
# ---------------------------------------------------------------------------

func test_combat_formula_cannon_vs_legend_wall_equal_results_in_tiebreaker() -> void:
	# Arrange
	var atk: int     = _atk(WeaponDefenseSystem.WeaponType.CANNON)          # 8000
	var def_val: int = _def(WeaponDefenseSystem.DefenseType.LEGEND_WALL)    # 8000

	# Act
	var result: String = _resolve_combat(atk, def_val)

	# Assert
	assert_eq(result, "QUIZ_TIEBREAKER", "Cannon (8000) vs Legend Wall (8000) must be a tiebreaker")

# ---------------------------------------------------------------------------
# TC5: Any weapon vs no defense (DEF = 0) → CAPTURE
# ---------------------------------------------------------------------------

func test_combat_formula_any_weapon_vs_no_defense_results_in_capture() -> void:
	# Arrange — DEF = 0 means neutral castle with no defense installed
	var def_val: int = 0

	# Act / Assert
	for wt: WeaponDefenseSystem.WeaponType in [
		WeaponDefenseSystem.WeaponType.BALLISTA,
		WeaponDefenseSystem.WeaponType.CATAPULT,
		WeaponDefenseSystem.WeaponType.CANNON,
	]:
		var atk: int = _atk(wt)
		assert_eq(
			_resolve_combat(atk, def_val),
			"CAPTURE",
			"Weapon %d should always capture an undefended castle (DEF=0)" % int(wt)
		)

# ---------------------------------------------------------------------------
# TC6: CANNON (8000) vs STONE_WALL (3000) → CAPTURE
# ---------------------------------------------------------------------------

func test_combat_formula_cannon_vs_stone_wall_results_in_capture() -> void:
	# Arrange
	var atk: int     = _atk(WeaponDefenseSystem.WeaponType.CANNON)       # 8000
	var def_val: int = _def(WeaponDefenseSystem.DefenseType.STONE_WALL)  # 3000

	# Act
	var result: String = _resolve_combat(atk, def_val)

	# Assert
	assert_eq(result, "CAPTURE", "Cannon (8000) should capture past Stone Wall (3000)")

# ---------------------------------------------------------------------------
# TC7: BALLISTA (1000) vs WOOD_WALL (1000) → QUIZ_TIEBREAKER
# ---------------------------------------------------------------------------

func test_combat_formula_ballista_vs_wood_wall_equal_results_in_tiebreaker() -> void:
	# Arrange
	var atk: int     = _atk(WeaponDefenseSystem.WeaponType.BALLISTA)    # 1000
	var def_val: int = _def(WeaponDefenseSystem.DefenseType.WOOD_WALL)  # 1000

	# Act
	var result: String = _resolve_combat(atk, def_val)

	# Assert
	assert_eq(result, "QUIZ_TIEBREAKER", "Ballista (1000) vs Wood Wall (1000) must be a tiebreaker")

# ---------------------------------------------------------------------------
# TC8: CATAPULT (3000) vs FENCE (200) → CAPTURE (strict dominance)
# ---------------------------------------------------------------------------

func test_combat_formula_catapult_strictly_dominates_fence() -> void:
	# Arrange
	var atk: int     = _atk(WeaponDefenseSystem.WeaponType.CATAPULT)  # 3000
	var def_val: int = _def(WeaponDefenseSystem.DefenseType.FENCE)    # 200

	# Act
	var result: String = _resolve_combat(atk, def_val)

	# Assert
	assert_eq(result, "CAPTURE")

# ---------------------------------------------------------------------------
# TC9: Catalog ATK values match GDD spec
# ---------------------------------------------------------------------------

func test_combat_formula_weapon_catalog_atk_values_match_spec() -> void:
	# GDD §3 Rule 2 — ATK: Ballista=1000, Catapult=3000, Cannon=8000
	assert_eq(_atk(WeaponDefenseSystem.WeaponType.BALLISTA), 1000, "Ballista ATK")
	assert_eq(_atk(WeaponDefenseSystem.WeaponType.CATAPULT), 3000, "Catapult ATK")
	assert_eq(_atk(WeaponDefenseSystem.WeaponType.CANNON),   8000, "Cannon ATK")

# ---------------------------------------------------------------------------
# TC10: Catalog DEF values match GDD spec
# ---------------------------------------------------------------------------

func test_combat_formula_defense_catalog_def_values_match_spec() -> void:
	# GDD §3 Rule 2 — DEF: Fence=200, Wood Wall=1000, Stone Wall=3000, Legend Wall=8000
	assert_eq(_def(WeaponDefenseSystem.DefenseType.FENCE),       200,  "Fence DEF")
	assert_eq(_def(WeaponDefenseSystem.DefenseType.WOOD_WALL),   1000, "Wood Wall DEF")
	assert_eq(_def(WeaponDefenseSystem.DefenseType.STONE_WALL),  3000, "Stone Wall DEF")
	assert_eq(_def(WeaponDefenseSystem.DefenseType.LEGEND_WALL), 8000, "Legend Wall DEF")
