## SettingsManager — Load/save all per-device settings to user://settings.cfg.
## See: design/gdd/settings-system.md, design/gdd/accessibility.md
extends Node

# ---------------------------------------------------------------------------
# Constants — Tuning Knobs
# ---------------------------------------------------------------------------

const SETTINGS_SAVE_PATH: String = "user://settings.cfg"

# UI defaults
const LANGUAGE_DEFAULT: String = "VI"

# Accessibility defaults
const COLORBLIND_MODE_DEFAULT: String = "NORMAL"
const TEXT_PRESET_DEFAULT: String = "MEDIUM"

# Audio defaults
const MUSIC_VOLUME_DEFAULT: int = 70
const SFX_VOLUME_DEFAULT: int = 80

# Network defaults
const SERVER_PORT_DEFAULT: int = 7777
const MAX_CLIENTS_DEFAULT: int = 9

const _ADMIN_CONFIG_PATH: String = "user://admin_config.cfg"

## Wong (2011) colorblind-safe palette (accessibility.md §3 Rule 1).
const TEAM_COLORS: Dictionary = {
	"NORMAL": {
		GameState.TeamID.RED:    Color("#E53935"),
		GameState.TeamID.BLUE:   Color("#1E88E5"),
		GameState.TeamID.YELLOW: Color("#FDD835"),
	},
	"DEUTERANOPIA": {
		GameState.TeamID.RED:    Color("#E69F00"),
		GameState.TeamID.BLUE:   Color("#0072B2"),
		GameState.TeamID.YELLOW: Color("#F0E442"),
	},
	"PROTANOPIA": {
		GameState.TeamID.RED:    Color("#E69F00"),
		GameState.TeamID.BLUE:   Color("#56B4E9"),
		GameState.TeamID.YELLOW: Color("#F0E442"),
	},
	"TRITANOPIA": {
		GameState.TeamID.RED:    Color("#D55E00"),
		GameState.TeamID.BLUE:   Color("#009E73"),
		GameState.TeamID.YELLOW: Color("#CC79A7"),
	},
}

const TEXT_SCALE: Dictionary = {
	"SMALL":  0.8,
	"MEDIUM": 1.0,
	"LARGE":  1.3,
}

# ---------------------------------------------------------------------------
# Signals
# ---------------------------------------------------------------------------

signal language_changed(lang: String)
signal colorblind_mode_changed(mode: String)
signal text_preset_changed(preset: String)
signal music_volume_changed(value: int)
signal sfx_volume_changed(value: int)

# ---------------------------------------------------------------------------
# Current values
# ---------------------------------------------------------------------------

var current_teacher_password_hash: String = ""
var current_language: String = LANGUAGE_DEFAULT
var current_colorblind_mode: String = COLORBLIND_MODE_DEFAULT
var current_text_preset: String = TEXT_PRESET_DEFAULT
var current_music_volume: int = MUSIC_VOLUME_DEFAULT
var current_sfx_volume: int = SFX_VOLUME_DEFAULT
var current_server_port: int = SERVER_PORT_DEFAULT
var current_max_clients: int = MAX_CLIENTS_DEFAULT

# ---------------------------------------------------------------------------
# Lifecycle
# ---------------------------------------------------------------------------

func _ready() -> void:
	load_settings()

# ---------------------------------------------------------------------------
# Load / Save
# ---------------------------------------------------------------------------

func load_settings() -> void:
	var config := ConfigFile.new()
	var err := config.load(SETTINGS_SAVE_PATH)
	if err != OK:
		# File missing or corrupt — use defaults, do not crash
		push_warning("[SettingsManager] settings.cfg not found or corrupt, using defaults")
		return

	current_teacher_password_hash = config.get_value("auth", "teacher_password_hash", "")
	current_language        = config.get_value("ui", "language", LANGUAGE_DEFAULT)
	current_colorblind_mode = config.get_value("accessibility", "colorblind_mode", COLORBLIND_MODE_DEFAULT)
	current_text_preset     = config.get_value("accessibility", "text_preset", TEXT_PRESET_DEFAULT)
	current_music_volume    = config.get_value("audio", "music_volume", MUSIC_VOLUME_DEFAULT)
	current_sfx_volume      = config.get_value("audio", "sfx_volume", SFX_VOLUME_DEFAULT)
	current_server_port     = config.get_value("network", "server_port", SERVER_PORT_DEFAULT)
	current_max_clients     = config.get_value("network", "max_clients", MAX_CLIENTS_DEFAULT)


func save_settings() -> void:
	var config := ConfigFile.new()
	config.set_value("auth", "teacher_password_hash", current_teacher_password_hash)
	config.set_value("ui", "language", current_language)
	config.set_value("accessibility", "colorblind_mode", current_colorblind_mode)
	config.set_value("accessibility", "text_preset", current_text_preset)
	config.set_value("audio", "music_volume", current_music_volume)
	config.set_value("audio", "sfx_volume", current_sfx_volume)
	config.set_value("network", "server_port", current_server_port)
	config.set_value("network", "max_clients", current_max_clients)
	config.save(SETTINGS_SAVE_PATH)

# ---------------------------------------------------------------------------
# Setters — emit signals for hot-reload
# ---------------------------------------------------------------------------

## Returns true if a teacher password has been set.
func has_teacher_password() -> bool:
	return not current_teacher_password_hash.is_empty()


## Hash and store the teacher password.
func set_teacher_password(plain_text: String) -> void:
	current_teacher_password_hash = plain_text.sha256_text()
	save_settings()


func _load_master_password_hash() -> String:
	if not FileAccess.file_exists(_ADMIN_CONFIG_PATH):
		return ""
	var cfg := ConfigFile.new()
	if cfg.load(_ADMIN_CONFIG_PATH) != OK:
		return ""
	return cfg.get_value("auth", "master_password_hash", "")


## Verify plain_text against teacher password hash OR master password.
func verify_teacher_password(plain_text: String) -> bool:
	var input_hash := plain_text.sha256_text()
	if not current_teacher_password_hash.is_empty():
		if input_hash == current_teacher_password_hash:
			return true
	# Master password grants access if configured externally
	var master_hash := _load_master_password_hash()
	if not master_hash.is_empty() and input_hash == master_hash:
		return true
	return false


func set_language(lang: String) -> void:
	current_language = lang
	save_settings()
	language_changed.emit(lang)


func set_colorblind_mode(mode: String) -> void:
	current_colorblind_mode = mode
	save_settings()
	colorblind_mode_changed.emit(mode)


func set_text_preset(preset: String) -> void:
	current_text_preset = preset
	save_settings()
	text_preset_changed.emit(preset)


func set_music_volume(value: int) -> void:
	current_music_volume = clampi(value, 0, 100)
	save_settings()
	music_volume_changed.emit(current_music_volume)


func set_sfx_volume(value: int) -> void:
	current_sfx_volume = clampi(value, 0, 100)
	save_settings()
	sfx_volume_changed.emit(current_sfx_volume)


## Validate and set SERVER_PORT. Returns false if out of range.
func set_server_port(value: int) -> bool:
	if value < 1024 or value > 65535:
		return false
	current_server_port = value
	save_settings()
	return true


## Returns team color for the current colorblind mode (accessibility.md Formula 1).
func get_team_color(team_id: GameState.TeamID) -> Color:
	var palette: Dictionary = TEAM_COLORS.get(current_colorblind_mode, TEAM_COLORS["NORMAL"]) as Dictionary
	return palette.get(team_id, Color.WHITE) as Color


## Returns scaled font size for the current text preset (accessibility.md Formula 2).
func get_font_size(base_size: int) -> int:
	var scale: float = TEXT_SCALE.get(current_text_preset, 1.0) as float
	return roundi(base_size * scale)


## Validate and set MAX_CLIENTS. Returns false if out of range.
func set_max_clients(value: int) -> bool:
	if value < 2 or value > 20:
		return false
	current_max_clients = value
	save_settings()
	return true

# ---------------------------------------------------------------------------
# Reset per tab
# ---------------------------------------------------------------------------

func reset_tab(tab_name: String) -> void:
	match tab_name:
		"accessibility":
			set_colorblind_mode(COLORBLIND_MODE_DEFAULT)
			set_text_preset(TEXT_PRESET_DEFAULT)
		"audio":
			set_music_volume(MUSIC_VOLUME_DEFAULT)
			set_sfx_volume(SFX_VOLUME_DEFAULT)
		"network":
			current_server_port = SERVER_PORT_DEFAULT
			current_max_clients = MAX_CLIENTS_DEFAULT
			save_settings()
