## QuizManager — Màn hình soạn câu hỏi theo từng môn học.
## Mỗi môn lưu riêng: subject_Toan.json, subject_Ly.json, v.v.
## Tổ hợp khối sẽ gộp câu hỏi từ các môn thành phần khi thi.
## Truy cập từ Startup, không cần kết nối mạng.
## See: design/gdd/prematch-setup.md
class_name QuizManager
extends Control

# ---------------------------------------------------------------------------
# Constants
# ---------------------------------------------------------------------------

const QUESTION_PREVIEW_LENGTH: int = 80
const USER_PATH_TEMPLATE: String = "user://questions/subject_%s.json"
const RES_PATH_TEMPLATE:  String = "res://assets/questions/subject_%s.json"

## Tất cả các môn có thể soạn câu hỏi (union của mọi tổ hợp).
const ALL_SUBJECTS: Array[String] = [
	"Toan", "Ly", "Hoa", "Sinh", "Van", "Su", "Dia", "Anh", "Nga", "Phap", "Trung",
]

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

const DIFFICULTY_DISPLAY: Dictionary = {
	"VI": {"De": "Dễ", "TrungBinh": "Trung bình", "Kho": "Khó"},
	"EN": {"De": "Easy", "TrungBinh": "Medium", "Kho": "Hard"},
}

const _TEXTS: Dictionary = {
	"VI": {
		"title":            "Soạn Câu Hỏi",
		"add_question":     "+ Thêm câu hỏi",
		"back":             "Quay lại",
		"status_no_subj":   "Chọn môn học để xem câu hỏi",
		"status_count":     "%s — %d câu",
		"filter_all_diff":  "Tất cả độ khó",
		"search_hint":      "Tìm kiếm...",
		"delete_confirm":   "Xóa câu hỏi này?\nHành động không thể hoàn tác.",
		"delete_ok":        "Xóa",
		"delete_cancel":    "Hủy",
		"toast_disk_error": "⚠ Không thể lưu vào ổ đĩa. Kiểm tra dung lượng.",
		"unsaved_badge":    "⚠",
		"edit_btn":         "Sửa",
		"del_btn":          "Xóa",
		"questions_suffix": "câu",
	},
	"EN": {
		"title":            "Quiz Manager",
		"add_question":     "+ Add Question",
		"back":             "Back",
		"status_no_subj":   "Select a subject to view questions",
		"status_count":     "%s — %d questions",
		"filter_all_diff":  "All difficulty",
		"search_hint":      "Search...",
		"delete_confirm":   "Delete this question?\nThis action cannot be undone.",
		"delete_ok":        "Delete",
		"delete_cancel":    "Cancel",
		"toast_disk_error": "⚠ Cannot save to disk. Check storage.",
		"unsaved_badge":    "⚠",
		"edit_btn":         "Edit",
		"del_btn":          "Del",
		"questions_suffix": "questions",
	},
}

# ---------------------------------------------------------------------------
# State
# ---------------------------------------------------------------------------

var _selected_subject:  String              = ""
var _questions:         Array[Dictionary]   = []
var _filter_difficulty: String              = ""
var _filter_search:     String              = ""

# ---------------------------------------------------------------------------
# Node references
# ---------------------------------------------------------------------------

@onready var _title_label:       Label         = $Main/TitleLabel
@onready var _subject_grid:      GridContainer = $Main/KhoiGrid
@onready var _placeholder_label: Label         = $Main/PlaceholderLabel
@onready var _content_box:       VBoxContainer = $Main/ContentBox
@onready var _subject_filter:    OptionButton  = $Main/ContentBox/FilterRow/SubjectFilter
@onready var _diff_filter:       OptionButton  = $Main/ContentBox/FilterRow/DifficultyFilter
@onready var _search_input:      LineEdit      = $Main/ContentBox/FilterRow/SearchInput
@onready var _add_button:        Button        = $Main/ContentBox/AddButton
@onready var _question_list:     VBoxContainer = $Main/ContentBox/QuestionScroll/QuestionList
@onready var _status_label:      Label         = $Main/BottomBar/StatusLabel
@onready var _back_button:       Button        = $Main/BottomBar/BackButton
@onready var _question_editor: QuestionEditorPanel = $QuestionEditor

# ---------------------------------------------------------------------------
# Lifecycle
# ---------------------------------------------------------------------------

func _ready() -> void:
	assert(_title_label       != null, "Missing: Main/TitleLabel")
	assert(_subject_grid      != null, "Missing: Main/KhoiGrid")
	assert(_placeholder_label != null, "Missing: Main/PlaceholderLabel")
	assert(_content_box       != null, "Missing: Main/ContentBox")
	assert(_subject_filter    != null, "Missing: Main/ContentBox/FilterRow/SubjectFilter")
	assert(_diff_filter       != null, "Missing: Main/ContentBox/FilterRow/DifficultyFilter")
	assert(_search_input      != null, "Missing: Main/ContentBox/FilterRow/SearchInput")
	assert(_add_button        != null, "Missing: Main/ContentBox/AddButton")
	assert(_question_list     != null, "Missing: Main/ContentBox/QuestionScroll/QuestionList")
	assert(_status_label      != null, "Missing: Main/BottomBar/StatusLabel")
	assert(_back_button       != null, "Missing: Main/BottomBar/BackButton")
	assert(_question_editor   != null, "Missing: QuestionEditor")

	_ensure_user_dir()
	_update_ui_text()
	_build_subject_grid()
	_setup_difficulty_filter()

	# SubjectFilter không dùng nữa (soạn theo môn riêng, không cần lọc thêm)
	_subject_filter.visible = false

	_placeholder_label.visible = true
	_content_box.visible = false

	_question_editor.question_saved.connect(_on_question_saved)
	_back_button.pressed.connect(_on_back_pressed)
	_add_button.pressed.connect(_on_add_pressed)
	_diff_filter.item_selected.connect(_on_diff_filter_changed)
	_search_input.text_changed.connect(_on_search_changed)

	_update_status()


func _exit_tree() -> void:
	if _question_editor and _question_editor.question_saved.is_connected(_on_question_saved):
		_question_editor.question_saved.disconnect(_on_question_saved)
	if _back_button and _back_button.pressed.is_connected(_on_back_pressed):
		_back_button.pressed.disconnect(_on_back_pressed)
	if _add_button and _add_button.pressed.is_connected(_on_add_pressed):
		_add_button.pressed.disconnect(_on_add_pressed)
	if _diff_filter and _diff_filter.item_selected.is_connected(_on_diff_filter_changed):
		_diff_filter.item_selected.disconnect(_on_diff_filter_changed)
	if _search_input and _search_input.text_changed.is_connected(_on_search_changed):
		_search_input.text_changed.disconnect(_on_search_changed)

# ---------------------------------------------------------------------------
# Build subject grid
# ---------------------------------------------------------------------------

func _build_subject_grid() -> void:
	for child in _subject_grid.get_children():
		child.queue_free()
	var lang := SettingsManager.current_language
	var t := _t_dict()
	for subj: String in ALL_SUBJECTS:
		var q_count := _count_on_disk(subj)
		var btn := Button.new()
		btn.text = "%s\n%d %s" % [_subj(subj, lang), q_count, t["questions_suffix"]]
		btn.custom_minimum_size = Vector2(140, 72)
		btn.toggle_mode = true
		btn.name = "Subj" + subj
		btn.toggled.connect(_on_subject_toggled.bind(subj, btn))
		_subject_grid.add_child(btn)


func _setup_difficulty_filter() -> void:
	var lang := SettingsManager.current_language
	var t := _t_dict()
	var dd: Dictionary = DIFFICULTY_DISPLAY.get(lang, DIFFICULTY_DISPLAY["VI"]) as Dictionary
	_diff_filter.clear()
	_diff_filter.add_item(t["filter_all_diff"])
	_diff_filter.set_item_metadata(0, "")
	for key: String in ["De", "TrungBinh", "Kho"]:
		_diff_filter.add_item(str(dd[key]))
		_diff_filter.set_item_metadata(_diff_filter.item_count - 1, key)
	_diff_filter.selected = 0

# ---------------------------------------------------------------------------
# Subject selection
# ---------------------------------------------------------------------------

func _on_subject_toggled(is_pressed: bool, subj: String, pressed_btn: Button) -> void:
	if not is_pressed:
		_selected_subject = ""
		_questions.clear()
		_placeholder_label.visible = true
		_content_box.visible = false
		_update_status()
		return

	for child in _subject_grid.get_children():
		if child is Button and child != pressed_btn:
			child.button_pressed = false

	_selected_subject = subj
	_load_questions(subj)
	_placeholder_label.visible = false
	_content_box.visible = true
	_filter_difficulty = ""
	_filter_search = ""
	_search_input.text = ""
	_diff_filter.selected = 0
	_rebuild_question_list()
	_update_status()

# ---------------------------------------------------------------------------
# File I/O
# ---------------------------------------------------------------------------

func _ensure_user_dir() -> void:
	var dir := DirAccess.open("user://")
	if dir and not dir.dir_exists("questions"):
		dir.make_dir("questions")


func _count_on_disk(subject_key: String) -> int:
	return (_load_from_disk(subject_key).get("questions", []) as Array).size()


func _load_questions(subject_key: String) -> void:
	var raw: Array = _load_from_disk(subject_key).get("questions", []) as Array
	_questions.clear()
	for q: Variant in raw:
		if q is Dictionary and _valid_schema(q as Dictionary):
			_questions.append(q as Dictionary)
		else:
			push_warning("[QuizManager] Invalid question skipped in subject '%s'" % subject_key)


func _load_from_disk(subject_key: String) -> Dictionary:
	for path: String in [USER_PATH_TEMPLATE % subject_key, RES_PATH_TEMPLATE % subject_key]:
		if FileAccess.file_exists(path):
			var f := FileAccess.open(path, FileAccess.READ)
			if f:
				var parsed: Variant = JSON.parse_string(f.get_as_text())
				f.close()
				if parsed is Dictionary:
					return parsed as Dictionary
				push_error("[QuizManager] Corrupt JSON at %s" % path)
	return {"subject": subject_key, "questions": []}


func _save_to_disk() -> bool:
	if _selected_subject.is_empty():
		return false
	var path := USER_PATH_TEMPLATE % _selected_subject
	var f := FileAccess.open(path, FileAccess.WRITE)
	if not f:
		push_error("[QuizManager] Cannot write %s — disk full?" % path)
		_show_toast(_t_dict()["toast_disk_error"])
		return false
	f.store_string(JSON.stringify({
		"subject":   _selected_subject,
		"questions": _questions,
	}, "\t"))
	f.close()
	return true


func _valid_schema(q: Dictionary) -> bool:
	for field: String in ["id", "subject", "difficulty", "question_text", "options", "correct_answer"]:
		if not q.has(field):
			return false
	var opts: Variant = q.get("options", {})
	if not (opts is Dictionary and opts.has("A") and opts.has("B") and opts.has("C") and opts.has("D")):
		return false
	return q["correct_answer"] in ["A", "B", "C", "D"]


func _generate_id(subject: String, difficulty: String) -> String:
	var numbers: Array[int] = []
	for q: Dictionary in _questions:
		var id_str: String = q.get("id", "") as String
		if id_str.length() >= 4:
			var num_str := id_str.substr(1, 3)
			if num_str.is_valid_int():
				numbers.append(int(num_str))
	var next_num: int = (int(numbers.max()) + 1) if not numbers.is_empty() else 1
	var diff_code: String = ({"De": "DE", "TrungBinh": "TB", "Kho": "KH"} as Dictionary).get(difficulty, "XX") as String
	return "Q%03d_%s_%s" % [next_num, subject.to_upper(), diff_code]

# ---------------------------------------------------------------------------
# Question list UI
# ---------------------------------------------------------------------------

func _rebuild_question_list() -> void:
	for child in _question_list.get_children():
		child.queue_free()
	var lang := SettingsManager.current_language
	var t := _t_dict()
	for q: Dictionary in _get_filtered():
		_question_list.add_child(_make_row(q, lang, t))
	_update_status()


func _get_filtered() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for q: Dictionary in _questions:
		if not _filter_difficulty.is_empty() and q.get("difficulty", "") != _filter_difficulty:
			continue
		if not _filter_search.is_empty():
			if not (q.get("question_text", "") as String).to_lower().contains(_filter_search.to_lower()):
				continue
		result.append(q)
	return result


func _make_row(q: Dictionary, lang: String, t: Dictionary) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var actual_idx := _questions.find(q)

	var preview_text: String = q.get("question_text", "") as String
	if preview_text.length() > QUESTION_PREVIEW_LENGTH:
		preview_text = preview_text.substr(0, QUESTION_PREVIEW_LENGTH) + "…"
	var preview := Label.new()
	preview.text = preview_text
	preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview.clip_text = true
	row.add_child(preview)

	var diff_lbl := Label.new()
	var dd: Dictionary = DIFFICULTY_DISPLAY.get(lang, DIFFICULTY_DISPLAY["VI"]) as Dictionary
	diff_lbl.text = dd.get(q.get("difficulty", "") as String, "?") as String
	diff_lbl.custom_minimum_size = Vector2(90, 0)
	row.add_child(diff_lbl)

	var edit_btn := Button.new()
	edit_btn.text = t["edit_btn"]
	edit_btn.custom_minimum_size = Vector2(56, 30)
	edit_btn.pressed.connect(_on_edit_question.bind(actual_idx))
	row.add_child(edit_btn)

	var del_btn := Button.new()
	del_btn.text = t["del_btn"]
	del_btn.custom_minimum_size = Vector2(56, 30)
	del_btn.pressed.connect(_on_delete_question.bind(actual_idx))
	row.add_child(del_btn)

	if q.get("_unsaved", false):
		var badge := Label.new()
		badge.text = t["unsaved_badge"]
		badge.modulate = Color(1.0, 0.75, 0.0)
		row.add_child(badge)

	return row

# ---------------------------------------------------------------------------
# CRUD
# ---------------------------------------------------------------------------

func _on_add_pressed() -> void:
	var subjects: Array[String] = [_selected_subject]
	_question_editor.open_for_new(subjects)


func _on_edit_question(index: int) -> void:
	if index < 0 or index >= _questions.size():
		return
	var subjects: Array[String] = [_selected_subject]
	_question_editor.open_for_edit(_questions[index], subjects)


func _on_delete_question(index: int) -> void:
	if index < 0 or index >= _questions.size():
		return
	var t := _t_dict()
	var dialog := ConfirmationDialog.new()
	dialog.dialog_text = t["delete_confirm"]
	dialog.ok_button_text = t["delete_ok"]
	dialog.cancel_button_text = t["delete_cancel"]
	add_child(dialog)
	dialog.popup_centered()
	dialog.confirmed.connect(func():
		_questions.remove_at(index)
		_save_to_disk()
		_refresh_subject_button_count(_selected_subject)
		_rebuild_question_list()
		dialog.queue_free()
	)
	dialog.canceled.connect(func(): dialog.queue_free())


func _on_question_saved(question_data: Dictionary, is_edit: bool, original_id: String) -> void:
	if is_edit:
		for i: int in _questions.size():
			if _questions[i].get("id", "") == original_id:
				_questions[i] = question_data
				break
	else:
		question_data["id"] = _generate_id(
			question_data.get("subject", _selected_subject) as String,
			question_data.get("difficulty", "De") as String,
		)
		_questions.append(question_data)

	var saved := _save_to_disk()
	if not saved:
		if not is_edit:
			_questions.back()["_unsaved"] = true
		else:
			for q: Dictionary in _questions:
				if q.get("id", "") == original_id:
					q["_unsaved"] = true
					break

	# Refresh button count for this subject
	_refresh_subject_button_count(_selected_subject)
	_rebuild_question_list()

# ---------------------------------------------------------------------------
# Filters
# ---------------------------------------------------------------------------

func _on_diff_filter_changed(index: int) -> void:
	var meta: Variant = _diff_filter.get_item_metadata(index)
	_filter_difficulty = meta if meta is String else ""
	_rebuild_question_list()


func _on_search_changed(text: String) -> void:
	_filter_search = text
	_rebuild_question_list()

# ---------------------------------------------------------------------------
# Navigation
# ---------------------------------------------------------------------------

func _on_back_pressed() -> void:
	get_tree().change_scene_to_file("res://src/ui/startup/Startup.tscn")

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

func _refresh_subject_button_count(subject_key: String) -> void:
	var lang := SettingsManager.current_language
	var t := _t_dict()
	var q_count := _count_on_disk(subject_key)
	var btn_name := "Subj" + subject_key
	var btn := _subject_grid.get_node_or_null(btn_name)
	if btn is Button:
		btn.text = "%s\n%d %s" % [_subj(subject_key, lang), q_count, t["questions_suffix"]]


func _update_status() -> void:
	var t := _t_dict()
	if _selected_subject.is_empty():
		_status_label.text = t["status_no_subj"]
	else:
		var lang := SettingsManager.current_language
		_status_label.text = t["status_count"] % [_subj(_selected_subject, lang), _questions.size()]


func _update_ui_text() -> void:
	var t := _t_dict()
	_title_label.text              = t["title"]
	_add_button.text               = t["add_question"]
	_back_button.text              = t["back"]
	_search_input.placeholder_text = t["search_hint"]
	_placeholder_label.text        = t["status_no_subj"]


func _show_toast(message: String) -> void:
	var toast := Label.new()
	toast.text = message
	toast.modulate = Color(1.0, 0.5, 0.0)
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(toast)
	await get_tree().create_timer(3.0).timeout
	if is_instance_valid(toast):
		toast.queue_free()


func _subj(subject_key: String, lang: String) -> String:
	return (SUBJECT_DISPLAY.get(lang, SUBJECT_DISPLAY["VI"]) as Dictionary).get(subject_key, subject_key) as String


func _t_dict() -> Dictionary:
	var lang := SettingsManager.current_language
	return _TEXTS.get(lang, _TEXTS["VI"]) as Dictionary
