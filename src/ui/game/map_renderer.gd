## MapRenderer — Visual 2D map for StrategyQuest Game HUD.
## Draws terrain zones and places interactive location markers at
## spatially meaningful positions within the map area.
## See: design/gdd/map-system.md, design/gdd/ui-hud-system.md Rule 2
class_name MapRenderer
extends Control

# ---------------------------------------------------------------------------
# Layout — normalized positions (0.0–1.0 within control size)
# ---------------------------------------------------------------------------

const LOCATION_POSITIONS: Dictionary = {
	"castle_gold":     Vector2(0.50, 0.13),
	"castle_red":      Vector2(0.10, 0.82),
	"castle_blue":     Vector2(0.90, 0.82),
	"vault":           Vector2(0.50, 0.52),
	"resource_wood1":  Vector2(0.40, 0.30),
	"resource_wood2":  Vector2(0.60, 0.30),
	"resource_stone1": Vector2(0.20, 0.69),
	"resource_stone2": Vector2(0.80, 0.69),
	"resource_iron1":  Vector2(0.30, 0.69),
	"resource_iron2":  Vector2(0.70, 0.69),
}

const LOCATION_ICONS: Dictionary = {
	"castle_gold":     "🏰",
	"castle_red":      "🏰",
	"castle_blue":     "🏰",
	"vault":           "⚡",
	"resource_wood1":  "🌲",
	"resource_wood2":  "🌲",
	"resource_stone1": "🪨",
	"resource_stone2": "🪨",
	"resource_iron1":  "⚙",
	"resource_iron2":  "⚙",
}

## Terrain zone label strings — keyed by SettingsManager.current_language.
const _TERRAIN_LABELS: Dictionary = {
	"VI": {
		"plain":    "Đồng Bằng",
		"forest":   "Rừng",
		"mountain": "Núi",
		"water":    "Biển",
	},
	"EN": {
		"plain":    "Plain",
		"forest":   "Forest",
		"mountain": "Mountain",
		"water":    "Water",
	},
}

## UI button text — keyed by SettingsManager.current_language.
const _UI_TEXTS: Dictionary = {
	"VI": {"move_btn": "Đến đây", "tent_self": "Lều của bạn"},
	"EN": {"move_btn": "Go Here", "tent_self": "Yours"},
}

## Token colors — keyed by WeaponDefense.TokenType int value.
const TOKEN_COLORS: Dictionary = {
	1: Color(0.910, 0.784, 0.251, 1.0),  # MONG_THAN   — #E8C840
	2: Color(0.910, 0.471, 0.196, 1.0),  # CHIEU_ROI_DO — #E87832
	3: Color(0.627, 0.251, 0.847, 1.0),  # BAT_QUAI    — #A040D8
}
## Token short labels — keyed by WeaponDefense.TokenType int value.
const TOKEN_LABELS: Dictionary = { 1: "MG", 2: "CR", 3: "BQ" }

## Fixed marker size — consistent across all resolutions.
const MARKER_SIZE: Vector2 = Vector2(72.0, 72.0)
## Shared tent marker — same width as MARKER_SIZE; subordinated via lower bg alpha.
const TENT_MARKER_SIZE: Vector2 = Vector2(72.0, 72.0)
## Player's own tent is taller to accommodate the extra "Lều của bạn" label row.
const PLAYER_TENT_MARKER_SIZE: Vector2 = Vector2(72.0, 88.0)
## Team color background alpha for opponent tent panels (lower = visually subordinate).
const TENT_BG_ALPHA: float = 0.55
## Width and alpha of the line connecting tents within a team camp.
const CAMP_LINE_WIDTH: float = 1.2
const CAMP_LINE_ALPHA: float = 0.4
## Font size for terrain labels (decorative — intentionally small).
const TERRAIN_LABEL_FONT_SIZE: int = 10

# ---------------------------------------------------------------------------
# Signals / State
# ---------------------------------------------------------------------------

signal location_pressed(location_id: String)
## Emitted when the mouse enters a location marker button.
signal location_hovered(location_id: String)
## Emitted when the mouse leaves a location marker button and no preview is active.
signal location_hover_cleared()

## loc_id → PanelContainer marker node.
var _markers: Dictionary = {}
## loc_id → Button inside each marker.
var _marker_buttons: Dictionary = {}
## Whether all location buttons are disabled (e.g. PAUSE state).
var _all_disabled: bool = false
## castle_id → active capture Tween (killed before starting a new one).
var _castle_tweens: Dictionary = {}
## session_id → location_id currently occupied ("" if none).
var _player_positions: Dictionary = {}
## loc_id → { session_id → Panel } — styled token badges, one per player.
var _player_badge_nodes: Dictionary = {}
## loc_id → HBoxContainer — badge row inside each marker.
var _badge_rows: Dictionary = {}
## loc_id → icon Label — kept for text-preset rescaling.
var _icon_labels: Dictionary = {}
## loc_id → name Label — kept for text-preset rescaling.
var _name_labels: Dictionary = {}
## castle_id → StyleBoxFlat — for live border-color updates on ownership change.
var _castle_styles: Dictionary = {}
## castle_id → Panel node (OwnerBadge 14×14px).
var _owner_badges: Dictionary = {}
## castle_id → { "icon": Label, "val": Label } (DefenseBadge, hidden when no defense).
var _defense_badges: Dictionary = {}
## castle_id → Panel node (TokenBadge 12×12px).
var _token_badges: Dictionary = {}
## loc_id → normalized Vector2 (0.0–1.0) for dynamically placed tent markers.
var _tent_positions: Dictionary = {}
## int(TeamID) → Array[String] of tent loc_ids — used for drawing camp connection lines.
var _tent_ids_by_team: Dictionary = {}
## loc_id → Label — "Của bạn" label added only for the local player's own tent.
var _player_tent_self_lbls: Dictionary = {}
## loc_id of the local player's own tent — used by _reposition_markers for taller size.
var _player_tent_loc_id: String = ""

## loc_id that is currently hovered by mouse (empty = none).
var _hovered_location_id: String = ""
## Normalized (0.0–1.0) waypoints for the active path preview.
var _path_preview_points: Array[Vector2] = []
## true → green path (can afford energy), false → red path (cannot afford).
var _path_preview_can_afford: bool = true
## Accumulated time for water animation and hover glow pulse.
var _water_time: float = 0.0
## castle_id → {start_time, color, duration} — active capture ripple overlays.
var _castle_ripples: Dictionary = {}

# ---------------------------------------------------------------------------
# Lifecycle
# ---------------------------------------------------------------------------

func _ready() -> void:
	clip_contents = true
	_build_markers()
	_apply_text_preset()
	SettingsManager.text_preset_changed.connect(_on_text_preset_changed)
	MapManager.dynamic_location_registered.connect(_on_dynamic_location_registered)
	MapManager.dynamic_locations_cleared.connect(_on_dynamic_locations_cleared)
	queue_redraw()


func _exit_tree() -> void:
	if SettingsManager.text_preset_changed.is_connected(_on_text_preset_changed):
		SettingsManager.text_preset_changed.disconnect(_on_text_preset_changed)
	if MapManager.dynamic_location_registered.is_connected(_on_dynamic_location_registered):
		MapManager.dynamic_location_registered.disconnect(_on_dynamic_location_registered)
	if MapManager.dynamic_locations_cleared.is_connected(_on_dynamic_locations_cleared):
		MapManager.dynamic_locations_cleared.disconnect(_on_dynamic_locations_cleared)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_reposition_markers()
		queue_redraw()


func _process(delta: float) -> void:
	_water_time += delta * 0.8
	queue_redraw()

# ---------------------------------------------------------------------------
# Drawing — terrain zones, connection roads, path preview, camp lines
# ---------------------------------------------------------------------------

func _draw() -> void:
	var w := size.x
	var h := size.y
	if w == 0.0 or h == 0.0:
		return
	_draw_terrain(w, h)
	_draw_connections(w, h)
	_draw_ripples(w, h)
	_draw_path_preview(w, h)
	_draw_camp_connections(w, h)


## Terrain zones — indie-quality multi-pass rendering with biome decorations.
## Delegates to zone-specific helpers; animated water driven by _water_time.
func _draw_terrain(w: float, h: float) -> void:
	var lang: String   = SettingsManager.current_language
	var labels: Dictionary = (_TERRAIN_LABELS.get(lang, _TERRAIN_LABELS["EN"]) as Dictionary)

	draw_rect(Rect2(0.0, 0.0, w, h), Color(0.28, 0.52, 0.18))
	_draw_grass_texture(w, h)
	_draw_water_band(w, h, labels.get("water", "Water") as String)
	_draw_forest_zone(Vector2(w * 0.40, h * 0.30), w * 0.14, w, h,
		labels.get("forest", "Forest") as String)
	_draw_forest_zone(Vector2(w * 0.60, h * 0.30), w * 0.14, w, h,
		labels.get("forest", "Forest") as String)
	_draw_mountain_zone(Vector2(w * 0.20, h * 0.69), w * 0.11, w, h,
		labels.get("mountain", "Mountain") as String)
	_draw_mountain_zone(Vector2(w * 0.80, h * 0.69), w * 0.11, w, h,
		labels.get("mountain", "Mountain") as String)
	_draw_terrain_label(labels.get("plain", "Plain") as String, Vector2(w * 0.50, h * 0.40), w)
	_draw_hover_glow(w, h)
	_draw_map_border(w, h)


## Draw a single terrain zone label centered at pos.
## Font size scales with control width; clamped 8–14px so it stays legible at all sizes.
func _draw_terrain_label(text: String, pos: Vector2, w: float) -> void:
	var font_size: int = clampi(roundi(TERRAIN_LABEL_FONT_SIZE * (w / 220.0)), 8, 14)
	draw_string(
		ThemeDB.fallback_font,
		pos,
		text,
		HORIZONTAL_ALIGNMENT_CENTER,
		-1,
		font_size,
		Color(1.0, 1.0, 1.0, 0.60)
	)


## Roads — 3-pass: ambient glow → dark outline → fill.
## Castle roads connect each spawn to its nearby resources.
## Vault roads connect all resource sites to the central vault.
func _draw_connections(w: float, h: float) -> void:
	var road_fill  := Color(0.60, 0.48, 0.32, 0.72)
	var vault_fill := Color(1.00, 0.88, 0.25, 0.65)

	# Castle → nearby resource roads
	_draw_road("castle_gold",    "resource_wood1",  road_fill, 3.5, w, h)
	_draw_road("castle_gold",    "resource_wood2",  road_fill, 3.5, w, h)
	_draw_road("castle_red",     "resource_iron1",  road_fill, 3.5, w, h)
	_draw_road("castle_red",     "resource_stone1", road_fill, 3.5, w, h)
	_draw_road("castle_blue",    "resource_iron2",  road_fill, 3.5, w, h)
	_draw_road("castle_blue",    "resource_stone2", road_fill, 3.5, w, h)

	# Cross-connections between adjacent resources on the same flank
	_draw_road("resource_stone1", "resource_iron1", road_fill, 2.5, w, h)
	_draw_road("resource_stone2", "resource_iron2", road_fill, 2.5, w, h)

	# Resource → vault roads (golden highlight)
	_draw_road("resource_wood1",  "vault", vault_fill, 3.0, w, h)
	_draw_road("resource_wood2",  "vault", vault_fill, 3.0, w, h)
	_draw_road("resource_iron1",  "vault", vault_fill, 3.0, w, h)
	_draw_road("resource_iron2",  "vault", vault_fill, 3.0, w, h)


## 3-pass road: wide transparent glow, dark outline, fill.
func _draw_road(
	id_a: String, id_b: String,
	fill_color: Color, fill_width: float,
	w: float, h: float
) -> void:
	if not LOCATION_POSITIONS.has(id_a) or not LOCATION_POSITIONS.has(id_b):
		return
	var pa := (LOCATION_POSITIONS[id_a] as Vector2) * Vector2(w, h)
	var pb := (LOCATION_POSITIONS[id_b] as Vector2) * Vector2(w, h)
	draw_line(pa, pb, Color(fill_color.r, fill_color.g, fill_color.b, 0.12), fill_width * 4.5, true)
	draw_line(pa, pb, Color(0.0, 0.0, 0.0, 0.35), fill_width + 2.5, true)
	draw_line(pa, pb, fill_color, fill_width, true)


## Expanding ripple rings drawn under castle markers after a capture event.
func _draw_ripples(w: float, h: float) -> void:
	var to_remove: Array[String] = []
	for castle_id: String in _castle_ripples:
		var data: Dictionary    = _castle_ripples[castle_id] as Dictionary
		var elapsed: float      = _water_time - (data.get("start_time", 0.0) as float)
		var duration: float     = data.get("duration", 0.80) as float
		var t: float            = clampf(elapsed / duration, 0.0, 1.0)
		if t >= 1.0:
			to_remove.append(castle_id)
			continue
		var norm_pos: Vector2   = LOCATION_POSITIONS.get(castle_id, Vector2.ZERO) as Vector2
		var pos                 := norm_pos * Vector2(w, h)
		var eased               := 1.0 - (1.0 - t) * (1.0 - t)
		var r                   := MARKER_SIZE.x * 1.8 * eased
		var alpha               := (1.0 - t) * 0.60
		var col: Color          = data.get("color", Color.WHITE) as Color
		draw_arc(pos, r, 0.0, TAU, 32, Color(col.r, col.g, col.b, alpha), 2.5, true)
		if r > 12.0:
			draw_arc(pos, r * 0.55, 0.0, TAU, 24, Color(col.r, col.g, col.b, alpha * 0.40), 1.5, true)
	for castle_id: String in to_remove:
		_castle_ripples.erase(castle_id)


## Dark vignette frame on all 4 edges.
func _draw_map_border(w: float, h: float) -> void:
	var t := minf(w, h) * 0.035
	draw_rect(Rect2(0.0, 0.0,     w, t), Color(0.0, 0.0, 0.0, 0.38))
	draw_rect(Rect2(0.0, h - t,   w, t), Color(0.0, 0.0, 0.0, 0.38))
	draw_rect(Rect2(0.0, 0.0,     t, h), Color(0.0, 0.0, 0.0, 0.38))
	draw_rect(Rect2(w - t, 0.0,   t, h), Color(0.0, 0.0, 0.0, 0.38))


## Scattered grass dots using deterministic index-based jitter — no RNG needed.
func _draw_grass_texture(w: float, h: float) -> void:
	var dot_r := maxf(1.2, w * 0.0032)
	for row in range(6):
		for col in range(8):
			var idx  := row * 8 + col
			var jx   := float(idx * 7 % 17 - 8) / 8.0 * (w / 8.0) * 0.55
			var jy   := float(idx * 13 % 11 - 5) / 5.0 * (h / 6.0) * 0.55
			var x    := (float(col) + 0.5) / 8.0 * w + jx
			var y    := (float(row) + 0.5) / 6.0 * h + jy
			if y > h * 0.87:
				continue
			if Vector2(x - w * 0.40, y - h * 0.30).length() < w * 0.16:
				continue
			if Vector2(x - w * 0.60, y - h * 0.30).length() < w * 0.16:
				continue
			if Vector2(x - w * 0.20, y - h * 0.69).length() < w * 0.13:
				continue
			if Vector2(x - w * 0.80, y - h * 0.69).length() < w * 0.13:
				continue
			draw_circle(Vector2(x, y), dot_r, Color(0.16, 0.40, 0.09, 0.20))


## Animated water band — base fill + shimmer wave lines driven by _water_time.
## Band starts at y=0.88 so castles at y=0.82 remain in the green land zone.
func _draw_water_band(w: float, h: float, label: String) -> void:
	draw_rect(Rect2(0.0, h * 0.88, w, h * 0.12), Color(0.14, 0.40, 0.74, 0.93))
	draw_rect(Rect2(0.0, h * 0.88, w, h * 0.008), Color(0.72, 0.88, 1.00, 0.42))
	for i in range(3):
		var y_base := h * (0.900 + float(i) * 0.025)
		for s in range(20):
			var t0  := float(s) / 20.0
			var t1  := float(s + 1) / 20.0
			var px0 := t0 * w
			var px1 := t1 * w
			var py0 := y_base + sin(_water_time + t0 * TAU * 1.5 + float(i) * 0.9) * (h * 0.008)
			var py1 := y_base + sin(_water_time + t1 * TAU * 1.5 + float(i) * 0.9) * (h * 0.008)
			draw_line(Vector2(px0, py0), Vector2(px1, py1),
				Color(0.48, 0.72, 0.96, 0.30 - float(i) * 0.08), 1.2, true)
	_draw_terrain_label(label, Vector2(w * 0.50, h * 0.94), w)


## Forest zone — 3-pass circle with layered tree-canopy dots.
func _draw_forest_zone(center: Vector2, radius: float, w: float, h: float, label: String) -> void:
	draw_circle(center, radius * 1.30, Color(0.05, 0.26, 0.05, 0.22))
	draw_circle(center, radius,         Color(0.07, 0.34, 0.09, 0.83))
	draw_circle(center, radius * 0.68,  Color(0.04, 0.24, 0.06, 0.48))
	var offsets: Array[Vector2] = [
		Vector2(-0.44, -0.30), Vector2(0.02, -0.52), Vector2(0.46, -0.28),
		Vector2(-0.52,  0.12), Vector2(0.02,  0.16), Vector2(0.52,  0.12),
		Vector2(-0.26,  0.46), Vector2(0.28,  0.46),
	]
	var tr := radius * 0.145
	for off: Vector2 in offsets:
		var tp := center + off * radius
		draw_circle(tp, tr * 1.35, Color(0.03, 0.20, 0.04, 0.58))
		draw_circle(tp, tr,        Color(0.11, 0.46, 0.13, 0.86))
	_draw_terrain_label(label, center + Vector2(0.0, radius * 0.18), w)


## Mountain zone — 3-pass circle with snow cap and triangular peak outlines.
func _draw_mountain_zone(center: Vector2, radius: float, w: float, h: float, label: String) -> void:
	draw_circle(center, radius * 1.32, Color(0.28, 0.30, 0.36, 0.22))
	draw_circle(center, radius,         Color(0.40, 0.44, 0.50, 0.86))
	draw_circle(center + Vector2(0.0, -radius * 0.34), radius * 0.28, Color(0.88, 0.91, 0.94, 0.72))
	var peaks: Array = [
		[Vector2(-0.55, 0.28), Vector2(-0.22, -0.52), Vector2(0.12, 0.28)],
		[Vector2(-0.08, 0.32), Vector2( 0.26, -0.42), Vector2(0.58, 0.32)],
		[Vector2(-0.70, 0.28), Vector2(-0.40, -0.32), Vector2(-0.08, 0.28)],
	]
	for peak: Array in peaks:
		var p0: Vector2 = center + (peak[0] as Vector2) * radius
		var p1: Vector2 = center + (peak[1] as Vector2) * radius
		var p2: Vector2 = center + (peak[2] as Vector2) * radius
		draw_line(p0, p1, Color(0.18, 0.20, 0.26, 0.68), 1.5, true)
		draw_line(p1, p2, Color(0.18, 0.20, 0.26, 0.68), 1.5, true)
	_draw_terrain_label(label, center + Vector2(0.0, radius * 0.22), w)


## Pulsing glow circle under the currently hovered location marker.
func _draw_hover_glow(w: float, h: float) -> void:
	if _hovered_location_id.is_empty():
		return
	var norm_pos: Vector2
	if LOCATION_POSITIONS.has(_hovered_location_id):
		norm_pos = LOCATION_POSITIONS[_hovered_location_id] as Vector2
	elif _tent_positions.has(_hovered_location_id):
		norm_pos = _tent_positions[_hovered_location_id] as Vector2
	else:
		return
	var pos   := norm_pos * Vector2(w, h)
	var pulse := (sin(_water_time * 2.5) + 1.0) * 0.5
	var r     := MARKER_SIZE.x * 0.60 + pulse * 7.0
	draw_circle(pos, r,        Color(1.00, 0.95, 0.70, 0.11 + pulse * 0.07))
	draw_circle(pos, r * 0.72, Color(1.00, 0.90, 0.50, 0.07))


## Path preview overlay — green when affordable, red when not.
## Called after _draw_connections so it renders on top of roads.
func _draw_path_preview(w: float, h: float) -> void:
	if _path_preview_points.size() < 2:
		return
	var color := Color(0.13, 0.87, 0.27, 0.85) if _path_preview_can_afford \
		else Color(1.0, 0.20, 0.20, 0.85)
	var pts: Array[Vector2] = []
	for p: Vector2 in _path_preview_points:
		pts.append(p * Vector2(w, h))
	for i: int in range(pts.size() - 1):
		draw_line(pts[i], pts[i + 1], color, 4.0, true)
	for i: int in range(1, pts.size() - 1):
		draw_circle(pts[i], 5.0, color)
	# Endpoint ring at destination
	draw_arc(pts[pts.size() - 1], 9.0, 0.0, TAU, 24, color, 2.5, true)

# ---------------------------------------------------------------------------
# Location markers (built once in _ready)
# ---------------------------------------------------------------------------

func _build_markers() -> void:
	for loc_id: String in LOCATION_POSITIONS:
		var loc_type: String = _get_location_type(loc_id)
		var panel := PanelContainer.new()
		panel.name = "Marker_" + loc_id
		panel.custom_minimum_size = MARKER_SIZE
		panel.visible = false
		var marker_style := _build_marker_style(loc_type)
		panel.add_theme_stylebox_override("panel", marker_style)
		if loc_type == "castle":
			_castle_styles[loc_id] = marker_style

		var vbox := VBoxContainer.new()
		vbox.alignment = BoxContainer.ALIGNMENT_CENTER
		vbox.add_theme_constant_override("separation", 1)
		panel.add_child(vbox)

		var icon_lbl := Label.new()
		icon_lbl.text = LOCATION_ICONS.get(loc_id, "?") as String
		icon_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		icon_lbl.add_theme_font_size_override("font_size", 18)
		icon_lbl.set_meta("base_font_size", 18)

		if loc_type == "castle":
			# Row_Top: OwnerBadge + castle icon side by side
			var row_top := HBoxContainer.new()
			row_top.alignment = BoxContainer.ALIGNMENT_CENTER
			row_top.add_theme_constant_override("separation", 3)
			vbox.add_child(row_top)
			var owner_badge := _build_owner_badge(GameState.TeamID.NONE)
			row_top.add_child(owner_badge)
			row_top.add_child(icon_lbl)
			_owner_badges[loc_id] = owner_badge
		else:
			vbox.add_child(icon_lbl)

		var loc_data: Dictionary = MapManager.LOCATIONS.get(loc_id, {}) as Dictionary
		var display_name: String = loc_data.get("display_name", loc_id) as String
		var name_lbl := Label.new()
		name_lbl.text = display_name
		name_lbl.clip_text = true
		name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		name_lbl.tooltip_text = display_name
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lbl.add_theme_font_size_override("font_size", 9)
		name_lbl.set_meta("base_font_size", 9)
		vbox.add_child(name_lbl)

		if loc_type == "castle":
			# Row_Mid: DefenseBadge (hidden) + TokenBadge
			var row_mid := HBoxContainer.new()
			row_mid.alignment = BoxContainer.ALIGNMENT_CENTER
			row_mid.add_theme_constant_override("separation", 4)
			vbox.add_child(row_mid)

			var def_box := HBoxContainer.new()
			def_box.alignment = BoxContainer.ALIGNMENT_CENTER
			def_box.add_theme_constant_override("separation", 2)
			var def_icon := Label.new()
			def_icon.text = "🛡"
			def_icon.add_theme_font_size_override("font_size", 10)
			def_icon.add_theme_color_override("font_color", Color(0.941, 0.933, 0.847))
			def_icon.visible = false
			var def_val := Label.new()
			def_val.add_theme_font_size_override("font_size", 9)
			def_val.add_theme_color_override("font_color", Color(0.533, 0.933, 0.533))
			def_val.visible = false
			def_box.add_child(def_icon)
			def_box.add_child(def_val)
			row_mid.add_child(def_box)
			_defense_badges[loc_id] = {"icon": def_icon, "val": def_val}

			var req_token: int = WeaponDefenseSystem.CASTLE_REQUIRED_TOKEN.get(loc_id, 0) as int
			var tok_badge := _build_token_badge(req_token, GameState.TeamID.NONE)
			row_mid.add_child(tok_badge)
			_token_badges[loc_id] = tok_badge

		var btn := Button.new()
		var _lang_m: String = SettingsManager.current_language
		btn.text = ((_UI_TEXTS.get(_lang_m, _UI_TEXTS["EN"]) as Dictionary).get("move_btn", "Go Here") as String)
		btn.custom_minimum_size = Vector2(48.0, 20.0)
		btn.pressed.connect(_on_marker_pressed.bind(loc_id))
		btn.mouse_entered.connect(_on_marker_hovered.bind(loc_id))
		btn.mouse_exited.connect(_on_marker_hover_exited.bind(loc_id))
		vbox.add_child(btn)

		var badges_row := HBoxContainer.new()
		badges_row.alignment = BoxContainer.ALIGNMENT_CENTER
		badges_row.add_theme_constant_override("separation", 2)
		vbox.add_child(badges_row)

		_player_badge_nodes[loc_id] = {}
		_badge_rows[loc_id]         = badges_row
		_icon_labels[loc_id]        = icon_lbl
		_name_labels[loc_id]        = name_lbl
		_markers[loc_id]            = panel
		_marker_buttons[loc_id]     = btn
		add_child(panel)

	call_deferred("_reposition_markers")
	call_deferred("_wire_focus_order")


## Returns "castle" | "resource" | "vault" | "tent" for a given loc_id.
func _get_location_type(loc_id: String) -> String:
	if loc_id.begins_with("castle_"):
		return "castle"
	if loc_id.begins_with("resource_"):
		return "resource"
	if loc_id == "vault":
		return "vault"
	return "tent"


## Builds a StyleBoxFlat matching the visual spec for each location type.
func _build_marker_style(loc_type: String) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.border_width_left   = 2
	style.border_width_right  = 2
	style.border_width_top    = 2
	style.border_width_bottom = 2
	match loc_type:
		"castle":
			style.bg_color     = Color(0.20, 0.12, 0.08, 0.88)
			style.border_color = Color(0.80, 0.65, 0.20, 0.90)
			style.corner_radius_top_left     = 4
			style.corner_radius_top_right    = 4
			style.corner_radius_bottom_left  = 4
			style.corner_radius_bottom_right = 4
		"resource":
			style.bg_color     = Color(0.10, 0.22, 0.10, 0.82)
			style.border_color = Color(0.45, 0.72, 0.35, 0.90)
			style.corner_radius_top_left     = 6
			style.corner_radius_top_right    = 6
			style.corner_radius_bottom_left  = 6
			style.corner_radius_bottom_right = 6
		"vault":
			style.bg_color     = Color(0.18, 0.10, 0.30, 0.90)
			style.border_color = Color(0.70, 0.45, 1.00, 0.90)
			style.corner_radius_top_left     = 8
			style.corner_radius_top_right    = 8
			style.corner_radius_bottom_left  = 8
			style.corner_radius_bottom_right = 8
		_:
			style.bg_color     = Color(0.15, 0.15, 0.15, 0.80)
			style.border_color = Color(0.60, 0.60, 0.60, 0.80)
			style.corner_radius_top_left     = 4
			style.corner_radius_top_right    = 4
			style.corner_radius_bottom_left  = 4
			style.corner_radius_bottom_right = 4
	return style


## Builds a 14×14 circular OwnerBadge for castle markers.
## NONE → neutral grey; TEAM → filled team colour with dark border.
func _build_owner_badge(team_id: GameState.TeamID) -> Panel:
	var badge := Panel.new()
	badge.custom_minimum_size = Vector2(14.0, 14.0)
	var style := StyleBoxFlat.new()
	_apply_owner_badge_style(style, team_id)
	badge.add_theme_stylebox_override("panel", style)
	return badge


## Builds a 12×12 circular TokenBadge for castle markers.
## req_token: WeaponDefenseSystem.TokenType int (1/2/3).
## holding_team: team that currently holds this token (NONE = unclaimed).
func _build_token_badge(req_token: int, holding_team: GameState.TeamID) -> Panel:
	var badge := Panel.new()
	badge.custom_minimum_size = Vector2(12.0, 12.0)
	var style := StyleBoxFlat.new()
	_apply_token_badge_style(style, req_token, holding_team)
	badge.add_theme_stylebox_override("panel", style)
	var lbl := Label.new()
	lbl.text = TOKEN_LABELS.get(req_token, "?") as String
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment   = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 7)
	lbl.add_theme_color_override("font_color", Color.WHITE)
	lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	badge.add_child(lbl)
	return badge


func _apply_owner_badge_style(style: StyleBoxFlat, team_id: GameState.TeamID) -> void:
	style.corner_radius_top_left     = 7
	style.corner_radius_top_right    = 7
	style.corner_radius_bottom_left  = 7
	style.corner_radius_bottom_right = 7
	if team_id == GameState.TeamID.NONE:
		style.bg_color            = Color(0.533, 0.533, 0.533, 0.30)
		style.border_color        = Color(0.690, 0.690, 0.690, 1.0)
		style.border_width_left   = 2
		style.border_width_right  = 2
		style.border_width_top    = 2
		style.border_width_bottom = 2
	else:
		var tc: Color = SettingsManager.get_team_color(team_id)
		style.bg_color            = Color(tc.r, tc.g, tc.b, 0.85)
		style.border_color        = Color(tc.r * 0.6, tc.g * 0.6, tc.b * 0.6, 1.0)
		style.border_width_left   = 2
		style.border_width_right  = 2
		style.border_width_top    = 2
		style.border_width_bottom = 2


func _apply_token_badge_style(style: StyleBoxFlat, req_token: int, holding_team: GameState.TeamID) -> void:
	style.corner_radius_top_left     = 6
	style.corner_radius_top_right    = 6
	style.corner_radius_bottom_left  = 6
	style.corner_radius_bottom_right = 6
	if holding_team != GameState.TeamID.NONE:
		var tc: Color    = SettingsManager.get_team_color(holding_team)
		var tok_col: Color = TOKEN_COLORS.get(req_token, Color.WHITE) as Color
		style.bg_color            = Color(tc.r, tc.g, tc.b, 0.85)
		style.border_color        = tok_col
		style.border_width_left   = 2
		style.border_width_right  = 2
		style.border_width_top    = 2
		style.border_width_bottom = 2
	else:
		style.bg_color            = Color(0.20, 0.20, 0.267, 0.70)
		style.border_color        = Color(0.533, 0.533, 0.533, 1.0)
		style.border_width_left   = 1
		style.border_width_right  = 1
		style.border_width_top    = 1
		style.border_width_bottom = 1


func _reposition_markers() -> void:
	var w := size.x
	var h := size.y
	if w == 0.0 or h == 0.0:
		return
	for loc_id: String in _markers:
		var norm_pos: Vector2
		var marker_size: Vector2
		if LOCATION_POSITIONS.has(loc_id):
			norm_pos    = LOCATION_POSITIONS[loc_id] as Vector2
			marker_size = MARKER_SIZE
		elif _tent_positions.has(loc_id):
			norm_pos    = _tent_positions[loc_id] as Vector2
			marker_size = PLAYER_TENT_MARKER_SIZE if loc_id == _player_tent_loc_id else TENT_MARKER_SIZE
		else:
			continue
		var centre := Vector2(norm_pos.x * w, norm_pos.y * h)
		var panel  := _markers[loc_id] as PanelContainer
		panel.size     = marker_size
		panel.position = centre - marker_size * 0.5
		panel.visible  = true


func _on_marker_pressed(loc_id: String) -> void:
	AudioManager.play_sfx("ui_click")
	location_pressed.emit(loc_id)


func _on_marker_hovered(loc_id: String) -> void:
	_hovered_location_id = loc_id
	location_hovered.emit(loc_id)


func _on_marker_hover_exited(loc_id: String) -> void:
	if _hovered_location_id == loc_id:
		_hovered_location_id = ""
		clear_path_preview()
		location_hover_cleared.emit()

# ---------------------------------------------------------------------------
# Public API (called by GameMap)
# ---------------------------------------------------------------------------

## Disable or enable all location markers (PAUSE state).
func set_all_disabled(is_disabled: bool) -> void:
	_all_disabled = is_disabled
	for loc_id: String in _marker_buttons:
		(_marker_buttons[loc_id] as Button).disabled = is_disabled


## Update castle marker with capture animation: flash white → team colour + scale pop.
func refresh_castle_owner(castle_id: String, team_id: GameState.TeamID) -> void:
	if not _markers.has(castle_id):
		return
	if _castle_tweens.has(castle_id):
		(_castle_tweens[castle_id] as Tween).kill()
	_update_owner_badge(castle_id, team_id)
	var panel      := _markers[castle_id] as PanelContainer
	var target_col := SettingsManager.get_team_color(team_id) \
		if team_id != GameState.TeamID.NONE else Color.WHITE

	panel.modulate = Color.WHITE
	panel.scale    = Vector2(1.40, 1.40)
	var tween := create_tween()
	_castle_tweens[castle_id] = tween
	tween.set_parallel(true)
	tween.tween_property(panel, "modulate", target_col, 0.45)
	tween.tween_property(panel, "scale", Vector2.ONE, 0.35) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_castle_ripples[castle_id] = {
		"start_time": _water_time,
		"color":      target_col,
		"duration":   0.80,
	}


## Update the DefenseBadge labels for a castle.
## defense_type: WeaponDefenseSystem.DefenseType int (0 = NONE → hide badge).
func refresh_castle_defense(castle_id: String, defense_type: int) -> void:
	if not _defense_badges.has(castle_id):
		return
	var badge_data: Dictionary = _defense_badges[castle_id] as Dictionary
	var def_icon := badge_data["icon"] as Label
	var def_val  := badge_data["val"] as Label
	if defense_type == 0:
		def_icon.visible = false
		def_val.visible  = false
	else:
		var val: int = WeaponDefenseSystem.get_castle_defense_value(castle_id) as int
		def_val.text     = _format_defense_value(val)
		def_icon.visible = true
		def_val.visible  = true


## Update the TokenBadge for a castle when its required token changes hands.
## holding_team: team that holds the token now (NONE = unclaimed).
func refresh_castle_token_badge(castle_id: String, holding_team: GameState.TeamID) -> void:
	if not _token_badges.has(castle_id):
		return
	var badge     := _token_badges[castle_id] as Panel
	var req_token: int = WeaponDefenseSystem.CASTLE_REQUIRED_TOKEN.get(castle_id, 0) as int
	var style     := StyleBoxFlat.new()
	_apply_token_badge_style(style, req_token, holding_team)
	badge.add_theme_stylebox_override("panel", style)


func _update_owner_badge(castle_id: String, team_id: GameState.TeamID) -> void:
	if not _owner_badges.has(castle_id):
		return
	var badge := _owner_badges[castle_id] as Panel
	var style := StyleBoxFlat.new()
	_apply_owner_badge_style(style, team_id)
	badge.add_theme_stylebox_override("panel", style)


## Format a defense value for compact display: 200→"0.2k", 1000→"1k", 3000→"3k".
func _format_defense_value(val: int) -> String:
	if val < 1000:
		return "%.1fk" % (val / 1000.0)
	return "%dk" % (val / 1000)


## Show a styled token badge for a player at a location.
## Moves the badge from the player's previous location automatically.
## Pass empty string for location_id to remove without placing a new one.
func update_player_position(session_id: String, team_color: Color, location_id: String) -> void:
	var old_loc: String = _player_positions.get(session_id, "") as String
	if not old_loc.is_empty() and old_loc != location_id:
		_remove_badge_at(session_id, old_loc)
	_player_positions[session_id] = location_id
	if location_id.is_empty() or not _badge_rows.has(location_id):
		return
	var badges: Dictionary = _player_badge_nodes.get(location_id, {}) as Dictionary
	if badges.has(session_id):
		return

	var token := Panel.new()
	token.custom_minimum_size = Vector2(14.0, 14.0)
	var style := StyleBoxFlat.new()
	style.bg_color            = team_color
	style.border_width_left   = 2
	style.border_width_right  = 2
	style.border_width_top    = 2
	style.border_width_bottom = 2
	style.border_color = Color(team_color.r * 0.5, team_color.g * 0.5, team_color.b * 0.5, 1.0)
	style.corner_radius_top_left     = 7
	style.corner_radius_top_right    = 7
	style.corner_radius_bottom_left  = 7
	style.corner_radius_bottom_right = 7
	token.add_theme_stylebox_override("panel", style)
	token.tooltip_text = session_id

	(_badge_rows[location_id] as HBoxContainer).add_child(token)
	badges[session_id] = token


## Remove all badges for a player (on disconnect or match end).
func remove_player(session_id: String) -> void:
	var old_loc: String = _player_positions.get(session_id, "") as String
	if not old_loc.is_empty():
		_remove_badge_at(session_id, old_loc)
	_player_positions.erase(session_id)


## Clear every player badge — call on match start/reset.
func clear_all_positions() -> void:
	for session_id: String in _player_positions.keys().duplicate():
		remove_player(session_id)


func _remove_badge_at(session_id: String, loc_id: String) -> void:
	var badges: Dictionary = _player_badge_nodes.get(loc_id, {}) as Dictionary
	var badge := badges.get(session_id) as Node
	if badge != null:
		badge.queue_free()
		badges.erase(session_id)


## Grey out a resource location when it has been depleted.
func set_location_depleted(loc_id: String, is_depleted: bool) -> void:
	if not _markers.has(loc_id):
		return
	var panel := _markers[loc_id] as PanelContainer
	panel.modulate = Color(0.38, 0.38, 0.38, 0.70) if is_depleted else Color.WHITE
	if _marker_buttons.has(loc_id):
		(_marker_buttons[loc_id] as Button).disabled = is_depleted or _all_disabled


## Push a path preview overlay onto the map.
## points: ordered list of loc_ids (start → end, inclusive).
## can_afford: true → green line, false → red line.
func set_path_preview(points: Array[String], can_afford: bool) -> void:
	_path_preview_points.clear()
	for loc_id: String in points:
		if LOCATION_POSITIONS.has(loc_id):
			_path_preview_points.append(LOCATION_POSITIONS[loc_id] as Vector2)
	_path_preview_can_afford = can_afford
	queue_redraw()


## Remove the path preview overlay immediately.
func clear_path_preview() -> void:
	_path_preview_points.clear()
	queue_redraw()

# ---------------------------------------------------------------------------
# Accessibility — text scaling
# ---------------------------------------------------------------------------

func _on_text_preset_changed(_preset: String) -> void:
	_apply_text_preset()


func _apply_text_preset() -> void:
	for loc_id: String in _icon_labels:
		var icon_lbl := _icon_labels[loc_id] as Label
		var name_lbl := _name_labels[loc_id] as Label
		var icon_base: int = icon_lbl.get_meta("base_font_size", 18) as int
		var name_base: int = name_lbl.get_meta("base_font_size", 9) as int
		icon_lbl.add_theme_font_size_override("font_size", SettingsManager.get_font_size(icon_base))
		name_lbl.add_theme_font_size_override("font_size", SettingsManager.get_font_size(name_base))
	for loc_id: String in _player_tent_self_lbls:
		var self_lbl := _player_tent_self_lbls[loc_id] as Label
		var base: int = self_lbl.get_meta("base_font_size", 8) as int
		self_lbl.add_theme_font_size_override("font_size", SettingsManager.get_font_size(base))

# ---------------------------------------------------------------------------
# Accessibility — keyboard / gamepad focus order
# ---------------------------------------------------------------------------

func _wire_focus_order() -> void:
	# Static locations — sorted top-to-bottom, left-to-right by visual position.
	var ids: Array[String] = []
	for loc_id: String in LOCATION_POSITIONS:
		if _marker_buttons.has(loc_id):
			ids.append(loc_id)
	ids.sort_custom(func(a: String, b: String) -> bool:
		var pa := LOCATION_POSITIONS[a] as Vector2
		var pb := LOCATION_POSITIONS[b] as Vector2
		if not is_equal_approx(pa.y, pb.y):
			return pa.y < pb.y
		return pa.x < pb.x
	)
	# Tent markers appended after static locations (sorted by visual position too).
	var tent_ids: Array[String] = []
	for loc_id: String in _tent_positions:
		if _marker_buttons.has(loc_id):
			tent_ids.append(loc_id)
	tent_ids.sort_custom(func(a: String, b: String) -> bool:
		var pa := _tent_positions[a] as Vector2
		var pb := _tent_positions[b] as Vector2
		if not is_equal_approx(pa.y, pb.y):
			return pa.y < pb.y
		return pa.x < pb.x
	)
	ids.append_array(tent_ids)
	var count := ids.size()
	if count == 0:
		return
	for i: int in range(count):
		var btn      := _marker_buttons[ids[i]] as Button
		var prev_btn := _marker_buttons[ids[(i - 1 + count) % count]] as Button
		var next_btn := _marker_buttons[ids[(i + 1) % count]] as Button
		btn.focus_neighbor_top    = btn.get_path_to(prev_btn)
		btn.focus_neighbor_bottom = btn.get_path_to(next_btn)

# ---------------------------------------------------------------------------
# Tent markers — built dynamically from MapManager.dynamic_location_registered
# ---------------------------------------------------------------------------

## Convert grid coordinates (0–20) to normalized visual position (0.0–1.0).
## Matches LOCATION_POSITIONS: x = gx/20, y = gy/20 × 0.85 + 0.05 (compresses vertically
## so castles at gy=18 land at ≈0.82, leaving room for the water band below).
func _grid_to_visual(gx: int, gy: int) -> Vector2:
	var x := float(gx) / 20.0
	var y := float(gy) / 20.0 * 0.85 + 0.05
	return Vector2(clampf(x, 0.02, 0.98), clampf(y, 0.02, 0.98))


## Build one tent marker for a dynamic spawn location and add it to the map.
## data must include: grid_x, grid_y, display_name, team_id (int), camp_index (int).
func _build_tent_marker(loc_id: String, data: Dictionary) -> void:
	if _markers.has(loc_id):
		return

	var team_id: GameState.TeamID = data.get("team_id", int(GameState.TeamID.NONE)) as GameState.TeamID
	var camp_index: int           = data.get("camp_index", 0) as int
	var gx: int                   = data.get("grid_x", 0) as int
	var gy: int                   = data.get("grid_y", 0) as int

	var norm_pos: Vector2 = _grid_to_visual(gx, gy)
	_tent_positions[loc_id] = norm_pos

	var team_key: int = int(team_id)
	if not _tent_ids_by_team.has(team_key):
		_tent_ids_by_team[team_key] = [] as Array[String]
	(_tent_ids_by_team[team_key] as Array[String]).append(loc_id)

	# Build node tree
	var panel := PanelContainer.new()
	panel.name = "TentMarker_" + loc_id
	panel.custom_minimum_size = TENT_MARKER_SIZE
	panel.visible = false

	var style := StyleBoxFlat.new()
	var team_color: Color = SettingsManager.get_team_color(team_id)
	style.bg_color        = Color(team_color.r, team_color.g, team_color.b, TENT_BG_ALPHA)
	style.border_width_left   = 1
	style.border_width_right  = 1
	style.border_width_top    = 1
	style.border_width_bottom = 1
	style.border_color = Color(team_color.r * 0.65, team_color.g * 0.65, team_color.b * 0.65, 0.85)
	style.corner_radius_top_left     = 6
	style.corner_radius_top_right    = 6
	style.corner_radius_bottom_left  = 6
	style.corner_radius_bottom_right = 6
	panel.add_theme_stylebox_override("panel", style)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 1)
	panel.add_child(vbox)

	var icon_lbl := Label.new()
	icon_lbl.text = "⛺"
	icon_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	icon_lbl.add_theme_font_size_override("font_size", SettingsManager.get_font_size(14))
	icon_lbl.set_meta("base_font_size", 14)
	vbox.add_child(icon_lbl)

	var display_name: String = data.get("display_name", "Lều %d" % (camp_index + 1)) as String
	var name_lbl := Label.new()
	name_lbl.text = display_name
	name_lbl.clip_text = true
	name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_lbl.tooltip_text = display_name
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.add_theme_font_size_override("font_size", SettingsManager.get_font_size(8))
	name_lbl.set_meta("base_font_size", 8)
	vbox.add_child(name_lbl)

	var btn := Button.new()
	var _lang_t: String = SettingsManager.current_language
	btn.text = ((_UI_TEXTS.get(_lang_t, _UI_TEXTS["EN"]) as Dictionary).get("move_btn", "Go Here") as String)
	btn.custom_minimum_size = Vector2(48.0, 18.0)
	btn.disabled = _all_disabled
	btn.pressed.connect(_on_marker_pressed.bind(loc_id))
	btn.mouse_entered.connect(_on_marker_hovered.bind(loc_id))
	btn.mouse_exited.connect(_on_marker_hover_exited.bind(loc_id))
	vbox.add_child(btn)

	var badges_row := HBoxContainer.new()
	badges_row.alignment = BoxContainer.ALIGNMENT_CENTER
	badges_row.add_theme_constant_override("separation", 2)
	vbox.add_child(badges_row)

	_player_badge_nodes[loc_id] = {}
	_badge_rows[loc_id]         = badges_row
	_icon_labels[loc_id]        = icon_lbl
	_name_labels[loc_id]        = name_lbl
	_markers[loc_id]            = panel
	_marker_buttons[loc_id]     = btn
	add_child(panel)


## Remove all tent markers and clean up associated state. Called on match reset.
func _clear_tent_markers() -> void:
	for loc_id: String in _tent_positions.keys().duplicate():
		var badges: Dictionary = _player_badge_nodes.get(loc_id, {}) as Dictionary
		for session_id: String in badges.keys().duplicate():
			_remove_badge_at(session_id, loc_id)
		if _markers.has(loc_id):
			(_markers[loc_id] as PanelContainer).queue_free()
		_markers.erase(loc_id)
		_marker_buttons.erase(loc_id)
		_badge_rows.erase(loc_id)
		_player_badge_nodes.erase(loc_id)
		_icon_labels.erase(loc_id)
		_name_labels.erase(loc_id)
		_player_tent_self_lbls.erase(loc_id)
		_tent_positions.erase(loc_id)
	_tent_ids_by_team.clear()
	_player_tent_loc_id = ""


## Mark one tent as the local player's own: applies thicker white border, glow shadow,
## and adds a localized "Của bạn" / "Yours" label below the tent name.
## Call this from game_map after SpawnPlacement.placement_complete fires.
func mark_player_tent(loc_id: String) -> void:
	if not _markers.has(loc_id):
		return
	if _player_tent_self_lbls.has(loc_id):
		return
	var panel := _markers[loc_id] as PanelContainer
	var style := panel.get_theme_stylebox("panel") as StyleBoxFlat
	style.border_width_left   = 3
	style.border_width_right  = 3
	style.border_width_top    = 3
	style.border_width_bottom = 3
	style.border_color        = Color(1.0, 1.0, 1.0, 0.95)
	style.bg_color            = Color(style.bg_color.r, style.bg_color.g, style.bg_color.b, 0.80)
	var lang := SettingsManager.current_language
	var self_text: String = ((_UI_TEXTS.get(lang, _UI_TEXTS["EN"]) as Dictionary).get("tent_self", "Yours") as String)
	var self_lbl := Label.new()
	self_lbl.text = self_text
	self_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	self_lbl.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0))
	self_lbl.add_theme_font_size_override("font_size", SettingsManager.get_font_size(8))
	self_lbl.set_meta("base_font_size", 8)
	var vbox := panel.get_child(0) as VBoxContainer
	vbox.add_child(self_lbl)
	vbox.move_child(self_lbl, 2)
	_player_tent_self_lbls[loc_id] = self_lbl
	_player_tent_loc_id = loc_id
	_reposition_markers()


## Draw lines connecting the 3 tents within each team's camp.
## Uses immediate-mode drawing — only called from _draw(), not per-frame.
func _draw_camp_connections(w: float, h: float) -> void:
	if _tent_ids_by_team.is_empty():
		return
	for team_key: int in _tent_ids_by_team:
		var ids: Array[String] = _tent_ids_by_team[team_key] as Array[String]
		if ids.size() < 2:
			continue
		var team_color: Color = SettingsManager.get_team_color(team_key as GameState.TeamID)
		var line_color := Color(team_color.r, team_color.g, team_color.b, CAMP_LINE_ALPHA)
		var count := ids.size()
		for i: int in range(count - 1):
			var id_a: String = ids[i]
			var id_b: String = ids[i + 1]
			if not (_tent_positions.has(id_a) and _tent_positions.has(id_b)):
				continue
			var pa: Vector2 = (_tent_positions[id_a] as Vector2) * Vector2(w, h)
			var pb: Vector2 = (_tent_positions[id_b] as Vector2) * Vector2(w, h)
			draw_line(pa, pb, line_color, CAMP_LINE_WIDTH)


func _on_dynamic_location_registered(loc_id: String, data: Dictionary) -> void:
	_build_tent_marker(loc_id, data)
	_reposition_markers()
	_wire_focus_order()
	queue_redraw()


func _on_dynamic_locations_cleared() -> void:
	_clear_tent_markers()
	_wire_focus_order()
	queue_redraw()
