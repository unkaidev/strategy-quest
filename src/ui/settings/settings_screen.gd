## SettingsScreen — 3-tab Settings panel (Accessibility / Audio / Network).
## All UI built programmatically — no .tscn editing required.
## Set `SettingsScreen.return_path` before navigating here so Close returns correctly.
## See: design/gdd/settings-system.md, design/gdd/accessibility.md
class_name SettingsScreen
extends Control

# ---------------------------------------------------------------------------
# Static — return destination (set before change_scene_to_file)
# ---------------------------------------------------------------------------

## Set this before navigating to Settings so Close returns to the right screen.
static var return_path: String = "res://src/ui/startup/Startup.tscn"

# ---------------------------------------------------------------------------
# Text
# ---------------------------------------------------------------------------

const _TEXTS: Dictionary = {
	"VI": {
		"title":       "Cài Đặt",
		"tab_access":  "Hiển Thị",
		"tab_audio":   "Âm Thanh",
		"tab_network": "Mạng",
		"cb_label":    "Chế độ màu:",
		"cb_normal":   "Bình Thường",
		"cb_deut":     "Deuteranopia",
		"cb_prot":     "Protanopia",
		"cb_trit":     "Tritanopia",
		"text_label":  "Cỡ chữ:",
		"text_small":  "Nhỏ (80%)",
		"text_medium": "Vừa (100%)",
		"text_large":  "Lớn (130%)",
		"music_label": "Nhạc nền: %d%%",
		"sfx_label":   "Hiệu ứng: %d%%",
		"port_label":  "Port server:",
		"clients_label": "Số client tối đa:",
		"reset":       "Mặc Định",
		"close":       "← Màn Hình Chính",
	},
	"EN": {
		"title":       "Settings",
		"tab_access":  "Display",
		"tab_audio":   "Audio",
		"tab_network": "Network",
		"cb_label":    "Color mode:",
		"cb_normal":   "Normal",
		"cb_deut":     "Deuteranopia",
		"cb_prot":     "Protanopia",
		"cb_trit":     "Tritanopia",
		"text_label":  "Text size:",
		"text_small":  "Small (80%)",
		"text_medium": "Medium (100%)",
		"text_large":  "Large (130%)",
		"music_label": "Music: %d%%",
		"sfx_label":   "SFX: %d%%",
		"port_label":  "Server port:",
		"clients_label": "Max clients:",
		"reset":       "Reset to Default",
		"close":       "← Main Screen",
	},
}

const _CB_MODES: Array  = ["NORMAL", "DEUTERANOPIA", "PROTANOPIA", "TRITANOPIA"]
const _CB_KEYS: Array   = ["cb_normal", "cb_deut", "cb_prot", "cb_trit"]
const _TEXT_PRESETS: Array = ["SMALL", "MEDIUM", "LARGE"]
const _TEXT_KEYS: Array    = ["text_small", "text_medium", "text_large"]

# ---------------------------------------------------------------------------
# Node refs (built in _ready)
# ---------------------------------------------------------------------------

var _tab_container: TabContainer
var _cb_buttons: Dictionary  = {}  # mode_key → Button
var _text_buttons: Dictionary = {} # preset_key → Button
var _music_slider: HSlider
var _sfx_slider:   HSlider
var _music_label:  Label
var _sfx_label:    Label
var _port_input:    SpinBox
var _clients_input: SpinBox

# ---------------------------------------------------------------------------
# Lifecycle
# ---------------------------------------------------------------------------

func _ready() -> void:
	_build_ui()
	_refresh_all()
	SettingsManager.colorblind_mode_changed.connect(_on_colorblind_mode_changed)
	SettingsManager.text_preset_changed.connect(_on_text_preset_changed)
	SettingsManager.music_volume_changed.connect(_on_music_volume_changed)
	SettingsManager.sfx_volume_changed.connect(_on_sfx_volume_changed)


func _exit_tree() -> void:
	if SettingsManager.colorblind_mode_changed.is_connected(_on_colorblind_mode_changed):
		SettingsManager.colorblind_mode_changed.disconnect(_on_colorblind_mode_changed)
	if SettingsManager.text_preset_changed.is_connected(_on_text_preset_changed):
		SettingsManager.text_preset_changed.disconnect(_on_text_preset_changed)
	if SettingsManager.music_volume_changed.is_connected(_on_music_volume_changed):
		SettingsManager.music_volume_changed.disconnect(_on_music_volume_changed)
	if SettingsManager.sfx_volume_changed.is_connected(_on_sfx_volume_changed):
		SettingsManager.sfx_volume_changed.disconnect(_on_sfx_volume_changed)

# ---------------------------------------------------------------------------
# Build UI
# ---------------------------------------------------------------------------

func _build_ui() -> void:
	var t := _t()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Dark overlay
	var bg := ColorRect.new()
	bg.color = Color(0.08, 0.08, 0.08, 0.96)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	# Centered panel — CenterContainer ensures correct centering at any resolution
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(660, 500)
	center.add_child(panel)

	var outer_vbox := VBoxContainer.new()
	outer_vbox.add_theme_constant_override("separation", 12)
	outer_vbox.add_theme_constant_override("margin_left",   16)
	outer_vbox.add_theme_constant_override("margin_right",  16)
	outer_vbox.add_theme_constant_override("margin_top",    16)
	outer_vbox.add_theme_constant_override("margin_bottom", 16)
	panel.add_child(outer_vbox)

	var title := Label.new()
	title.text = t["title"] as String
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	outer_vbox.add_child(title)

	_tab_container = TabContainer.new()
	_tab_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer_vbox.add_child(_tab_container)

	_build_accessibility_tab()
	_build_audio_tab()
	_build_network_tab()

	var close_btn := Button.new()
	close_btn.text = t["close"] as String
	close_btn.pressed.connect(_on_close_pressed)
	outer_vbox.add_child(close_btn)


func _build_accessibility_tab() -> void:
	var t  := _t()
	var tab := VBoxContainer.new()
	tab.name = t["tab_access"] as String
	tab.add_theme_constant_override("separation", 14)
	_tab_container.add_child(tab)

	# Colorblind mode
	var cb_label := Label.new()
	cb_label.text = t["cb_label"] as String
	tab.add_child(cb_label)

	var cb_hbox := HBoxContainer.new()
	cb_hbox.add_theme_constant_override("separation", 8)
	tab.add_child(cb_hbox)

	var cb_group := ButtonGroup.new()
	for i: int in _CB_MODES.size():
		var mode: String = _CB_MODES[i] as String
		var btn := Button.new()
		btn.text      = t.get(_CB_KEYS[i], mode) as String
		btn.toggle_mode  = true
		btn.button_group = cb_group
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(_on_colorblind_button_pressed.bind(mode))
		cb_hbox.add_child(btn)
		_cb_buttons[mode] = btn

	tab.add_child(HSeparator.new())

	# Text size
	var text_label := Label.new()
	text_label.text = t["text_label"] as String
	tab.add_child(text_label)

	var text_hbox := HBoxContainer.new()
	text_hbox.add_theme_constant_override("separation", 8)
	tab.add_child(text_hbox)

	var text_group := ButtonGroup.new()
	for i: int in _TEXT_PRESETS.size():
		var preset: String = _TEXT_PRESETS[i] as String
		var btn := Button.new()
		btn.text         = t.get(_TEXT_KEYS[i], preset) as String
		btn.toggle_mode  = true
		btn.button_group = text_group
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(_on_text_button_pressed.bind(preset))
		text_hbox.add_child(btn)
		_text_buttons[preset] = btn

	tab.add_child(HSeparator.new())

	var reset_btn := Button.new()
	reset_btn.text = t["reset"] as String
	reset_btn.pressed.connect(func() -> void: SettingsManager.reset_tab("accessibility"))
	tab.add_child(reset_btn)


func _build_audio_tab() -> void:
	var t  := _t()
	var tab := VBoxContainer.new()
	tab.name = t["tab_audio"] as String
	tab.add_theme_constant_override("separation", 12)
	_tab_container.add_child(tab)

	_music_label = Label.new()
	tab.add_child(_music_label)
	_music_slider = HSlider.new()
	_music_slider.min_value = 0
	_music_slider.max_value = 100
	_music_slider.step      = 1
	_music_slider.value     = SettingsManager.current_music_volume
	_music_slider.value_changed.connect(_on_music_slider_changed)
	tab.add_child(_music_slider)

	tab.add_child(HSeparator.new())

	_sfx_label = Label.new()
	tab.add_child(_sfx_label)
	_sfx_slider = HSlider.new()
	_sfx_slider.min_value = 0
	_sfx_slider.max_value = 100
	_sfx_slider.step      = 1
	_sfx_slider.value     = SettingsManager.current_sfx_volume
	_sfx_slider.value_changed.connect(_on_sfx_slider_changed)
	tab.add_child(_sfx_slider)

	tab.add_child(HSeparator.new())

	var reset_btn := Button.new()
	reset_btn.text = t["reset"] as String
	reset_btn.pressed.connect(func() -> void: SettingsManager.reset_tab("audio"))
	tab.add_child(reset_btn)


func _build_network_tab() -> void:
	var t  := _t()
	var tab := VBoxContainer.new()
	tab.name = t["tab_network"] as String
	tab.add_theme_constant_override("separation", 12)
	_tab_container.add_child(tab)

	var port_row := HBoxContainer.new()
	var port_label := Label.new()
	port_label.text = t["port_label"] as String
	port_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_port_input = SpinBox.new()
	_port_input.min_value = 1024
	_port_input.max_value = 65535
	_port_input.value     = SettingsManager.current_server_port
	_port_input.value_changed.connect(_on_port_changed)
	port_row.add_child(port_label)
	port_row.add_child(_port_input)
	tab.add_child(port_row)

	var clients_row := HBoxContainer.new()
	var clients_label := Label.new()
	clients_label.text = t["clients_label"] as String
	clients_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_clients_input = SpinBox.new()
	_clients_input.min_value = 2
	_clients_input.max_value = 20
	_clients_input.value     = SettingsManager.current_max_clients
	_clients_input.value_changed.connect(_on_clients_changed)
	clients_row.add_child(clients_label)
	clients_row.add_child(_clients_input)
	tab.add_child(clients_row)

	tab.add_child(HSeparator.new())

	var reset_btn := Button.new()
	reset_btn.text = t["reset"] as String
	reset_btn.pressed.connect(func() -> void: SettingsManager.reset_tab("network"))
	tab.add_child(reset_btn)

# ---------------------------------------------------------------------------
# Refresh helpers
# ---------------------------------------------------------------------------

func _refresh_all() -> void:
	_refresh_colorblind_buttons()
	_refresh_text_buttons()
	_refresh_audio_labels()


func _refresh_colorblind_buttons() -> void:
	var current := SettingsManager.current_colorblind_mode
	for mode: String in _cb_buttons:
		(_cb_buttons[mode] as Button).button_pressed = (mode == current)


func _refresh_text_buttons() -> void:
	var current := SettingsManager.current_text_preset
	for preset: String in _text_buttons:
		(_text_buttons[preset] as Button).button_pressed = (preset == current)


func _refresh_audio_labels() -> void:
	var t := _t()
	_music_label.text = t["music_label"] % SettingsManager.current_music_volume
	_sfx_label.text   = t["sfx_label"]   % SettingsManager.current_sfx_volume

# ---------------------------------------------------------------------------
# Button / slider handlers
# ---------------------------------------------------------------------------

func _on_colorblind_button_pressed(mode: String) -> void:
	SettingsManager.set_colorblind_mode(mode)


func _on_text_button_pressed(preset: String) -> void:
	SettingsManager.set_text_preset(preset)


func _on_music_slider_changed(value: float) -> void:
	SettingsManager.set_music_volume(int(value))


func _on_sfx_slider_changed(value: float) -> void:
	SettingsManager.set_sfx_volume(int(value))


func _on_port_changed(value: float) -> void:
	SettingsManager.set_server_port(int(value))


func _on_clients_changed(value: float) -> void:
	SettingsManager.set_max_clients(int(value))


func _on_close_pressed() -> void:
	get_tree().change_scene_to_file(return_path)

# ---------------------------------------------------------------------------
# Settings signal callbacks — refresh highlight state
# ---------------------------------------------------------------------------

func _on_colorblind_mode_changed(_mode: String) -> void:
	_refresh_colorblind_buttons()


func _on_text_preset_changed(_preset: String) -> void:
	_refresh_text_buttons()


func _on_music_volume_changed(value: int) -> void:
	_music_slider.set_value_no_signal(value)
	_refresh_audio_labels()


func _on_sfx_volume_changed(value: int) -> void:
	_sfx_slider.set_value_no_signal(value)
	_refresh_audio_labels()

# ---------------------------------------------------------------------------
# Helper
# ---------------------------------------------------------------------------

func _t() -> Dictionary:
	return _TEXTS.get(SettingsManager.current_language, _TEXTS["VI"]) as Dictionary
