## WeaponDefenseSystem — Item catalog, team inventory, castle defenses, token management.
## Handles weapon/defense purchase flow with 10s veto window (GDD weapon-defense.md).
## Token distribution and transfer tracked here (GDD occupancy-system.md §4 Rule 4).
## Server-authoritative: all mutations on server, synced to clients via RPC.
## See: design/gdd/weapon-defense.md, design/gdd/occupancy-system.md
class_name WeaponDefense
extends Node

# ---------------------------------------------------------------------------
# Enums
# ---------------------------------------------------------------------------

enum WeaponType  { NONE = 0, BALLISTA = 1, CATAPULT = 2, CANNON = 3 }
enum DefenseType { NONE = 0, FENCE = 1, WOOD_WALL = 2, STONE_WALL = 3, LEGEND_WALL = 4 }
enum ItemState   { DESTROYED = 0, IN_INVENTORY = 1, ATTACKING = 2 }
enum TokenType   { NONE = 0, MONG_THAN = 1, CHIEU_ROI_DO = 2, BAT_QUAI = 3 }

# ---------------------------------------------------------------------------
# Constants — Item Catalog (weapon-defense.md §3 Rule 1-2)
# ---------------------------------------------------------------------------

const VETO_WINDOW_SECONDS: float = 10.0
const MAX_WEAPON_SLOTS: int      = 3   # One slot per weapon type (BALLISTA/CATAPULT/CANNON)
const MAX_DEFENSE_SLOTS: int     = 3   # One slot per castle (enforced by map — 3 castles)

## ATK values and resource costs per weapon (weapon-defense.md §3 Rule 2).
const WEAPON_DATA: Dictionary = {
	WeaponType.BALLISTA: { "name_vi": "Nỏ Thần",    "name_en": "Ballista", "atk": 1000, "wood": 150, "stone": 0,   "iron": 20 },
	WeaponType.CATAPULT: { "name_vi": "Máy Bắn Đá", "name_en": "Catapult", "atk": 3000, "wood": 250, "stone": 30,  "iron": 50 },
	WeaponType.CANNON:   { "name_vi": "Đại Bác",    "name_en": "Cannon",   "atk": 8000, "wood": 400, "stone": 50,  "iron": 80 },
}

## DEF values and resource costs per defense (weapon-defense.md §3 Rule 2).
const DEFENSE_DATA: Dictionary = {
	DefenseType.FENCE:       { "name_vi": "Hàng Rào",   "name_en": "Fence",       "def": 200,  "wood": 30,  "stone": 10,  "iron": 0  },
	DefenseType.WOOD_WALL:   { "name_vi": "Tường Gỗ",   "name_en": "Wood Wall",   "def": 1000, "wood": 80,  "stone": 40,  "iron": 10 },
	DefenseType.STONE_WALL:  { "name_vi": "Tường Đá",   "name_en": "Stone Wall",  "def": 3000, "wood": 50,  "stone": 150, "iron": 30 },
	DefenseType.LEGEND_WALL: { "name_vi": "Tường Thần", "name_en": "Legend Wall", "def": 8000, "wood": 100, "stone": 200, "iron": 60 },
}

## Token required to capture each castle when NEUTRAL (combat-resolution.md §3 Rule 5).
const CASTLE_REQUIRED_TOKEN: Dictionary = {
	"castle_gold":  TokenType.MONG_THAN,
	"castle_red":   TokenType.CHIEU_ROI_DO,
	"castle_blue":  TokenType.BAT_QUAI,
}

# ---------------------------------------------------------------------------
# Signals
# ---------------------------------------------------------------------------

## Emitted on all peers when a team's weapon inventory changes.
signal inventory_updated(team_id: GameState.TeamID)
## Emitted on all peers when a castle's defense changes.
signal castle_defense_updated(castle_id: String, defense_type: DefenseType)
## Emitted on all peers when tokens are redistributed.
signal tokens_updated(team_id: GameState.TeamID)
## Emitted on server + broadcast when purchase veto window opens.
signal purchase_proposed(team_id: GameState.TeamID, initiator_id: String, item_type_key: int, is_weapon: bool, timer: float)
## Emitted on server when purchase is vetoed.
signal purchase_vetoed(team_id: GameState.TeamID, vetoer_id: String)
## Emitted on all peers when purchase veto window closes (approved or rejected).
signal purchase_result(team_id: GameState.TeamID, approved: bool, item_type_key: int, is_weapon: bool, reason: String)

# ---------------------------------------------------------------------------
# State — Server-authoritative, synced to clients
# ---------------------------------------------------------------------------

## Team weapon inventory. { TeamID: { WeaponType: ItemState } }
var team_weapons: Dictionary = {}

## Castle active defense. { castle_id: DefenseType } — only owned castles have entries.
var castle_defenses: Dictionary = {}

## Team token holdings. { TeamID: { TokenType: bool } }
var team_tokens: Dictionary = {}

## Active purchase veto requests (server-only).
## { TeamID: { item_type, is_weapon, castle_id, initiator_id, votes, timer } }
var _pending_purchases: Dictionary = {}

# ---------------------------------------------------------------------------
# Lifecycle
# ---------------------------------------------------------------------------

func _ready() -> void:
	_init_inventories()


func _process(delta: float) -> void:
	if not multiplayer.is_server():
		return
	_tick_purchase_veto_windows(delta)

# ---------------------------------------------------------------------------
# Match Init / Reset
# ---------------------------------------------------------------------------

## Called by NetworkManager on match start (server only).
## Tokens start unclaimed — obtained from Knowledge Vault quiz (map-system.md §1b).
func initialize_match() -> void:
	if not multiplayer.is_server():
		return
	_init_inventories()
	rpc_sync_all_tokens.rpc(_serialize_tokens())


## Returns the next unclaimed token in fixed order: MONG_THAN → CHIEU_ROI_DO → BAT_QUAI.
## Returns TokenType.NONE if all 3 tokens are already held by a team.
## Called by QuizSystem when a player answers correctly at the Knowledge Vault.
##
## Example:
##   var tok := WeaponDefenseSystem.get_next_unclaimed_token()
##   if tok != WeaponDefenseSystem.TokenType.NONE:
##       WeaponDefenseSystem.transfer_token(GameState.TeamID.NONE, team_id, tok)
func get_next_unclaimed_token() -> TokenType:
	for tok: TokenType in [TokenType.MONG_THAN, TokenType.CHIEU_ROI_DO, TokenType.BAT_QUAI]:
		var claimed := false
		for tid: GameState.TeamID in team_tokens:
			if (team_tokens[tid] as Dictionary).get(tok, false) as bool:
				claimed = true
				break
		if not claimed:
			return tok
	return TokenType.NONE


## Full reset for match end → lobby.
func reset() -> void:
	_pending_purchases.clear()
	castle_defenses.clear()
	_init_inventories()


func _init_inventories() -> void:
	for tid: GameState.TeamID in [GameState.TeamID.RED, GameState.TeamID.BLUE, GameState.TeamID.YELLOW]:
		team_weapons[tid] = {}
		team_tokens[tid]  = {
			TokenType.MONG_THAN:    false,
			TokenType.CHIEU_ROI_DO: false,
			TokenType.BAT_QUAI:     false,
		}

# ---------------------------------------------------------------------------
# Public API — Weapon Inventory
# ---------------------------------------------------------------------------

## Returns ItemState for a weapon. DESTROYED = not owned.
func get_weapon_state(team_id: GameState.TeamID, weapon_type: WeaponType) -> ItemState:
	return (team_weapons.get(team_id, {}) as Dictionary).get(weapon_type, ItemState.DESTROYED) as ItemState


## Returns the highest-ATK weapon in IN_INVENTORY state for a team, or WeaponType.NONE.
func get_best_weapon(team_id: GameState.TeamID) -> WeaponType:
	var best: WeaponType = WeaponType.NONE
	var best_atk: int    = -1
	for wt: WeaponType in [WeaponType.CANNON, WeaponType.CATAPULT, WeaponType.BALLISTA]:
		if get_weapon_state(team_id, wt) == ItemState.IN_INVENTORY:
			var atk: int = (WEAPON_DATA.get(wt, {}) as Dictionary).get("atk", 0) as int
			if atk > best_atk:
				best_atk = atk
				best = wt
	return best


## Returns ATK value for a weapon type.
func get_weapon_atk(weapon_type: WeaponType) -> int:
	return (WEAPON_DATA.get(weapon_type, {}) as Dictionary).get("atk", 0) as int


## Server: change a weapon's state and sync to all clients.
func set_weapon_state(team_id: GameState.TeamID, weapon_type: WeaponType, state: ItemState) -> void:
	if not multiplayer.is_server():
		push_error("[WeaponDefenseSystem] set_weapon_state must be called on server")
		return
	team_weapons[team_id][weapon_type] = state
	rpc_sync_team_weapons.rpc(int(team_id), _serialize_weapons(team_id))
	inventory_updated.emit(team_id)

# ---------------------------------------------------------------------------
# Public API — Castle Defense
# ---------------------------------------------------------------------------

## Returns active defense type on a castle (NONE = no defense).
func get_castle_defense_type(castle_id: String) -> DefenseType:
	return castle_defenses.get(castle_id, DefenseType.NONE) as DefenseType


## Returns DEF value for a castle's current defense (0 = no defense).
func get_castle_defense_value(castle_id: String) -> int:
	var dt: DefenseType = get_castle_defense_type(castle_id)
	if dt == DefenseType.NONE:
		return 0
	return (DEFENSE_DATA.get(dt, {}) as Dictionary).get("def", 0) as int


## Server: set or clear defense on a castle. Syncs to all clients.
func set_castle_defense(castle_id: String, defense_type: DefenseType) -> void:
	if not multiplayer.is_server():
		push_error("[WeaponDefenseSystem] set_castle_defense must be called on server")
		return
	if defense_type == DefenseType.NONE:
		castle_defenses.erase(castle_id)
	else:
		castle_defenses[castle_id] = defense_type
	rpc_sync_castle_defense.rpc(castle_id, int(defense_type))
	castle_defense_updated.emit(castle_id, defense_type)


## Destroy defense on a castle (capture or replacement).
func destroy_castle_defense(castle_id: String) -> void:
	set_castle_defense(castle_id, DefenseType.NONE)

# ---------------------------------------------------------------------------
# Public API — Tokens
# ---------------------------------------------------------------------------

## Returns whether a team holds a specific token.
func get_team_token(team_id: GameState.TeamID, token_type: TokenType) -> bool:
	return (team_tokens.get(team_id, {}) as Dictionary).get(token_type, false) as bool


## Returns the required token to capture a neutral castle (NONE if no requirement).
func get_required_token(castle_id: String) -> TokenType:
	return CASTLE_REQUIRED_TOKEN.get(castle_id, TokenType.NONE) as TokenType


## Server: transfer a token from one team to another. from_team=NONE for initial vault grant.
func transfer_token(from_team: GameState.TeamID, to_team: GameState.TeamID, token_type: TokenType) -> void:
	if not multiplayer.is_server():
		push_error("[WeaponDefenseSystem] transfer_token must be called on server")
		return
	if token_type == TokenType.NONE:
		return
	if from_team != GameState.TeamID.NONE and team_tokens.has(from_team):
		team_tokens[from_team][token_type] = false
		tokens_updated.emit(from_team)
	if team_tokens.has(to_team):
		team_tokens[to_team][token_type] = true
		tokens_updated.emit(to_team)
	rpc_sync_all_tokens.rpc(_serialize_tokens())

# ---------------------------------------------------------------------------
# Public API — Contributor helpers
# ---------------------------------------------------------------------------

## Returns session_id of the player with highest contribution in a team.
## Tie-break: lowest session_id string (GDD Formula 6).
func get_highest_contributor(team_id: GameState.TeamID) -> String:
	var members: Array = (GameState.teams.get(team_id, {}) as Dictionary).get("members", []) as Array
	var best_id: String = ""
	var best_score: int = -1
	for pid: String in members:
		var score: int = GameState.player_contribution.get(pid, 0) as int
		if score > best_score or (score == best_score and (best_id.is_empty() or pid < best_id)):
			best_score = score
			best_id    = pid
	return best_id

# ---------------------------------------------------------------------------
# Public API — Purchase Flow (server-only)
# ---------------------------------------------------------------------------

## Propose a weapon or defense purchase with veto window.
## castle_id is required for defense purchases (which castle to equip).
## Called from GameMap UI or test button.
func request_purchase(
	session_id: String,
	item_type_key: int,
	is_weapon: bool,
	castle_id: String = ""
) -> void:
	if not multiplayer.is_server():
		push_error("[WeaponDefenseSystem] request_purchase must be called on server")
		return

	var player_data: Dictionary = GameState.players.get(session_id, {}) as Dictionary
	var team_id: GameState.TeamID = player_data.get("team_id", GameState.TeamID.NONE) as GameState.TeamID
	if team_id == GameState.TeamID.NONE:
		_reject_purchase_to_peer(session_id, "not_on_team")
		return

	# Guard: only one purchase request per team at a time
	if _pending_purchases.has(team_id):
		_reject_purchase_to_peer(session_id, "purchase_pending")
		return

	# Guard: initiator must be highest contributor (GDD Rule 4)
	var initiator := get_highest_contributor(team_id)
	if not initiator.is_empty() and initiator != session_id:
		_reject_purchase_to_peer(session_id, "not_initiator")
		return

	# Guard: initiator must be IDLE — not in an active quiz at request time (GDD Rule 4)
	if QuizSystem.is_player_in_quiz(session_id):
		_reject_purchase_to_peer(session_id, "player_in_quiz")
		return

	# Guard: can buy this item?
	if is_weapon:
		var wt: WeaponType = item_type_key as WeaponType
		if get_weapon_state(team_id, wt) == ItemState.IN_INVENTORY:
			_reject_purchase_to_peer(session_id, "already_owned")
			return
		if not _can_afford_weapon(team_id, wt):
			_reject_purchase_to_peer(session_id, "insufficient_resources")
			return
	else:
		var dt: DefenseType = item_type_key as DefenseType
		if not castle_id.is_empty() and MapManager.get_castle_owner(castle_id) != team_id:
			_reject_purchase_to_peer(session_id, "not_castle_owner")
			return
		if not _can_afford_defense(team_id, dt):
			_reject_purchase_to_peer(session_id, "insufficient_resources")
			return

	_pending_purchases[team_id] = {
		"item_type":    item_type_key,
		"is_weapon":    is_weapon,
		"castle_id":    castle_id,
		"initiator_id": session_id,
		"votes":        {},
		"timer":        VETO_WINDOW_SECONDS,
	}

	rpc_purchase_proposed.rpc(int(team_id), session_id, item_type_key, is_weapon, VETO_WINDOW_SECONDS)
	purchase_proposed.emit(team_id, session_id, item_type_key, is_weapon, VETO_WINDOW_SECONDS)
	push_warning("[WeaponDefenseSystem] Purchase proposed: team=%d item=%d is_weapon=%s" % [
		int(team_id), item_type_key, str(is_weapon)
	])


## Submit a vote (approve or veto) for the pending purchase of a team.
## Called from GameMap UI when a player taps Approve/Veto.
func submit_vote(session_id: String, team_id: GameState.TeamID, is_veto: bool) -> void:
	if not multiplayer.is_server():
		push_error("[WeaponDefenseSystem] submit_vote must be called on server")
		return
	if not _pending_purchases.has(team_id):
		return
	var req: Dictionary = _pending_purchases[team_id] as Dictionary
	var votes: Dictionary = req["votes"] as Dictionary
	if votes.has(session_id):
		return  # Duplicate vote — EC5: silent ignore
	votes[session_id] = is_veto
	if is_veto:
		_reject_purchase(team_id, session_id)

# ---------------------------------------------------------------------------
# Private — Veto window tick
# ---------------------------------------------------------------------------

func _tick_purchase_veto_windows(delta: float) -> void:
	for team_id: GameState.TeamID in _pending_purchases.keys():
		var req: Dictionary = _pending_purchases[team_id] as Dictionary
		req["timer"] = (req["timer"] as float) - delta
		if (req["timer"] as float) <= 0.0:
			_approve_purchase(team_id)


func _reject_purchase(team_id: GameState.TeamID, vetoer_id: String) -> void:
	if not _pending_purchases.has(team_id):
		return
	var req: Dictionary = _pending_purchases[team_id] as Dictionary
	_pending_purchases.erase(team_id)
	var item_type: int  = req["item_type"] as int
	var is_weapon: bool = req["is_weapon"] as bool
	rpc_purchase_result.rpc(int(team_id), false, item_type, is_weapon, "vetoed")
	purchase_vetoed.emit(team_id, vetoer_id)
	purchase_result.emit(team_id, false, item_type, is_weapon, "vetoed")
	push_warning("[WeaponDefenseSystem] Purchase vetoed by %s" % vetoer_id)


func _approve_purchase(team_id: GameState.TeamID) -> void:
	if not _pending_purchases.has(team_id):
		return
	var req: Dictionary = _pending_purchases[team_id] as Dictionary
	_pending_purchases.erase(team_id)

	var item_type: int    = req["item_type"] as int
	var is_weapon: bool   = req["is_weapon"] as bool
	var castle_id: String = req.get("castle_id", "") as String

	if is_weapon:
		var wt: WeaponType = item_type as WeaponType
		# Re-check resources at approve time (EC3 — resources may have changed during veto window)
		if not _can_afford_weapon(team_id, wt):
			rpc_purchase_result.rpc(int(team_id), false, item_type, is_weapon, "insufficient_resources")
			purchase_result.emit(team_id, false, item_type, is_weapon, "insufficient_resources")
			return
		var cost: Dictionary = WEAPON_DATA.get(wt, {}) as Dictionary
		ResourceManager.deduct_resources(team_id, cost["wood"] as int, cost["stone"] as int, cost["iron"] as int)
		set_weapon_state(team_id, wt, ItemState.IN_INVENTORY)
	else:
		var dt: DefenseType = item_type as DefenseType
		# Re-check resources and castle ownership (EC3)
		if not _can_afford_defense(team_id, dt):
			rpc_purchase_result.rpc(int(team_id), false, item_type, is_weapon, "insufficient_resources")
			purchase_result.emit(team_id, false, item_type, is_weapon, "insufficient_resources")
			return
		if not castle_id.is_empty() and MapManager.get_castle_owner(castle_id) != team_id:
			rpc_purchase_result.rpc(int(team_id), false, item_type, is_weapon, "lost_castle")
			purchase_result.emit(team_id, false, item_type, is_weapon, "lost_castle")
			return
		var cost: Dictionary = DEFENSE_DATA.get(dt, {}) as Dictionary
		ResourceManager.deduct_resources(team_id, cost["wood"] as int, cost["stone"] as int, cost["iron"] as int)
		if not castle_id.is_empty():
			set_castle_defense(castle_id, dt)

	rpc_purchase_result.rpc(int(team_id), true, item_type, is_weapon, "")
	purchase_result.emit(team_id, true, item_type, is_weapon, "")
	push_warning("[WeaponDefenseSystem] Purchase approved: team=%d item=%d is_weapon=%s" % [
		int(team_id), item_type, str(is_weapon)
	])

# ---------------------------------------------------------------------------
# Private — Affordability checks
# ---------------------------------------------------------------------------

func _can_afford_weapon(team_id: GameState.TeamID, weapon_type: WeaponType) -> bool:
	var cost: Dictionary = WEAPON_DATA.get(weapon_type, {}) as Dictionary
	if cost.is_empty():
		return false
	var res: Dictionary = ResourceManager.get_resources(team_id)
	return (res["wood"] as int)  >= (cost["wood"]  as int) \
		and (res["stone"] as int) >= (cost["stone"] as int) \
		and (res["iron"] as int)  >= (cost["iron"]  as int)


func _can_afford_defense(team_id: GameState.TeamID, defense_type: DefenseType) -> bool:
	var cost: Dictionary = DEFENSE_DATA.get(defense_type, {}) as Dictionary
	if cost.is_empty():
		return false
	var res: Dictionary = ResourceManager.get_resources(team_id)
	return (res["wood"] as int)  >= (cost["wood"]  as int) \
		and (res["stone"] as int) >= (cost["stone"] as int) \
		and (res["iron"] as int)  >= (cost["iron"]  as int)


func _reject_purchase_to_peer(session_id: String, reason: String) -> void:
	push_warning("[WeaponDefenseSystem] Purchase rejected for %s: %s" % [session_id, reason])
	# UI feedback — handled by purchase_result signal via RPC if needed

# ---------------------------------------------------------------------------
# Private — Serialization for snapshot / RPC
# ---------------------------------------------------------------------------

func _serialize_tokens() -> Dictionary:
	var result: Dictionary = {}
	for tid: GameState.TeamID in team_tokens:
		result[int(tid)] = {}
		for tok: TokenType in (team_tokens[tid] as Dictionary):
			(result[int(tid)] as Dictionary)[int(tok)] = (team_tokens[tid] as Dictionary)[tok] as bool
	return result


func _serialize_weapons(team_id: GameState.TeamID) -> Dictionary:
	var result: Dictionary = {}
	for wt: WeaponType in (team_weapons.get(team_id, {}) as Dictionary):
		result[int(wt)] = int((team_weapons[team_id] as Dictionary)[wt] as ItemState)
	return result


func serialize_for_snapshot() -> Dictionary:
	var weapons: Dictionary = {}
	for tid: GameState.TeamID in team_weapons:
		weapons[int(tid)] = _serialize_weapons(tid)
	var defenses: Dictionary = {}
	for cid: String in castle_defenses:
		defenses[cid] = int(castle_defenses[cid] as DefenseType)
	return {
		"weapons":  weapons,
		"defenses": defenses,
		"tokens":   _serialize_tokens(),
	}


func apply_snapshot(data: Dictionary) -> void:
	_init_inventories()
	var weapons: Dictionary = data.get("weapons", {}) as Dictionary
	for tid_key: int in weapons:
		var tid: GameState.TeamID = tid_key as GameState.TeamID
		for wt_key: int in (weapons[tid_key] as Dictionary):
			team_weapons[tid][wt_key as WeaponType] = (weapons[tid_key] as Dictionary)[wt_key] as ItemState
	castle_defenses.clear()
	var defenses: Dictionary = data.get("defenses", {}) as Dictionary
	for cid: String in defenses:
		castle_defenses[cid] = defenses[cid] as DefenseType
	var token_data: Dictionary = data.get("tokens", {}) as Dictionary
	for tid_key: int in token_data:
		var tid: GameState.TeamID = tid_key as GameState.TeamID
		for tok_key: int in (token_data[tid_key] as Dictionary):
			team_tokens[tid][tok_key as TokenType] = (token_data[tid_key] as Dictionary)[tok_key] as bool

# ---------------------------------------------------------------------------
# RPC: Server → all clients
# ---------------------------------------------------------------------------

## Sync token holdings to all clients.
@rpc("authority", "reliable")
func rpc_sync_all_tokens(token_data: Dictionary) -> void:
	if multiplayer.is_server():
		return
	for tid_key: int in token_data:
		var tid: GameState.TeamID = tid_key as GameState.TeamID
		for tok_key: int in (token_data[tid_key] as Dictionary):
			(team_tokens[tid] as Dictionary)[tok_key as TokenType] = \
				(token_data[tid_key] as Dictionary)[tok_key] as bool
		tokens_updated.emit(tid)


## Sync one team's weapon inventory.
@rpc("authority", "reliable")
func rpc_sync_team_weapons(team_id_int: int, weapon_data: Dictionary) -> void:
	if multiplayer.is_server():
		return
	var tid: GameState.TeamID = team_id_int as GameState.TeamID
	for wt_key: int in weapon_data:
		(team_weapons[tid] as Dictionary)[wt_key as WeaponType] = weapon_data[wt_key] as ItemState
	inventory_updated.emit(tid)


## Sync one castle's defense. No call_local — server updates state in set_castle_defense()
## before calling this RPC, consistent with rpc_sync_resources/rpc_sync_gold pattern.
@rpc("authority", "reliable")
func rpc_sync_castle_defense(castle_id: String, defense_type_int: int) -> void:
	if multiplayer.is_server():
		return
	var dt: DefenseType = defense_type_int as DefenseType
	if dt == DefenseType.NONE:
		castle_defenses.erase(castle_id)
	else:
		castle_defenses[castle_id] = dt
	castle_defense_updated.emit(castle_id, dt)


## Broadcast purchase proposed (veto window open) to all clients.
@rpc("authority", "reliable")
func rpc_purchase_proposed(team_id_int: int, initiator_id: String, item_type_key: int, is_weapon: bool, timer: float) -> void:
	if multiplayer.is_server():
		return
	purchase_proposed.emit(team_id_int as GameState.TeamID, initiator_id, item_type_key, is_weapon, timer)


## Broadcast purchase result (approved or rejected) to all clients.
@rpc("authority", "reliable")
func rpc_purchase_result(team_id_int: int, approved: bool, item_type_key: int, is_weapon: bool, reason: String) -> void:
	if multiplayer.is_server():
		return
	purchase_result.emit(team_id_int as GameState.TeamID, approved, item_type_key, is_weapon, reason)

# ---------------------------------------------------------------------------
# RPC: Client → Server (vote submission)
# ---------------------------------------------------------------------------

## Client submits veto vote. is_veto = true to block purchase.
@rpc("any_peer", "reliable")
func rpc_submit_purchase_vote(team_id_int: int, is_veto: bool) -> void:
	if not multiplayer.is_server():
		return
	var peer_id := multiplayer.get_remote_sender_id()
	if not AntiCheat.check_rpc(peer_id):
		return
	var session_id := NetworkManager.get_session_id(peer_id)
	if session_id.is_empty():
		return
	submit_vote(session_id, team_id_int as GameState.TeamID, is_veto)
