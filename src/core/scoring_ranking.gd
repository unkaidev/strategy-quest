## ScoringRanking — Live ranking facade + top contributor + results assembly.
## Delegates ranking math to OccupancySystem.get_final_scores(); does NOT duplicate logic.
## MatchLogger owns file export; this system owns UI-facing data aggregation only.
## See: design/gdd/scoring-ranking.md
extends Node

# ---------------------------------------------------------------------------
# Signals
# ---------------------------------------------------------------------------

## Emitted on all clients when any team's gold changes (HUD should refresh ranking).
signal ranking_changed()

## Emitted on all clients when RESULTS data is ready (end of match).
## results: Array[Dictionary] — same structure as get_results_data()
signal results_ready(results: Array)

# ---------------------------------------------------------------------------
# Lifecycle
# ---------------------------------------------------------------------------

func _ready() -> void:
	GameState.gold_updated.connect(_on_gold_updated)


# ---------------------------------------------------------------------------
# Public API — read-only, safe to call on any peer
# ---------------------------------------------------------------------------

## Returns current team ranking for live HUD.
## Each entry: { team_id, gold, castle_count, token_count, rank }
## Rank uses competition ranking (ties share same rank; next rank skipped).
## Usage: var ranking := ScoringRanking.get_live_ranking()
func get_live_ranking() -> Array[Dictionary]:
	return OccupancySystem.get_final_scores()


## Returns player IDs with the highest quiz_correct_count in the given team.
## Returns all tied players if multiple share the maximum.
## Returns empty array if team has no members.
## Usage: var top := ScoringRanking.get_top_contributors(GameState.TeamID.RED)
func get_top_contributors(team_id: GameState.TeamID) -> Array[String]:
	var members: Array = (GameState.teams[team_id] as Dictionary).get("members", []) as Array
	if members.is_empty():
		return []

	var max_correct: int = 0
	for pid: String in members:
		var count: int = GameState.quiz_correct_count.get(pid, 0) as int
		if count > max_correct:
			max_correct = count

	var result: Array[String] = []
	for pid: String in members:
		if (GameState.quiz_correct_count.get(pid, 0) as int) == max_correct:
			result.append(pid)
	return result


## Assembles full results payload for RESULTS screen.
## Returns Array[Dictionary], one entry per team, sorted by rank:
##   { team_id, color_name, rank, gold, castle_count, token_count,
##     top_contributors: [player_id, ...],
##     members: [{ player_id, display_name, quiz_correct_count }] }
## Usage: var data := ScoringRanking.get_results_data()
func get_results_data() -> Array[Dictionary]:
	var ranking: Array[Dictionary] = OccupancySystem.get_final_scores()
	var results: Array[Dictionary] = []

	for entry: Dictionary in ranking:
		var team_id: GameState.TeamID = entry["team_id"] as GameState.TeamID
		var team_data: Dictionary = GameState.teams[team_id] as Dictionary
		var members: Array = team_data.get("members", []) as Array

		var member_records: Array[Dictionary] = []
		for pid: String in members:
			var pdata: Dictionary = GameState.players.get(pid, {}) as Dictionary
			member_records.append({
				"player_id":          pid,
				"display_name":       pdata.get("display_name", pid) as String,
				"quiz_correct_count": GameState.quiz_correct_count.get(pid, 0) as int,
			})

		results.append({
			"team_id":          int(team_id),
			"color_name":       team_data.get("color_name", "") as String,
			"rank":             entry["rank"] as int,
			"gold":             entry["gold"] as int,
			"castle_count":     entry["castle_count"] as int,
			"token_count":      entry["token_count"] as int,
			"top_contributors": get_top_contributors(team_id),
			"members":          member_records,
		})

	return results


## Server: compute final results and broadcast to all clients.
## Called by NetworkManager.end_match() after match ends.
## Usage: ScoringRanking.broadcast_results()
func broadcast_results() -> void:
	if not multiplayer.is_server():
		push_error("[ScoringRanking] broadcast_results() must be called on server")
		return
	var results := get_results_data()
	rpc_results_ready.rpc(results)

# ---------------------------------------------------------------------------
# RPC: server → all clients
# ---------------------------------------------------------------------------

@rpc("authority", "call_local", "reliable")
func rpc_results_ready(results: Array) -> void:
	results_ready.emit(results)


@rpc("authority", "call_local", "unreliable")
func rpc_ranking_changed() -> void:
	ranking_changed.emit()

# ---------------------------------------------------------------------------
# Internal
# ---------------------------------------------------------------------------

func _on_gold_updated(_team_id: GameState.TeamID, _new_amount: int) -> void:
	if multiplayer.is_server():
		rpc_ranking_changed.rpc()  # call_local + reliable RPC reaches all peers including server
