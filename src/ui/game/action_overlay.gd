## ActionOverlay — Semi-transparent bottom panel showing pending purchase/attack proposals.
## Student view: shows proposals for own team only (GDD EC2 — không thấy team khác).
## Host view (S4-2): shows ALL pending proposals from all teams simultaneously.
## Veto countdown bar colour: green (>0.5) → yellow (0.2–0.5) → red (<0.2), GDD Formula 4.
## Automatically hidden when match is PAUSED (GDD EC6 — Pause > Action priority).
## See: design/gdd/ui-hud-system.md §3 Rule 5, §4 Formula 4
class_name ActionOverlay
extends Control

# ---------------------------------------------------------------------------
# Constants — Tuning Knobs (ui-hud-system.md §7)
# ---------------------------------------------------------------------------

## Veto bar fill ratio above which bar is green.
const VETO_THRESHOLD_HIGH: float = 0.5
## Veto bar fill ratio above which bar is yellow (below = red).
const VETO_THRESHOLD_LOW:  float = 0.2

const _COLOR_GREEN:  Color = Color(0.2, 0.85, 0.2)
const _COLOR_YELLOW: Color = Color(1.0,  0.80, 0.1)
const _COLOR_RED:    Color = Color(0.90, 0.20, 0.2)

# ---------------------------------------------------------------------------
# Node references
# ---------------------------------------------------------------------------

@onready var _panel: Panel         = $Panel
@onready var _list:  VBoxContainer = $Panel/Scroll/List

# ---------------------------------------------------------------------------
# State
# ---------------------------------------------------------------------------

## Active proposals. Keys: "purchase_<team_int>" | "attack_<castle_id>"
## Entry shape:
##   proposal_type: String ("purchase" | "attack")
##   team_id:        GameState.TeamID
##   initiator_id:   String (player session_id who proposed)
##   item_type_key:  int    (WeaponType or DefenseType — purchase only)
##   is_weapon:      bool   (purchase only)
##   castle_id:      String (attack only)
##   timer_max:      float
##   timer_remaining: float
var _proposals: Dictionary = {}

## Per-key UI nodes: { key → { "bar": ProgressBar, "cd": Label, "btn": Button } }
var _rows: Dictionary = {}

# ---------------------------------------------------------------------------
# Lifecycle
# ---------------------------------------------------------------------------

func _ready() -> void:
	assert(_panel != null, "ActionOverlay: Missing $Panel")
	assert(_list  != null, "ActionOverlay: Missing $Panel/Scroll/List")
	hide()

	WeaponDefenseSystem.purchase_proposed.connect(_on_purchase_proposed)
	WeaponDefenseSystem.purchase_vetoed.connect(_on_purchase_vetoed)
	WeaponDefenseSystem.purchase_result.connect(_on_purchase_result)
	CombatSystem.attack_proposed.connect(_on_attack_proposed)
	CombatSystem.attack_vetoed.connect(_on_attack_vetoed)
	CombatSystem.combat_resolved.connect(_on_combat_resolved)
	GameState.match_state_changed.connect(_on_match_state_changed)


func _exit_tree() -> void:
	if WeaponDefenseSystem.purchase_proposed.is_connected(_on_purchase_proposed):
		WeaponDefenseSystem.purchase_proposed.disconnect(_on_purchase_proposed)
	if WeaponDefenseSystem.purchase_vetoed.is_connected(_on_purchase_vetoed):
		WeaponDefenseSystem.purchase_vetoed.disconnect(_on_purchase_vetoed)
	if WeaponDefenseSystem.purchase_result.is_connected(_on_purchase_result):
		WeaponDefenseSystem.purchase_result.disconnect(_on_purchase_result)
	if CombatSystem.attack_proposed.is_connected(_on_attack_proposed):
		CombatSystem.attack_proposed.disconnect(_on_attack_proposed)
	if CombatSystem.attack_vetoed.is_connected(_on_attack_vetoed):
		CombatSystem.attack_vetoed.disconnect(_on_attack_vetoed)
	if CombatSystem.combat_resolved.is_connected(_on_combat_resolved):
		CombatSystem.combat_resolved.disconnect(_on_combat_resolved)
	if GameState.match_state_changed.is_connected(_on_match_state_changed):
		GameState.match_state_changed.disconnect(_on_match_state_changed)


func _process(delta: float) -> void:
	if not visible or _proposals.is_empty():
		return
	for key: String in _proposals:
		var entry: Dictionary = _proposals[key] as Dictionary
		entry["timer_remaining"] = maxf((entry["timer_remaining"] as float) - delta, 0.0)
		_update_row_timer(key, entry)

# ---------------------------------------------------------------------------
# Signal handlers — Purchase
# ---------------------------------------------------------------------------

func _on_purchase_proposed(
	team_id: GameState.TeamID,
	initiator_id: String,
	item_type_key: int,
	is_weapon: bool,
	timer: float
) -> void:
	if not _should_show(team_id):
		return
	var key: String = "purchase_%d" % int(team_id)
	_proposals[key] = {
		"proposal_type":   "purchase",
		"team_id":          team_id,
		"initiator_id":     initiator_id,
		"item_type_key":    item_type_key,
		"is_weapon":        is_weapon,
		"castle_id":        "",
		"timer_max":        timer,
		"timer_remaining":  timer,
	}
	_rebuild_list()
	show()


func _on_purchase_vetoed(team_id: GameState.TeamID, _vetoer_id: String) -> void:
	_remove_proposal("purchase_%d" % int(team_id))


func _on_purchase_result(
	team_id: GameState.TeamID,
	_approved: bool,
	_item_type_key: int,
	_is_weapon: bool,
	_reason: String
) -> void:
	_remove_proposal("purchase_%d" % int(team_id))

# ---------------------------------------------------------------------------
# Signal handlers — Attack
# ---------------------------------------------------------------------------

func _on_attack_proposed(
	attacker_team: GameState.TeamID,
	attacker_id: String,
	castle_id: String,
	timer: float
) -> void:
	if not _should_show(attacker_team):
		return
	var key: String = "attack_%s" % castle_id
	_proposals[key] = {
		"proposal_type":   "attack",
		"team_id":          attacker_team,
		"initiator_id":     attacker_id,
		"item_type_key":    0,
		"is_weapon":        false,
		"castle_id":        castle_id,
		"timer_max":        timer,
		"timer_remaining":  timer,
	}
	_rebuild_list()
	show()


func _on_attack_vetoed(_attacker_team: GameState.TeamID, _vetoer_id: String, castle_id: String) -> void:
	_remove_proposal("attack_%s" % castle_id)


func _on_combat_resolved(castle_id: String, _attacker_team: GameState.TeamID, _result: int) -> void:
	_remove_proposal("attack_%s" % castle_id)


func _on_match_state_changed(new_state: GameState.MatchState) -> void:
	# EC6: Pause Overlay overrides Action Overlay — highest priority in overlay stack
	if new_state == GameState.MatchState.PAUSED:
		hide()
	elif new_state == GameState.MatchState.PLAYING and not _proposals.is_empty():
		show()

# ---------------------------------------------------------------------------
# List building — synchronous free + rebuild (proposals are low-frequency events)
# ---------------------------------------------------------------------------

func _rebuild_list() -> void:
	for child: Node in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_rows.clear()

	var first := true
	for key: String in _proposals:
		var entry: Dictionary = _proposals[key] as Dictionary
		if not first:
			_list.add_child(HSeparator.new())
		first = false
		_build_row(key, entry)


func _build_row(key: String, entry: Dictionary) -> void:
	var lang := SettingsManager.current_language

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	_list.add_child(vbox)

	# Title — item name (purchase) or castle name (attack)
	var title := Label.new()
	title.text = _proposal_title(entry, lang)
	title.add_theme_font_size_override("font_size", 15)
	vbox.add_child(title)

	# Proposer — team colour + display name
	var player_data: Dictionary = GameState.players.get(
		entry["initiator_id"] as String, {}) as Dictionary
	var display_name: String = player_data.get("display_name", "?") as String
	var proposer := Label.new()
	proposer.text     = "%s — %s" % [_team_name(entry["team_id"] as GameState.TeamID, lang), display_name]
	proposer.modulate = _team_color(entry["team_id"] as GameState.TeamID)
	proposer.add_theme_font_size_override("font_size", 13)
	vbox.add_child(proposer)

	# Veto countdown bar (GDD Formula 4)
	var bar := ProgressBar.new()
	bar.min_value           = 0.0
	bar.max_value           = entry["timer_max"] as float
	bar.value               = entry["timer_remaining"] as float
	bar.show_percentage     = false
	bar.custom_minimum_size = Vector2(0.0, 12.0)
	vbox.add_child(bar)

	# Bottom row: remaining seconds + veto button
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 8)
	vbox.add_child(hbox)

	var cd_label := Label.new()
	cd_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cd_label.add_theme_font_size_override("font_size", 13)
	hbox.add_child(cd_label)

	# Veto button: shown to teammates (not initiator) and always to host
	var can_veto: bool = GameState.host_mode or (
		_my_team() == (entry["team_id"] as GameState.TeamID) and
		(entry["initiator_id"] as String) != GameState.my_session_id
	)
	var veto_btn := Button.new()
	veto_btn.text    = "Phủ Quyết" if lang == "VI" else "Veto"
	veto_btn.visible = can_veto
	veto_btn.add_theme_font_size_override("font_size", 13)
	veto_btn.pressed.connect(_on_veto_pressed.bind(key, entry))
	hbox.add_child(veto_btn)

	_apply_bar_color(bar, cd_label, entry["timer_remaining"] as float, entry["timer_max"] as float)
	_rows[key] = { "bar": bar, "cd": cd_label, "btn": veto_btn }


func _update_row_timer(key: String, entry: Dictionary) -> void:
	if not _rows.has(key):
		return
	var row: Dictionary  = _rows[key] as Dictionary
	var bar: ProgressBar = row["bar"] as ProgressBar
	var cd:  Label       = row["cd"]  as Label
	var remaining: float = entry["timer_remaining"] as float
	bar.value = remaining
	_apply_bar_color(bar, cd, remaining, entry["timer_max"] as float)


func _apply_bar_color(bar: ProgressBar, cd: Label, remaining: float, max_time: float) -> void:
	var fill: float = remaining / max_time if max_time > 0.0 else 0.0
	var prefix: String
	if fill > VETO_THRESHOLD_HIGH:
		bar.modulate = _COLOR_GREEN
		prefix = "✓ "
	elif fill > VETO_THRESHOLD_LOW:
		bar.modulate = _COLOR_YELLOW
		prefix = "⚠ "
	else:
		bar.modulate = _COLOR_RED
		prefix = "‼ "
	cd.text = "%s%ds" % [prefix, ceili(remaining)]

# ---------------------------------------------------------------------------
# Veto action
# ---------------------------------------------------------------------------

func _on_veto_pressed(key: String, entry: Dictionary) -> void:
	# Disable immediately to prevent double-veto spam
	if _rows.has(key):
		((_rows[key] as Dictionary)["btn"] as Button).disabled = true

	if (entry["proposal_type"] as String) == "purchase":
		var team_id := entry["team_id"] as GameState.TeamID
		if multiplayer.is_server():
			WeaponDefenseSystem.submit_vote(GameState.my_session_id, team_id, true)
		else:
			WeaponDefenseSystem.rpc_submit_purchase_vote.rpc_id(1, int(team_id), true)
	else:
		var castle_id := entry["castle_id"] as String
		if multiplayer.is_server():
			CombatSystem.submit_attack_vote(GameState.my_session_id, castle_id, true)
		else:
			CombatSystem.rpc_submit_attack_vote.rpc_id(1, castle_id, true)

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

func _remove_proposal(key: String) -> void:
	_proposals.erase(key)
	_rebuild_list()
	if _proposals.is_empty():
		hide()


func _should_show(team_id: GameState.TeamID) -> bool:
	if GameState.host_mode:
		return true          # Host sees all teams (S4-2)
	return _my_team() == team_id  # Student only sees own team (EC2)


func _my_team() -> GameState.TeamID:
	var pd: Dictionary = GameState.players.get(GameState.my_session_id, {}) as Dictionary
	return pd.get("team_id", GameState.TeamID.NONE) as GameState.TeamID


func _proposal_title(entry: Dictionary, lang: String) -> String:
	if (entry["proposal_type"] as String) == "purchase":
		var stats: Dictionary
		if entry["is_weapon"] as bool:
			stats = WeaponDefenseSystem.WEAPON_DATA.get(
				entry["item_type_key"] as WeaponDefenseSystem.WeaponType, {}) as Dictionary
		else:
			stats = WeaponDefenseSystem.DEFENSE_DATA.get(
				entry["item_type_key"] as WeaponDefenseSystem.DefenseType, {}) as Dictionary
		var item_name: String = stats.get("name_vi" if lang == "VI" else "name_en", "?") as String
		return ("Đề xuất mua %s" if lang == "VI" else "Purchase: %s") % item_name
	else:
		var castle_data: Dictionary = MapManager.LOCATIONS.get(
			entry["castle_id"] as String, {}) as Dictionary
		var castle_name: String = castle_data.get(
			"display_name", entry["castle_id"] as String) as String
		return ("Đề xuất tấn công %s" if lang == "VI" else "Attack: %s") % castle_name


func _team_name(team_id: GameState.TeamID, lang: String) -> String:
	match team_id:
		GameState.TeamID.RED:    return "Team Đỏ"   if lang == "VI" else "Red Team"
		GameState.TeamID.BLUE:   return "Team Xanh"  if lang == "VI" else "Blue Team"
		GameState.TeamID.YELLOW: return "Team Vàng"  if lang == "VI" else "Yellow Team"
		_:                       return "???"


func _team_color(team_id: GameState.TeamID) -> Color:
	match team_id:
		GameState.TeamID.RED:    return Color(1.0, 0.4, 0.4)
		GameState.TeamID.BLUE:   return Color(0.4, 0.7, 1.0)
		GameState.TeamID.YELLOW: return Color(1.0, 0.9, 0.3)
		_:                       return Color.WHITE
