## PersonalResourceHUD — Per-player resource strip anchored bottom-center.
## Shows local player's team: gold, wood, stone, iron, best weapon, castle defenses.
## Host compact view shows all 3 teams in a single horizontal strip.
## Responds to: resources_changed, gold_updated, inventory_updated,
##              castle_defense_updated, tokens_updated, text_preset_changed,
##              colorblind_mode_changed, match_state_changed.
## Build layout programmatically — no .tscn dependency.
## See: design/gdd/ui-hud-system.md §4
class_name PersonalResourceHUD
extends PanelContainer

# ---------------------------------------------------------------------------
# Constants — Tuning Knobs
# ---------------------------------------------------------------------------

const _BASE_FONT: Dictionary = {
	"team_label":   11,
	"energy_lbl":   11,
	"gold":         12,
	"resources":    12,
	"weapon":       12,
	"defense":      11,
	"separator":    10,
}

const _TEXTS := {
	"VI": {
		"energy_fmt":    "⚡ %d/%d",
		"gold_fmt":      "Vàng: %d",
		"wood_fmt":      "Gỗ: %d",
		"stone_fmt":     "Đá: %d",
		"iron_fmt":      "Sắt: %d",
		"weapon_none":   "Vũ khí: —",
		"weapon_fmt":    "VK: %s",
		"defense_none":  "—",
		"defense_fmt":   "%s",
		"team_red":      "ĐỎ",
		"team_blue":     "XANH",
		"team_yellow":   "VÀNG",
		"castles_label": "Lâu đài:",
	},
	"EN": {
		"energy_fmt":    "⚡ %d/%d",
		"gold_fmt":      "Gold: %d",
		"wood_fmt":      "Wood: %d",
		"stone_fmt":     "Stone: %d",
		"iron_fmt":      "Iron: %d",
		"weapon_none":   "Weapon: —",
		"weapon_fmt":    "WP: %s",
		"defense_none":  "—",
		"defense_fmt":   "%s",
		"team_red":      "RED",
		"team_blue":     "BLUE",
		"team_yellow":   "YELLOW",
		"castles_label": "Castles:",
	},
}

# Ordered list of teams for host compact view
const _ALL_TEAMS: Array = [
	GameState.TeamID.RED,
	GameState.TeamID.BLUE,
	GameState.TeamID.YELLOW,
]

# Castle IDs in fixed display order (matches MapManager.LOCATIONS)
const _CASTLE_IDS: Array = ["castle_gold", "castle_red", "castle_blue"]

# ---------------------------------------------------------------------------
# State — built refs per team slot
# ---------------------------------------------------------------------------

## { int(TeamID) -> _TeamSlot } — holds all label refs for a team slot.
## In player mode only one slot (own team). In host mode three slots.
var _slots: Dictionary = {}

# ---------------------------------------------------------------------------
# Inner class: per-team slot refs
# ---------------------------------------------------------------------------

class _TeamSlot:
	var team_id: GameState.TeamID = GameState.TeamID.NONE
	var root_panel: PanelContainer = null
	var team_lbl: Label       = null
	var energy_lbl: Label       = null
	var energy_bar: ProgressBar = null
	var energy_fill_normal: StyleBoxFlat  = null
	var energy_fill_warning: StyleBoxFlat = null
	var gold_lbl: Label       = null
	var wood_lbl: Label       = null
	var stone_lbl: Label      = null
	var iron_lbl: Label       = null
	var weapon_lbl: Label     = null
	## Array[Label] — one per castle in _CASTLE_IDS order
	var defense_lbls: Array[Label] = []

# ---------------------------------------------------------------------------
# Lifecycle
# ---------------------------------------------------------------------------

func _ready() -> void:
	_build_layout()
	_connect_signals()
	_refresh_all()
	_apply_text_preset()


func _exit_tree() -> void:
	if ResourceManager.resources_changed.is_connected(_on_resources_changed):
		ResourceManager.resources_changed.disconnect(_on_resources_changed)
	if GameState.gold_updated.is_connected(_on_gold_updated):
		GameState.gold_updated.disconnect(_on_gold_updated)
	if WeaponDefenseSystem.inventory_updated.is_connected(_on_inventory_updated):
		WeaponDefenseSystem.inventory_updated.disconnect(_on_inventory_updated)
	if WeaponDefenseSystem.castle_defense_updated.is_connected(_on_castle_defense_updated):
		WeaponDefenseSystem.castle_defense_updated.disconnect(_on_castle_defense_updated)
	if WeaponDefenseSystem.tokens_updated.is_connected(_on_tokens_updated):
		WeaponDefenseSystem.tokens_updated.disconnect(_on_tokens_updated)
	if SettingsManager.text_preset_changed.is_connected(_on_text_preset_changed):
		SettingsManager.text_preset_changed.disconnect(_on_text_preset_changed)
	if SettingsManager.colorblind_mode_changed.is_connected(_on_colorblind_mode_changed):
		SettingsManager.colorblind_mode_changed.disconnect(_on_colorblind_mode_changed)
	if GameState.match_state_changed.is_connected(_on_match_state_changed):
		GameState.match_state_changed.disconnect(_on_match_state_changed)
	if not GameState.host_mode:
		if MovementSystem.energy_updated.is_connected(_on_energy_updated):
			MovementSystem.energy_updated.disconnect(_on_energy_updated)

# ---------------------------------------------------------------------------
# Layout construction
# ---------------------------------------------------------------------------

func _build_layout() -> void:
	# Outer panel style — dark translucent bar
	var outer_style := StyleBoxFlat.new()
	outer_style.bg_color              = Color(0.06, 0.06, 0.08, 0.90)
	outer_style.border_color          = Color(0.30, 0.30, 0.35, 0.70)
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
	outer_style.content_margin_top    = 5.0
	outer_style.content_margin_bottom = 5.0
	add_theme_stylebox_override("panel", outer_style)

	# Horizontal strip — one slot per displayed team
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 8)
	add_child(hbox)

	if GameState.host_mode:
		# Host compact view: all 3 teams
		for i: int in range(_ALL_TEAMS.size()):
			var team_id: GameState.TeamID = _ALL_TEAMS[i] as GameState.TeamID
			var slot := _build_team_slot(team_id, hbox)
			_slots[int(team_id)] = slot
			# Vertical separator between teams (except after last)
			if i < _ALL_TEAMS.size() - 1:
				var vsep := VSeparator.new()
				vsep.add_theme_constant_override("separation", 4)
				hbox.add_child(vsep)
	else:
		# Player mode: only own team
		var my_team_id: GameState.TeamID = _get_my_team()
		if my_team_id == GameState.TeamID.NONE:
			# No team yet — build placeholder slot for RED, will refresh when team assigned
			my_team_id = GameState.TeamID.RED
		var slot := _build_team_slot(my_team_id, hbox)
		_slots[int(my_team_id)] = slot


func _build_team_slot(team_id: GameState.TeamID, parent: HBoxContainer) -> _TeamSlot:
	var slot := _TeamSlot.new()
	slot.team_id = team_id
	var team_color: Color = SettingsManager.get_team_color(team_id)

	# Slot panel with team-colored top border
	var slot_panel := PanelContainer.new()
	var slot_style := StyleBoxFlat.new()
	slot_style.bg_color              = Color(team_color.r, team_color.g, team_color.b, 0.12)
	slot_style.border_color          = team_color
	slot_style.border_width_left     = 0
	slot_style.border_width_right    = 0
	slot_style.border_width_top      = 3
	slot_style.border_width_bottom   = 0
	slot_style.corner_radius_top_left     = 4
	slot_style.corner_radius_top_right    = 4
	slot_style.corner_radius_bottom_left  = 4
	slot_style.corner_radius_bottom_right = 4
	slot_style.content_margin_left   = 6.0
	slot_style.content_margin_right  = 6.0
	slot_style.content_margin_top    = 4.0
	slot_style.content_margin_bottom = 4.0
	slot_panel.add_theme_stylebox_override("panel", slot_style)
	parent.add_child(slot_panel)
	slot.root_panel = slot_panel

	var inner_vbox := VBoxContainer.new()
	inner_vbox.add_theme_constant_override("separation", 2)
	slot_panel.add_child(inner_vbox)

	# Team name label
	var lang := SettingsManager.current_language
	var t: Dictionary = _TEXTS.get(lang, _TEXTS["VI"]) as Dictionary

	var team_lbl := Label.new()
	team_lbl.text = _team_name(team_id, t)
	team_lbl.add_theme_color_override("font_color", team_color)
	team_lbl.add_theme_font_size_override("font_size", SettingsManager.get_font_size(_BASE_FONT["team_label"]))
	team_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	inner_vbox.add_child(team_lbl)
	slot.team_lbl = team_lbl

	if not GameState.host_mode:
		var ep_row := HBoxContainer.new()
		ep_row.add_theme_constant_override("separation", 4)
		var energy_lbl := Label.new()
		energy_lbl.text = t["energy_fmt"] % [MovementSystem.ENERGY_PER_TURN, MovementSystem.ENERGY_PER_TURN]
		energy_lbl.add_theme_color_override("font_color", Color(0.85, 0.95, 0.90, 1.0))
		energy_lbl.add_theme_font_size_override("font_size", SettingsManager.get_font_size(_BASE_FONT["energy_lbl"]))
		ep_row.add_child(energy_lbl)
		slot.energy_lbl = energy_lbl
		var energy_bar := ProgressBar.new()
		energy_bar.max_value = MovementSystem.ENERGY_PER_TURN
		energy_bar.value = MovementSystem.ENERGY_PER_TURN
		energy_bar.show_percentage = false
		energy_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		energy_bar.custom_minimum_size = Vector2(0.0, 8.0)
		# Pre-build both fill styles — swapped in _refresh_energy without re-allocating.
		var fill_normal := StyleBoxFlat.new()
		fill_normal.bg_color = Color(0.30, 0.75, 0.55, 1.0)
		fill_normal.corner_radius_top_left     = 3
		fill_normal.corner_radius_top_right    = 3
		fill_normal.corner_radius_bottom_left  = 3
		fill_normal.corner_radius_bottom_right = 3
		slot.energy_fill_normal = fill_normal
		var fill_warning := StyleBoxFlat.new()
		fill_warning.bg_color = Color(0.95, 0.45, 0.20, 1.0)
		fill_warning.corner_radius_top_left     = 3
		fill_warning.corner_radius_top_right    = 3
		fill_warning.corner_radius_bottom_left  = 3
		fill_warning.corner_radius_bottom_right = 3
		slot.energy_fill_warning = fill_warning
		energy_bar.add_theme_stylebox_override("fill", fill_normal)
		var track_style := StyleBoxFlat.new()
		track_style.bg_color = Color(0.10, 0.10, 0.13, 0.85)
		track_style.border_color = Color(0.30, 0.30, 0.35, 0.70)
		track_style.border_width_left   = 1
		track_style.border_width_right  = 1
		track_style.border_width_top    = 1
		track_style.border_width_bottom = 1
		track_style.corner_radius_top_left     = 3
		track_style.corner_radius_top_right    = 3
		track_style.corner_radius_bottom_left  = 3
		track_style.corner_radius_bottom_right = 3
		energy_bar.add_theme_stylebox_override("background", track_style)
		ep_row.add_child(energy_bar)
		slot.energy_bar = energy_bar
		inner_vbox.add_child(ep_row)

	# Gold row
	var gold_lbl := Label.new()
	gold_lbl.text = t["gold_fmt"] % 0
	gold_lbl.add_theme_color_override("font_color", Color(0.95, 0.85, 0.30, 1.0))
	gold_lbl.add_theme_font_size_override("font_size", SettingsManager.get_font_size(_BASE_FONT["gold"]))
	inner_vbox.add_child(gold_lbl)
	slot.gold_lbl = gold_lbl

	# Resources row (horizontal: wood / stone / iron)
	var res_hbox := HBoxContainer.new()
	res_hbox.add_theme_constant_override("separation", 5)
	inner_vbox.add_child(res_hbox)

	var wood_lbl := Label.new()
	wood_lbl.text = t["wood_fmt"] % 0
	wood_lbl.add_theme_color_override("font_color", Color(0.60, 0.85, 0.45, 1.0))
	wood_lbl.add_theme_font_size_override("font_size", SettingsManager.get_font_size(_BASE_FONT["resources"]))
	res_hbox.add_child(wood_lbl)
	slot.wood_lbl = wood_lbl

	var stone_lbl := Label.new()
	stone_lbl.text = t["stone_fmt"] % 0
	stone_lbl.add_theme_color_override("font_color", Color(0.75, 0.75, 0.80, 1.0))
	stone_lbl.add_theme_font_size_override("font_size", SettingsManager.get_font_size(_BASE_FONT["resources"]))
	res_hbox.add_child(stone_lbl)
	slot.stone_lbl = stone_lbl

	var iron_lbl := Label.new()
	iron_lbl.text = t["iron_fmt"] % 0
	iron_lbl.add_theme_color_override("font_color", Color(0.50, 0.70, 0.95, 1.0))
	iron_lbl.add_theme_font_size_override("font_size", SettingsManager.get_font_size(_BASE_FONT["resources"]))
	res_hbox.add_child(iron_lbl)
	slot.iron_lbl = iron_lbl

	# Weapon row
	var weapon_lbl := Label.new()
	weapon_lbl.text = t["weapon_none"] as String
	weapon_lbl.add_theme_color_override("font_color", Color(0.90, 0.70, 0.40, 1.0))
	weapon_lbl.add_theme_font_size_override("font_size", SettingsManager.get_font_size(_BASE_FONT["weapon"]))
	inner_vbox.add_child(weapon_lbl)
	slot.weapon_lbl = weapon_lbl

	# Castle defenses row (A3: iterate castle ownership per team, then get defense type)
	var defense_hbox := HBoxContainer.new()
	defense_hbox.add_theme_constant_override("separation", 4)
	inner_vbox.add_child(defense_hbox)

	var castles_prefix := Label.new()
	castles_prefix.text = t["castles_label"] as String
	castles_prefix.add_theme_color_override("font_color", Color(0.70, 0.70, 0.70, 0.80))
	castles_prefix.add_theme_font_size_override("font_size", SettingsManager.get_font_size(_BASE_FONT["defense"]))
	defense_hbox.add_child(castles_prefix)

	slot.defense_lbls.clear()
	for _castle_id: String in _CASTLE_IDS:
		var def_lbl := Label.new()
		def_lbl.text = t["defense_none"] as String
		def_lbl.add_theme_color_override("font_color", Color(0.75, 0.75, 0.75, 0.70))
		def_lbl.add_theme_font_size_override("font_size", SettingsManager.get_font_size(_BASE_FONT["defense"]))
		defense_hbox.add_child(def_lbl)
		slot.defense_lbls.append(def_lbl)

	return slot


func _connect_signals() -> void:
	ResourceManager.resources_changed.connect(_on_resources_changed)
	GameState.gold_updated.connect(_on_gold_updated)
	WeaponDefenseSystem.inventory_updated.connect(_on_inventory_updated)
	WeaponDefenseSystem.castle_defense_updated.connect(_on_castle_defense_updated)
	WeaponDefenseSystem.tokens_updated.connect(_on_tokens_updated)
	SettingsManager.text_preset_changed.connect(_on_text_preset_changed)
	SettingsManager.colorblind_mode_changed.connect(_on_colorblind_mode_changed)
	GameState.match_state_changed.connect(_on_match_state_changed)
	if not GameState.host_mode:
		MovementSystem.energy_updated.connect(_on_energy_updated)

# ---------------------------------------------------------------------------
# Full refresh
# ---------------------------------------------------------------------------

func _refresh_all() -> void:
	for tid_key: int in _slots:
		var slot: _TeamSlot = _slots[tid_key] as _TeamSlot
		_refresh_slot(slot)


func _refresh_slot(slot: _TeamSlot) -> void:
	_refresh_gold(slot)
	_refresh_resources(slot)
	_refresh_weapon(slot)
	_refresh_defenses(slot)
	_refresh_energy(slot)


func _refresh_gold(slot: _TeamSlot) -> void:
	if slot.gold_lbl == null:
		return
	var lang := SettingsManager.current_language
	var t: Dictionary = _TEXTS.get(lang, _TEXTS["VI"]) as Dictionary
	var gold: int = GameState.gold.get(slot.team_id, 0) as int
	slot.gold_lbl.text = t["gold_fmt"] % gold


func _refresh_resources(slot: _TeamSlot) -> void:
	if slot.wood_lbl == null:
		return
	var lang := SettingsManager.current_language
	var t: Dictionary = _TEXTS.get(lang, _TEXTS["VI"]) as Dictionary
	var res: Dictionary = ResourceManager.get_resources(slot.team_id)
	slot.wood_lbl.text  = t["wood_fmt"]  % (res["wood"]  as int)
	slot.stone_lbl.text = t["stone_fmt"] % (res["stone"] as int)
	slot.iron_lbl.text  = t["iron_fmt"]  % (res["iron"]  as int)


func _refresh_weapon(slot: _TeamSlot) -> void:
	if slot.weapon_lbl == null:
		return
	var lang := SettingsManager.current_language
	var t: Dictionary = _TEXTS.get(lang, _TEXTS["VI"]) as Dictionary
	var best: WeaponDefenseSystem.WeaponType = WeaponDefenseSystem.get_best_weapon(slot.team_id)
	if best == WeaponDefenseSystem.WeaponType.NONE:
		slot.weapon_lbl.text = t["weapon_none"] as String
	else:
		var wdata: Dictionary = WeaponDefenseSystem.WEAPON_DATA.get(best, {}) as Dictionary
		var wname: String
		if lang == "VI":
			wname = wdata.get("name_vi", "?") as String
		else:
			wname = wdata.get("name_en", "?") as String
		slot.weapon_lbl.text = t["weapon_fmt"] % wname


func _refresh_defenses(slot: _TeamSlot) -> void:
	# A3: iterate _CASTLE_IDS, show defense only for castles owned by this team
	var lang := SettingsManager.current_language
	var t: Dictionary = _TEXTS.get(lang, _TEXTS["VI"]) as Dictionary
	for i: int in range(_CASTLE_IDS.size()):
		var castle_id: String = _CASTLE_IDS[i] as String
		var def_lbl: Label = slot.defense_lbls[i]
		if def_lbl == null:
			continue
		# Only show defense for castles owned by this team
		var owner: GameState.TeamID = MapManager.get_castle_owner(castle_id)
		if owner != slot.team_id:
			def_lbl.text = t["defense_none"] as String
			def_lbl.add_theme_color_override("font_color", Color(0.75, 0.75, 0.75, 0.35))
			continue
		var def_type: WeaponDefenseSystem.DefenseType = WeaponDefenseSystem.get_castle_defense_type(castle_id)
		if def_type == WeaponDefenseSystem.DefenseType.NONE:
			def_lbl.text = t["defense_none"] as String
			def_lbl.add_theme_color_override("font_color", Color(0.75, 0.75, 0.75, 0.50))
		else:
			var ddata: Dictionary = WeaponDefenseSystem.DEFENSE_DATA.get(def_type, {}) as Dictionary
			var dname: String
			if lang == "VI":
				dname = ddata.get("name_vi", "?") as String
			else:
				dname = ddata.get("name_en", "?") as String
			def_lbl.text = t["defense_fmt"] % dname
			def_lbl.add_theme_color_override("font_color", Color(0.60, 0.90, 0.70, 1.0))

func _refresh_energy(slot: _TeamSlot) -> void:
	if slot.energy_lbl == null or slot.energy_bar == null:
		return
	if GameState.match_state != GameState.MatchState.PLAYING:
		return
	var lang := SettingsManager.current_language
	var t: Dictionary = _TEXTS.get(lang, _TEXTS["VI"]) as Dictionary
	var energy: float = MovementSystem.get_energy(GameState.my_session_id)
	var max_ep: int   = MovementSystem.ENERGY_PER_TURN
	slot.energy_lbl.text  = t["energy_fmt"] % [int(energy), max_ep]
	slot.energy_bar.value = energy
	var is_warning: bool = energy <= float(MovementSystem.ENERGY_WARNING_THRESHOLD)
	if is_warning:
		if slot.energy_fill_warning != null:
			slot.energy_bar.add_theme_stylebox_override("fill", slot.energy_fill_warning)
		slot.energy_lbl.add_theme_color_override("font_color", Color(1.0, 0.75, 0.30, 1.0))
	else:
		if slot.energy_fill_normal != null:
			slot.energy_bar.add_theme_stylebox_override("fill", slot.energy_fill_normal)
		slot.energy_lbl.add_theme_color_override("font_color", Color(0.85, 0.95, 0.90, 1.0))

# ---------------------------------------------------------------------------
# Signal handlers
# ---------------------------------------------------------------------------

func _on_resources_changed(team_id: GameState.TeamID, _w: int, _s: int, _i: int) -> void:
	var slot: _TeamSlot = _slots.get(int(team_id), null) as _TeamSlot
	if slot != null:
		_refresh_resources(slot)


func _on_gold_updated(team_id: GameState.TeamID, _new_amount: int) -> void:
	var slot: _TeamSlot = _slots.get(int(team_id), null) as _TeamSlot
	if slot != null:
		_refresh_gold(slot)


func _on_inventory_updated(team_id: GameState.TeamID) -> void:
	var slot: _TeamSlot = _slots.get(int(team_id), null) as _TeamSlot
	if slot != null:
		_refresh_weapon(slot)


func _on_castle_defense_updated(_castle_id: String, _defense_type: WeaponDefenseSystem.DefenseType) -> void:
	# Defense may affect any team's owned castle — refresh all slots
	_refresh_all_defenses()


func _on_tokens_updated(_team_id: GameState.TeamID) -> void:
	# Token changes can shift castle capture — refresh defenses for accuracy
	_refresh_all_defenses()


func _on_match_state_changed(_new_state: GameState.MatchState) -> void:
	# Re-check team assignment on match start (player may have joined team after HUD was built)
	if not GameState.host_mode:
		_maybe_rebuild_player_slot()


func _on_energy_updated(player_id: String, _energy: float) -> void:
	if player_id != GameState.my_session_id:
		return
	for tid_key: int in _slots:
		_refresh_energy(_slots[tid_key] as _TeamSlot)


func _on_text_preset_changed(_preset: String) -> void:
	_apply_text_preset()


func _on_colorblind_mode_changed(_mode: String) -> void:
	_rebuild_slot_colors()

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

func _refresh_all_defenses() -> void:
	for tid_key: int in _slots:
		var slot: _TeamSlot = _slots[tid_key] as _TeamSlot
		_refresh_defenses(slot)


func _get_my_team() -> GameState.TeamID:
	var pdata: Dictionary = GameState.players.get(GameState.my_session_id, {}) as Dictionary
	return pdata.get("team_id", GameState.TeamID.NONE) as GameState.TeamID


func _maybe_rebuild_player_slot() -> void:
	## If local player joined a team after initial build, rebuild slot for correct team.
	if GameState.host_mode:
		return
	var my_team: GameState.TeamID = _get_my_team()
	if my_team == GameState.TeamID.NONE:
		return
	if _slots.has(int(my_team)):
		return
	# Player's team changed — clear old slot and rebuild
	for child: Node in get_children():
		child.queue_free()
	_slots.clear()
	_build_layout()
	_refresh_all()
	_apply_text_preset()


func _rebuild_slot_colors() -> void:
	# Rebuild slot panel StyleBoxFlat with new colorblind-adjusted team colors,
	# then refresh label colors via the normal refresh path.
	for tid_key: int in _slots:
		var slot: _TeamSlot = _slots[tid_key] as _TeamSlot
		if slot.root_panel == null:
			continue
		var team_color: Color = SettingsManager.get_team_color(slot.team_id)
		var slot_style := StyleBoxFlat.new()
		slot_style.bg_color              = Color(team_color.r, team_color.g, team_color.b, 0.12)
		slot_style.border_color          = team_color
		slot_style.border_width_left     = 0
		slot_style.border_width_right    = 0
		slot_style.border_width_top      = 3
		slot_style.border_width_bottom   = 0
		slot_style.corner_radius_top_left     = 4
		slot_style.corner_radius_top_right    = 4
		slot_style.corner_radius_bottom_left  = 4
		slot_style.corner_radius_bottom_right = 4
		slot_style.content_margin_left   = 6.0
		slot_style.content_margin_right  = 6.0
		slot_style.content_margin_top    = 4.0
		slot_style.content_margin_bottom = 4.0
		slot.root_panel.add_theme_stylebox_override("panel", slot_style)
		if slot.team_lbl != null:
			slot.team_lbl.add_theme_color_override("font_color", team_color)
	_refresh_all()


func _team_name(team_id: GameState.TeamID, t: Dictionary) -> String:
	match team_id:
		GameState.TeamID.RED:    return t["team_red"] as String
		GameState.TeamID.BLUE:   return t["team_blue"] as String
		GameState.TeamID.YELLOW: return t["team_yellow"] as String
		_:                       return "???"

# ---------------------------------------------------------------------------
# Text preset
# ---------------------------------------------------------------------------

func _apply_text_preset() -> void:
	for tid_key: int in _slots:
		var slot: _TeamSlot = _slots[tid_key] as _TeamSlot
		_apply_slot_font_sizes(slot)


func _apply_slot_font_sizes(slot: _TeamSlot) -> void:
	if slot.team_lbl != null:
		slot.team_lbl.add_theme_font_size_override(
			"font_size", SettingsManager.get_font_size(_BASE_FONT["team_label"]))
	if slot.energy_lbl != null:
		slot.energy_lbl.add_theme_font_size_override(
			"font_size", SettingsManager.get_font_size(_BASE_FONT["energy_lbl"]))
	if slot.gold_lbl != null:
		slot.gold_lbl.add_theme_font_size_override(
			"font_size", SettingsManager.get_font_size(_BASE_FONT["gold"]))
	if slot.wood_lbl != null:
		slot.wood_lbl.add_theme_font_size_override(
			"font_size", SettingsManager.get_font_size(_BASE_FONT["resources"]))
	if slot.stone_lbl != null:
		slot.stone_lbl.add_theme_font_size_override(
			"font_size", SettingsManager.get_font_size(_BASE_FONT["resources"]))
	if slot.iron_lbl != null:
		slot.iron_lbl.add_theme_font_size_override(
			"font_size", SettingsManager.get_font_size(_BASE_FONT["resources"]))
	if slot.weapon_lbl != null:
		slot.weapon_lbl.add_theme_font_size_override(
			"font_size", SettingsManager.get_font_size(_BASE_FONT["weapon"]))
	for def_lbl: Label in slot.defense_lbls:
		if def_lbl != null:
			def_lbl.add_theme_font_size_override(
				"font_size", SettingsManager.get_font_size(_BASE_FONT["defense"]))
