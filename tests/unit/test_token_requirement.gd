## Unit tests cho hệ thống token chiếm giữ lâu đài (occupancy-system.md §3 Rule 1-5).
## Validates: token requirement per castle, team token holding, token transfer.
## Chạy với GUT: https://github.com/bitwes/Gut
## Sprint: S3-8
extends GutTest

# ---------------------------------------------------------------------------
# Aliases
# ---------------------------------------------------------------------------

const WDS  := WeaponDefenseSystem
const TID  := GameState.TeamID
const TOK  := WeaponDefenseSystem.TokenType

# ---------------------------------------------------------------------------
# Setup / Teardown
# ---------------------------------------------------------------------------

func before_each() -> void:
	GameState.reset()
	WeaponDefenseSystem.reset()

func after_each() -> void:
	GameState.reset()
	WeaponDefenseSystem.reset()

# ---------------------------------------------------------------------------
# TC1: castle_gold yêu cầu token MONG_THAN
# ---------------------------------------------------------------------------

func test_token_requirement_castle_gold_requires_mong_than() -> void:
	# Act
	var required: WDS.TokenType = WDS.get_required_token("castle_gold")

	# Assert
	assert_eq(required, TOK.MONG_THAN, "castle_gold must require MONG_THAN token")

# ---------------------------------------------------------------------------
# TC2: castle_red yêu cầu token CHIEU_ROI_DO
# ---------------------------------------------------------------------------

func test_token_requirement_castle_red_requires_chieu_roi_do() -> void:
	# Act
	var required: WDS.TokenType = WDS.get_required_token("castle_red")

	# Assert
	assert_eq(required, TOK.CHIEU_ROI_DO, "castle_red must require CHIEU_ROI_DO token")

# ---------------------------------------------------------------------------
# TC3: castle_blue yêu cầu token BAT_QUAI
# ---------------------------------------------------------------------------

func test_token_requirement_castle_blue_requires_bat_quai() -> void:
	# Act
	var required: WDS.TokenType = WDS.get_required_token("castle_blue")

	# Assert
	assert_eq(required, TOK.BAT_QUAI, "castle_blue must require BAT_QUAI token")

# ---------------------------------------------------------------------------
# TC4: Resource/Vault locations không yêu cầu token (NONE)
# ---------------------------------------------------------------------------

func test_token_requirement_non_castle_locations_require_no_token() -> void:
	# Non-castle location IDs have no token requirement
	for loc_id: String in ["resource_wood1", "resource_stone1", "resource_iron1", "vault"]:
		var required: WDS.TokenType = WDS.get_required_token(loc_id)
		assert_eq(
			required, TOK.NONE,
			"Non-castle location '%s' should require no token" % loc_id
		)

# ---------------------------------------------------------------------------
# TC5: get_team_token trả về false khi chưa có token
# ---------------------------------------------------------------------------

func test_token_requirement_team_has_no_token_by_default() -> void:
	# Arrange — fresh reset, no tokens distributed
	# Act / Assert
	for team_id: TID in [TID.RED, TID.BLUE, TID.YELLOW]:
		for tok: TOK in [TOK.MONG_THAN, TOK.CHIEU_ROI_DO, TOK.BAT_QUAI]:
			assert_false(
				WDS.get_team_token(team_id, tok),
				"Team %d should hold no token after reset" % int(team_id)
			)

# ---------------------------------------------------------------------------
# TC6: transfer_token gán token cho team đích
# ---------------------------------------------------------------------------

func test_token_requirement_transfer_token_grants_to_recipient() -> void:
	# Arrange — server mock not needed; transfer_token is authoritative
	# We test state mutation directly (server-side logic unit test)
	# Force server context by mutating team_tokens directly for setup
	WDS.team_tokens[TID.RED][TOK.MONG_THAN] = true

	# Act — transfer from RED to BLUE
	WDS.transfer_token(TID.RED, TID.BLUE, TOK.MONG_THAN)

	# Assert
	assert_false(WDS.get_team_token(TID.RED,  TOK.MONG_THAN), "RED should no longer hold MONG_THAN after transfer")
	assert_true( WDS.get_team_token(TID.BLUE, TOK.MONG_THAN), "BLUE should hold MONG_THAN after receiving it")

# ---------------------------------------------------------------------------
# TC7: transfer_token từ NONE (vault grant) chỉ cấp cho team đích, không xoá ai
# ---------------------------------------------------------------------------

func test_token_requirement_transfer_from_none_grants_without_removing() -> void:
	# Arrange — NONE → RED (initial grant from neutral castle capture)
	# Act
	WDS.transfer_token(TID.NONE, TID.RED, TOK.CHIEU_ROI_DO)

	# Assert — RED gains token; BLUE/YELLOW unaffected
	assert_true( WDS.get_team_token(TID.RED,    TOK.CHIEU_ROI_DO), "RED should hold CHIEU_ROI_DO after vault grant")
	assert_false(WDS.get_team_token(TID.BLUE,   TOK.CHIEU_ROI_DO), "BLUE should not hold CHIEU_ROI_DO")
	assert_false(WDS.get_team_token(TID.YELLOW, TOK.CHIEU_ROI_DO), "YELLOW should not hold CHIEU_ROI_DO")

# ---------------------------------------------------------------------------
# TC8: _count_tokens helper — team với 0 token trả về 0
# ---------------------------------------------------------------------------

func test_token_requirement_zero_tokens_counted_correctly() -> void:
	# Arrange — no tokens distributed
	# Act
	var count_red: int    = _count_tokens(TID.RED)
	var count_blue: int   = _count_tokens(TID.BLUE)
	var count_yellow: int = _count_tokens(TID.YELLOW)

	# Assert
	assert_eq(count_red,    0, "RED should have 0 tokens after reset")
	assert_eq(count_blue,   0, "BLUE should have 0 tokens after reset")
	assert_eq(count_yellow, 0, "YELLOW should have 0 tokens after reset")

# ---------------------------------------------------------------------------
# TC9: _count_tokens — team với 2 token trả về 2
# ---------------------------------------------------------------------------

func test_token_requirement_two_tokens_counted_correctly() -> void:
	# Arrange — give BLUE two tokens
	WDS.team_tokens[TID.BLUE][TOK.MONG_THAN]    = true
	WDS.team_tokens[TID.BLUE][TOK.CHIEU_ROI_DO] = true

	# Act
	var count: int = _count_tokens(TID.BLUE)

	# Assert
	assert_eq(count, 2, "BLUE should count 2 tokens when holding MONG_THAN + CHIEU_ROI_DO")

# ---------------------------------------------------------------------------
# TC10: get_team_token sau transfer trả về đúng state cho cả hai team
# ---------------------------------------------------------------------------

func test_token_requirement_after_transfer_both_teams_state_correct() -> void:
	# Arrange — YELLOW holds BAT_QUAI
	WDS.team_tokens[TID.YELLOW][TOK.BAT_QUAI] = true

	# Act — YELLOW loses castle_blue → RED captures it
	WDS.transfer_token(TID.YELLOW, TID.RED, TOK.BAT_QUAI)

	# Assert
	assert_true( WDS.get_team_token(TID.RED,    TOK.BAT_QUAI), "RED should now hold BAT_QUAI")
	assert_false(WDS.get_team_token(TID.YELLOW, TOK.BAT_QUAI), "YELLOW should no longer hold BAT_QUAI")
	assert_false(WDS.get_team_token(TID.BLUE,   TOK.BAT_QUAI), "BLUE should be unaffected")

# ---------------------------------------------------------------------------
# Private helper — mirrors Results._count_tokens() for test isolation
# ---------------------------------------------------------------------------

func _count_tokens(team_id: TID) -> int:
	var count: int = 0
	for tok: TOK in [TOK.MONG_THAN, TOK.CHIEU_ROI_DO, TOK.BAT_QUAI]:
		if WDS.get_team_token(team_id, tok):
			count += 1
	return count
