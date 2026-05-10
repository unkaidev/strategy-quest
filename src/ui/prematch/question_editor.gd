## QuestionEditor — overlay form for adding or editing a quiz question.
## See: design/gdd/prematch-setup.md Rule 4
class_name QuestionEditorPanel
extends Control

# ---------------------------------------------------------------------------
# Signals
# ---------------------------------------------------------------------------

## Emitted when a valid question is saved.
## question_data: the full question dict; is_edit: false = new; original_id: previous id
signal question_saved(question_data: Dictionary, is_edit: bool, original_id: String)

# ---------------------------------------------------------------------------
# Node references
# ---------------------------------------------------------------------------

@onready var _title_label: Label         = $Panel/ScrollContainer/Form/TitleLabel
@onready var _question_input: TextEdit   = $Panel/ScrollContainer/Form/QuestionSection/QuestionInput
@onready var _option_a: LineEdit         = $Panel/ScrollContainer/Form/OptionsSection/OptionsGrid/OptionAInput
@onready var _option_b: LineEdit         = $Panel/ScrollContainer/Form/OptionsSection/OptionsGrid/OptionBInput
@onready var _option_c: LineEdit         = $Panel/ScrollContainer/Form/OptionsSection/OptionsGrid/OptionCInput
@onready var _option_d: LineEdit         = $Panel/ScrollContainer/Form/OptionsSection/OptionsGrid/OptionDInput
@onready var _answer_a: Button           = $Panel/ScrollContainer/Form/AnswerSection/AnswerRow/AnswerA
@onready var _answer_b: Button           = $Panel/ScrollContainer/Form/AnswerSection/AnswerRow/AnswerB
@onready var _answer_c: Button           = $Panel/ScrollContainer/Form/AnswerSection/AnswerRow/AnswerC
@onready var _answer_d: Button           = $Panel/ScrollContainer/Form/AnswerSection/AnswerRow/AnswerD
@onready var _subject_dropdown: OptionButton = $Panel/ScrollContainer/Form/MetaSection/SubjectDropdown
@onready var _diff_easy: Button          = $Panel/ScrollContainer/Form/MetaSection/DiffSection/DiffEasy
@onready var _diff_medium: Button        = $Panel/ScrollContainer/Form/MetaSection/DiffSection/DiffMedium
@onready var _diff_hard: Button          = $Panel/ScrollContainer/Form/MetaSection/DiffSection/DiffHard
@onready var _explanation_input: LineEdit = $Panel/ScrollContainer/Form/ExplanationSection/ExplanationInput
@onready var _error_label: Label         = $Panel/ScrollContainer/Form/ErrorLabel
@onready var _save_button: Button        = $Panel/ScrollContainer/Form/ActionRow/SaveButton
@onready var _cancel_button: Button      = $Panel/ScrollContainer/Form/ActionRow/CancelButton

# ---------------------------------------------------------------------------
# State
# ---------------------------------------------------------------------------

var _is_editing: bool = false
var _original_id: String = ""
var _subjects: Array[String] = []

# ---------------------------------------------------------------------------
# Localization
# ---------------------------------------------------------------------------

const _TEXTS: Dictionary = {
	"VI": {
		"title_add":            "Thêm Câu Hỏi",
		"title_edit":           "Sửa Câu Hỏi",
		"save":                 "Lưu",
		"cancel":               "Hủy",
		"diff_easy":            "Dễ",
		"diff_medium":          "Trung bình",
		"diff_hard":            "Khó",
		"err_question_empty":   "Câu hỏi không được để trống.",
		"err_option_empty":     "Tất cả 4 đáp án phải được điền.",
		"err_option_dup":       "Các đáp án phải khác nhau.",
		"err_answer_missing":   "Vui lòng chọn đáp án đúng.",
		"err_subject_missing":  "Vui lòng chọn môn học.",
		"err_diff_missing":     "Vui lòng chọn độ khó.",
	},
	"EN": {
		"title_add":            "Add Question",
		"title_edit":           "Edit Question",
		"save":                 "Save",
		"cancel":               "Cancel",
		"diff_easy":            "Easy",
		"diff_medium":          "Medium",
		"diff_hard":            "Hard",
		"err_question_empty":   "Question text cannot be empty.",
		"err_option_empty":     "All 4 options must be filled in.",
		"err_option_dup":       "All options must be different.",
		"err_answer_missing":   "Please select the correct answer.",
		"err_subject_missing":  "Please select a subject.",
		"err_diff_missing":     "Please select a difficulty level.",
	},
}

const _SUBJECT_NAMES: Dictionary = {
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

# ---------------------------------------------------------------------------
# Lifecycle
# ---------------------------------------------------------------------------

func _ready() -> void:
	assert(_title_label       != null, "Missing: Form/TitleLabel")
	assert(_question_input    != null, "Missing: Form/QuestionSection/QuestionInput")
	assert(_option_a          != null, "Missing: Form/OptionsSection/OptionsGrid/OptionAInput")
	assert(_option_b          != null, "Missing: Form/OptionsSection/OptionsGrid/OptionBInput")
	assert(_option_c          != null, "Missing: Form/OptionsSection/OptionsGrid/OptionCInput")
	assert(_option_d          != null, "Missing: Form/OptionsSection/OptionsGrid/OptionDInput")
	assert(_answer_a          != null, "Missing: Form/AnswerSection/AnswerRow/AnswerA")
	assert(_answer_b          != null, "Missing: Form/AnswerSection/AnswerRow/AnswerB")
	assert(_answer_c          != null, "Missing: Form/AnswerSection/AnswerRow/AnswerC")
	assert(_answer_d          != null, "Missing: Form/AnswerSection/AnswerRow/AnswerD")
	assert(_subject_dropdown  != null, "Missing: Form/MetaSection/SubjectDropdown")
	assert(_diff_easy         != null, "Missing: Form/MetaSection/DiffSection/DiffEasy")
	assert(_diff_medium       != null, "Missing: Form/MetaSection/DiffSection/DiffMedium")
	assert(_diff_hard         != null, "Missing: Form/MetaSection/DiffSection/DiffHard")
	assert(_explanation_input != null, "Missing: Form/ExplanationSection/ExplanationInput")
	assert(_error_label       != null, "Missing: Form/ErrorLabel")
	assert(_save_button       != null, "Missing: Form/ActionRow/SaveButton")
	assert(_cancel_button     != null, "Missing: Form/ActionRow/CancelButton")

	_save_button.pressed.connect(_on_save_pressed)
	_cancel_button.pressed.connect(_on_cancel_pressed)

	# Answer buttons — exclusive toggle handled in GDScript
	_answer_a.pressed.connect(func(): _select_answer("A"))
	_answer_b.pressed.connect(func(): _select_answer("B"))
	_answer_c.pressed.connect(func(): _select_answer("C"))
	_answer_d.pressed.connect(func(): _select_answer("D"))

	# Difficulty buttons — exclusive toggle handled in GDScript
	_diff_easy.pressed.connect(func(): _select_difficulty("De"))
	_diff_medium.pressed.connect(func(): _select_difficulty("TrungBinh"))
	_diff_hard.pressed.connect(func(): _select_difficulty("Kho"))

	_update_ui_text()
	visible = false

# ---------------------------------------------------------------------------
# Public API
# ---------------------------------------------------------------------------

## Open form for a new question. subjects = list of subject keys for this khối.
func open_for_new(subjects: Array[String]) -> void:
	_is_editing = false
	_original_id = ""
	_subjects = subjects
	_clear_form()
	_populate_subject_dropdown()
	# Auto-select subject nếu chỉ có 1 lựa chọn (luồng soạn theo môn)
	if _subjects.size() > 0:
		_subject_dropdown.selected = 0
	_title_label.text = _t("title_add")
	_error_label.text = ""
	visible = true


## Open form pre-filled with existing question data for editing.
func open_for_edit(question_data: Dictionary, subjects: Array[String]) -> void:
	_is_editing = true
	_original_id = question_data.get("id", "")
	_subjects = subjects
	_clear_form()
	_populate_subject_dropdown()
	_fill_form(question_data)
	_title_label.text = _t("title_edit")
	_error_label.text = ""
	visible = true

# ---------------------------------------------------------------------------
# Form logic
# ---------------------------------------------------------------------------

func _clear_form() -> void:
	_question_input.text = ""
	_option_a.text = ""
	_option_b.text = ""
	_option_c.text = ""
	_option_d.text = ""
	_deselect_all_answers()
	_deselect_all_difficulties()
	_explanation_input.text = ""
	_error_label.text = ""


func _fill_form(q: Dictionary) -> void:
	_question_input.text = q.get("question_text", "") as String
	var opts: Dictionary = q.get("options", {}) as Dictionary
	_option_a.text = opts.get("A", "") as String
	_option_b.text = opts.get("B", "") as String
	_option_c.text = opts.get("C", "") as String
	_option_d.text = opts.get("D", "") as String
	_select_answer(q.get("correct_answer", "") as String)
	_explanation_input.text = q.get("explanation", "") as String
	# Select matching subject in dropdown
	var subj: String = q.get("subject", "") as String
	for i: int in _subject_dropdown.item_count:
		if _subject_dropdown.get_item_metadata(i) == subj:
			_subject_dropdown.selected = i
			break
	_select_difficulty(q.get("difficulty", "") as String)


func _populate_subject_dropdown() -> void:
	_subject_dropdown.clear()
	var lang := SettingsManager.current_language
	var names: Dictionary = _SUBJECT_NAMES.get(lang, _SUBJECT_NAMES["VI"]) as Dictionary
	for subj: String in _subjects:
		_subject_dropdown.add_item(names.get(subj, subj) as String)
		_subject_dropdown.set_item_metadata(_subject_dropdown.item_count - 1, subj)
	_subject_dropdown.selected = -1


func _select_answer(answer: String) -> void:
	_answer_a.button_pressed = (answer == "A")
	_answer_b.button_pressed = (answer == "B")
	_answer_c.button_pressed = (answer == "C")
	_answer_d.button_pressed = (answer == "D")


func _deselect_all_answers() -> void:
	_answer_a.button_pressed = false
	_answer_b.button_pressed = false
	_answer_c.button_pressed = false
	_answer_d.button_pressed = false


func _get_selected_answer() -> String:
	if _answer_a.button_pressed: return "A"
	if _answer_b.button_pressed: return "B"
	if _answer_c.button_pressed: return "C"
	if _answer_d.button_pressed: return "D"
	return ""


func _select_difficulty(diff_key: String) -> void:
	_diff_easy.button_pressed   = (diff_key == "De")
	_diff_medium.button_pressed = (diff_key == "TrungBinh")
	_diff_hard.button_pressed   = (diff_key == "Kho")


func _deselect_all_difficulties() -> void:
	_diff_easy.button_pressed   = false
	_diff_medium.button_pressed = false
	_diff_hard.button_pressed   = false


func _get_selected_difficulty() -> String:
	if _diff_easy.button_pressed:   return "De"
	if _diff_medium.button_pressed: return "TrungBinh"
	if _diff_hard.button_pressed:   return "Kho"
	return ""

# ---------------------------------------------------------------------------
# Save handler
# ---------------------------------------------------------------------------

func _on_save_pressed() -> void:
	var q_text  := _question_input.text.strip_edges()
	var opt_a   := _option_a.text.strip_edges()
	var opt_b   := _option_b.text.strip_edges()
	var opt_c   := _option_c.text.strip_edges()
	var opt_d   := _option_d.text.strip_edges()
	var answer  := _get_selected_answer()
	var diff    := _get_selected_difficulty()
	var subject := ""
	if _subject_dropdown.selected >= 0:
		subject = str(_subject_dropdown.get_item_metadata(_subject_dropdown.selected))

	# --- Validation ---
	if q_text.is_empty():
		_error_label.text = _t("err_question_empty"); return
	if opt_a.is_empty() or opt_b.is_empty() or opt_c.is_empty() or opt_d.is_empty():
		_error_label.text = _t("err_option_empty"); return
	# Duplicate option check
	var unique := {}
	for o: String in [opt_a, opt_b, opt_c, opt_d]:
		unique[o] = true
	if unique.size() < 4:
		_error_label.text = _t("err_option_dup"); return
	if answer.is_empty():
		_error_label.text = _t("err_answer_missing"); return
	if subject.is_empty():
		_error_label.text = _t("err_subject_missing"); return
	if diff.is_empty():
		_error_label.text = _t("err_diff_missing"); return

	var question_data := {
		"id":            _original_id,
		"subject":       subject,
		"difficulty":    diff,
		"question_text": q_text,
		"options":       {"A": opt_a, "B": opt_b, "C": opt_c, "D": opt_d},
		"correct_answer": answer,
		"explanation":   _explanation_input.text.strip_edges(),
	}
	question_saved.emit(question_data, _is_editing, _original_id)
	visible = false


func _on_cancel_pressed() -> void:
	visible = false

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

func _update_ui_text() -> void:
	_save_button.text   = _t("save")
	_cancel_button.text = _t("cancel")
	_diff_easy.text     = _t("diff_easy")
	_diff_medium.text   = _t("diff_medium")
	_diff_hard.text     = _t("diff_hard")


func _t(key: String) -> String:
	var lang := SettingsManager.current_language
	return (_TEXTS.get(lang, _TEXTS["VI"]) as Dictionary).get(key, key) as String
