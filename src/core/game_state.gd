## GameState — Global match state authority (server-side source of truth).
## Clients read from this via RPC sync from NetworkManager.
extends Node

# ---------------------------------------------------------------------------
# Enums
# ---------------------------------------------------------------------------

enum MatchState { LOBBY, COUNTDOWN, PLAYING, PAUSED, RESULTS }
enum TeamID { NONE = 0, RED = 1, BLUE = 2, YELLOW = 3 }

# ---------------------------------------------------------------------------
# Signals
# ---------------------------------------------------------------------------

signal match_state_changed(new_state: MatchState)
signal player_joined(player_id: String)
signal player_left(player_id: String)
signal team_updated(team_id: TeamID)
signal gold_updated(team_id: TeamID, new_amount: int)

# ---------------------------------------------------------------------------
# Match state
# ---------------------------------------------------------------------------

var match_state: MatchState = MatchState.LOBBY :
	set(value):
		match_state = value
		match_state_changed.emit(value)

# ---------------------------------------------------------------------------
# Players  { player_session_id: PlayerData }
# ---------------------------------------------------------------------------

## Set by RoleSelect — true if this instance is the host (teacher).
var host_mode: bool = false

## Session ID for this instance — generated fresh each launch (in-memory).
## Unique per process, so multiple instances on the same machine don't collide.
var my_session_id: String = ""

## Set by Startup "Đổi Mật Khẩu" button — tells RoleSelect to open in change-password mode.
var change_password_requested: bool = false

## Khối thi được chọn tại Pre-match Setup — broadcast tới tất cả clients.
var selected_khoi: String = ""

## Player data structure — mirrors team-management.md
var players: Dictionary = {}

## Returns a new PlayerData dictionary with default values.
func make_player(
	player_id: String,
	display_name: String,
	team_id: TeamID = TeamID.NONE
) -> Dictionary:
	return {
		"player_id": player_id,
		"display_name": display_name,
		"team_id": team_id,
		"connection_status": "CONNECTED",
		"is_ready": false,
		"peer_id": -1,  # ENet peer id
	}

# ---------------------------------------------------------------------------
# Teams  { TeamID: TeamData }
# ---------------------------------------------------------------------------

var teams: Dictionary = {
	TeamID.RED:    { "team_id": TeamID.RED,    "color_name": "Đỏ",   "members": [] },
	TeamID.BLUE:   { "team_id": TeamID.BLUE,   "color_name": "Xanh", "members": [] },
	TeamID.YELLOW: { "team_id": TeamID.YELLOW, "color_name": "Vàng", "members": [] },
}

# ---------------------------------------------------------------------------
# Resources  { TeamID: gold_amount }
# ---------------------------------------------------------------------------

var gold: Dictionary = {
	TeamID.RED:    0,
	TeamID.BLUE:   0,
	TeamID.YELLOW: 0,
}

# ---------------------------------------------------------------------------
# Quiz tracking  { player_session_id: correct_count }
# ---------------------------------------------------------------------------

var quiz_correct_count: Dictionary = {}

## Per-player cumulative resource contribution (W+S+I earned via correct quizzes).
## Used by WeaponDefenseSystem to determine purchase initiator (highest contributor).
## { player_session_id: int }
var player_contribution: Dictionary = {}

# ---------------------------------------------------------------------------
# Public API
# ---------------------------------------------------------------------------

## Register a player. Called by NetworkManager on peer_connected.
func add_player(player_id: String, display_name: String, peer_id: int) -> void:
	var data := make_player(player_id, display_name)
	data["peer_id"] = peer_id
	players[player_id] = data
	quiz_correct_count[player_id] = 0
	player_contribution[player_id] = 0
	player_joined.emit(player_id)


## Remove a player. Called by NetworkManager on peer_disconnected.
func remove_player(player_id: String) -> void:
	if player_id in players:
		var team_id: TeamID = players[player_id]["team_id"]
		_remove_from_team(player_id, team_id)
		players.erase(player_id)
		player_left.emit(player_id)


## Mark player as disconnected (keeps slot open for reconnect).
func mark_player_disconnected(player_id: String) -> void:
	if player_id in players:
		players[player_id]["connection_status"] = "DISCONNECTED"
		players[player_id]["is_ready"] = false


## Reconnect a player — restore their slot.
func reconnect_player(player_id: String, new_peer_id: int) -> void:
	if player_id in players:
		players[player_id]["connection_status"] = "CONNECTED"
		players[player_id]["peer_id"] = new_peer_id


## Remove player from their current team. Returns false if not in any team.
func leave_team(player_id: String) -> bool:
	if not player_id in players:
		return false
	var team_id: TeamID = players[player_id]["team_id"] as TeamID
	if team_id == TeamID.NONE:
		return false
	players[player_id]["team_id"] = TeamID.NONE
	_remove_from_team(player_id, team_id)
	return true


## Assign player to a team. Returns false if team is full (max 3) or team_id is invalid.
func assign_team(player_id: String, team_id: TeamID) -> bool:
	if team_id == TeamID.NONE:
		push_error("[GameState] assign_team called with TeamID.NONE for player: %s" % player_id)
		return false
	if not player_id in players:
		return false
	if teams[team_id]["members"].size() >= 3:
		return false

	# Remove from old team first
	var old_team: TeamID = players[player_id]["team_id"]
	if old_team != TeamID.NONE:
		_remove_from_team(player_id, old_team)

	players[player_id]["team_id"] = team_id
	teams[team_id]["members"].append(player_id)
	team_updated.emit(team_id)
	return true


## Set player ready status.
func set_player_ready(player_id: String, is_ready: bool) -> void:
	if player_id in players:
		players[player_id]["is_ready"] = is_ready


## Returns true if all connected players are ready and at least one is CONNECTED.
func all_players_ready() -> bool:
	if players.is_empty():
		return false
	var connected_count := 0
	for pid: String in players:
		if players[pid]["connection_status"] == "CONNECTED":
			connected_count += 1
			if not players[pid]["is_ready"]:
				return false
	return connected_count > 0


## Add gold to a team. Gold never decreases via this method.
func add_gold(team_id: TeamID, amount: int) -> void:
	if team_id == TeamID.NONE:
		push_error("[GameState] add_gold called with TeamID.NONE")
		return
	gold[team_id] += amount
	gold_updated.emit(team_id, gold[team_id])


## Set gold to an absolute value. Used by ResourceManager to apply server sync
## on clients without bypassing encapsulation.
func set_gold(team_id: TeamID, amount: int) -> void:
	if team_id == TeamID.NONE:
		push_error("[GameState] set_gold called with TeamID.NONE")
		return
	gold[team_id] = amount
	gold_updated.emit(team_id, amount)


## Deduct gold from a team. Returns false if insufficient funds or team_id invalid.
func spend_gold(team_id: TeamID, amount: int) -> bool:
	if team_id == TeamID.NONE:
		push_error("[GameState] spend_gold called with TeamID.NONE")
		return false
	if gold[team_id] < amount:
		return false
	gold[team_id] -= amount
	gold_updated.emit(team_id, gold[team_id])
	return true


## Reset all match state for a new game.
func reset() -> void:
	match_state = MatchState.LOBBY
	selected_khoi = ""
	players.clear()
	quiz_correct_count.clear()
	player_contribution.clear()
	for team_id: TeamID in teams:
		teams[team_id]["members"].clear()
	gold[TeamID.RED] = 0
	gold[TeamID.BLUE] = 0
	gold[TeamID.YELLOW] = 0


# ---------------------------------------------------------------------------
# Private helpers
# ---------------------------------------------------------------------------

func _remove_from_team(player_id: String, team_id: TeamID) -> void:
	if team_id == TeamID.NONE:
		return
	teams[team_id]["members"].erase(player_id)
	team_updated.emit(team_id)
