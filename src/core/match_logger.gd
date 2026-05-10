## MatchLogger — Ghi match_YYYYMMDD_HHMMSS.json sau mỗi match kết thúc.
## Server-only: finalize_match() là no-op trên client.
## Output: user://match_logs/match_YYYYMMDD_HHMMSS.json
## See: design/gdd/scoring-ranking.md (S4-7)
extends Node

const MATCH_LOG_DIRECTORY: String = "user://match_logs/"

var _match_id: String = ""
var _start_time: float = 0.0

# ---------------------------------------------------------------------------
# Match lifecycle
# ---------------------------------------------------------------------------

## Call on server when match starts. match_id should match the AntiCheat log id.
func initialize_match(match_id: String) -> void:
	if not multiplayer.is_server():
		return
	_match_id   = match_id
	_start_time = Time.get_unix_time_from_system()
	_ensure_directory()


## Call on server when match ends — collects state and writes JSON to disk.
func finalize_match() -> void:
	if not multiplayer.is_server():
		return
	var end_time: float = Time.get_unix_time_from_system()
	_write_to_disk(_build_payload(end_time))
	_match_id = ""


## Full reset when returning to lobby.
func reset() -> void:
	_match_id   = ""
	_start_time = 0.0

# ---------------------------------------------------------------------------
# Payload builder
# ---------------------------------------------------------------------------

func _build_payload(end_time: float) -> Dictionary:
	var teams_data: Dictionary = {}
	for team_id: GameState.TeamID in [GameState.TeamID.RED, GameState.TeamID.BLUE, GameState.TeamID.YELLOW]:
		var members_data: Array[Dictionary] = []
		for pid: String in (GameState.teams[team_id]["members"] as Array):
			var pdata: Dictionary = GameState.players.get(pid, {}) as Dictionary
			members_data.append({
				"player_id":    pid,
				"display_name": pdata.get("display_name", "?") as String,
				"quiz_correct": GameState.quiz_correct_count.get(pid, 0) as int,
				"contribution": GameState.player_contribution.get(pid, 0) as int,
			})
		teams_data[_team_key(team_id)] = {
			"gold":    GameState.gold.get(team_id, 0) as int,
			"castles": MapManager.get_castles_owned_by(team_id).size(),
			"tokens":  _count_tokens(team_id),
			"members": members_data,
		}
	return {
		"match_id":     _match_id,
		"khoi":         GameState.selected_khoi,
		"started_at":   _start_time,
		"ended_at":     end_time,
		"duration_sec": snappedf(end_time - _start_time, 0.1),
		"teams":        teams_data,
	}

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

func _count_tokens(team_id: GameState.TeamID) -> int:
	var count: int = 0
	for tok: WeaponDefenseSystem.TokenType in [
		WeaponDefenseSystem.TokenType.MONG_THAN,
		WeaponDefenseSystem.TokenType.CHIEU_ROI_DO,
		WeaponDefenseSystem.TokenType.BAT_QUAI,
	]:
		if WeaponDefenseSystem.get_team_token(team_id, tok):
			count += 1
	return count


func _team_key(team_id: GameState.TeamID) -> String:
	match team_id:
		GameState.TeamID.RED:    return "RED"
		GameState.TeamID.BLUE:   return "BLUE"
		GameState.TeamID.YELLOW: return "YELLOW"
		_:                       return "NONE"

# ---------------------------------------------------------------------------
# File I/O
# ---------------------------------------------------------------------------

func _write_to_disk(payload: Dictionary) -> void:
	var path: String = MATCH_LOG_DIRECTORY + "match_%s.json" % _match_id
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("[MatchLogger] Không thể ghi '%s' (err=%d)" % [
			path, FileAccess.get_open_error()
		])
		return
	file.store_string(JSON.stringify(payload, "\t"))
	file.close()
	push_warning("[MatchLogger] Match log đã ghi: %s" % path)


func _ensure_directory() -> void:
	DirAccess.make_dir_recursive_absolute(
		ProjectSettings.globalize_path(MATCH_LOG_DIRECTORY)
	)
