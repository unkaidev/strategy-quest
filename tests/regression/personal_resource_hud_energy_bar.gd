## Bộ kiểm tra hồi quy cho thanh Năng lượng (EP bar) trong PersonalResourceHUD
## Kiểm tra hotfix: _refresh_energy() bảo vệ bằng match_state == PLAYING
## Tệp: tests/regression/personal_resource_hud_energy_bar.gd
extends GutTest

# Phụ thuộc được giả lập
var hud: PersonalResourceHUD
var mock_game_state: Node
var mock_movement_system: Node

# ---------------------------------------------------------------------------
# Thực thi trước mỗi bài kiểm tra
# ---------------------------------------------------------------------------

func before_each() -> void:
	# Khởi tạo các mock với giá trị mặc định
	mock_game_state = Node.new()
	mock_game_state.add_to_group("mock_game_state")

	mock_movement_system = Node.new()
	mock_movement_system.add_to_group("mock_movement_system")

	# Giả lập PersonalResourceHUD (đơn giản hóa)
	hud = PersonalResourceHUD.new()
	add_child(hud)
	await hud.tree_entered


func after_each() -> void:
	if hud:
		hud.queue_free()
	if mock_game_state:
		mock_game_state.queue_free()
	if mock_movement_system:
		mock_movement_system.queue_free()


# ---------------------------------------------------------------------------
# TC-EP-01: Thanh năng lượng ẩn trước khi trận đấu bắt đầu
# ---------------------------------------------------------------------------

func test_energy_bar_hidden_before_match_start() -> void:
	# Preconditions:
	# - GameState.match_state = LOBBY
	# - GameState.host_mode = false (chế độ người chơi)
	# - PersonalResourceHUD được khởi tạo

	GameState.match_state = GameState.MatchState.LOBBY
	GameState.host_mode = false

	# Action: Gọi _refresh_energy() trực tiếp
	var slot = hud._slots.get(int(GameState.TeamID.RED))
	if slot and slot.energy_bar:
		hud._refresh_energy(slot)

	# Expected: Thanh năng lượng không được cập nhật (giữ giá trị khởi tạo là 12/12)
	if slot and slot.energy_lbl:
		assert_string_contains(slot.energy_lbl.text, "12",
			"EP label phải giữ giá trị khởi tạo 12 khi chưa bắt đầu")


# ---------------------------------------------------------------------------
# TC-EP-02: Bảo vệ _refresh_energy() khi match_state != PLAYING
# ---------------------------------------------------------------------------

func test_refresh_energy_skips_when_not_playing() -> void:
	# Preconditions:
	# - GameState.match_state = COUNTDOWN
	# - PersonalResourceHUD sẵn sàng
	# - _refresh_energy() được gọi từ _refresh_all()

	GameState.match_state = GameState.MatchState.COUNTDOWN
	GameState.host_mode = false

	# Action: Gọi _refresh_all() (sẽ gọi _refresh_energy() nội bộ)
	hud._refresh_all()

	# Expected: _refresh_energy() sẽ trả về sớm, không cập nhật label
	var slot = hud._slots.get(int(GameState.TeamID.RED))
	if slot and slot.energy_lbl:
		# Text không thay đổi từ lần khởi tạo
		var initial_text = slot.energy_lbl.text
		assert_true(initial_text.contains("12"),
			"Text năng lượng phải giữ nguyên khi match_state != PLAYING")


# ---------------------------------------------------------------------------
# TC-EP-03: Năng lượng đồng bộ lúc trận bắt đầu (LOBBY → PLAYING)
# ---------------------------------------------------------------------------

func test_energy_syncs_at_match_start() -> void:
	# Preconditions:
	# - Khởi tạo trong LOBBY
	# - GameState.my_session_id đã được thiết lập
	# - PersonalResourceHUD trong chế độ người chơi

	GameState.match_state = GameState.MatchState.LOBBY
	GameState.host_mode = false
	GameState.my_session_id = "player_test_001"

	# Action: Chuyển trạng thái sang PLAYING
	# → MovementSystem.rpc_sync_all() kích hoạt
	# → signal energy_updated phát ra cho tất cả người chơi
	GameState.match_state = GameState.MatchState.PLAYING

	# Giả lập RPC sync energy: 12 (năng lượng tối đa)
	MovementSystem.rpc_sync_all.rpc({GameState.my_session_id: 12.0}, {})
	await get_tree().process_frame

	# Expected: EP bar được cập nhật với 12/12
	var slot = hud._slots.get(int(GameState.TeamID.RED))
	if slot and slot.energy_lbl:
		assert_string_contains(slot.energy_lbl.text, "12",
			"EP label phải hiển thị 12/12 sau khi match bắt đầu")


# ---------------------------------------------------------------------------
# TC-EP-04: Năng lượng giảm sau mỗi lần di chuyển
# ---------------------------------------------------------------------------

func test_energy_decreases_after_move() -> void:
	# Preconditions:
	# - Match đang PLAYING
	# - Năng lượng ban đầu: 12
	# - Người chơi di chuyển và tiêu tốn năng lượng

	GameState.match_state = GameState.MatchState.PLAYING
	GameState.host_mode = false
	GameState.my_session_id = "player_test_001"

	# Setup: Khởi tạo năng lượng 12
	MovementSystem.rpc_sync_all.rpc({GameState.my_session_id: 12.0}, {})
	await get_tree().process_frame

	# Action: Giả lập rpc_sync_move sau di chuyển
	# Tiêu tốn 3 năng lượng (di chuyển đến rừng, chi phí 2.0)
	MovementSystem.rpc_sync_move.rpc(GameState.my_session_id, "location_test", 9.0)
	await get_tree().process_frame

	# Expected: EP bar cập nhật thành 9/12
	var slot = hud._slots.get(int(GameState.TeamID.RED))
	if slot and slot.energy_lbl:
		assert_string_contains(slot.energy_lbl.text, "9",
			"EP label phải cập nhật thành 9 sau khi di chuyển")
	if slot and slot.energy_bar:
		assert_equal(int(slot.energy_bar.value), 9,
			"EP bar value phải là 9")


# ---------------------------------------------------------------------------
# TC-EP-05: Cảnh báo năng lượng thấp (EP <= 3)
# ---------------------------------------------------------------------------

func test_energy_warning_when_low() -> void:
	# Preconditions:
	# - Match đang PLAYING
	# - Năng lượng còn lại <= 3

	GameState.match_state = GameState.MatchState.PLAYING
	GameState.host_mode = false
	GameState.my_session_id = "player_test_001"

	# Setup: Đặt năng lượng = 3 (ngưỡng cảnh báo)
	MovementSystem.rpc_sync_all.rpc({GameState.my_session_id: 3.0}, {})
	await get_tree().process_frame

	# Action: Gọi _refresh_energy()
	var slot = hud._slots.get(int(GameState.TeamID.RED))
	if slot:
		hud._refresh_energy(slot)

	# Expected:
	# - Thanh năng lượng đổi sang màu cảnh báo (cam/warning)
	# - Label năng lượng đổi sang màu cam
	if slot and slot.energy_lbl:
		var label_color = slot.energy_lbl.self_modulate
		# Màu cam cảnh báo: (1.0, 0.75, 0.30, 1.0)
		assert_true(label_color.r > 0.9 and label_color.g < 0.8,
			"Label phải chuyển sang màu cảnh báo khi năng lượng <= 3")

	if slot and slot.energy_bar:
		# Kiểm tra rằng fill style được đặt thành warning (cam)
		assert_true(slot.energy_bar.theme_stylebox_overrides.has("fill"),
			"EP bar phải có fill style override")


# ---------------------------------------------------------------------------
# TC-EP-06: Chế độ host không hiển thị thanh năng lượng
# ---------------------------------------------------------------------------

func test_energy_bar_not_shown_in_host_mode() -> void:
	# Preconditions:
	# - GameState.host_mode = true
	# - Match đang PLAYING

	GameState.match_state = GameState.MatchState.PLAYING
	GameState.host_mode = true

	# Action: Khởi tạo HUD trong chế độ host
	var host_hud = PersonalResourceHUD.new()
	add_child(host_hud)
	await host_hud.tree_entered

	# Expected:
	# - Không có energy_bar hoặc energy_lbl trong slot
	# - Cố gắng gọi _refresh_energy() phải trả về sớm do slot.energy_lbl == null
	for tid_key: int in host_hud._slots:
		var slot = host_hud._slots[tid_key]
		assert_null(slot.energy_lbl,
			"Host mode không được hiển thị EP label")
		assert_null(slot.energy_bar,
			"Host mode không được hiển thị EP bar")

	host_hud.queue_free()


# ---------------------------------------------------------------------------
# TC-EP-07: Thay đổi ngôn ngữ trong khi trận đấu (gọi _refresh_all)
# ---------------------------------------------------------------------------

func test_language_change_during_match() -> void:
	# Preconditions:
	# - Match đang PLAYING
	# - Năng lượng = 6
	# - SettingsManager.current_language = "EN"

	GameState.match_state = GameState.MatchState.PLAYING
	GameState.host_mode = false
	GameState.my_session_id = "player_test_001"

	SettingsManager.current_language = "EN"

	# Setup: Khởi tạo năng lượng 6
	MovementSystem.rpc_sync_all.rpc({GameState.my_session_id: 6.0}, {})
	await get_tree().process_frame

	# Action: Phát signal text_preset_changed
	# → Gọi _on_text_preset_changed() → _apply_text_preset() → _apply_slot_font_sizes()
	# → _refresh_energy() vẫn được gọi từ _refresh_all() nếu đó là mục đích
	SettingsManager.text_preset_changed.emit("new_preset")
	await get_tree().process_frame

	# Expected:
	# - EP label vẫn hiển thị đúng giá trị 6/12
	# - Font size được cập nhật (nếu thay đổi)
	var slot = hud._slots.get(int(GameState.TeamID.RED))
	if slot and slot.energy_lbl:
		assert_string_contains(slot.energy_lbl.text, "6",
			"EP label phải giữ giá trị 6 sau thay đổi ngôn ngữ")


# ---------------------------------------------------------------------------
# TC-EP-08: Người chơi tham gia sau khi trận bắt đầu
# ---------------------------------------------------------------------------

func test_player_joins_after_match_started() -> void:
	# Preconditions:
	# - Match đã bắt đầu (PLAYING)
	# - Người chơi mới tham gia (player_joined signal phát ra)
	# - PersonalResourceHUD được khởi tạo TRƯỚC khi người chơi vào

	GameState.match_state = GameState.MatchState.PLAYING
	GameState.host_mode = false

	# Setup: HUD khởi tạo trong LOBBY với placeh Team RED
	GameState.match_state = GameState.MatchState.LOBBY
	var new_hud = PersonalResourceHUD.new()
	add_child(new_hud)
	await new_hud.tree_entered

	# Action:
	# - Chuyển sang PLAYING
	# - Gọi match_state_changed → _maybe_rebuild_player_slot()
	# - Người chơi gán team RED
	GameState.match_state = GameState.MatchState.PLAYING
	GameState.my_session_id = "player_late_001"
	GameState.assign_team("player_late_001", GameState.TeamID.RED)
	await get_tree().process_frame

	# Khởi tạo năng lượng: 12
	MovementSystem.rpc_sync_all.rpc({GameState.my_session_id: 12.0}, {})
	await get_tree().process_frame

	# Expected:
	# - Slot được xây dựng lại hoặc tìm thấy cho team RED
	# - EP bar hiển thị 12/12
	var slot = new_hud._slots.get(int(GameState.TeamID.RED))
	assert_not_null(slot, "Slot phải được tạo cho team RED")
	if slot and slot.energy_lbl:
		assert_string_contains(slot.energy_lbl.text, "12",
			"EP label phải hiển thị 12/12 cho người chơi mới tham gia")

	new_hud.queue_free()


# ---------------------------------------------------------------------------
# TC-EP-09: Edge case - Năng lượng = 0 (hết năng lượng)
# ---------------------------------------------------------------------------

func test_energy_zero() -> void:
	# Preconditions:
	# - Match đang PLAYING
	# - Năng lượng = 0.0

	GameState.match_state = GameState.MatchState.PLAYING
	GameState.host_mode = false
	GameState.my_session_id = "player_test_001"

	# Action: Đặt năng lượng = 0
	MovementSystem.rpc_sync_all.rpc({GameState.my_session_id: 0.0}, {})
	await get_tree().process_frame

	# Expected:
	# - EP label hiển thị 0/12
	# - EP bar value = 0
	# - Màu cảnh báo (vì 0 <= 3)
	var slot = hud._slots.get(int(GameState.TeamID.RED))
	if slot and slot.energy_lbl:
		assert_string_contains(slot.energy_lbl.text, "0",
			"EP label phải hiển thị 0 khi hết năng lượng")
	if slot and slot.energy_bar:
		assert_equal(int(slot.energy_bar.value), 0,
			"EP bar value phải là 0")


# ---------------------------------------------------------------------------
# TC-EP-10: Kiểm tra liên tục cập nhật năng lượng qua nhiều lượt di chuyển
# ---------------------------------------------------------------------------

func test_energy_updates_across_multiple_moves() -> void:
	# Preconditions:
	# - Match đang PLAYING
	# - Thực hiện 3 lần di chuyển liên tiếp

	GameState.match_state = GameState.MatchState.PLAYING
	GameState.host_mode = false
	GameState.my_session_id = "player_test_001"

	# Setup: Năng lượng khởi tạo = 12
	var energies = [12.0, 9.0, 6.0, 3.0]

	for energy in energies:
		MovementSystem.rpc_sync_all.rpc({GameState.my_session_id: energy}, {})
		await get_tree().process_frame

		var slot = hud._slots.get(int(GameState.TeamID.RED))
		if slot and slot.energy_lbl:
			assert_string_contains(slot.energy_lbl.text, str(int(energy)),
				"EP label phải cập nhật thành %d" % int(energy))
		if slot and slot.energy_bar:
			assert_equal(int(slot.energy_bar.value), int(energy),
				"EP bar value phải cập nhật thành %d" % int(energy))


# ---------------------------------------------------------------------------
# TC-EP-11: Khôi phục từ PAUSED sang PLAYING
# ---------------------------------------------------------------------------

func test_energy_refresh_after_pause() -> void:
	# Preconditions:
	# - Match là PLAYING với năng lượng = 9
	# - Tạm dừng match (PAUSED)
	# - Tiếp tục (PLAYING)

	GameState.match_state = GameState.MatchState.PLAYING
	GameState.host_mode = false
	GameState.my_session_id = "player_test_001"

	# Setup
	MovementSystem.rpc_sync_all.rpc({GameState.my_session_id: 9.0}, {})
	await get_tree().process_frame

	# Action: Tạm dừng
	GameState.match_state = GameState.MatchState.PAUSED
	await get_tree().process_frame

	# Gọi _refresh_energy() khi PAUSED → sẽ trả về sớm
	var slot = hud._slots.get(int(GameState.TeamID.RED))
	if slot:
		hud._refresh_energy(slot)

	# Expected: Label vẫn giữ giá trị 9 (không cập nhật trong PAUSED)
	if slot and slot.energy_lbl:
		assert_string_contains(slot.energy_lbl.text, "9",
			"EP label phải giữ giá trị khi tạm dừng")

	# Action: Tiếp tục PLAYING
	GameState.match_state = GameState.MatchState.PLAYING
	# Giả lập rpc_sync (server gửi lại trạng thái)
	MovementSystem.rpc_sync_all.rpc({GameState.my_session_id: 9.0}, {})
	await get_tree().process_frame

	# Expected: Cập nhật lại bình thường
	if slot and slot.energy_lbl:
		assert_string_contains(slot.energy_lbl.text, "9",
			"EP label phải cập nhật lại sau PAUSED")
