## GameMap — Main game screen shown during PLAYING state.
## Displays isometric map placeholder, team panels, match timer, event log.
## Host View adds Pause and End Match controls (ui-hud-system.md §3 Rule 3).
## See: design/gdd/ui-hud-system.md
class_name GameMap
extends Control

# ---------------------------------------------------------------------------
# Constants — Tuning Knobs (see ui-hud-system.md §7)
# ---------------------------------------------------------------------------

const EVENT_LOG_SIZE: int = 3

## Base font sizes (px) from GameMap.tscn — used with SettingsManager.get_font_size() for text scaling.
const _BASE_FONT: Dictionary = {
	"match_name": 18, "timer": 24,
	"rank": 13, "gold": 13, "castles": 13, "resources": 11,
	"event": 12, "button": 14, "pause_msg": 36, "banner": 14,
	"pending_title": 13, "pending_empty": 11, "pending_row": 12,
	"token_badge": 10,
}

const _TEXTS := {
	"VI": {
		"match_name":         "StrategyQuest",
		"map_placeholder":    "Bản Đồ\n(Sprint 3)",
		"pause":              "Tạm Dừng",
		"resume":             "Tiếp Tục",
		"end_match":          "Kết Thúc Trận",
		"test_quiz":          "Test Quiz",
		"rank_fmt":           "Hạng: #%d",
		"gold_fmt":           "Vàng: %d",
		"castles_fmt":        "Lâu đài: %d",
		"resources_fmt":      "Gỗ: %d  Đá: %d  Sắt: %d",
		"paused_msg":         "TẠM DỪNG\nChờ giáo viên...",
		"early_term_warning": "⚠ 2+ team không có người chơi — Kết thúc sớm?",
		"captured_fmt":       "🏰 Team %s chiếm %s",
		"quiz_start_fmt":     "Quiz bắt đầu cho %s",
		"quiz_correct_fmt":   "✓ %s trả lời đúng",
		"quiz_wrong_fmt":     "✗ %s trả lời sai",
		"move_fmt":           "%s → %s",
		"rejected_not_playing": "⚠ Trận chưa bắt đầu",
		"rejected_no_team":     "⚠ Chưa chọn team",
		"rejected_invalid":     "⚠ Địa điểm không hợp lệ",
		"rejected_no_path":     "⚠ Không đến được vị trí này",
		"rejected_no_energy":   "⚠ Không đủ năng lượng",
		"locations_title":    "Chọn địa điểm:",
		"section_castles":    "🏰 Lâu Đài",
		"section_resources":  "📦 Tài Nguyên",
		"section_vault":      "⚡ Kho Tri Thức",
		"pending_title":    "⚡ Đang Chờ:",
		"pending_empty":    "(Không có)",
		"pending_attack":   "⚔ %s → %s",
		"pending_purchase": "🛒 %s mua %s",
		"vault_key_fmt":    "🔑 Team %s nhận Chìa Khóa %s",
		"attack_failed_fmt": "⚔ Team %s tấn công %s thất bại",
		"attack_vetoed_fmt": "🚫 Team %s hủy tấn công %s",
		"purchase_ok_fmt":   "🛒 Team %s mua %s thành công",
		"purchase_no_fmt":   "🚫 Team %s mua %s bị từ chối",
		"spawn_title":       "XÁC ĐỊNH VỊ TRÍ XUẤT PHÁT",
		"spawn_dismiss":     "Bắt đầu ngay",
		"spawn_countdown":   "Tự động đóng sau %d giây...",
		"spawn_my_team":     "Bạn là: %s — %s",
	},
	"EN": {
		"match_name":         "StrategyQuest",
		"map_placeholder":    "Map\n(Sprint 3)",
		"pause":              "Pause",
		"resume":             "Resume",
		"end_match":          "End Match",
		"test_quiz":          "Test Quiz",
		"rank_fmt":           "Rank: #%d",
		"gold_fmt":           "Gold: %d",
		"castles_fmt":        "Castles: %d",
		"resources_fmt":      "Wood: %d  Stone: %d  Iron: %d",
		"paused_msg":         "PAUSED\nWaiting for teacher...",
		"early_term_warning": "⚠ 2+ teams have no players — End early?",
		"captured_fmt":       "🏰 Team %s captured %s",
		"quiz_start_fmt":     "Quiz started for %s",
		"quiz_correct_fmt":   "✓ %s answered correctly",
		"quiz_wrong_fmt":     "✗ %s answered wrong",
		"move_fmt":           "%s → %s",
		"rejected_not_playing": "⚠ Match not started",
		"rejected_no_team":     "⚠ Not on a team",
		"rejected_invalid":     "⚠ Invalid location",
		"rejected_no_path":     "⚠ Cannot reach this location",
		"rejected_no_energy":   "⚠ Not enough energy",
		"locations_title":    "Select location:",
		"section_castles":    "🏰 Castles",
		"section_resources":  "📦 Resources",
		"section_vault":      "⚡ Knowledge Vault",
		"pending_title":    "⚡ Pending:",
		"pending_empty":    "(None)",
		"pending_attack":   "⚔ %s → %s",
		"pending_purchase": "🛒 %s buys %s",
		"vault_key_fmt":    "🔑 Team %s received Key %s",
		"attack_failed_fmt": "⚔ Team %s attack on %s failed",
		"attack_vetoed_fmt": "🚫 Team %s cancelled attack on %s",
		"purchase_ok_fmt":   "🛒 Team %s bought %s",
		"purchase_no_fmt":   "🚫 Team %s purchase rejected: %s",
		"spawn_title":       "SPAWN POSITIONS ASSIGNED",
		"spawn_dismiss":     "Start Now",
		"spawn_countdown":   "Auto-closing in %d s...",
		"spawn_my_team":     "You are: %s — %s",
	},
}

# ---------------------------------------------------------------------------
# Node references
# ---------------------------------------------------------------------------

@onready var _match_name_label: Label = $Layout/TopBar/MatchNameLabel
@onready var _timer_label: Label      = $Layout/TopBar/TimerLabel

@onready var _red_gold_label: Label    = $Layout/ContentArea/TeamPanel/TeamRedPanel/GoldLabel
@onready var _blue_gold_label: Label   = $Layout/ContentArea/TeamPanel/TeamBluePanel/GoldLabel
@onready var _yellow_gold_label: Label = $Layout/ContentArea/TeamPanel/TeamYellowPanel/GoldLabel

@onready var _red_castles_label: Label    = $Layout/ContentArea/TeamPanel/TeamRedPanel/CastlesLabel
@onready var _blue_castles_label: Label   = $Layout/ContentArea/TeamPanel/TeamBluePanel/CastlesLabel
@onready var _yellow_castles_label: Label = $Layout/ContentArea/TeamPanel/TeamYellowPanel/CastlesLabel

@onready var _red_rank_label: Label    = $Layout/ContentArea/TeamPanel/TeamRedPanel/RankLabel
@onready var _blue_rank_label: Label   = $Layout/ContentArea/TeamPanel/TeamBluePanel/RankLabel
@onready var _yellow_rank_label: Label = $Layout/ContentArea/TeamPanel/TeamYellowPanel/RankLabel

@onready var _red_resources_label: Label    = $Layout/ContentArea/TeamPanel/TeamRedPanel/ResourcesLabel
@onready var _blue_resources_label: Label   = $Layout/ContentArea/TeamPanel/TeamBluePanel/ResourcesLabel
@onready var _yellow_resources_label: Label = $Layout/ContentArea/TeamPanel/TeamYellowPanel/ResourcesLabel

@onready var _event_line_1: Label = $Layout/BottomBar/EventLog/EventLine1
@onready var _event_line_2: Label = $Layout/BottomBar/EventLog/EventLine2
@onready var _event_line_3: Label = $Layout/BottomBar/EventLog/EventLine3

@onready var _host_controls: HBoxContainer = $Layout/BottomBar/HostControls
@onready var _pause_button: Button         = $Layout/BottomBar/HostControls/PauseButton
@onready var _end_match_button: Button     = $Layout/BottomBar/HostControls/EndMatchButton
@onready var _test_quiz_button: Button     = $Layout/BottomBar/HostControls/TestQuizButton

@onready var _pause_overlay: Panel    = $PauseOverlay
@onready var _pause_label: Label      = $PauseOverlay/PauseLabel
@onready var _early_term_banner: Panel = $EarlyTermBanner
@onready var _banner_label: Label      = $EarlyTermBanner/BannerLabel

@onready var _map_area: Control     = $Layout/ContentArea/MapArea
@onready var _quiz_overlay: Control = $QuizOverlay

# ---------------------------------------------------------------------------
# State
# ---------------------------------------------------------------------------

var _event_log: Array[String] = []
## MapRenderer instance — owns the visual map and location markers.
var _map_renderer: MapRenderer = null
## "attack:{team_id}" | "purchase:{team_id}" → display text (host-only).
var _pending_actions: Dictionary = {}
## ScoreboardPanel — compact ranking overlay (top-right corner).
var _scoreboard_panel: ScoreboardPanel = null
## PersonalResourceHUD — resource strip anchored bottom-center.
var _resource_hud: PersonalResourceHUD = null
## PlayerAvatarHUD — floating overlay hiển thị info từng người chơi trên map.
var _avatar_hud: PlayerAvatarHUD = null
var _host_pending_panel: VBoxContainer = null
## int(TeamID) → Array[Panel] — 3 token badges per panel, indexed by TokenType-1 (0=MG,1=CR,2=BQ).
var _team_token_badges: Dictionary = {}
## Tracks last logged quiz_id to prevent duplicate event log entries.
var _last_logged_quiz_id: String = ""
## Tracks previous match state to distinguish COUNTDOWN→PLAYING from PAUSED→PLAYING.
## Only COUNTDOWN→PLAYING should clear player positions on the map.
var _previous_match_state: GameState.MatchState = GameState.MatchState.LOBBY
## MoveRejectionToast — brief animated toast for movement rejection feedback.
## Anchored to GameMap root so it centers across full viewport.
var _rejection_toast: MoveRejectionToast = null
## PathCostTooltip — hover tooltip hiển thị chi phí EP khi hover location.
## Anchored to GameMap root để follow chuột qua toàn viewport.
var _path_cost_tooltip: PathCostTooltip = null
## PlacementAnnouncementOverlay — shown once after spawn placement resolves.
var _placement_overlay: Control = null
## Countdown label inside the overlay — updated each second by the timer.
var _placement_countdown_lbl: Label = null
## Seconds remaining until the overlay auto-dismisses.
var _placement_secs_left: int = 5

# ---------------------------------------------------------------------------
# Lifecycle
# ---------------------------------------------------------------------------

func _ready() -> void:
	assert(_match_name_label     != null, "Missing: Layout/TopBar/MatchNameLabel")
	assert(_timer_label          != null, "Missing: Layout/TopBar/TimerLabel")
	assert(_red_gold_label       != null, "Missing: Layout/ContentArea/TeamPanel/TeamRedPanel/GoldLabel")
	assert(_blue_gold_label      != null, "Missing: Layout/ContentArea/TeamPanel/TeamBluePanel/GoldLabel")
	assert(_yellow_gold_label    != null, "Missing: Layout/ContentArea/TeamPanel/TeamYellowPanel/GoldLabel")
	assert(_red_castles_label    != null, "Missing: Layout/ContentArea/TeamPanel/TeamRedPanel/CastlesLabel")
	assert(_blue_castles_label   != null, "Missing: Layout/ContentArea/TeamPanel/TeamBluePanel/CastlesLabel")
	assert(_yellow_castles_label != null, "Missing: Layout/ContentArea/TeamPanel/TeamYellowPanel/CastlesLabel")
	assert(_red_rank_label    != null, "Missing: Layout/ContentArea/TeamPanel/TeamRedPanel/RankLabel")
	assert(_blue_rank_label   != null, "Missing: Layout/ContentArea/TeamPanel/TeamBluePanel/RankLabel")
	assert(_yellow_rank_label != null, "Missing: Layout/ContentArea/TeamPanel/TeamYellowPanel/RankLabel")
	assert(_red_resources_label    != null, "Missing: Layout/ContentArea/TeamPanel/TeamRedPanel/ResourcesLabel")
	assert(_blue_resources_label   != null, "Missing: Layout/ContentArea/TeamPanel/TeamBluePanel/ResourcesLabel")
	assert(_yellow_resources_label != null, "Missing: Layout/ContentArea/TeamPanel/TeamYellowPanel/ResourcesLabel")
	assert(_event_line_1         != null, "Missing: Layout/BottomBar/EventLog/EventLine1")
	assert(_event_line_2         != null, "Missing: Layout/BottomBar/EventLog/EventLine2")
	assert(_event_line_3         != null, "Missing: Layout/BottomBar/EventLog/EventLine3")
	assert(_host_controls        != null, "Missing: Layout/BottomBar/HostControls")
	assert(_pause_button         != null, "Missing: Layout/BottomBar/HostControls/PauseButton")
	assert(_end_match_button     != null, "Missing: Layout/BottomBar/HostControls/EndMatchButton")
	assert(_pause_overlay        != null, "Missing: PauseOverlay")
	assert(_pause_label          != null, "Missing: PauseOverlay/PauseLabel")
	assert(_early_term_banner    != null, "Missing: EarlyTermBanner")
	assert(_banner_label         != null, "Missing: EarlyTermBanner/BannerLabel")
	assert(_map_area             != null, "Missing: Layout/ContentArea/MapArea")
	assert(_quiz_overlay         != null, "Missing: QuizOverlay")
	assert(_test_quiz_button     != null, "Missing: Layout/BottomBar/HostControls/TestQuizButton")

	_pause_overlay.visible     = false
	_early_term_banner.visible = false
	_host_controls.visible     = GameState.host_mode

	TimerManager.match_timer_updated.connect(_on_match_timer_updated)
	TimerManager.match_timer_ended.connect(_on_match_timer_ended)
	GameState.gold_updated.connect(_on_gold_updated)
	GameState.team_updated.connect(_on_team_updated)
	GameState.match_state_changed.connect(_on_match_state_changed)
	MapManager.castle_ownership_changed.connect(_on_castle_ownership_changed)
	ResourceManager.resources_changed.connect(_on_resources_changed)
	QuizSystem.quiz_active_changed.connect(_on_quiz_active_changed)
	QuizSystem.quiz_completed.connect(_on_quiz_completed)
	InputSystem.action_approved.connect(_on_action_approved)
	InputSystem.action_rejected.connect(_on_action_rejected)
	MovementSystem.position_updated.connect(_on_position_updated)
	NetworkManager.match_ended.connect(_on_match_ended)
	NetworkManager.peer_left.connect(_on_peer_left)
	if not GameState.host_mode:
		NetworkManager.reconnect_started.connect(_on_reconnect_started)
	SettingsManager.colorblind_mode_changed.connect(_on_colorblind_mode_changed)
	SettingsManager.text_preset_changed.connect(_on_text_preset_changed)
	ScoringRanking.ranking_changed.connect(_on_ranking_changed)
	WeaponDefenseSystem.castle_defense_updated.connect(_on_castle_defense_updated)
	WeaponDefenseSystem.tokens_updated.connect(_on_tokens_updated)
	QuizSystem.vault_key_awarded.connect(_on_vault_key_awarded)
	CombatSystem.combat_resolved.connect(_on_combat_resolved)
	WeaponDefenseSystem.purchase_result.connect(_on_purchase_result_panel)
	MapManager.resource_depleted.connect(_on_resource_depleted)
	MapManager.map_reset.connect(_on_map_reset_resources)

	if GameState.host_mode:
		_pause_button.pressed.connect(_on_pause_pressed)
		_end_match_button.pressed.connect(_on_end_match_pressed)
		_test_quiz_button.pressed.connect(_on_test_quiz_pressed)
		CombatSystem.attack_proposed.connect(_on_attack_proposed)
		CombatSystem.attack_vetoed.connect(_on_attack_vetoed_host)
		WeaponDefenseSystem.purchase_proposed.connect(_on_purchase_proposed)
		_build_host_pending_panel()

	_init_map_renderer()
	_sync_initial_depleted_state()
	_update_ui_text()
	_refresh_timer(TimerManager.match_time_remaining)
	_refresh_all_team_panels()
	_refresh_all_resources()
	_init_team_token_rows()
	_refresh_event_log()
	_apply_text_preset()
	_wire_ui_click_sfx()
	_init_scoreboard_panel()
	_init_resource_hud()
	_init_rejection_toast()
	_init_path_cost_tooltip()
	_init_placement_overlay()


func _exit_tree() -> void:
	if TimerManager.match_timer_updated.is_connected(_on_match_timer_updated):
		TimerManager.match_timer_updated.disconnect(_on_match_timer_updated)
	if TimerManager.match_timer_ended.is_connected(_on_match_timer_ended):
		TimerManager.match_timer_ended.disconnect(_on_match_timer_ended)
	if GameState.gold_updated.is_connected(_on_gold_updated):
		GameState.gold_updated.disconnect(_on_gold_updated)
	if GameState.team_updated.is_connected(_on_team_updated):
		GameState.team_updated.disconnect(_on_team_updated)
	if GameState.match_state_changed.is_connected(_on_match_state_changed):
		GameState.match_state_changed.disconnect(_on_match_state_changed)
	if MapManager.castle_ownership_changed.is_connected(_on_castle_ownership_changed):
		MapManager.castle_ownership_changed.disconnect(_on_castle_ownership_changed)
	if ResourceManager.resources_changed.is_connected(_on_resources_changed):
		ResourceManager.resources_changed.disconnect(_on_resources_changed)
	if QuizSystem.quiz_active_changed.is_connected(_on_quiz_active_changed):
		QuizSystem.quiz_active_changed.disconnect(_on_quiz_active_changed)
	if QuizSystem.quiz_completed.is_connected(_on_quiz_completed):
		QuizSystem.quiz_completed.disconnect(_on_quiz_completed)
	if InputSystem.action_approved.is_connected(_on_action_approved):
		InputSystem.action_approved.disconnect(_on_action_approved)
	if InputSystem.action_rejected.is_connected(_on_action_rejected):
		InputSystem.action_rejected.disconnect(_on_action_rejected)
	if MovementSystem.position_updated.is_connected(_on_position_updated):
		MovementSystem.position_updated.disconnect(_on_position_updated)
	if SpawnPlacement.placement_complete.is_connected(_on_placement_complete):
		SpawnPlacement.placement_complete.disconnect(_on_placement_complete)
	if _map_renderer != null:
		if _map_renderer.location_hovered.is_connected(_on_location_hovered):
			_map_renderer.location_hovered.disconnect(_on_location_hovered)
		if _map_renderer.location_hover_cleared.is_connected(_on_location_hover_cleared):
			_map_renderer.location_hover_cleared.disconnect(_on_location_hover_cleared)
	if NetworkManager.match_ended.is_connected(_on_match_ended):
		NetworkManager.match_ended.disconnect(_on_match_ended)
	if NetworkManager.peer_left.is_connected(_on_peer_left):
		NetworkManager.peer_left.disconnect(_on_peer_left)
	if not GameState.host_mode:
		if NetworkManager.reconnect_started.is_connected(_on_reconnect_started):
			NetworkManager.reconnect_started.disconnect(_on_reconnect_started)
	if SettingsManager.colorblind_mode_changed.is_connected(_on_colorblind_mode_changed):
		SettingsManager.colorblind_mode_changed.disconnect(_on_colorblind_mode_changed)
	if SettingsManager.text_preset_changed.is_connected(_on_text_preset_changed):
		SettingsManager.text_preset_changed.disconnect(_on_text_preset_changed)
	if ScoringRanking.ranking_changed.is_connected(_on_ranking_changed):
		ScoringRanking.ranking_changed.disconnect(_on_ranking_changed)
	if WeaponDefenseSystem.castle_defense_updated.is_connected(_on_castle_defense_updated):
		WeaponDefenseSystem.castle_defense_updated.disconnect(_on_castle_defense_updated)
	if WeaponDefenseSystem.tokens_updated.is_connected(_on_tokens_updated):
		WeaponDefenseSystem.tokens_updated.disconnect(_on_tokens_updated)
	if QuizSystem.vault_key_awarded.is_connected(_on_vault_key_awarded):
		QuizSystem.vault_key_awarded.disconnect(_on_vault_key_awarded)
	if CombatSystem.combat_resolved.is_connected(_on_combat_resolved):
		CombatSystem.combat_resolved.disconnect(_on_combat_resolved)
	if WeaponDefenseSystem.purchase_result.is_connected(_on_purchase_result_panel):
		WeaponDefenseSystem.purchase_result.disconnect(_on_purchase_result_panel)
	if MapManager.resource_depleted.is_connected(_on_resource_depleted):
		MapManager.resource_depleted.disconnect(_on_resource_depleted)
	if MapManager.map_reset.is_connected(_on_map_reset_resources):
		MapManager.map_reset.disconnect(_on_map_reset_resources)
	if GameState.host_mode:
		if _pause_button.pressed.is_connected(_on_pause_pressed):
			_pause_button.pressed.disconnect(_on_pause_pressed)
		if _end_match_button.pressed.is_connected(_on_end_match_pressed):
			_end_match_button.pressed.disconnect(_on_end_match_pressed)
		if _test_quiz_button.pressed.is_connected(_on_test_quiz_pressed):
			_test_quiz_button.pressed.disconnect(_on_test_quiz_pressed)
		if CombatSystem.attack_proposed.is_connected(_on_attack_proposed):
			CombatSystem.attack_proposed.disconnect(_on_attack_proposed)
		if CombatSystem.attack_vetoed.is_connected(_on_attack_vetoed_host):
			CombatSystem.attack_vetoed.disconnect(_on_attack_vetoed_host)
		if WeaponDefenseSystem.purchase_proposed.is_connected(_on_purchase_proposed):
			WeaponDefenseSystem.purchase_proposed.disconnect(_on_purchase_proposed)

# ---------------------------------------------------------------------------
# Timer callbacks
# ---------------------------------------------------------------------------

func _on_match_timer_updated(seconds_remaining: float) -> void:
	_refresh_timer(seconds_remaining)


func _on_match_timer_ended() -> void:
	_refresh_timer(0.0)
	if multiplayer.is_server():
		NetworkManager.end_match()


func _refresh_timer(seconds_remaining: float) -> void:
	_timer_label.text = TimerManager.format_time(seconds_remaining)

# ---------------------------------------------------------------------------
# Team panel callbacks
# ---------------------------------------------------------------------------

func _on_gold_updated(team_id: GameState.TeamID, _new_amount: int) -> void:
	_refresh_team_panel(team_id)


func _on_team_updated(team_id: GameState.TeamID) -> void:
	_refresh_team_panel(team_id)


func _refresh_all_team_panels() -> void:
	_refresh_team_panel(GameState.TeamID.RED)
	_refresh_team_panel(GameState.TeamID.BLUE)
	_refresh_team_panel(GameState.TeamID.YELLOW)


func _refresh_team_panel(team_id: GameState.TeamID) -> void:
	var lang := SettingsManager.current_language
	var t: Dictionary = _TEXTS.get(lang, _TEXTS["VI"]) as Dictionary
	var gold_amount: int = GameState.gold.get(team_id, 0) as int
	var castle_count: int = MapManager.get_castles_owned_by(team_id).size()
	var rank: int = 1
	for entry: Dictionary in ScoringRanking.get_live_ranking():
		if (entry["team_id"] as GameState.TeamID) == team_id:
			rank = entry["rank"] as int
			break
	_rank_label_for(team_id).text    = t["rank_fmt"] % rank
	_gold_label_for(team_id).text    = t["gold_fmt"] % gold_amount
	_castles_label_for(team_id).text = t["castles_fmt"] % castle_count
	# Apply colorblind-safe team color to panel (accessibility.md Rule 2)
	var panel := _panel_for(team_id)
	if panel != null:
		panel.modulate = SettingsManager.get_team_color(team_id)

# ---------------------------------------------------------------------------
# Resource callbacks
# ---------------------------------------------------------------------------

func _on_resources_changed(team_id: GameState.TeamID, _w: int, _s: int, _i: int) -> void:
	_refresh_resources(team_id)


func _refresh_all_resources() -> void:
	_refresh_resources(GameState.TeamID.RED)
	_refresh_resources(GameState.TeamID.BLUE)
	_refresh_resources(GameState.TeamID.YELLOW)


func _refresh_resources(team_id: GameState.TeamID) -> void:
	var lang := SettingsManager.current_language
	var t: Dictionary = _TEXTS.get(lang, _TEXTS["VI"]) as Dictionary
	var res: Dictionary = ResourceManager.get_resources(team_id)
	_resources_label_for(team_id).text = t["resources_fmt"] % [
		res["wood"] as int, res["stone"] as int, res["iron"] as int
	]


func _resources_label_for(team_id: GameState.TeamID) -> Label:
	match team_id:
		GameState.TeamID.RED:    return _red_resources_label
		GameState.TeamID.BLUE:   return _blue_resources_label
		GameState.TeamID.YELLOW: return _yellow_resources_label
		_:
			push_error("[GameMap] _resources_label_for: unknown team_id %d" % team_id)
			return _red_resources_label

# ---------------------------------------------------------------------------
# Map callbacks
# ---------------------------------------------------------------------------

func _on_castle_ownership_changed(castle_id: String, new_owner: GameState.TeamID) -> void:
	var lang := SettingsManager.current_language
	var t: Dictionary = _TEXTS.get(lang, _TEXTS["VI"]) as Dictionary
	var castle_data: Dictionary = MapManager.LOCATIONS.get(castle_id, {}) as Dictionary
	var castle_name: String = castle_data.get("display_name", castle_id) as String
	_push_event(t["captured_fmt"] % [_team_color_name(new_owner), castle_name])
	_refresh_all_team_panels()
	if _map_renderer != null:
		_map_renderer.refresh_castle_owner(castle_id, new_owner)


func _on_castle_defense_updated(castle_id: String, defense_type: WeaponDefenseSystem.DefenseType) -> void:
	if _map_renderer != null:
		_map_renderer.refresh_castle_defense(castle_id, int(defense_type))


func _on_resource_depleted(resource_id: String) -> void:
	if _map_renderer != null:
		_map_renderer.set_location_depleted(resource_id, true)


func _on_map_reset_resources() -> void:
	_sync_initial_depleted_state()


## Sync depleted visual state for all resource locations at init or after map_reset.
## Iterates resource_states directly — avoids LocationType enum comparison.
func _sync_initial_depleted_state() -> void:
	if _map_renderer == null:
		return
	for res_id: String in MapManager.resource_states:
		_map_renderer.set_location_depleted(res_id, not MapManager.is_resource_available(res_id))


func _on_tokens_updated(team_id: GameState.TeamID) -> void:
	# Chỉ refresh row token của team thay đổi — không toàn bộ 3 teams
	_refresh_team_tokens(team_id)
	# Castle badges phụ thuộc token holder của bất kỳ team nào — vẫn cần refresh tất cả castles
	for castle_id: String in WeaponDefenseSystem.CASTLE_REQUIRED_TOKEN:
		var req_token: int = WeaponDefenseSystem.CASTLE_REQUIRED_TOKEN[castle_id] as int
		var holding_team := _find_token_holder(req_token)
		if _map_renderer != null:
			_map_renderer.refresh_castle_token_badge(castle_id, holding_team)


## Refresh all 3 castle token badges + all 3 team token rows after any token state change.
func _refresh_all_token_badges() -> void:
	for castle_id: String in WeaponDefenseSystem.CASTLE_REQUIRED_TOKEN:
		var req_token: int = WeaponDefenseSystem.CASTLE_REQUIRED_TOKEN[castle_id] as int
		var holding_team := _find_token_holder(req_token)
		if _map_renderer != null:
			_map_renderer.refresh_castle_token_badge(castle_id, holding_team)
	for team_id: GameState.TeamID in [GameState.TeamID.RED, GameState.TeamID.BLUE, GameState.TeamID.YELLOW]:
		_refresh_team_tokens(team_id)


func _find_token_holder(token_type: int) -> GameState.TeamID:
	for team_id: GameState.TeamID in [GameState.TeamID.RED, GameState.TeamID.BLUE, GameState.TeamID.YELLOW]:
		if WeaponDefenseSystem.get_team_token(team_id, token_type as WeaponDefenseSystem.TokenType):
			return team_id
	return GameState.TeamID.NONE


## Build a 3-badge token row inside each team VBoxContainer (appended after ResourcesLabel).
func _init_team_token_rows() -> void:
	for team_id: GameState.TeamID in [GameState.TeamID.RED, GameState.TeamID.BLUE, GameState.TeamID.YELLOW]:
		var panel: Control = _panel_for(team_id)
		if panel == null:
			continue
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 3)
		panel.add_child(row)
		var badges: Array[Panel] = []
		for token_type: int in [1, 2, 3]:
			var badge := Panel.new()
			badge.custom_minimum_size = Vector2(24.0, 24.0)
			var style := StyleBoxFlat.new()
			style.bg_color            = Color(0.20, 0.20, 0.20, 0.40)
			style.border_color        = Color(0.40, 0.40, 0.40, 0.60)
			style.border_width_left   = 1
			style.border_width_right  = 1
			style.border_width_top    = 1
			style.border_width_bottom = 1
			style.corner_radius_top_left     = 4
			style.corner_radius_top_right    = 4
			style.corner_radius_bottom_left  = 4
			style.corner_radius_bottom_right = 4
			badge.add_theme_stylebox_override("panel", style)
			var lbl := Label.new()
			lbl.text = MapRenderer.TOKEN_LABELS.get(token_type, "?") as String
			lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			lbl.vertical_alignment   = VERTICAL_ALIGNMENT_CENTER
			lbl.add_theme_font_size_override("font_size", _BASE_FONT["token_badge"])
			lbl.add_theme_color_override("font_color", Color(0.8, 0.8, 0.8, 0.50))
			lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			badge.add_child(lbl)
			row.add_child(badge)
			badges.append(badge)
		_team_token_badges[int(team_id)] = badges
	_refresh_all_token_badges()


func _refresh_team_tokens(team_id: GameState.TeamID) -> void:
	var badges: Array[Panel] = _team_token_badges.get(int(team_id), []) as Array[Panel]
	if badges.is_empty():
		return
	for i: int in range(3):
		var token_type: int = i + 1
		var badge := badges[i]
		var holding: bool = WeaponDefenseSystem.get_team_token(
			team_id, token_type as WeaponDefenseSystem.TokenType
		)
		var style := StyleBoxFlat.new()
		style.corner_radius_top_left     = 4
		style.corner_radius_top_right    = 4
		style.corner_radius_bottom_left  = 4
		style.corner_radius_bottom_right = 4
		var lbl := badge.get_child(0) as Label
		if lbl == null:
			continue
		if holding:
			var tok_col: Color = MapRenderer.TOKEN_COLORS.get(token_type, Color.WHITE) as Color
			style.bg_color     = tok_col
			style.border_color = Color(tok_col.r * 0.7, tok_col.g * 0.7, tok_col.b * 0.7, 1.0)
			style.border_width_left   = 1
			style.border_width_right  = 1
			style.border_width_top    = 1
			style.border_width_bottom = 1
			lbl.add_theme_color_override("font_color", Color.WHITE)
		else:
			style.bg_color     = Color(0.20, 0.20, 0.20, 0.40)
			style.border_color = Color(0.40, 0.40, 0.40, 0.60)
			style.border_width_left   = 1
			style.border_width_right  = 1
			style.border_width_top    = 1
			style.border_width_bottom = 1
			lbl.add_theme_color_override("font_color", Color(0.8, 0.8, 0.8, 0.50))
		badge.add_theme_stylebox_override("panel", style)

# ---------------------------------------------------------------------------
# Event log
# ---------------------------------------------------------------------------

func _push_event(text: String) -> void:
	_event_log.append(text)
	if _event_log.size() > EVENT_LOG_SIZE:
		_event_log = _event_log.slice(_event_log.size() - EVENT_LOG_SIZE)
	_refresh_event_log()


func _refresh_event_log() -> void:
	var lines: Array[Label] = [_event_line_1, _event_line_2, _event_line_3]
	for i: int in EVENT_LOG_SIZE:
		var log_idx: int = _event_log.size() - EVENT_LOG_SIZE + i
		lines[i].text = _event_log[log_idx] if log_idx >= 0 else ""

# ---------------------------------------------------------------------------
# Host controls
# ---------------------------------------------------------------------------

func _on_pause_pressed() -> void:
	if not multiplayer.is_server():
		return
	if GameState.match_state == GameState.MatchState.PAUSED:
		NetworkManager.resume_match()
	else:
		NetworkManager.pause_match()
	# UI update is handled by _on_match_state_changed (fires on all peers via call_local RPC)


func _on_end_match_pressed() -> void:
	if not multiplayer.is_server():
		return
	NetworkManager.end_match()


func _on_match_ended() -> void:
	SceneTransition.go_to("res://src/ui/game/Results.tscn")


func _on_reconnect_started() -> void:
	SceneTransition.go_to("res://src/ui/startup/Startup.tscn")


## Runs on ALL peers (GameState.match_state_changed fires via call_local RPC chain).
## Handles pause overlay visibility and host button text from a single source of truth.
func _on_match_state_changed(new_state: GameState.MatchState) -> void:
	var lang := SettingsManager.current_language
	var t: Dictionary = _TEXTS.get(lang, _TEXTS["VI"]) as Dictionary
	var prev := _previous_match_state
	_previous_match_state = new_state
	match new_state:
		GameState.MatchState.PAUSED:
			_pause_overlay.visible = true
			_set_location_buttons_disabled(true)
			if GameState.host_mode:
				_pause_button.text = t["resume"] as String
		GameState.MatchState.PLAYING:
			_pause_overlay.visible = false
			_early_term_banner.visible = false
			_set_location_buttons_disabled(false)
			if GameState.host_mode:
				_pause_button.text = t["pause"] as String
			# Only clear positions on fresh match start (COUNTDOWN→PLAYING).
			# PAUSED→PLAYING (resume) must preserve existing player badges on the map.
			if prev == GameState.MatchState.COUNTDOWN:
				_init_player_positions()


## Clears all player badges when transitioning to PLAYING.
## Positions repopulate as each player's first action_approved fires.
func _init_player_positions() -> void:
	if _map_renderer != null:
		_map_renderer.clear_all_positions()


## Called when any peer disconnects — check early termination condition (GDD Rule 5).
func _on_peer_left(peer_id: int) -> void:
	_check_early_termination()
	if _map_renderer != null:
		var session_id := NetworkManager.get_session_id(peer_id)
		if not session_id.is_empty():
			_map_renderer.remove_player(session_id)


## Show early termination banner to host when ≥2 teams have 0 active players (GDD Formula 3).
func _check_early_termination() -> void:
	if not GameState.host_mode:
		return
	if GameState.match_state != GameState.MatchState.PLAYING:
		return
	var empty_teams := 0
	for team_id: GameState.TeamID in [GameState.TeamID.RED, GameState.TeamID.BLUE, GameState.TeamID.YELLOW]:
		var active := 0
		for pid: String in (GameState.teams[team_id]["members"] as Array):
			var pdata: Dictionary = GameState.players.get(pid, {}) as Dictionary
			if (pdata.get("connection_status", "DISCONNECTED") as String) == "CONNECTED":
				active += 1
		if active == 0:
			empty_teams += 1
	_early_term_banner.visible = (empty_teams >= 2)


func _on_test_quiz_pressed() -> void:
	if not multiplayer.is_server():
		return
	# Đảm bảo server session được đăng ký để QuizSystem có thể gửi câu hỏi
	if NetworkManager.get_peer_id(GameState.my_session_id) == -1:
		NetworkManager.register_session(1, GameState.my_session_id)
	# Đảm bảo server host ở trong một team
	var player_data: Dictionary = GameState.players.get(GameState.my_session_id, {}) as Dictionary
	if player_data.get("team_id", GameState.TeamID.NONE) as GameState.TeamID == GameState.TeamID.NONE:
		GameState.assign_team(GameState.my_session_id, GameState.TeamID.RED)
	var quiz_id := QuizSystem.start_for_player(
		GameState.my_session_id, "De", QuizSystem.LocationType.RESOURCE
	)
	if quiz_id.is_empty():
		_push_event("⚠ Test quiz thất bại — kiểm tra QuestionDatabase đã load chưa")

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

func _on_colorblind_mode_changed(_mode: String) -> void:
	_refresh_all_team_panels()


func _on_ranking_changed() -> void:
	_refresh_all_team_panels()


func _on_text_preset_changed(_preset: String) -> void:
	_apply_text_preset()


func _apply_text_preset() -> void:
	_match_name_label.add_theme_font_size_override("font_size", SettingsManager.get_font_size(_BASE_FONT["match_name"]))
	_timer_label.add_theme_font_size_override("font_size", SettingsManager.get_font_size(_BASE_FONT["timer"]))
	for lbl: Label in [_red_rank_label, _blue_rank_label, _yellow_rank_label]:
		lbl.add_theme_font_size_override("font_size", SettingsManager.get_font_size(_BASE_FONT["rank"]))
	for lbl: Label in [_red_gold_label, _blue_gold_label, _yellow_gold_label]:
		lbl.add_theme_font_size_override("font_size", SettingsManager.get_font_size(_BASE_FONT["gold"]))
	for lbl: Label in [_red_castles_label, _blue_castles_label, _yellow_castles_label]:
		lbl.add_theme_font_size_override("font_size", SettingsManager.get_font_size(_BASE_FONT["castles"]))
	for lbl: Label in [_red_resources_label, _blue_resources_label, _yellow_resources_label]:
		lbl.add_theme_font_size_override("font_size", SettingsManager.get_font_size(_BASE_FONT["resources"]))
	for badges: Array in _team_token_badges.values():
		for badge: Panel in badges:
			var lbl := badge.get_child(0) as Label
			if lbl != null:
				lbl.add_theme_font_size_override("font_size", SettingsManager.get_font_size(_BASE_FONT["token_badge"]))
	for lbl: Label in [_event_line_1, _event_line_2, _event_line_3]:
		lbl.add_theme_font_size_override("font_size", SettingsManager.get_font_size(_BASE_FONT["event"]))
	_pause_label.add_theme_font_size_override("font_size", SettingsManager.get_font_size(_BASE_FONT["pause_msg"]))
	_banner_label.add_theme_font_size_override("font_size", SettingsManager.get_font_size(_BASE_FONT["banner"]))
	if GameState.host_mode:
		for btn: Button in [_pause_button, _end_match_button, _test_quiz_button]:
			btn.add_theme_font_size_override("font_size", SettingsManager.get_font_size(_BASE_FONT["button"]))


func _panel_for(team_id: GameState.TeamID) -> Control:
	match team_id:
		GameState.TeamID.RED:    return $Layout/ContentArea/TeamPanel/TeamRedPanel
		GameState.TeamID.BLUE:   return $Layout/ContentArea/TeamPanel/TeamBluePanel
		GameState.TeamID.YELLOW: return $Layout/ContentArea/TeamPanel/TeamYellowPanel
		_: return null


func _gold_label_for(team_id: GameState.TeamID) -> Label:
	match team_id:
		GameState.TeamID.RED:    return _red_gold_label
		GameState.TeamID.BLUE:   return _blue_gold_label
		GameState.TeamID.YELLOW: return _yellow_gold_label
		_:
			push_error("[GameMap] _gold_label_for: unknown team_id %d" % team_id)
			return _red_gold_label


func _castles_label_for(team_id: GameState.TeamID) -> Label:
	match team_id:
		GameState.TeamID.RED:    return _red_castles_label
		GameState.TeamID.BLUE:   return _blue_castles_label
		GameState.TeamID.YELLOW: return _yellow_castles_label
		_:
			push_error("[GameMap] _castles_label_for: unknown team_id %d" % team_id)
			return _red_castles_label


func _rank_label_for(team_id: GameState.TeamID) -> Label:
	match team_id:
		GameState.TeamID.RED:    return _red_rank_label
		GameState.TeamID.BLUE:   return _blue_rank_label
		GameState.TeamID.YELLOW: return _yellow_rank_label
		_:
			push_error("[GameMap] _rank_label_for: unknown team_id %d" % team_id)
			return _red_rank_label


func _team_color_name(team_id: GameState.TeamID) -> String:
	var lang := SettingsManager.current_language
	match team_id:
		GameState.TeamID.RED:    return "Đỏ" if lang == "VI" else "Red"
		GameState.TeamID.BLUE:   return "Xanh" if lang == "VI" else "Blue"
		GameState.TeamID.YELLOW: return "Vàng" if lang == "VI" else "Yellow"
		_:                       return "???"


func _on_quiz_active_changed(session_id: String, is_active: bool) -> void:
	var lang := SettingsManager.current_language
	var t: Dictionary = _TEXTS.get(lang, _TEXTS["VI"]) as Dictionary
	var player_data: Dictionary = GameState.players.get(session_id, {}) as Dictionary
	var display_name: String = player_data.get("display_name", session_id) as String
	if is_active:
		_push_event(t["quiz_start_fmt"] % display_name)


func _on_quiz_completed(quiz_id: String, session_id: String, is_correct: bool) -> void:
	if quiz_id == _last_logged_quiz_id:
		return
	_last_logged_quiz_id = quiz_id
	var lang := SettingsManager.current_language
	var t: Dictionary = _TEXTS.get(lang, _TEXTS["VI"]) as Dictionary
	var player_data: Dictionary = GameState.players.get(session_id, {}) as Dictionary
	var display_name: String = player_data.get("display_name", session_id) as String
	if is_correct:
		_push_event(t["quiz_correct_fmt"] % display_name)
	else:
		_push_event(t["quiz_wrong_fmt"] % display_name)


func _on_vault_key_awarded(team_id: int, key_type: int) -> void:
	var lang := SettingsManager.current_language
	var t: Dictionary = _TEXTS.get(lang, _TEXTS["VI"]) as Dictionary
	var team_name := _team_color_name(team_id as GameState.TeamID)
	var key_name: String = MapRenderer.TOKEN_LABELS.get(key_type, "?") as String
	_push_event(t["vault_key_fmt"] % [team_name, key_name])
	_flash_team_panel(team_id as GameState.TeamID)


func _flash_team_panel(team_id: GameState.TeamID) -> void:
	var panel := _panel_for(team_id)
	if panel == null:
		return
	var tween := create_tween()
	tween.tween_property(panel, "modulate", Color(1.6, 1.5, 0.4, 1.0), 0.12)
	tween.tween_property(panel, "modulate", Color.WHITE, 0.5).set_trans(Tween.TRANS_SINE)


func _update_ui_text() -> void:
	var lang := SettingsManager.current_language
	var t: Dictionary = _TEXTS.get(lang, _TEXTS["VI"]) as Dictionary
	_match_name_label.text  = t["match_name"] as String
	_pause_label.text       = t["paused_msg"] as String
	_banner_label.text      = t["early_term_warning"] as String
	if GameState.host_mode:
		_pause_button.text     = t["pause"] as String
		_end_match_button.text = t["end_match"] as String
		_test_quiz_button.text = t["test_quiz"] as String

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

func _wire_ui_click_sfx() -> void:
	for btn: Button in find_children("*", "Button", true, false):
		btn.pressed.connect(func() -> void: AudioManager.play_sfx("ui_click"))

# ---------------------------------------------------------------------------
# Location buttons (built programmatically — MapArea placeholder for Sprint 3)
# ---------------------------------------------------------------------------

## Instantiates the visual map renderer and wires its location signal.
func _init_map_renderer() -> void:
	_map_renderer = MapRenderer.new()
	_map_renderer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_map_area.add_child(_map_renderer)
	_map_renderer.location_pressed.connect(_on_location_button_pressed)
	_map_renderer.location_hovered.connect(_on_location_hovered)
	_map_renderer.location_hover_cleared.connect(_on_location_hover_cleared)
	SpawnPlacement.placement_complete.connect(_on_placement_complete)
	var modal := CharacterModal.new()
	modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal.add_to_group("character_modal")
	add_child(modal)
	_avatar_hud = PlayerAvatarHUD.new()
	_map_area.add_child(_avatar_hud)
	_avatar_hud.set_modal_ref(modal)


func _set_location_buttons_disabled(is_disabled: bool) -> void:
	if _map_renderer != null:
		_map_renderer.set_all_disabled(is_disabled)


func _on_location_button_pressed(location_id: String) -> void:
	if multiplayer.is_server():
		InputSystem.propose_move_local(GameState.my_session_id, location_id)
	else:
		InputSystem.rpc_propose_move.rpc_id(1, location_id)


func _on_location_hovered(loc_id: String) -> void:
	if _map_renderer == null:
		return
	if GameState.match_state != GameState.MatchState.PLAYING:
		return
	var my_id := GameState.my_session_id
	var from_id := MovementSystem.get_position(my_id)
	if from_id.is_empty() or from_id == loc_id:
		return
	var cost := MovementSystem.get_path_cost(from_id, loc_id)
	if cost < 0.0:
		if _path_cost_tooltip != null:
			_path_cost_tooltip.show_no_path()
		return
	var can_afford := MovementSystem.get_energy(my_id) >= cost
	_map_renderer.set_path_preview([from_id, loc_id], can_afford)
	if _path_cost_tooltip != null:
		_path_cost_tooltip.show_cost(int(cost), can_afford)


func _on_location_hover_cleared() -> void:
	if _map_renderer != null:
		_map_renderer.clear_path_preview()
	if _path_cost_tooltip != null:
		_path_cost_tooltip.hide_tooltip()


## After spawn placement, mark the shared team tent and show the announcement overlay.
## All 3 players on a team share the same tent (slot 0).
func _on_placement_complete(_assignments: Dictionary) -> void:
	if _map_renderer != null:
		var my_data: Dictionary = GameState.players.get(GameState.my_session_id, {}) as Dictionary
		var my_team := my_data.get("team_id", GameState.TeamID.NONE) as GameState.TeamID
		if my_team != GameState.TeamID.NONE:
			var tent_loc_id := SpawnPlacement.get_player_spawn_location_id(my_team, 0)
			if not tent_loc_id.is_empty():
				_map_renderer.mark_player_tent(tent_loc_id)
	_show_placement_overlay()

# ---------------------------------------------------------------------------
# InputSystem callbacks
# ---------------------------------------------------------------------------

func _on_action_approved(session_id: String, _action_type: String, location_id: String) -> void:
	var lang := SettingsManager.current_language
	var t: Dictionary = _TEXTS.get(lang, _TEXTS["VI"]) as Dictionary
	var player_data: Dictionary = GameState.players.get(session_id, {}) as Dictionary
	var display_name: String = player_data.get("display_name", session_id) as String
	var loc_data: Dictionary = MapManager.all_locations().get(location_id, {}) as Dictionary
	var loc_name: String = loc_data.get("display_name", location_id) as String
	_push_event(t["move_fmt"] % [display_name, loc_name])


func _on_position_updated(player_id: String, location_id: String) -> void:
	if _map_renderer == null:
		return
	var player_data: Dictionary = GameState.players.get(player_id, {}) as Dictionary
	var team_id := player_data.get("team_id", GameState.TeamID.NONE) as GameState.TeamID
	var team_color: Color = SettingsManager.get_team_color(team_id) \
		if team_id != GameState.TeamID.NONE else Color(0.75, 0.75, 0.75)
	_map_renderer.update_player_position(player_id, team_color, location_id)


func _on_action_rejected(reason: String) -> void:
	var lang := SettingsManager.current_language
	var t: Dictionary = _TEXTS.get(lang, _TEXTS["VI"]) as Dictionary
	var msg: String
	match reason:
		"match_not_playing":   msg = t["rejected_not_playing"] as String
		"not_on_team":         msg = t["rejected_no_team"] as String
		"invalid_location":    msg = t["rejected_invalid"] as String
		"no_path":             msg = t["rejected_no_path"] as String
		"insufficient_energy": msg = t["rejected_no_energy"] as String
		_:                     msg = "⚠ " + reason
	_push_event(msg)
	# Show toast only for movement rejections (energy / no-path). Other reasons are informational.
	if _rejection_toast != null:
		match reason:
			"match_not_playing", "not_on_team", "invalid_location":
				pass  # event log only
			_:
				_rejection_toast.show_rejection(msg)

# ---------------------------------------------------------------------------
# Host View — Pending Actions panel (S4-2)
# ---------------------------------------------------------------------------

func _build_host_pending_panel() -> void:
	var lang := SettingsManager.current_language
	var t: Dictionary = _TEXTS.get(lang, _TEXTS["VI"]) as Dictionary

	var container := PanelContainer.new()
	container.name = "HostPendingPanel"
	container.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	container.offset_left   = -220.0
	container.offset_top    = 60.0
	container.offset_right  = -4.0
	container.offset_bottom = 300.0
	add_child(container)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 2)
	container.add_child(vbox)
	_host_pending_panel = vbox

	var title := Label.new()
	title.text = t["pending_title"] as String
	title.add_theme_font_size_override("font_size", SettingsManager.get_font_size(_BASE_FONT["pending_title"]))
	vbox.add_child(title)

	_refresh_pending_panel()


func _refresh_pending_panel() -> void:
	if _host_pending_panel == null:
		return
	var lang := SettingsManager.current_language
	var t: Dictionary = _TEXTS.get(lang, _TEXTS["VI"]) as Dictionary

	# Remove all rows except title (index 0)
	for i: int in range(_host_pending_panel.get_child_count() - 1, 0, -1):
		_host_pending_panel.get_child(i).queue_free()

	if _pending_actions.is_empty():
		var lbl := Label.new()
		lbl.text = t["pending_empty"] as String
		lbl.add_theme_color_override("font_color", Color(0.6, 0.6, 0.6))
		lbl.add_theme_font_size_override("font_size", SettingsManager.get_font_size(_BASE_FONT["pending_empty"]))
		_host_pending_panel.add_child(lbl)
		return

	for key: String in _pending_actions:
		var lbl := Label.new()
		lbl.text = _pending_actions[key] as String
		lbl.add_theme_font_size_override("font_size", SettingsManager.get_font_size(_BASE_FONT["pending_row"]))
		_host_pending_panel.add_child(lbl)


func _on_attack_proposed(
	attacker_team: GameState.TeamID,
	_attacker_id: String,
	castle_id: String,
	_timer: float
) -> void:
	var lang := SettingsManager.current_language
	var t: Dictionary = _TEXTS.get(lang, _TEXTS["VI"]) as Dictionary
	var castle_data: Dictionary = MapManager.LOCATIONS.get(castle_id, {}) as Dictionary
	var castle_name: String = castle_data.get("display_name", castle_id) as String
	_pending_actions["attack:" + str(int(attacker_team))] = \
		t["pending_attack"] % [_team_color_name(attacker_team), castle_name]
	_refresh_pending_panel()


func _on_combat_resolved(
	castle_id: String,
	attacker_team: GameState.TeamID,
	result: CombatSystem.CombatResult
) -> void:
	if result == CombatSystem.CombatResult.FAIL:
		var lang := SettingsManager.current_language
		var t: Dictionary = _TEXTS.get(lang, _TEXTS["VI"]) as Dictionary
		var castle_data: Dictionary = MapManager.LOCATIONS.get(castle_id, {}) as Dictionary
		var castle_name: String = castle_data.get("display_name", castle_id) as String
		_push_event(t["attack_failed_fmt"] % [_team_color_name(attacker_team), castle_name])
	if GameState.host_mode:
		_pending_actions.erase("attack:" + str(int(attacker_team)))
		_refresh_pending_panel()


func _on_attack_vetoed_host(attacker_team: GameState.TeamID, _vetoer_id: String, castle_id: String) -> void:
	var lang := SettingsManager.current_language
	var t: Dictionary = _TEXTS.get(lang, _TEXTS["VI"]) as Dictionary
	var castle_data: Dictionary = MapManager.LOCATIONS.get(castle_id, {}) as Dictionary
	var castle_name: String = castle_data.get("display_name", castle_id) as String
	_push_event(t["attack_vetoed_fmt"] % [_team_color_name(attacker_team), castle_name])
	_pending_actions.erase("attack:" + str(int(attacker_team)))
	_refresh_pending_panel()


func _on_purchase_proposed(
	team_id: GameState.TeamID,
	_initiator_id: String,
	item_type_key: int,
	is_weapon: bool,
	_timer: float
) -> void:
	var lang := SettingsManager.current_language
	var t: Dictionary = _TEXTS.get(lang, _TEXTS["VI"]) as Dictionary
	var name_key: String = "name_vi" if lang == "VI" else "name_en"
	var item_name: String
	if is_weapon:
		item_name = (WeaponDefenseSystem.WEAPON_DATA.get(
			item_type_key as WeaponDefenseSystem.WeaponType, {}
		) as Dictionary).get(name_key, "?") as String
	else:
		item_name = (WeaponDefenseSystem.DEFENSE_DATA.get(
			item_type_key as WeaponDefenseSystem.DefenseType, {}
		) as Dictionary).get(name_key, "?") as String
	_pending_actions["purchase:" + str(int(team_id))] = \
		t["pending_purchase"] % [_team_color_name(team_id), item_name]
	_refresh_pending_panel()


func _on_purchase_result_panel(
	team_id: GameState.TeamID,
	approved: bool,
	item_type_key: int,
	is_weapon: bool,
	_reason: String
) -> void:
	var lang := SettingsManager.current_language
	var t: Dictionary = _TEXTS.get(lang, _TEXTS["VI"]) as Dictionary
	var name_key: String = "name_vi" if lang == "VI" else "name_en"
	var item_name: String
	if is_weapon:
		item_name = (WeaponDefenseSystem.WEAPON_DATA.get(
			item_type_key as WeaponDefenseSystem.WeaponType, {}
		) as Dictionary).get(name_key, "?") as String
	else:
		item_name = (WeaponDefenseSystem.DEFENSE_DATA.get(
			item_type_key as WeaponDefenseSystem.DefenseType, {}
		) as Dictionary).get(name_key, "?") as String
	if approved:
		_push_event(t["purchase_ok_fmt"] % [_team_color_name(team_id), item_name])
	else:
		_push_event(t["purchase_no_fmt"] % [_team_color_name(team_id), item_name])
	if GameState.host_mode:
		_pending_actions.erase("purchase:" + str(int(team_id)))
		_refresh_pending_panel()

# ---------------------------------------------------------------------------
# ScoreboardPanel + PersonalResourceHUD — init helpers
# ---------------------------------------------------------------------------

## Instantiate ScoreboardPanel and anchor it to the top-right corner.
## The panel manages its own signal connections and visibility logic.
func _init_scoreboard_panel() -> void:
	_scoreboard_panel = ScoreboardPanel.new()
	_scoreboard_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_scoreboard_panel.offset_left   = -200.0
	# In host mode, start below HostPendingPanel (offset_top=300 + 8px margin).
	var _sb_top: float = 308.0 if GameState.host_mode else 8.0
	_scoreboard_panel.offset_top    = _sb_top
	_scoreboard_panel.offset_right  = -8.0
	_scoreboard_panel.offset_bottom = _sb_top + 300.0
	add_child(_scoreboard_panel)


## Instantiate PersonalResourceHUD and anchor it to the bottom-center.
## The panel manages its own signal connections and team detection.
func _init_resource_hud() -> void:
	_resource_hud = PersonalResourceHUD.new()
	_resource_hud.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	# Host mode shows 3 team slots (5 rows each + margins ≈ 99px); player mode adds energy bar row.
	var hud_height: float = 110.0 if GameState.host_mode else 95.0
	_resource_hud.offset_top    = -hud_height
	_resource_hud.offset_bottom = -8.0
	_resource_hud.offset_left   = 8.0
	_resource_hud.offset_right  = -8.0
	add_child(_resource_hud)


## Instantiate MoveRejectionToast and add to GameMap root (not _map_area).
## Root attachment ensures the toast centers across the full viewport.
func _init_rejection_toast() -> void:
	_rejection_toast = MoveRejectionToast.new()
	add_child(_rejection_toast)


## Instantiate PathCostTooltip and add to GameMap root.
## Root attachment allows _reposition() to clamp against full viewport bounds.
func _init_path_cost_tooltip() -> void:
	_path_cost_tooltip = PathCostTooltip.new()
	add_child(_path_cost_tooltip)

# ---------------------------------------------------------------------------
# Placement Announcement Overlay — shown once per match after spawn placement
# ---------------------------------------------------------------------------

func _init_placement_overlay() -> void:
	var overlay := Control.new()
	overlay.name = "PlacementOverlay"
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.visible = false
	add_child(overlay)
	_placement_overlay = overlay


func _show_placement_overlay() -> void:
	if _placement_overlay == null:
		return
	# Clear content from any previous match
	for child: Node in _placement_overlay.get_children():
		child.free()
	_placement_countdown_lbl = null
	_placement_secs_left = 5

	var lang := SettingsManager.current_language
	var t: Dictionary = _TEXTS.get(lang, _TEXTS["VI"]) as Dictionary

	# Dimming layer
	var dimming := ColorRect.new()
	dimming.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dimming.color = Color(0.0, 0.0, 0.0, 0.55)
	_placement_overlay.add_child(dimming)

	# CenterContainer ensures the panel is always centered
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_placement_overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(440.0, 0.0)
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color            = Color(0.08, 0.08, 0.12, 0.96)
	panel_style.border_color        = Color(0.70, 0.65, 0.25, 0.85)
	panel_style.border_width_left   = 2
	panel_style.border_width_right  = 2
	panel_style.border_width_top    = 2
	panel_style.border_width_bottom = 2
	panel_style.corner_radius_top_left     = 6
	panel_style.corner_radius_top_right    = 6
	panel_style.corner_radius_bottom_left  = 6
	panel_style.corner_radius_bottom_right = 6
	panel.add_theme_stylebox_override("panel", panel_style)
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left",   16)
	margin.add_theme_constant_override("margin_right",  16)
	margin.add_theme_constant_override("margin_top",    14)
	margin.add_theme_constant_override("margin_bottom", 14)
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	margin.add_child(vbox)

	# Title
	var title := Label.new()
	title.text = t.get("spawn_title", "SPAWN POSITIONS ASSIGNED") as String
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", SettingsManager.get_font_size(16))
	title.add_theme_color_override("font_color", Color(1.0, 0.92, 0.60, 1.0))
	vbox.add_child(title)

	# One row per team
	var my_data: Dictionary = GameState.players.get(GameState.my_session_id, {}) as Dictionary
	var my_team := my_data.get("team_id", GameState.TeamID.NONE) as GameState.TeamID
	for team_id: GameState.TeamID in [GameState.TeamID.RED, GameState.TeamID.BLUE, GameState.TeamID.YELLOW]:
		vbox.add_child(_build_spawn_row(team_id, my_team))

	# Summary line (hidden if player has no team assignment yet)
	if my_team != GameState.TeamID.NONE:
		var my_region := SpawnPlacement.get_region_display_name(my_team)
		var summary := Label.new()
		summary.text = (t.get("spawn_my_team", "You are: %s — %s") as String) % \
			[_team_color_name(my_team), my_region]
		summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		summary.add_theme_font_size_override("font_size", SettingsManager.get_font_size(13))
		summary.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0))
		vbox.add_child(summary)

	# Dismiss button
	var dismiss_btn := Button.new()
	dismiss_btn.text = t.get("spawn_dismiss", "Start Now") as String
	dismiss_btn.add_theme_font_size_override("font_size", SettingsManager.get_font_size(14))
	dismiss_btn.pressed.connect(_dismiss_placement_overlay)
	vbox.add_child(dismiss_btn)

	# Countdown label
	_placement_countdown_lbl = Label.new()
	_placement_countdown_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_placement_countdown_lbl.add_theme_font_size_override("font_size", SettingsManager.get_font_size(11))
	_placement_countdown_lbl.add_theme_color_override("font_color", Color(0.70, 0.70, 0.70, 0.80))
	_placement_countdown_lbl.text = (t.get("spawn_countdown", "Auto-closing in %d s...") as String) % _placement_secs_left
	vbox.add_child(_placement_countdown_lbl)

	# Countdown timer
	var timer := Timer.new()
	timer.name = "PlacementCountdown"
	timer.wait_time = 1.0
	timer.one_shot = false
	timer.timeout.connect(_on_placement_countdown)
	_placement_overlay.add_child(timer)
	timer.start()

	# Fade-in entrance
	_placement_overlay.modulate.a = 0.0
	_placement_overlay.visible = true
	var tween := create_tween()
	tween.tween_property(_placement_overlay, "modulate:a", 1.0, 0.20) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _build_spawn_row(team_id: GameState.TeamID, my_team: GameState.TeamID) -> Control:
	var is_my_row := (team_id == my_team)
	var row := PanelContainer.new()
	if is_my_row:
		var tc: Color   = SettingsManager.get_team_color(team_id)
		var row_style   := StyleBoxFlat.new()
		row_style.bg_color            = Color(tc.r, tc.g, tc.b, 0.25)
		row_style.border_color        = Color(tc.r, tc.g, tc.b, 0.70)
		row_style.border_width_left   = 3
		row_style.border_width_right  = 0
		row_style.border_width_top    = 0
		row_style.border_width_bottom = 0
		row.add_theme_stylebox_override("panel", row_style)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 8)
	row.add_child(hbox)

	# Team colour square
	var sq := Panel.new()
	sq.custom_minimum_size = Vector2(10.0, 10.0)
	var sq_style := StyleBoxFlat.new()
	sq_style.bg_color            = SettingsManager.get_team_color(team_id)
	sq_style.border_color        = Color(0.0, 0.0, 0.0, 0.40)
	sq_style.border_width_left   = 1
	sq_style.border_width_right  = 1
	sq_style.border_width_top    = 1
	sq_style.border_width_bottom = 1
	sq_style.corner_radius_top_left     = 2
	sq_style.corner_radius_top_right    = 2
	sq_style.corner_radius_bottom_left  = 2
	sq_style.corner_radius_bottom_right = 2
	sq.add_theme_stylebox_override("panel", sq_style)
	hbox.add_child(sq)

	# Team name
	var name_lbl := Label.new()
	name_lbl.text = "Team " + _team_color_name(team_id)
	name_lbl.add_theme_font_size_override("font_size", SettingsManager.get_font_size(12))
	name_lbl.add_theme_color_override("font_color",
		Color(1.0, 1.0, 1.0, 1.0) if is_my_row else Color(0.85, 0.85, 0.85, 1.0))
	hbox.add_child(name_lbl)

	# Dice roll badge
	var dice_val: int = SpawnPlacement.dice_rolls.get(int(team_id), 0) as int
	var dice_panel := Panel.new()
	dice_panel.custom_minimum_size = Vector2(28.0, 20.0)
	var dice_style := StyleBoxFlat.new()
	dice_style.bg_color            = Color(0.16, 0.16, 0.24, 0.90)
	dice_style.border_color        = Color(0.60, 0.60, 0.70, 0.80)
	dice_style.border_width_left   = 1
	dice_style.border_width_right  = 1
	dice_style.border_width_top    = 1
	dice_style.border_width_bottom = 1
	dice_style.corner_radius_top_left     = 3
	dice_style.corner_radius_top_right    = 3
	dice_style.corner_radius_bottom_left  = 3
	dice_style.corner_radius_bottom_right = 3
	dice_panel.add_theme_stylebox_override("panel", dice_style)
	var dice_lbl := Label.new()
	dice_lbl.text = str(dice_val)
	dice_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dice_lbl.vertical_alignment   = VERTICAL_ALIGNMENT_CENTER
	dice_lbl.add_theme_font_size_override("font_size", SettingsManager.get_font_size(11))
	dice_lbl.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.90))
	dice_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dice_panel.add_child(dice_lbl)
	hbox.add_child(dice_panel)

	# Arrow separator
	var arrow := Label.new()
	arrow.text = "→"
	arrow.add_theme_font_size_override("font_size", SettingsManager.get_font_size(12))
	arrow.add_theme_color_override("font_color", Color(0.75, 0.75, 0.75, 0.80))
	hbox.add_child(arrow)

	# Region name (expands to fill remaining width)
	var region_lbl := Label.new()
	region_lbl.text = SpawnPlacement.get_region_display_name(team_id)
	region_lbl.add_theme_font_size_override("font_size", SettingsManager.get_font_size(12))
	region_lbl.add_theme_color_override("font_color",
		Color(1.0, 1.0, 1.0, 1.0) if is_my_row else Color(1.0, 1.0, 1.0, 0.90))
	region_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(region_lbl)

	# Star for Region A (best position)
	if SpawnPlacement.get_spawn_region(team_id) == int(SpawnPlacement.Region.A):
		var star := Label.new()
		star.text = "★"
		star.add_theme_font_size_override("font_size", SettingsManager.get_font_size(12))
		star.add_theme_color_override("font_color", Color(0.80, 0.65, 0.20, 1.0))
		hbox.add_child(star)

	return row


func _dismiss_placement_overlay() -> void:
	if _placement_overlay == null or not _placement_overlay.visible:
		return
	var timer := _placement_overlay.get_node_or_null("PlacementCountdown") as Timer
	if timer != null:
		timer.stop()
	var tween := create_tween()
	tween.tween_property(_placement_overlay, "modulate:a", 0.0, 0.15) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(_placement_overlay.hide)


func _on_placement_countdown() -> void:
	_placement_secs_left -= 1
	if _placement_secs_left <= 0:
		_dismiss_placement_overlay()
		return
	if _placement_countdown_lbl == null or not is_instance_valid(_placement_countdown_lbl):
		return
	var lang := SettingsManager.current_language
	var t: Dictionary = _TEXTS.get(lang, _TEXTS["VI"]) as Dictionary
	_placement_countdown_lbl.text = (t.get("spawn_countdown", "Auto-closing in %d s...") as String) % _placement_secs_left


func _unhandled_input(event: InputEvent) -> void:
	if _placement_overlay == null or not _placement_overlay.visible:
		return
	if event is InputEventKey or event is InputEventJoypadButton \
			or event is InputEventMouseButton:
		_dismiss_placement_overlay()
		get_viewport().set_input_as_handled()
