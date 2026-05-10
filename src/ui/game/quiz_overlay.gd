## QuizOverlay — Hiển thị câu hỏi quiz và nhận input từ player.
## Chỉ hiển thị khi QuizSystem emit quiz_question_received cho session này.
## Gửi đáp án về server qua QuizSystem.rpc_submit_answer.rpc_id(1, ...).
## See: design/gdd/quiz-system.md, design/gdd/ui-hud-system.md
class_name QuizOverlay
extends Control

# ---------------------------------------------------------------------------
# Constants
# ---------------------------------------------------------------------------

const RESULT_DISPLAY_SECONDS: float = 4.0
const TIMER_WARNING_THRESHOLD: float = 10.0

const _TEXTS := {
	"VI": {
		"time_up":         "Hết giờ! Đang chờ kết quả...",
		"pick_answer":     "Chọn đáp án của bạn",
		"waiting_result":  "Đang chờ kết quả...",
		"correct":         "✓ ĐÚNG!",
		"wrong_fmt":       "✗ SAI — Đáp án đúng: %s",
		"reward_fmt":      "+%d Gỗ   +%d Đá   +%d Sắt",
		"loc_resource":    "Câu hỏi tài nguyên",
		"loc_castle":      "Câu hỏi chiếm lâu đài",
		"loc_vault":       "Câu hỏi Kho Bí Ẩn",
		"loc_default":     "Câu hỏi",
	},
	"EN": {
		"time_up":         "Time's up! Waiting for results...",
		"pick_answer":     "Choose your answer",
		"waiting_result":  "Waiting for result...",
		"correct":         "✓ CORRECT!",
		"wrong_fmt":       "✗ WRONG — Correct answer: %s",
		"reward_fmt":      "+%d Wood   +%d Stone   +%d Iron",
		"loc_resource":    "Resource question",
		"loc_castle":      "Castle capture question",
		"loc_vault":       "Secret Vault question",
		"loc_default":     "Question",
	},
}

# ---------------------------------------------------------------------------
# State
# ---------------------------------------------------------------------------

var _current_quiz_id: String = ""
var _local_timer: float      = 0.0
var _timer_running: bool     = false
var _answer_submitted: bool  = false

# ---------------------------------------------------------------------------
# Node references
# ---------------------------------------------------------------------------

@onready var _location_label: Label = $PanelContainer/MarginContainer/VBox/LocationTypeLabel
@onready var _question_label: Label = $PanelContainer/MarginContainer/VBox/QuestionLabel
@onready var _timer_label: Label    = $PanelContainer/MarginContainer/VBox/TimerRow/TimerLabel
@onready var _btn_a: Button         = $PanelContainer/MarginContainer/VBox/OptionsGrid/BtnA
@onready var _btn_b: Button         = $PanelContainer/MarginContainer/VBox/OptionsGrid/BtnB
@onready var _btn_c: Button         = $PanelContainer/MarginContainer/VBox/OptionsGrid/BtnC
@onready var _btn_d: Button         = $PanelContainer/MarginContainer/VBox/OptionsGrid/BtnD
@onready var _result_label: Label   = $PanelContainer/MarginContainer/VBox/ResultLabel
@onready var _reward_label: Label   = $PanelContainer/MarginContainer/VBox/RewardLabel
@onready var _submit_hint: Label    = $PanelContainer/MarginContainer/VBox/SubmitHint

# ---------------------------------------------------------------------------
# Lifecycle
# ---------------------------------------------------------------------------

func _ready() -> void:
	assert(_location_label != null, "Missing: LocationTypeLabel")
	assert(_question_label != null, "Missing: QuestionLabel")
	assert(_timer_label    != null, "Missing: TimerRow/TimerLabel")
	assert(_btn_a          != null, "Missing: OptionsGrid/BtnA")
	assert(_btn_b          != null, "Missing: OptionsGrid/BtnB")
	assert(_btn_c          != null, "Missing: OptionsGrid/BtnC")
	assert(_btn_d          != null, "Missing: OptionsGrid/BtnD")
	assert(_result_label   != null, "Missing: ResultLabel")
	assert(_reward_label   != null, "Missing: RewardLabel")
	assert(_submit_hint    != null, "Missing: SubmitHint")

	hide()

	QuizSystem.quiz_question_received.connect(_on_question_received)
	QuizSystem.quiz_result_received.connect(_on_result_received)

	_btn_a.pressed.connect(_on_answer_pressed.bind("A"))
	_btn_b.pressed.connect(_on_answer_pressed.bind("B"))
	_btn_c.pressed.connect(_on_answer_pressed.bind("C"))
	_btn_d.pressed.connect(_on_answer_pressed.bind("D"))


func _exit_tree() -> void:
	if QuizSystem.quiz_question_received.is_connected(_on_question_received):
		QuizSystem.quiz_question_received.disconnect(_on_question_received)
	if QuizSystem.quiz_result_received.is_connected(_on_result_received):
		QuizSystem.quiz_result_received.disconnect(_on_result_received)


func _process(delta: float) -> void:
	if not _timer_running:
		return
	_local_timer = maxf(_local_timer - delta, 0.0)
	_timer_label.text = "⏱ %ds" % ceili(_local_timer)
	_timer_label.modulate = Color(1.0, 0.3, 0.3) if _local_timer <= TIMER_WARNING_THRESHOLD else Color.WHITE
	if _local_timer <= 0.0:
		_timer_running = false
		_lock_buttons()
		_submit_hint.text = _t_dict()["time_up"]

# ---------------------------------------------------------------------------
# Quiz signal handlers
# ---------------------------------------------------------------------------

func _on_question_received(quiz_id: String, question_data: Dictionary, location_type: int) -> void:
	_current_quiz_id  = quiz_id
	_answer_submitted = false
	_local_timer      = QuizSystem.QUIZ_TIMEOUT_SECONDS
	_timer_running    = true

	_location_label.text = _location_type_text(location_type)
	_question_label.text = question_data.get("question_text", "") as String

	var opts: Dictionary = question_data.get("options", {}) as Dictionary
	_btn_a.text = "A.  " + (opts.get("A", "") as String)
	_btn_b.text = "B.  " + (opts.get("B", "") as String)
	_btn_c.text = "C.  " + (opts.get("C", "") as String)
	_btn_d.text = "D.  " + (opts.get("D", "") as String)

	_unlock_buttons()
	_result_label.visible = false
	_reward_label.visible = false
	_submit_hint.text    = _t_dict()["pick_answer"]
	_submit_hint.visible = true
	_timer_label.modulate = Color.WHITE
	_timer_label.text     = "⏱ %ds" % ceili(_local_timer)

	show()


func _on_result_received(
	quiz_id: String,
	is_correct: bool,
	correct_answer: String,
	explanation: String,
	wood: int,
	stone: int,
	iron: int
) -> void:
	if quiz_id != _current_quiz_id:
		return

	_timer_running       = false
	_submit_hint.visible = false
	_lock_buttons()

	var t := _t_dict()
	if is_correct:
		_result_label.text     = t["correct"]
		_result_label.modulate = Color(0.2, 0.9, 0.2)
		if wood > 0 or stone > 0 or iron > 0:
			_reward_label.text    = t["reward_fmt"] % [wood, stone, iron]
			_reward_label.visible = true
	else:
		_result_label.text     = t["wrong_fmt"] % correct_answer
		_result_label.modulate = Color(0.9, 0.2, 0.2)
		_reward_label.visible  = false

	_result_label.visible = true
	_animate_result(is_correct)

	# Hiển thị explanation thay cho câu hỏi
	if not explanation.is_empty():
		_question_label.text = explanation

	await get_tree().create_timer(RESULT_DISPLAY_SECONDS).timeout
	if is_instance_valid(self):
		_close()

# ---------------------------------------------------------------------------
# Input handlers
# ---------------------------------------------------------------------------

func _on_answer_pressed(answer: String) -> void:
	if _answer_submitted or _current_quiz_id.is_empty():
		return
	_answer_submitted = true
	_timer_running    = false
	_lock_buttons()
	_submit_hint.text = _t_dict()["waiting_result"]
	if multiplayer.is_server():
		# Server-as-player (test mode): gọi trực tiếp vì rpc_id(1,...) self-call
		# sẽ khiến get_remote_sender_id() trả về 0 (không hợp lệ)
		QuizSystem.submit_answer_local(_current_quiz_id, answer)
	else:
		# Client bình thường: gửi RPC lên server (peer_id 1)
		QuizSystem.rpc_submit_answer.rpc_id(1, _current_quiz_id, answer)

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

func _lock_buttons() -> void:
	_btn_a.disabled = true
	_btn_b.disabled = true
	_btn_c.disabled = true
	_btn_d.disabled = true


func _unlock_buttons() -> void:
	_btn_a.disabled = false
	_btn_b.disabled = false
	_btn_c.disabled = false
	_btn_d.disabled = false


func _animate_result(_is_correct: bool) -> void:
	_result_label.scale = Vector2(1.35, 1.35)
	var tween := create_tween()
	tween.tween_property(_result_label, "scale", Vector2.ONE, 0.35) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _close() -> void:
	_current_quiz_id  = ""
	_timer_running    = false
	_answer_submitted = false
	hide()


func _location_type_text(location_type: int) -> String:
	var t := _t_dict()
	match location_type as QuizSystem.LocationType:
		QuizSystem.LocationType.RESOURCE: return t["loc_resource"]
		QuizSystem.LocationType.CASTLE:   return t["loc_castle"]
		QuizSystem.LocationType.VAULT:    return t["loc_vault"]
		_:                                return t["loc_default"]


func _t_dict() -> Dictionary:
	var lang := SettingsManager.current_language
	return _TEXTS.get(lang, _TEXTS["VI"]) as Dictionary
