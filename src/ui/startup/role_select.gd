## RoleSelect — First screen. Language selection + role (Teacher/Student) + password gate.
## See: design/gdd/ui-hud-system.md Rule 6, design/gdd/settings-system.md
class_name RoleSelect
extends Control

# ---------------------------------------------------------------------------
# Localization texts
# ---------------------------------------------------------------------------

const _TEXTS := {
	"VI": {
		"subtitle":        "Game Chiến Thuật Giáo Dục",
		"role_label":      "Bạn là ai?",
		"teacher":         "Giáo Viên",
		"student":         "Học Sinh",
		"lang_vi":         "Tiếng Việt",
		"lang_en":         "English",
		"pass_enter":      "Nhập mật khẩu giáo viên:",
		"pass_create":     "Tạo mật khẩu mới (lần đầu):",
		"confirm_label":   "Nhập lại mật khẩu:",
		"back":            "Quay Lại",
		"confirm":         "Xác Nhận",
		"placeholder":     "Mật khẩu...",
		"placeholder_cfm": "Nhập lại...",
		"err_empty":       "Vui lòng nhập mật khẩu.",
		"err_short":       "Mật khẩu tối thiểu 4 ký tự.",
		"err_mismatch":    "Mật khẩu nhập lại không khớp.",
		"err_wrong":       "Mật khẩu không đúng. Thử lại.",
		"pass_change":     "Nhập mật khẩu hiện tại:",
		"pass_new":        "Tạo mật khẩu mới:",
	},
	"EN": {
		"subtitle":        "Educational Strategy Game",
		"role_label":      "Who are you?",
		"teacher":         "Teacher",
		"student":         "Student",
		"lang_vi":         "Tiếng Việt",
		"lang_en":         "English",
		"pass_enter":      "Enter teacher password:",
		"pass_create":     "Create new password (first time):",
		"confirm_label":   "Confirm password:",
		"back":            "Back",
		"confirm":         "Confirm",
		"placeholder":     "Password...",
		"placeholder_cfm": "Confirm...",
		"err_empty":       "Please enter a password.",
		"err_short":       "Password must be at least 4 characters.",
		"err_mismatch":    "Passwords do not match.",
		"err_wrong":       "Incorrect password. Try again.",
		"pass_change":     "Enter current password:",
		"pass_new":        "Create new password:",
	},
}

# ---------------------------------------------------------------------------
# Screen states
# ---------------------------------------------------------------------------

enum ScreenState {
	ROLE_SELECT,      # Default: showing Teacher / Student buttons
	PASSWORD_ENTER,   # Teacher has existing password → enter it
	PASSWORD_CREATE,  # First time → create new password (with confirmation)
	PASSWORD_CHANGE,  # Teacher already logged in → change existing password (2-step)
}

var _screen_state: ScreenState = ScreenState.ROLE_SELECT
## Step tracker for PASSWORD_CHANGE (1 = verify old, 2 = set new).
var _change_step: int = 1

# ---------------------------------------------------------------------------
# Node references
# ---------------------------------------------------------------------------

@onready var _lang_vi_button: Button      = $VBox/LanguageSection/LangVIButton
@onready var _lang_en_button: Button      = $VBox/LanguageSection/LangENButton
@onready var _subtitle_label: Label       = $VBox/SubtitleLabel
@onready var _role_label: Label           = $VBox/RoleSection/RoleLabel
@onready var _teacher_button: Button      = $VBox/RoleSection/TeacherButton
@onready var _student_button: Button      = $VBox/RoleSection/StudentButton
@onready var _role_section: VBoxContainer = $VBox/RoleSection
@onready var _password_section: VBoxContainer = $VBox/PasswordSection
@onready var _password_title: Label       = $VBox/PasswordSection/PasswordTitleLabel
@onready var _password_input: LineEdit    = $VBox/PasswordSection/PasswordInput
@onready var _confirm_label: Label        = $VBox/PasswordSection/ConfirmPasswordLabel
@onready var _confirm_input: LineEdit     = $VBox/PasswordSection/ConfirmPasswordInput
@onready var _back_button: Button         = $VBox/PasswordSection/ActionRow/BackButton
@onready var _confirm_button: Button      = $VBox/PasswordSection/ActionRow/ConfirmButton
@onready var _error_label: Label          = $VBox/PasswordSection/ErrorLabel

# ---------------------------------------------------------------------------
# Lifecycle
# ---------------------------------------------------------------------------

func _ready() -> void:
	assert(_lang_vi_button   != null, "Missing node: VBox/LanguageSection/LangVIButton")
	assert(_lang_en_button   != null, "Missing node: VBox/LanguageSection/LangENButton")
	assert(_subtitle_label   != null, "Missing node: VBox/SubtitleLabel")
	assert(_role_label       != null, "Missing node: VBox/RoleSection/RoleLabel")
	assert(_teacher_button   != null, "Missing node: VBox/RoleSection/TeacherButton")
	assert(_student_button   != null, "Missing node: VBox/RoleSection/StudentButton")
	assert(_role_section     != null, "Missing node: VBox/RoleSection")
	assert(_password_section != null, "Missing node: VBox/PasswordSection")
	assert(_password_title   != null, "Missing node: VBox/PasswordSection/PasswordTitleLabel")
	assert(_password_input   != null, "Missing node: VBox/PasswordSection/PasswordInput")
	assert(_confirm_label    != null, "Missing node: VBox/PasswordSection/ConfirmPasswordLabel")
	assert(_confirm_input    != null, "Missing node: VBox/PasswordSection/ConfirmPasswordInput")
	assert(_back_button      != null, "Missing node: VBox/PasswordSection/ActionRow/BackButton")
	assert(_confirm_button   != null, "Missing node: VBox/PasswordSection/ActionRow/ConfirmButton")
	assert(_error_label      != null, "Missing node: VBox/PasswordSection/ErrorLabel")
	_update_language_buttons()
	_update_ui_text()
	if GameState.change_password_requested:
		GameState.change_password_requested = false
		_set_screen_state(ScreenState.PASSWORD_CHANGE)
	else:
		_set_screen_state(ScreenState.ROLE_SELECT)
	_wire_ui_click_sfx()


func _wire_ui_click_sfx() -> void:
	for btn: Button in find_children("*", "Button", true, false):
		btn.pressed.connect(func() -> void: AudioManager.play_sfx("ui_click"))

# ---------------------------------------------------------------------------
# Language handlers
# ---------------------------------------------------------------------------

func _on_lang_vi_pressed() -> void:
	SettingsManager.set_language("VI")
	_update_language_buttons()
	_update_ui_text()


func _on_lang_en_pressed() -> void:
	SettingsManager.set_language("EN")
	_update_language_buttons()
	_update_ui_text()


func _update_language_buttons() -> void:
	var is_vi := SettingsManager.current_language == "VI"
	_lang_vi_button.disabled = is_vi
	_lang_en_button.disabled = not is_vi


## Apply localized text to all UI elements.
func _update_ui_text() -> void:
	var lang := SettingsManager.current_language
	var t: Dictionary = _TEXTS.get(lang, _TEXTS["VI"]) as Dictionary
	_subtitle_label.text          = t["subtitle"]
	_role_label.text              = t["role_label"]
	_teacher_button.text          = t["teacher"]
	_student_button.text          = t["student"]
	_lang_vi_button.text          = t["lang_vi"]
	_lang_en_button.text          = t["lang_en"]
	_back_button.text             = t["back"]
	_confirm_button.text          = t["confirm"]
	_password_input.placeholder_text  = t["placeholder"]
	_confirm_input.placeholder_text   = t["placeholder_cfm"]
	_confirm_label.text           = t["confirm_label"]
	# Update dynamic password title based on current screen state
	_refresh_password_title(t)

# ---------------------------------------------------------------------------
# Role handlers
# ---------------------------------------------------------------------------

func _on_teacher_pressed() -> void:
	if SettingsManager.has_teacher_password():
		_set_screen_state(ScreenState.PASSWORD_ENTER)
	else:
		_set_screen_state(ScreenState.PASSWORD_CREATE)


func _on_student_pressed() -> void:
	GameState.host_mode = false
	_navigate_to_startup()

# ---------------------------------------------------------------------------
# Password handlers
# ---------------------------------------------------------------------------

func _on_back_pressed() -> void:
	_password_input.text = ""
	_confirm_input.text = ""
	if _screen_state == ScreenState.PASSWORD_CHANGE:
		_navigate_to_startup()
	else:
		_set_screen_state(ScreenState.ROLE_SELECT)


func _on_confirm_pressed() -> void:
	_process_password_confirm()


## Allow pressing Enter in either password field to confirm.
func _on_password_submitted(_text: String) -> void:
	_process_password_confirm()


func _process_password_confirm() -> void:
	_error_label.text = ""
	var lang := SettingsManager.current_language
	var t: Dictionary = _TEXTS.get(lang, _TEXTS["VI"]) as Dictionary
	var plain := _password_input.text

	if plain.is_empty():
		_error_label.text = t["err_empty"]
		return

	match _screen_state:
		ScreenState.PASSWORD_ENTER:
			if SettingsManager.verify_teacher_password(plain):
				GameState.host_mode = true
				_navigate_to_startup()
			else:
				_error_label.text = t["err_wrong"]
				_password_input.text = ""
				_password_input.grab_focus()

		ScreenState.PASSWORD_CREATE:
			var confirm := _confirm_input.text
			if plain.length() < 4:
				_error_label.text = t["err_short"]
				return
			if plain != confirm:
				_error_label.text = t["err_mismatch"]
				_confirm_input.text = ""
				_confirm_input.grab_focus()
				return
			SettingsManager.set_teacher_password(plain)
			GameState.host_mode = true
			_navigate_to_startup()

		ScreenState.PASSWORD_CHANGE:
			if _change_step == 1:
				# Step 1: verify current password
				if SettingsManager.verify_teacher_password(plain):
					_change_step = 2
					_password_input.text = ""
					_confirm_input.text = ""
					_confirm_label.visible = true
					_confirm_input.visible = true
					_password_title.text = t["pass_new"]
					_error_label.text = ""
					_password_input.grab_focus()
				else:
					_error_label.text = t["err_wrong"]
					_password_input.text = ""
					_password_input.grab_focus()
			else:
				# Step 2: save new password
				var confirm := _confirm_input.text
				if plain.length() < 4:
					_error_label.text = t["err_short"]
					return
				if plain != confirm:
					_error_label.text = t["err_mismatch"]
					_confirm_input.text = ""
					_confirm_input.grab_focus()
					return
				SettingsManager.set_teacher_password(plain)
				_navigate_to_startup()

# ---------------------------------------------------------------------------
# Screen state machine
# ---------------------------------------------------------------------------

func _set_screen_state(state: ScreenState) -> void:
	_screen_state = state
	_error_label.text = ""
	match state:
		ScreenState.ROLE_SELECT:
			_role_section.visible = true
			_password_section.visible = false

		ScreenState.PASSWORD_ENTER:
			_role_section.visible = false
			_password_section.visible = true
			_confirm_label.visible = false
			_confirm_input.visible = false
			_password_input.text = ""
			_password_input.grab_focus()
			_refresh_password_title(_TEXTS.get(SettingsManager.current_language, _TEXTS["VI"]) as Dictionary)

		ScreenState.PASSWORD_CREATE:
			_role_section.visible = false
			_password_section.visible = true
			_confirm_label.visible = true
			_confirm_input.visible = true
			_password_input.text = ""
			_confirm_input.text = ""
			_password_input.grab_focus()
			_refresh_password_title(_TEXTS.get(SettingsManager.current_language, _TEXTS["VI"]) as Dictionary)

		ScreenState.PASSWORD_CHANGE:
			_change_step = 1
			_role_section.visible = false
			_password_section.visible = true
			_confirm_label.visible = false
			_confirm_input.visible = false
			_password_input.text = ""
			_confirm_input.text = ""
			_password_input.grab_focus()
			_refresh_password_title(_TEXTS.get(SettingsManager.current_language, _TEXTS["VI"]) as Dictionary)

## Update password section title based on current state and language.
func _refresh_password_title(t: Dictionary) -> void:
	match _screen_state:
		ScreenState.PASSWORD_ENTER:
			_password_title.text = t["pass_enter"]
		ScreenState.PASSWORD_CREATE:
			_password_title.text = t["pass_create"]
		ScreenState.PASSWORD_CHANGE:
			_password_title.text = t["pass_change"]
		_:
			_password_title.text = ""

# ---------------------------------------------------------------------------
# Navigation
# ---------------------------------------------------------------------------

func _navigate_to_startup() -> void:
	get_tree().change_scene_to_file("res://src/ui/startup/Startup.tscn")
