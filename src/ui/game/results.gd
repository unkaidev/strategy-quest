## Results screen — displayed after match ends (RESULTS state).
## Shows team rankings by gold, top contributors per team, dismiss button for host.
## See: design/gdd/scoring-ranking.md, design/gdd/match-state-machine.md (Rule G3)
class_name Results
extends Control

# ---------------------------------------------------------------------------
# Constants
# ---------------------------------------------------------------------------


const _TEXTS: Dictionary = {
	"VI": {
		"title":       "Kết Quả Trận Đấu",
		"gold_fmt":    "%d vàng",
		"top_fmt":     "Top: %s (%d câu đúng)",
		"top_none":    "Top: —",
		"draw_suffix": " (đồng hạng)",
		"dismiss":     "Kết Thúc & Quay Lại Phòng Chờ",
		"team_red":    "Đội Đỏ",
		"team_blue":   "Đội Xanh",
		"team_yellow": "Đội Vàng",
	},
	"EN": {
		"title":       "Match Results",
		"gold_fmt":    "%d gold",
		"top_fmt":     "Top: %s (%d correct)",
		"top_none":    "Top: —",
		"draw_suffix": " (draw)",
		"dismiss":     "Finish & Return to Lobby",
		"team_red":    "Red Team",
		"team_blue":   "Blue Team",
		"team_yellow": "Yellow Team",
	},
}

# ---------------------------------------------------------------------------
# Node references
# ---------------------------------------------------------------------------

@onready var _title_label:        Label         = $Background/VBox/TitleLabel
@onready var _rankings_container: VBoxContainer = $Background/VBox/RankingsContainer
@onready var _dismiss_button:     Button        = $Background/VBox/DismissButton

# ---------------------------------------------------------------------------
# Lifecycle
# ---------------------------------------------------------------------------

func _ready() -> void:
	assert(_title_label        != null, "Missing: Background/VBox/TitleLabel")
	assert(_rankings_container != null, "Missing: Background/VBox/RankingsContainer")
	assert(_dismiss_button     != null, "Missing: Background/VBox/DismissButton")

	_dismiss_button.visible = GameState.host_mode
	_dismiss_button.pressed.connect(_on_dismiss_pressed)

	NetworkManager.results_dismissed.connect(_on_results_dismissed)
	SettingsManager.colorblind_mode_changed.connect(_on_colorblind_mode_changed)
	SettingsManager.text_preset_changed.connect(_on_text_preset_changed)

	_update_ui_text()
	_build_rankings()
	_apply_text_preset()
	_wire_ui_click_sfx()


func _wire_ui_click_sfx() -> void:
	for btn: Button in find_children("*", "Button", true, false):
		btn.pressed.connect(func() -> void: AudioManager.play_sfx("ui_click"))


func _exit_tree() -> void:
	if NetworkManager.results_dismissed.is_connected(_on_results_dismissed):
		NetworkManager.results_dismissed.disconnect(_on_results_dismissed)
	if SettingsManager.colorblind_mode_changed.is_connected(_on_colorblind_mode_changed):
		SettingsManager.colorblind_mode_changed.disconnect(_on_colorblind_mode_changed)
	if SettingsManager.text_preset_changed.is_connected(_on_text_preset_changed):
		SettingsManager.text_preset_changed.disconnect(_on_text_preset_changed)

# ---------------------------------------------------------------------------
# Build rankings UI
# ---------------------------------------------------------------------------

func _build_rankings() -> void:
	for child: Node in _rankings_container.get_children():
		child.queue_free()

	var t := _t_dict()
	var ranked := _compute_rankings()

	for entry: Dictionary in ranked:
		var team_id: GameState.TeamID = entry["team_id"] as GameState.TeamID
		var rank: int                 = entry["rank"] as int
		var gold: int                 = entry["gold"] as int
		var is_draw: bool             = entry.get("is_draw", false) as bool

		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(0, 88)
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 20)

		# Rank badge
		var rank_lbl := Label.new()
		rank_lbl.text = "#%d%s" % [rank, t["draw_suffix"] if is_draw else ""]
		rank_lbl.add_theme_font_size_override("font_size", SettingsManager.get_font_size(32))
		rank_lbl.custom_minimum_size = Vector2(88, 0)
		rank_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rank_lbl.vertical_alignment   = VERTICAL_ALIGNMENT_CENTER
		hbox.add_child(rank_lbl)

		# Team info column
		var vbox := VBoxContainer.new()
		vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vbox.add_theme_constant_override("separation", 4)

		var name_lbl := Label.new()
		name_lbl.text = _team_name(team_id)
		name_lbl.modulate = SettingsManager.get_team_color(team_id)
		name_lbl.add_theme_font_size_override("font_size", SettingsManager.get_font_size(22))
		vbox.add_child(name_lbl)

		var gold_lbl := Label.new()
		gold_lbl.text = t["gold_fmt"] % gold
		gold_lbl.add_theme_font_size_override("font_size", SettingsManager.get_font_size(16))
		vbox.add_child(gold_lbl)

		var top_lbl := Label.new()
		top_lbl.text = _top_contributor_text(team_id)
		top_lbl.add_theme_font_size_override("font_size", SettingsManager.get_font_size(13))
		top_lbl.modulate = Color(0.75, 0.75, 0.75)
		vbox.add_child(top_lbl)

		hbox.add_child(vbox)
		panel.add_child(hbox)
		_rankings_container.add_child(panel)

# ---------------------------------------------------------------------------
# Ranking logic (scoring-ranking.md Formula 2)
# ---------------------------------------------------------------------------

## Returns Array[Dictionary] sorted by gold DESC with competition ranking assigned.
## Tie-break order: 1) gold DESC, 2) castle count DESC, 3) token count DESC.
## Each entry: { team_id, gold, castles, tokens, rank, is_draw }
func _compute_rankings() -> Array[Dictionary]:
	var teams_data: Array[Dictionary] = []
	for team_id: GameState.TeamID in [GameState.TeamID.RED, GameState.TeamID.BLUE, GameState.TeamID.YELLOW]:
		teams_data.append({
			"team_id": team_id,
			"gold":    GameState.gold.get(team_id, 0) as int,
			"castles": MapManager.get_castles_owned_by(team_id).size(),
			"tokens":  _count_tokens(team_id),
			"rank":    1,
			"is_draw": false,
		})

	# Sort: gold DESC → castle count DESC → token count DESC (scoring-ranking.md Rule 2)
	teams_data.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ga: int = a["gold"] as int
		var gb: int = b["gold"] as int
		if ga != gb:
			return ga > gb
		var ca: int = a["castles"] as int
		var cb: int = b["castles"] as int
		if ca != cb:
			return ca > cb
		# Token count tie-break (scoring-ranking.md Rule 2 step 3 — S3)
		return (a["tokens"] as int) > (b["tokens"] as int)
	)

	# Assign competition ranks.
	# Tied teams (all three criteria equal) share the same rank; next rank is skipped.
	for i: int in teams_data.size():
		var entry: Dictionary = teams_data[i]
		if i == 0:
			entry["rank"]    = 1
			entry["is_draw"] = false
		else:
			var prev: Dictionary = teams_data[i - 1]
			var tied: bool = (
				(entry["gold"]    as int) == (prev["gold"]    as int)
				and (entry["castles"] as int) == (prev["castles"] as int)
				and (entry["tokens"]  as int) == (prev["tokens"]  as int)
			)
			if tied:
				entry["rank"]    = prev["rank"] as int
				entry["is_draw"] = true
				teams_data[i - 1]["is_draw"] = true
			else:
				entry["rank"]    = i + 1  # competition ranking — skips tied positions
				entry["is_draw"] = false

	return teams_data

# ---------------------------------------------------------------------------
# Top contributor (scoring-ranking.md Formula 3)
# ---------------------------------------------------------------------------

## Returns "Top: Name1, Name2 (N câu đúng)" — or "Top: —" if team is empty.
func _top_contributor_text(team_id: GameState.TeamID) -> String:
	var t := _t_dict()
	var members: Array = GameState.teams[team_id]["members"] as Array
	if members.is_empty():
		return t["top_none"] as String

	var max_correct := 0
	for pid: String in members:
		var count: int = GameState.quiz_correct_count.get(pid, 0) as int
		if count > max_correct:
			max_correct = count

	var top_names: Array[String] = []
	for pid: String in members:
		if (GameState.quiz_correct_count.get(pid, 0) as int) == max_correct:
			var pdata: Dictionary = GameState.players.get(pid, {}) as Dictionary
			top_names.append(pdata.get("display_name", pid.left(8)) as String)

	if top_names.is_empty():
		return t["top_none"] as String
	return t["top_fmt"] % [", ".join(PackedStringArray(top_names)), max_correct]

# ---------------------------------------------------------------------------
# Button handlers & network callbacks
# ---------------------------------------------------------------------------

func _on_dismiss_pressed() -> void:
	if not multiplayer.is_server():
		return
	NetworkManager.dismiss_results()


func _on_colorblind_mode_changed(_mode: String) -> void:
	_build_rankings()  # Rebuild to apply new team colors


func _on_text_preset_changed(_preset: String) -> void:
	_apply_text_preset()
	_build_rankings()  # Rebuild to apply new font sizes to dynamic labels


func _apply_text_preset() -> void:
	_title_label.add_theme_font_size_override("font_size", SettingsManager.get_font_size(32))


func _on_results_dismissed() -> void:
	get_tree().change_scene_to_file("res://src/ui/lobby/Lobby.tscn")

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

## Returns number of tokens currently held by a team (0–3).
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


func _team_name(team_id: GameState.TeamID) -> String:
	var t := _t_dict()
	match team_id:
		GameState.TeamID.RED:    return t["team_red"] as String
		GameState.TeamID.BLUE:   return t["team_blue"] as String
		GameState.TeamID.YELLOW: return t["team_yellow"] as String
		_:                       return "???"


func _update_ui_text() -> void:
	var t := _t_dict()
	_title_label.text    = t["title"] as String
	_dismiss_button.text = t["dismiss"] as String


func _t_dict() -> Dictionary:
	var lang := SettingsManager.current_language
	return _TEXTS.get(lang, _TEXTS["VI"]) as Dictionary
