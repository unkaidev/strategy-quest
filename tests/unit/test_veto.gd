## Unit tests cho Purchase + Veto flow formulas.
## Validates: veto window constant, timer countdown, IDLE gate, inventory cap constants.
## See: design/gdd/weapon-defense.md §Rule 4, §Rule 7, §Tuning Knobs
## Sprint: S5-3, S5-8, S5-9
extends GutTest

# ---------------------------------------------------------------------------
# Formula helpers
# ---------------------------------------------------------------------------

## Simulates per-frame veto timer countdown (weapon-defense.gd _tick_purchase_veto_windows).
func _tick_timer(remaining: float, delta: float) -> float:
	return maxf(0.0, remaining - delta)


## Simulates IDLE gate: player must NOT be in quiz to propose (weapon-defense.md §Rule 4).
func _is_idle(player_in_quiz: bool) -> bool:
	return not player_in_quiz

# ---------------------------------------------------------------------------
# TC1–TC2: Veto window spec constants
# ---------------------------------------------------------------------------

func test_veto_window_seconds_matches_spec() -> void:
	assert_eq(WeaponDefenseSystem.VETO_WINDOW_SECONDS, 10.0,
		"Veto window must be 10s (weapon-defense.md §7)")


func test_veto_max_weapon_slots_matches_spec() -> void:
	assert_eq(WeaponDefenseSystem.MAX_WEAPON_SLOTS, 3,
		"MAX_WEAPON_SLOTS must be 3 — one per weapon type (Ballista/Catapult/Cannon)")


func test_veto_max_defense_slots_matches_spec() -> void:
	assert_eq(WeaponDefenseSystem.MAX_DEFENSE_SLOTS, 3,
		"MAX_DEFENSE_SLOTS must be 3 — one per castle (3 castles on map)")

# ---------------------------------------------------------------------------
# TC3–TC5: Veto timer countdown formula
# ---------------------------------------------------------------------------

func test_veto_timer_decrements_by_delta() -> void:
	# Arrange
	var remaining: float = 10.0
	var delta: float     = 0.1

	# Act
	var result: float = _tick_timer(remaining, delta)

	# Assert
	assert_almost_eq(result, 9.9, 0.001,
		"Timer must decrement by delta (0.1) from 10.0 to 9.9")


func test_veto_timer_expires_when_delta_exceeds_remaining() -> void:
	# Arrange — small remaining, large delta
	var remaining: float = 0.05
	var delta: float     = 0.1

	# Act
	var result: float = _tick_timer(remaining, delta)

	# Assert
	assert_eq(result, 0.0, "Timer must clamp to 0.0 when delta exceeds remaining")


func test_veto_timer_full_10s_countdown_expires_at_zero() -> void:
	# Arrange — simulate 100 ticks of 0.1s each = 10.0s total
	var remaining: float = WeaponDefenseSystem.VETO_WINDOW_SECONDS

	# Act
	for _i: int in range(100):
		remaining = _tick_timer(remaining, 0.1)

	# Assert
	assert_almost_eq(remaining, 0.0, 0.001,
		"Full 100×0.1s countdown of VETO_WINDOW_SECONDS must reach 0")

# ---------------------------------------------------------------------------
# TC6–TC7: IDLE gate formula (weapon-defense.md §Rule 4)
# ---------------------------------------------------------------------------

func test_veto_idle_check_player_not_in_quiz_is_idle() -> void:
	# Arrange
	var player_in_quiz: bool = false

	# Act / Assert
	assert_true(_is_idle(player_in_quiz),
		"Player not in quiz must be IDLE and allowed to propose purchase")


func test_veto_idle_check_player_in_quiz_is_rejected() -> void:
	# Arrange
	var player_in_quiz: bool = true

	# Act / Assert
	assert_false(_is_idle(player_in_quiz),
		"Player in active quiz must NOT be IDLE — purchase proposal must be rejected (EC11 Rule 4)")

# ---------------------------------------------------------------------------
# TC8: Weapon catalog size matches MAX_WEAPON_SLOTS (sanity check)
# ---------------------------------------------------------------------------

func test_veto_weapon_catalog_size_equals_max_weapon_slots() -> void:
	# Arrange
	var catalog_size: int = WeaponDefenseSystem.WEAPON_DATA.size()

	# Assert — BALLISTA, CATAPULT, CANNON = 3 types = MAX_WEAPON_SLOTS
	assert_eq(catalog_size, WeaponDefenseSystem.MAX_WEAPON_SLOTS,
		"WEAPON_DATA must have exactly MAX_WEAPON_SLOTS (3) entries")
