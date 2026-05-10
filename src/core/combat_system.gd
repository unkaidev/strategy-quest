## CombatSystem — ATK vs DEF combat resolution, attack veto window, post-capture chain.
## Flow: InputSystem → request_attack() → 10s veto → ATK vs DEF comparison:
##   ATK > DEF  → CAPTURE (immediate)
##   ATK < DEF  → FAIL (weapon destroyed)
##   ATK == DEF → QUIZ_TIEBREAKER (castle quiz via QuizSystem)
## QuizSystem calls resolve_quiz_tiebreaker() to complete tiebreaker outcome.
## Post-capture chain: weapon DESTROYED → defense DESTROYED → owner updated → token transferred.
## Token rule: NEUTRAL castle requires corresponding token to attack (combat-resolution.md §3 Rule 5).
## Token transfer: winning team receives castle's deed token (from losing team or vault).
## See: design/gdd/combat-resolution.md
extends Node

# ---------------------------------------------------------------------------
# Constants
# ---------------------------------------------------------------------------

const ATTACK_VETO_WINDOW_SECONDS: float = 10.0

# ---------------------------------------------------------------------------
# Enums
# ---------------------------------------------------------------------------

enum CombatResult { CAPTURE = 0, FAIL = 1, QUIZ_TIEBREAKER = 2 }

# ---------------------------------------------------------------------------
# Signals
# ---------------------------------------------------------------------------

## Emitted on all peers when an attack veto window opens.
signal attack_proposed(attacker_team: GameState.TeamID, attacker_id: String, castle_id: String, timer: float)
## Emitted on server when an attack is vetoed.
signal attack_vetoed(attacker_team: GameState.TeamID, vetoer_id: String, castle_id: String)
## Emitted on all peers when combat resolves (CAPTURE / FAIL / QUIZ_TIEBREAKER).
signal combat_resolved(castle_id: String, attacker_team: GameState.TeamID, result: CombatResult)
## Emitted on all peers after the full post-capture chain completes.
signal castle_captured(castle_id: String, new_owner: GameState.TeamID, old_owner: GameState.TeamID)

# ---------------------------------------------------------------------------
# State — server-only
# ---------------------------------------------------------------------------

## Active attack veto windows.
## { castle_id: { attacker_team, attacker_id, weapon_type, votes, timer } }
var _pending_attacks: Dictionary = {}

## Weapons currently in ATTACKING state awaiting quiz tiebreaker result.
## { castle_id: { "team_id": TeamID, "weapon_type": WeaponType, "attacker_id": String } }
var _tiebreaker_weapons: Dictionary = {}

# ---------------------------------------------------------------------------
# Lifecycle
# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not multiplayer.is_server():
		return
	_tick_attack_veto_windows(delta)

# ---------------------------------------------------------------------------
# Public API — Attack initiation (server-only)
# ---------------------------------------------------------------------------

## Called by InputSystem when a player clicks a castle location.
## Validates token requirement, picks best weapon, opens veto window.
##
## Example:
##   CombatSystem.request_attack("player_abc", "castle_gold")
func request_attack(session_id: String, castle_id: String) -> void:
	if not multiplayer.is_server():
		push_error("[CombatSystem] request_attack must be called on server")
		return

	var player_data: Dictionary = GameState.players.get(session_id, {}) as Dictionary
	var team_id: GameState.TeamID = player_data.get("team_id", GameState.TeamID.NONE) as GameState.TeamID
	if team_id == GameState.TeamID.NONE:
		push_warning("[CombatSystem] %s is not on a team" % session_id)
		return

	# Guard: castle must be a valid location
	if not MapManager.LOCATIONS.has(castle_id):
		push_warning("[CombatSystem] Unknown castle_id: %s" % castle_id)
		return

	# Guard: cannot attack own castle
	var current_owner: GameState.TeamID = MapManager.get_castle_owner(castle_id)
	if current_owner == team_id:
		push_warning("[CombatSystem] Team %d attempted to attack own castle %s" % [int(team_id), castle_id])
		return

	# Guard: one pending attack per castle at a time
	if _pending_attacks.has(castle_id):
		push_warning("[CombatSystem] Castle %s already has a pending attack — ignoring" % castle_id)
		return

	# Guard: token requirement for NEUTRAL castles (combat-resolution.md §3 Rule 5)
	if current_owner == GameState.TeamID.NONE:
		var required_token: WeaponDefenseSystem.TokenType = WeaponDefenseSystem.get_required_token(castle_id)
		if required_token != WeaponDefenseSystem.TokenType.NONE:
			if not WeaponDefenseSystem.get_team_token(team_id, required_token):
				push_warning("[CombatSystem] Team %d lacks required token %d for neutral castle %s" % [
					int(team_id), int(required_token), castle_id
				])
				return

	# Guard: team must own a weapon
	var weapon_type: WeaponDefenseSystem.WeaponType = WeaponDefenseSystem.get_best_weapon(team_id)
	if weapon_type == WeaponDefenseSystem.WeaponType.NONE:
		push_warning("[CombatSystem] Team %d has no weapon available to attack" % int(team_id))
		return

	_pending_attacks[castle_id] = {
		"attacker_team": team_id,
		"attacker_id":   session_id,
		"weapon_type":   weapon_type,
		"votes":         {},
		"timer":         ATTACK_VETO_WINDOW_SECONDS,
	}

	rpc_attack_proposed.rpc(int(team_id), session_id, castle_id, ATTACK_VETO_WINDOW_SECONDS)
	attack_proposed.emit(team_id, session_id, castle_id, ATTACK_VETO_WINDOW_SECONDS)
	push_warning("[CombatSystem] Attack proposed: %s → %s (weapon=%d)" % [
		session_id, castle_id, int(weapon_type)
	])


## Submit a veto vote for the pending attack on a castle.
## Only members of the attacker's team may vote.
##
## Example:
##   CombatSystem.submit_attack_vote("teammate_id", "castle_gold", true)
func submit_attack_vote(session_id: String, castle_id: String, is_veto: bool) -> void:
	if not multiplayer.is_server():
		push_error("[CombatSystem] submit_attack_vote must be called on server")
		return
	if not _pending_attacks.has(castle_id):
		return

	var req: Dictionary    = _pending_attacks[castle_id] as Dictionary
	var team_id: GameState.TeamID = req["attacker_team"] as GameState.TeamID
	var player_data: Dictionary   = GameState.players.get(session_id, {}) as Dictionary
	if (player_data.get("team_id", GameState.TeamID.NONE) as GameState.TeamID) != team_id:
		return  # Only attacker's team can veto

	var votes: Dictionary = req["votes"] as Dictionary
	if votes.has(session_id):
		return  # EC5: duplicate vote — silent ignore
	votes[session_id] = is_veto
	if is_veto:
		_reject_attack(castle_id, session_id)


## Called by QuizSystem._resolve() after a castle QUIZ_TIEBREAKER resolves.
## is_correct = true → capture succeeds; false → capture fails.
##
## Example:
##   CombatSystem.resolve_quiz_tiebreaker("castle_gold", GameState.TeamID.RED, "player_abc", true)
func resolve_quiz_tiebreaker(
	castle_id: String,
	team_id: GameState.TeamID,
	session_id: String,
	is_correct: bool
) -> void:
	if not multiplayer.is_server():
		push_error("[CombatSystem] resolve_quiz_tiebreaker must be called on server")
		return

	# Retrieve and clear the tiebreaker weapon record
	var weapon_type: WeaponDefenseSystem.WeaponType = WeaponDefenseSystem.WeaponType.NONE
	if _tiebreaker_weapons.has(castle_id):
		var tw: Dictionary = _tiebreaker_weapons[castle_id] as Dictionary
		weapon_type = tw.get("weapon_type", WeaponDefenseSystem.WeaponType.NONE) as WeaponDefenseSystem.WeaponType
		_tiebreaker_weapons.erase(castle_id)

	if is_correct:
		_execute_capture(castle_id, team_id, session_id, weapon_type)
	else:
		# Weapon consumed in failed tiebreaker
		if weapon_type != WeaponDefenseSystem.WeaponType.NONE:
			WeaponDefenseSystem.set_weapon_state(team_id, weapon_type, WeaponDefenseSystem.ItemState.DESTROYED)
		rpc_combat_resolved.rpc(castle_id, int(team_id), int(CombatResult.FAIL))
		combat_resolved.emit(castle_id, team_id, CombatResult.FAIL)
		push_warning("[CombatSystem] Quiz tiebreaker FAILED: %s → %s" % [session_id, castle_id])


## Cancel all pending attacks and tiebreakers (match end, pause, or host abort).
func cancel_all() -> void:
	if not multiplayer.is_server():
		return
	_pending_attacks.clear()
	_tiebreaker_weapons.clear()
	push_warning("[CombatSystem] All pending attacks and tiebreakers cancelled")


## Reset for new match.
func reset() -> void:
	_pending_attacks.clear()
	_tiebreaker_weapons.clear()

# ---------------------------------------------------------------------------
# Private — Veto window tick
# ---------------------------------------------------------------------------

func _tick_attack_veto_windows(delta: float) -> void:
	for castle_id: String in _pending_attacks.keys():
		var req: Dictionary = _pending_attacks[castle_id] as Dictionary
		req["timer"] = (req["timer"] as float) - delta
		if (req["timer"] as float) <= 0.0:
			_approve_attack(castle_id)

# ---------------------------------------------------------------------------
# Private — Attack resolution
# ---------------------------------------------------------------------------

func _approve_attack(castle_id: String) -> void:
	if not _pending_attacks.has(castle_id):
		return
	var req: Dictionary = (_pending_attacks[castle_id] as Dictionary).duplicate()
	_pending_attacks.erase(castle_id)

	var team_id: GameState.TeamID = req["attacker_team"] as GameState.TeamID
	var attacker_id: String       = req["attacker_id"] as String
	var weapon_type: WeaponDefenseSystem.WeaponType = req["weapon_type"] as WeaponDefenseSystem.WeaponType

	# Re-validate at approval time (state may have changed during veto window)
	var current_owner: GameState.TeamID = MapManager.get_castle_owner(castle_id)
	if current_owner == team_id:
		push_warning("[CombatSystem] Castle %s now owned by attacker — attack cancelled" % castle_id)
		return

	if current_owner == GameState.TeamID.NONE:
		var required_token: WeaponDefenseSystem.TokenType = WeaponDefenseSystem.get_required_token(castle_id)
		if required_token != WeaponDefenseSystem.TokenType.NONE:
			if not WeaponDefenseSystem.get_team_token(team_id, required_token):
				push_warning("[CombatSystem] Token check failed at approval time for %s" % castle_id)
				return

	if WeaponDefenseSystem.get_weapon_state(team_id, weapon_type) != WeaponDefenseSystem.ItemState.IN_INVENTORY:
		push_warning("[CombatSystem] Weapon %d no longer available for team %d — attack cancelled" % [
			int(weapon_type), int(team_id)
		])
		return

	var atk: int     = WeaponDefenseSystem.get_weapon_atk(weapon_type)
	var def_val: int = WeaponDefenseSystem.get_castle_defense_value(castle_id)

	push_warning("[CombatSystem] Attack resolving: team=%d weapon=%d atk=%d vs def=%d castle=%s" % [
		int(team_id), int(weapon_type), atk, def_val, castle_id
	])

	if atk > def_val:
		# Weapon used → DESTROYED in post-capture chain
		WeaponDefenseSystem.set_weapon_state(team_id, weapon_type, WeaponDefenseSystem.ItemState.ATTACKING)
		_execute_capture(castle_id, team_id, attacker_id, weapon_type)

	elif atk < def_val:
		# Failed attack — weapon consumed
		WeaponDefenseSystem.set_weapon_state(team_id, weapon_type, WeaponDefenseSystem.ItemState.DESTROYED)
		rpc_combat_resolved.rpc(castle_id, int(team_id), int(CombatResult.FAIL))
		combat_resolved.emit(castle_id, team_id, CombatResult.FAIL)
		push_warning("[CombatSystem] Attack FAILED: team=%d castle=%s (atk=%d < def=%d)" % [
			int(team_id), castle_id, atk, def_val
		])

	else:
		# ATK == DEF → Quiz tiebreaker
		var difficulty: String = InputSystem.LOCATION_DIFFICULTY.get(
			MapManager.LocationType.CASTLE, "TrungBinh"
		) as String
		var quiz_id: String = QuizSystem.start_for_player(
			attacker_id, difficulty, QuizSystem.LocationType.CASTLE, castle_id
		)
		if quiz_id.is_empty():
			# Quiz start failed — roll back, treat as failed attack so weapon is not stuck
			WeaponDefenseSystem.set_weapon_state(
				team_id, weapon_type, WeaponDefenseSystem.ItemState.DESTROYED
			)
			rpc_combat_resolved.rpc(castle_id, int(team_id), int(CombatResult.FAIL))
			combat_resolved.emit(castle_id, team_id, CombatResult.FAIL)
			push_error("[CombatSystem] Tiebreaker quiz start failed for attacker %s — treating as FAIL" % attacker_id)
			return
		WeaponDefenseSystem.set_weapon_state(team_id, weapon_type, WeaponDefenseSystem.ItemState.ATTACKING)
		_tiebreaker_weapons[castle_id] = {
			"team_id":     team_id,
			"weapon_type": weapon_type,
			"attacker_id": attacker_id,
		}
		rpc_combat_resolved.rpc(castle_id, int(team_id), int(CombatResult.QUIZ_TIEBREAKER))
		combat_resolved.emit(castle_id, team_id, CombatResult.QUIZ_TIEBREAKER)
		push_warning("[CombatSystem] QUIZ TIEBREAKER: team=%d castle=%s (atk=%d == def=%d)" % [
			int(team_id), castle_id, atk, def_val
		])


func _reject_attack(castle_id: String, vetoer_id: String) -> void:
	if not _pending_attacks.has(castle_id):
		return
	var req: Dictionary   = _pending_attacks[castle_id] as Dictionary
	var team_id: GameState.TeamID = req["attacker_team"] as GameState.TeamID
	_pending_attacks.erase(castle_id)
	attack_vetoed.emit(team_id, vetoer_id, castle_id)
	rpc_attack_vetoed_broadcast.rpc(castle_id, int(team_id))
	push_warning("[CombatSystem] Attack on %s vetoed by %s" % [castle_id, vetoer_id])

# ---------------------------------------------------------------------------
# Private — Post-capture chain
# ---------------------------------------------------------------------------

## Execute full capture chain:
##   1. Destroy attacking weapon (if any)
##   2. Destroy castle defense
##   3. Transfer castle ownership
##   4. Transfer castle's deed token (old_owner → new_owner)
##   5. Broadcast result
func _execute_capture(
	castle_id: String,
	new_owner: GameState.TeamID,
	_attacker_id: String,
	weapon_used: WeaponDefenseSystem.WeaponType
) -> void:
	var old_owner: GameState.TeamID = MapManager.get_castle_owner(castle_id)

	# Step 1: Weapon consumed in attack (ATTACKING → DESTROYED)
	if weapon_used != WeaponDefenseSystem.WeaponType.NONE:
		WeaponDefenseSystem.set_weapon_state(new_owner, weapon_used, WeaponDefenseSystem.ItemState.DESTROYED)

	# Step 2: Destroy castle defense
	WeaponDefenseSystem.destroy_castle_defense(castle_id)

	# Step 3: Set new castle owner
	MapManager.set_castle_owner(castle_id, new_owner)

	# Step 4: Transfer deed token — castle's corresponding token follows ownership.
	# transfer_token handles old_owner=NONE (neutral) by granting without removing.
	var required_token: WeaponDefenseSystem.TokenType = WeaponDefenseSystem.get_required_token(castle_id)
	if required_token != WeaponDefenseSystem.TokenType.NONE:
		WeaponDefenseSystem.transfer_token(old_owner, new_owner, required_token)

	# Step 5: Broadcast
	rpc_castle_captured.rpc(castle_id, int(new_owner), int(old_owner))
	castle_captured.emit(castle_id, new_owner, old_owner)
	rpc_combat_resolved.rpc(castle_id, int(new_owner), int(CombatResult.CAPTURE))
	combat_resolved.emit(castle_id, new_owner, CombatResult.CAPTURE)

	push_warning("[CombatSystem] Castle CAPTURED: %s → team %d (was %d) token_transferred=%d" % [
		castle_id, int(new_owner), int(old_owner), int(required_token)
	])

# ---------------------------------------------------------------------------
# RPC: Server → all clients
# ---------------------------------------------------------------------------

## Broadcast attack veto window opening.
@rpc("authority", "reliable")
func rpc_attack_proposed(team_id_int: int, attacker_id: String, castle_id: String, timer: float) -> void:
	if multiplayer.is_server():
		return
	attack_proposed.emit(team_id_int as GameState.TeamID, attacker_id, castle_id, timer)


## Broadcast attack vetoed.
@rpc("authority", "reliable")
func rpc_attack_vetoed_broadcast(castle_id: String, team_id_int: int) -> void:
	if multiplayer.is_server():
		return
	attack_vetoed.emit(team_id_int as GameState.TeamID, "", castle_id)


## Broadcast combat outcome. Server emits directly; clients receive via this RPC.
@rpc("authority", "reliable")
func rpc_combat_resolved(castle_id: String, team_id_int: int, result_int: int) -> void:
	if multiplayer.is_server():
		return
	combat_resolved.emit(castle_id, team_id_int as GameState.TeamID, result_int as CombatResult)


## Broadcast post-capture completion. Server emits directly; clients receive via this RPC.
@rpc("authority", "reliable")
func rpc_castle_captured(castle_id: String, new_owner_int: int, old_owner_int: int) -> void:
	if multiplayer.is_server():
		return
	castle_captured.emit(castle_id, new_owner_int as GameState.TeamID, old_owner_int as GameState.TeamID)

# ---------------------------------------------------------------------------
# RPC: Client → Server (veto vote submission)
# ---------------------------------------------------------------------------

## Client submits veto vote for a pending attack. is_veto = true to block.
@rpc("any_peer", "reliable")
func rpc_submit_attack_vote(castle_id: String, is_veto: bool) -> void:
	if not multiplayer.is_server():
		return
	var peer_id    := multiplayer.get_remote_sender_id()
	if not AntiCheat.check_rpc(peer_id):
		return
	var session_id := NetworkManager.get_session_id(peer_id)
	if session_id.is_empty():
		return
	submit_attack_vote(session_id, castle_id, is_veto)
