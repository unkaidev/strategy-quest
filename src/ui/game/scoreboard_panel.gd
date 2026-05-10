## ScoreboardPanel — Compact ranking overlay shown during PLAYING state.
## Displays all 3 teams sorted by rank (gold, castle_count, token_count).
## Auto-rebuilds on ranking_changed. Force-hides only when local player is in quiz.
## Host compact view shows all 3 teams' gold+castles+tokens in one panel.
## Build layout programmatically — no .tscn dependency.
## See: design/gdd/ui-hud-system.md §3
class_name ScoreboardPanel
extends PanelContainer

# ---------------------------------------------------------------------------
# Constants — Tuning Knobs
# ---------------------------------------------------------------------------

const _BASE_FONT: Dictionary = {
	"title":       13,
	"rank":        12,
	"team_name":   12,
	"gold":        11,
	"castles":     11,
	"tokens":      11,
	"separator":   10,
}

const _TEXTS := {
	"VI": {
		"title":         "Bảng Xếp Hạng",
		"rank_fmt":      "#%d",
		"gold_fmt":      "Vàng: %d",
		"castles_fmt":   "Lâu đài: %d",
		"tokens_fmt":    "Token: %d",
		"team_red":      "Đỏ",
		"team_blue":     "Xanh",
		"team_yellow":   "Vàng",
	},
	"EN": {
		"title":         "Scoreboard",
		"rank_fmt":      "#%d",
		"gold_fmt":      "Gold: %d",
		"castles_fmt":   "Castles: %d",
		"tokens_fmt":    "Tokens: %d",
		"team_red":      "Red",
		"team_blue":     "Blue",
		"team_yellow":   "Yellow",
	},
}

# ---------------------------------------------------------------------------
# State
# ---------------------------------------------------------------------------

## True when the local player's quiz is active — panel force-hides.
var _quiz_hidden: bool = false

## True when player manually toggled panel off via Tab / ui_scoreboard action.
var _user_hidden: bool = false

## Title label — rebuilt each ranking change via _rebuild_rows().
var _title_label: Label = null

## Container that holds per-team rows. Rebuilt on ranking_changed.
var _rows_container: VBoxContainer = null

# ---------------------------------------------------------------------------
# Lifecycle
# ---------------------------------------------------------------------------

func _ready() -> void:
	_build_layout()
	_connect_signals()
	_rebuild_rows()
	_apply_text_preset()


func _exit_tree() -> void:
	if ScoringRanking.ranking_changed.is_connected(_on_ranking_changed):
		ScoringRanking.ranking_changed.disconnect(_on_ranking_changed)
	if QuizSystem.quiz_active_changed.is_connected(_on_quiz_active_changed):
		QuizSystem.quiz_active_changed.disconnect(_on_quiz_active_changed)
	if GameState.match_state_changed.is_connected(_on_match_state_changed):
		GameState.match_state_changed.disconnect(_on_match_state_changed)
	if SettingsManager.text_preset_changed.is_connected(_on_text_preset_changed):
		SettingsManager.text_preset_changed.disconnect(_on_text_preset_changed)
	if SettingsManager.colorblind_mode_changed.is_connected(_on_colorblind_mode_changed):
		SettingsManager.colorblind_mode_changed.disconnect(_on_colorblind_mode_changed)

# ---------------------------------------------------------------------------
# Layout construction
# ---------------------------------------------------------------------------

func _build_layout() -> void:
	# Outer panel style
	var outer_style := StyleBoxFlat.new()
	outer_style.bg_color              = Color(0.08, 0.08, 0.10, 0.90)
	outer_style.border_color          = Color(0.35, 0.35, 0.40, 0.80)
	outer_style.border_width_left     = 1
	outer_style.border_width_right    = 1
	outer_style.border_width_top      = 1
	outer_style.border_width_bottom   = 1
	outer_style.corner_radius_top_left     = 6
	outer_style.corner_radius_top_right    = 6
	outer_style.corner_radius_bottom_left  = 6
	outer_style.corner_radius_bottom_right = 6
	outer_style.content_margin_left   = 8.0
	outer_style.content_margin_right  = 8.0
	outer_style.content_margin_top    = 6.0
	outer_style.content_margin_bottom = 6.0
	add_theme_stylebox_override("panel", outer_style)

	custom_minimum_size = Vector2(180.0, 0.0)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	add_child(vbox)

	# Title label
	_title_label = Label.new()
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_title_label)

	# Separator
	var sep := HSeparator.new()
	vbox.add_child(sep)

	# Rows container — rebuilt on ranking_changed
	_rows_container = VBoxContainer.new()
	_rows_container.add_theme_constant_override("separation", 3)
	vbox.add_child(_rows_container)

	# Update title text
	var lang := SettingsManager.current_language
	var t: Dictionary = _TEXTS.get(lang, _TEXTS["VI"]) as Dictionary
	_title_label.text = t["title"] as String


func _connect_signals() -> void:
	ScoringRanking.ranking_changed.connect(_on_ranking_changed)
	QuizSystem.quiz_active_changed.connect(_on_quiz_active_changed)
	GameState.match_state_changed.connect(_on_match_state_changed)
	SettingsManager.text_preset_changed.connect(_on_text_preset_changed)
	SettingsManager.colorblind_mode_changed.connect(_on_colorblind_mode_changed)

# ---------------------------------------------------------------------------
# Row rebuild (queue_free + rebuild on ranking_changed — A2)
# ---------------------------------------------------------------------------

func _rebuild_rows() -> void:
	if _rows_container == null:
		return

	# Free all existing row children
	for child: Node in _rows_container.get_children():
		child.queue_free()

	var lang := SettingsManager.current_language
	var t: Dictionary = _TEXTS.get(lang, _TEXTS["VI"]) as Dictionary
	var ranking: Array[Dictionary] = ScoringRanking.get_live_ranking()

	for entry: Dictionary in ranking:
		var team_id: GameState.TeamID = entry["team_id"] as GameState.TeamID
		var rank: int       = entry["rank"] as int
		var gold: int       = entry["gold"] as int
		var castles: int    = entry["castle_count"] as int
		var tokens: int     = entry["token_count"] as int
		var team_color: Color = SettingsManager.get_team_color(team_id)

		# Row panel with team-colored left border
		var row_panel := PanelContainer.new()
		var row_style := StyleBoxFlat.new()
		row_style.bg_color                = Color(team_color.r, team_color.g, team_color.b, 0.15)
		row_style.border_color            = team_color
		row_style.border_width_left       = 3
		row_style.border_width_right      = 0
		row_style.border_width_top        = 0
		row_style.border_width_bottom     = 0
		row_style.corner_radius_top_left     = 3
		row_style.corner_radius_top_right    = 3
		row_style.corner_radius_bottom_left  = 3
		row_style.corner_radius_bottom_right = 3
		row_style.content_margin_left   = 6.0
		row_style.content_margin_right  = 4.0
		row_style.content_margin_top    = 2.0
		row_style.content_margin_bottom = 2.0
		row_panel.add_theme_stylebox_override("panel", row_style)
		_rows_container.add_child(row_panel)

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 4)
		row_panel.add_child(hbox)

		# Rank badge
		var rank_lbl := Label.new()
		rank_lbl.text = t["rank_fmt"] % rank
		rank_lbl.add_theme_color_override("font_color", Color.WHITE)
		rank_lbl.add_theme_font_size_override("font_size", SettingsManager.get_font_size(_BASE_FONT["rank"]))
		rank_lbl.custom_minimum_size = Vector2(26.0, 0.0)
		hbox.add_child(rank_lbl)

		# Team name
		var name_lbl := Label.new()
		name_lbl.text = _team_name(team_id, t)
		name_lbl.add_theme_color_override("font_color", team_color)
		name_lbl.add_theme_font_size_override("font_size", SettingsManager.get_font_size(_BASE_FONT["team_name"]))
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hbox.add_child(name_lbl)

		# Stats vbox (gold / castles / tokens)
		var stats_vbox := VBoxContainer.new()
		stats_vbox.add_theme_constant_override("separation", 2)
		hbox.add_child(stats_vbox)

		var gold_lbl := Label.new()
		gold_lbl.text = t["gold_fmt"] % gold
		gold_lbl.add_theme_color_override("font_color", Color(0.95, 0.85, 0.30, 1.0))
		gold_lbl.add_theme_font_size_override("font_size", SettingsManager.get_font_size(_BASE_FONT["gold"]))
		stats_vbox.add_child(gold_lbl)

		var castles_lbl := Label.new()
		castles_lbl.text = t["castles_fmt"] % castles
		castles_lbl.add_theme_color_override("font_color", Color(0.85, 0.85, 0.85, 1.0))
		castles_lbl.add_theme_font_size_override("font_size", SettingsManager.get_font_size(_BASE_FONT["castles"]))
		stats_vbox.add_child(castles_lbl)

		var tokens_lbl := Label.new()
		tokens_lbl.text = t["tokens_fmt"] % tokens
		tokens_lbl.add_theme_color_override("font_color", Color(0.75, 0.90, 0.75, 1.0))
		tokens_lbl.add_theme_font_size_override("font_size", SettingsManager.get_font_size(_BASE_FONT["tokens"]))
		stats_vbox.add_child(tokens_lbl)

	_update_visibility()


# ---------------------------------------------------------------------------
# Visibility logic — A1: force-hide only when local player's quiz is active
# ---------------------------------------------------------------------------

func _update_visibility() -> void:
	visible = (not _quiz_hidden) and (not _user_hidden)


func _unhandled_input(event: InputEvent) -> void:
	var is_toggle: bool
	if InputMap.has_action("ui_scoreboard"):
		is_toggle = event.is_action_pressed("ui_scoreboard")
	else:
		is_toggle = event is InputEventKey and event.pressed \
			and not event.echo and event.keycode == KEY_TAB
	if is_toggle:
		_user_hidden = not _user_hidden
		_update_visibility()
		get_viewport().set_input_as_handled()

# ---------------------------------------------------------------------------
# Signal handlers
# ---------------------------------------------------------------------------

func _on_ranking_changed() -> void:
	_rebuild_rows()


func _on_quiz_active_changed(session_id: String, is_active: bool) -> void:
	# Only respond to the local player's quiz session
	if session_id != GameState.my_session_id:
		return
	_quiz_hidden = is_active
	_update_visibility()


func _on_match_state_changed(new_state: GameState.MatchState) -> void:
	match new_state:
		GameState.MatchState.PLAYING:
			_update_visibility()
		GameState.MatchState.PAUSED:
			pass
		_:
			# RESULTS, ENDED, LOBBY — hide to avoid overlapping results screen
			visible = false


func _on_text_preset_changed(_preset: String) -> void:
	_apply_text_preset()
	_rebuild_rows()
	var lang := SettingsManager.current_language
	var t: Dictionary = _TEXTS.get(lang, _TEXTS["VI"]) as Dictionary
	if _title_label != null:
		_title_label.text = t["title"] as String


func _on_colorblind_mode_changed(_mode: String) -> void:
	_rebuild_rows()

# ---------------------------------------------------------------------------
# Text preset
# ---------------------------------------------------------------------------

func _apply_text_preset() -> void:
	if _title_label != null:
		_title_label.add_theme_font_size_override(
			"font_size", SettingsManager.get_font_size(_BASE_FONT["title"])
		)

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

func _team_name(team_id: GameState.TeamID, t: Dictionary) -> String:
	match team_id:
		GameState.TeamID.RED:    return t["team_red"] as String
		GameState.TeamID.BLUE:   return t["team_blue"] as String
		GameState.TeamID.YELLOW: return t["team_yellow"] as String
		_:                       return "???"
