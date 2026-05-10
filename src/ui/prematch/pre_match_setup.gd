## Pre-match Setup — Host chọn khối thi và mở Lobby.
## Quản lý câu hỏi đã chuyển sang QuizManager (src/ui/quiz/).
## See: design/gdd/prematch-setup.md
class_name PreMatchSetup
extends Control

# ---------------------------------------------------------------------------
# Constants
# ---------------------------------------------------------------------------

const MIN_QUESTIONS_TO_START: int = 10
const USER_PATH_TEMPLATE: String = "user://questions/subject_%s.json"
const RES_PATH_TEMPLATE:  String = "res://assets/questions/subject_%s.json"

const KHOI_DATA: Dictionary = {
	"A00": ["Toan", "Ly", "Hoa"],
	"A01": ["Toan", "Ly", "Anh"],
	"B00": ["Toan", "Hoa", "Sinh"],
	"C00": ["Van", "Su", "Dia"],
	"D01": ["Toan", "Van", "Anh"],
	"D02": ["Toan", "Van", "Nga"],
	"D03": ["Toan", "Van", "Phap"],
	"D04": ["Toan", "Van", "Trung"],
}

const SUBJECT_DISPLAY: Dictionary = {
	"VI": {
		"Toan": "Toán", "Ly": "Lý", "Hoa": "Hóa", "Sinh": "Sinh",
		"Van": "Văn", "Su": "Sử", "Dia": "Địa", "Anh": "Anh",
		"Nga": "Nga", "Phap": "Pháp", "Trung": "Trung",
	},
	"EN": {
		"Toan": "Math", "Ly": "Physics", "Hoa": "Chemistry", "Sinh": "Biology",
		"Van": "Literature", "Su": "History", "Dia": "Geography", "Anh": "English",
		"Nga": "Russian", "Phap": "French", "Trung": "Chinese",
	},
}

const _TEXTS: Dictionary = {
	"VI": {
		"title":            "Cài Đặt Trận Đấu",
		"hint":             "Chọn tổ hợp khối thi cho trận đấu này.",
		"back":             "Quay lại",
		"open_lobby":       "Mở Lobby",
		"status_no_khoi":   "Chưa chọn tổ hợp",
		"status_few":       "%s — %d câu — Cần thêm %d câu",
		"status_ready":     "%s — %d câu — Sẵn sàng",
		"questions_suffix": "câu",
	},
	"EN": {
		"title":            "Match Setup",
		"hint":             "Select the exam block for this match.",
		"back":             "Back",
		"open_lobby":       "Open Lobby",
		"status_no_khoi":   "No block selected",
		"status_few":       "%s — %d questions — Need %d more",
		"status_ready":     "%s — %d questions — Ready",
		"questions_suffix": "questions",
	},
}

# ---------------------------------------------------------------------------
# State
# ---------------------------------------------------------------------------

var _selected_khoi: String = ""

# ---------------------------------------------------------------------------
# Node references
# ---------------------------------------------------------------------------

@onready var _title_label:       Label         = $Main/TitleLabel
@onready var _hint_label:        Label         = $Main/HintLabel
@onready var _khoi_grid:         GridContainer = $Main/KhoiGrid
@onready var _status_label:      Label         = $Main/BottomBar/StatusLabel
@onready var _open_lobby_button: Button        = $Main/BottomBar/OpenLobbyButton
@onready var _back_button:       Button        = $Main/BottomBar/BackButton

# ---------------------------------------------------------------------------
# Lifecycle
# ---------------------------------------------------------------------------

func _ready() -> void:
	assert(_title_label       != null, "Missing: Main/TitleLabel")
	assert(_hint_label        != null, "Missing: Main/HintLabel")
	assert(_khoi_grid         != null, "Missing: Main/KhoiGrid")
	assert(_status_label      != null, "Missing: Main/BottomBar/StatusLabel")
	assert(_open_lobby_button != null, "Missing: Main/BottomBar/OpenLobbyButton")
	assert(_back_button       != null, "Missing: Main/BottomBar/BackButton")

	_update_ui_text()
	_build_khoi_grid()

	_back_button.pressed.connect(_on_back_pressed)
	_open_lobby_button.pressed.connect(_on_open_lobby_pressed)

	_update_lobby_button()

# ---------------------------------------------------------------------------
# Build khối grid
# ---------------------------------------------------------------------------

func _build_khoi_grid() -> void:
	for child in _khoi_grid.get_children():
		child.queue_free()
	var lang := SettingsManager.current_language
	var t := _t_dict()
	for khoi_id: String in KHOI_DATA:
		var subjects: Array = KHOI_DATA[khoi_id]
		var subj_text := " · ".join(PackedStringArray(subjects.map(func(s: String) -> String: return _subj(s, lang))))
		var q_count := _count_on_disk(khoi_id)
		var btn := Button.new()
		btn.text = "%s\n%s\n%d %s" % [khoi_id, subj_text, q_count, t["questions_suffix"]]
		btn.custom_minimum_size = Vector2(170, 88)
		btn.toggle_mode = true
		btn.name = "Khoi" + khoi_id
		btn.toggled.connect(_on_khoi_toggled.bind(khoi_id, btn))
		_khoi_grid.add_child(btn)

# ---------------------------------------------------------------------------
# Khối selection
# ---------------------------------------------------------------------------

func _on_khoi_toggled(is_pressed: bool, khoi_id: String, pressed_btn: Button) -> void:
	if not is_pressed:
		_selected_khoi = ""
		_update_lobby_button()
		return

	for child in _khoi_grid.get_children():
		if child is Button and child != pressed_btn:
			child.button_pressed = false

	_selected_khoi = khoi_id
	_update_lobby_button()

# ---------------------------------------------------------------------------
# File I/O (read-only — ghi được thực hiện ở QuizManager)
# ---------------------------------------------------------------------------

## Đếm tổng câu hỏi của tổ hợp = tổng câu hỏi của tất cả môn thành phần.
func _count_on_disk(khoi_id: String) -> int:
	var total := 0
	for subj: String in (KHOI_DATA.get(khoi_id, []) as Array):
		for path: String in [USER_PATH_TEMPLATE % subj, RES_PATH_TEMPLATE % subj]:
			if FileAccess.file_exists(path):
				var f := FileAccess.open(path, FileAccess.READ)
				if f:
					var parsed: Variant = JSON.parse_string(f.get_as_text())
					f.close()
					if parsed is Dictionary:
						total += ((parsed as Dictionary).get("questions", []) as Array).size()
				break  # Dùng file đầu tiên tìm thấy cho môn này
	return total

# ---------------------------------------------------------------------------
# Navigation
# ---------------------------------------------------------------------------

func _on_back_pressed() -> void:
	get_tree().change_scene_to_file("res://src/ui/startup/Startup.tscn")


func _on_open_lobby_pressed() -> void:
	NetworkManager.broadcast_match_config(_selected_khoi)
	get_tree().change_scene_to_file("res://src/ui/lobby/Lobby.tscn")

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

func _update_lobby_button() -> void:
	var t := _t_dict()
	if _selected_khoi.is_empty():
		_open_lobby_button.disabled = true
		_status_label.text = t["status_no_khoi"]
		return
	var count := _count_on_disk(_selected_khoi)
	if count < MIN_QUESTIONS_TO_START:
		_open_lobby_button.disabled = true
		_status_label.text = t["status_few"] % [_selected_khoi, count, MIN_QUESTIONS_TO_START - count]
	else:
		_open_lobby_button.disabled = false
		_status_label.text = t["status_ready"] % [_selected_khoi, count]


func _update_ui_text() -> void:
	var t := _t_dict()
	_title_label.text       = t["title"]
	_hint_label.text        = t["hint"]
	_back_button.text       = t["back"]
	_open_lobby_button.text = t["open_lobby"]


func _subj(subject_key: String, lang: String) -> String:
	return (SUBJECT_DISPLAY.get(lang, SUBJECT_DISPLAY["VI"]) as Dictionary).get(subject_key, subject_key) as String


func _t_dict() -> Dictionary:
	var lang := SettingsManager.current_language
	return _TEXTS.get(lang, _TEXTS["VI"]) as Dictionary
