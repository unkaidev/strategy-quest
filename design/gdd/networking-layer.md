# Networking Layer

**Last Updated**: 2026-04-05 (Approved)
**Status**: TIER 4 #4 | ✅ Approved

---

## Decisions Locked

| Gap | Quyết định |
|-----|-----------|
| G1 | Godot ENet (built-in MultiplayerAPI) — native Godot 4, không cần thư viện ngoài |
| G2 | Client-Server — 1 máy host (giáo viên) = server, authority tuyệt đối |
| G3 | 10 nodes: 9 student clients + 1 host server |
| G4 | Hybrid: event-driven bình thường + full state snapshot khi connect/reconnect |
| G5 | Reconnect tự do — behavior đã định nghĩa trong Team Management GDD |

---

## 1. Overview

Hệ thống Networking Layer cung cấp hạ tầng truyền thông giữa máy host (giáo viên/server) và 9 student clients qua **Godot ENet MultiplayerAPI**. Topology là **Client-Server**: host là authority tuyệt đối — mọi game logic chạy trên server, clients chỉ gửi input và nhận state update. Không có client-side prediction hay authoritative client. Strategy đồng bộ là **Hybrid**: event-driven trong suốt match (chỉ gửi khi có thay đổi) + full state snapshot khi client mới connect hoặc reconnect. Host identity (ai là server) được xác định khi launch app — giáo viên chọn "Host Match", học sinh chọn "Join Match" bằng IP. Networking Layer **không chứa game logic** — chỉ serialize/deserialize events và đảm bảo delivery đến đúng node.

---

## 2. Player Fantasy

**Giáo viên (Host):** Mở app, chọn "Host Match" — IP hiển thị ngay trên màn hình. Học sinh nhập IP vào và kết nối trong vài giây. Không cần cài đặt phức tạp, không cần internet — chạy trên WiFi trường hoặc LAN phòng máy tính. Khi tất cả 9 học sinh đã join, danh sách trong Lobby đầy đủ — giáo viên thấy ngay ai đã kết nối.

**Học sinh (Client):** Nhập IP của giáo viên, ấn "Join" → vào Lobby trong dưới 2 giây. Nếu bị disconnect do WiFi yếu, reconnect chỉ cần ấn lại "Join" với cùng IP — tự động vào đúng team cũ, không mất tiến trình. **Mạng mượt = game mượt** — học sinh không nhận ra Networking Layer đang chạy phía sau.

---

## 3. Detailed Rules

**Rule 1: Node Roles**
- **Server (host)**: Chạy toàn bộ game logic. Authority tuyệt đối. `multiplayer.is_server() == TRUE`
- **Client (student)**: Gửi input lên server via RPC. Nhận state update từ server. Không chạy game logic
- **Host identity**: Giáo viên launch app → chọn "Host" → `ENetMultiplayerPeer.create_server(PORT)`
- **Client join**: Học sinh nhập IP → `ENetMultiplayerPeer.create_client(host_ip, PORT)`

**Rule 2: Message Types**

| Type | Hướng | Channel | Reliability |
|------|-------|---------|-------------|
| Input (quiz answer, veto, purchase) | Client → Server | 0 | Reliable ordered |
| Game event (capture, purchase confirmed) | Server → All clients | 0 | Reliable ordered |
| State snapshot (full state) | Server → 1 client | 1 | Reliable unordered |
| Heartbeat/gold tick | Server → All clients | 1 | Reliable unordered |
| Connection status | Server ↔ Client | 0 | Reliable ordered |

**Rule 3: Connect & Join Flow**
1. Server khởi động, lắng nghe port `SERVER_PORT` (default 7777)
2. Client gửi connect request kèm `player_session_id` (UUID, tạo lúc launch) và `display_name`
3. Server validate theo thứ tự:
   - Nếu `player_session_id` đã tồn tại → **Reconnect path** (→ Rule 4)
   - Nếu `match_state != LOBBY` → Reject ("Match đã bắt đầu")
   - Nếu `client_count >= MAX_CLIENTS` → Reject ("Phòng đã đủ người")
   - Ngược lại → Accept as new player
4. Server gửi `state_snapshot` ngay sau accept
5. Client nhận snapshot → sync UI → hiển thị Lobby

**Rule 4: Reconnect Flow**
1. Client detect disconnect → hiển thị "Đang kết nối lại..."
2. Client retry connect mỗi `RECONNECT_INTERVAL_SEC` trong tối đa `RECONNECT_TIMEOUT_SEC`
3. Server nhận reconnect: tìm `player_session_id` cũ → restore team assignment
4. Server gửi full state snapshot → client resume từ state hiện tại
5. `player_connection_changed(player_id, CONNECTED)` phát đến Team Management

**Rule 5: Match Config Broadcast (Pre-match Setup → Lobby)**
- Khi host nhấn "Mở Lobby" trên màn **Pre-match Setup**:
  1. Host gọi `NetworkManager.broadcast_match_config(khoi_id: String)`
  2. Server gửi RPC `rpc_match_config_received(khoi_id)` đến **tất cả clients** (`authority`, `call_local`, `reliable`)
  3. Tất cả clients (kể cả host) nhận signal → navigate sang màn Lobby
  4. `GameState.selected_khoi = khoi_id` được set trên tất cả peers
- Client chỉ navigate sang Lobby khi nhận `rpc_match_config_received` — không tự chuyển

```gdscript
# Host gọi để broadcast cấu hình trận
@rpc("authority", "call_local", "reliable")
func rpc_match_config_received(khoi_id: String) -> void:
    GameState.selected_khoi = khoi_id
    # Signal cho UI navigate sang Lobby
    match_config_received.emit(khoi_id)
```

**Rule 6: Event Broadcast**
- Khi server xử lý xong 1 game event → broadcast event đến **tất cả clients** (kể cả client gửi input)
- Clients không tự apply logic — chỉ apply khi nhận broadcast từ server
- Thứ tự event đảm bảo: server xử lý FIFO, broadcast theo đúng thứ tự xử lý

**Rule 7: Match State Guard**
- Client chỉ được gửi input khi `match_state == PLAYING` và `connection_status == CONNECTED`
- Server reject mọi input đến ngoài PLAYING state — trả về `input_rejected` event

---

## 4. Formulas

**Formula 1: State Snapshot Structure**
```
StateSnapshot = {
  match_state: MatchState,
  match_elapsed: float,
  selected_khoi: String,  // khối thi đã chọn (set khi host broadcast match_config)
  teams: [
    {
      team_id, name, color,
      members: [{ player_id, display_name, connection_status, is_ready }],
      wood, stone, iron, gold_pool,
      tokens: [token_id]
    }
  ],
  castles: [
    { castle_id, owner_team_id, castle_def, defense_type }
  ],
  timestamp: server_time
}
```
**Kích thước ước tính:** ~2KB per snapshot — nhỏ, gửi không overhead

---

**Formula 2: RPC Pattern (Godot 4)**
```gdscript
# Client gửi input lên server
@rpc("any_peer", "call_remote", "reliable")
func submit_quiz_answer(player_id: String, answer_index: int) -> void:
    pass  // server-side implementation

# Server broadcast event đến tất cả
@rpc("authority", "call_local", "reliable")
func broadcast_game_event(event: Dictionary) -> void:
    pass  // client-side apply
```

---

**Formula 3: Reconnect Retry**
```
reconnect_attempts = 0

WHILE reconnect_attempts < MAX_RECONNECT_ATTEMPTS:
  try_connect(host_ip, SERVER_PORT)
  IF connected: BREAK
  wait(RECONNECT_INTERVAL_SEC)
  reconnect_attempts += 1

IF NOT connected:
  show_error("Không thể kết nối — kiểm tra IP và mạng")
```
**MAX_RECONNECT_ATTEMPTS** = `RECONNECT_TIMEOUT_SEC / RECONNECT_INTERVAL_SEC`

---

**Formula 4: Bandwidth Estimate**
```
// Event-driven (bình thường):
events_per_minute ≈ 20  // quiz answers + captures + purchases
avg_event_size ≈ 200 bytes
bandwidth_normal = 20 × 200 / 60 ≈ 67 bytes/sec per client

// Gold tick (mỗi 30s):
heartbeat_size ≈ 100 bytes → 3.3 bytes/sec

// Total per client ≈ ~100 bytes/sec << LAN capacity
```

---

## 5. Edge Cases

**EC1: Client join sau khi match đã bắt đầu (PLAYING)**
- **Tình huống**: Học sinh bị disconnect lúc COUNTDOWN, reconnect lúc match đang PLAYING
- **Xử lý**: Server validate: `player_id` đã tồn tại trong team? → Accept reconnect, gửi state snapshot với `match_state = PLAYING` và `match_elapsed` hiện tại
- **Kết quả**: Client resume đúng trạng thái — không được join như player mới

**EC2: Server (host) mất điện / crash**
- **Tình huống**: Máy giáo viên tắt đột ngột giữa trận
- **Xử lý**: Tất cả clients nhận disconnect event. Hiển thị "Kết nối bị mất — Chờ host khởi động lại". Clients retry theo Formula 3
- **Kết quả**: Không có host migration — chỉ host machine mới có thể restart server. Match state mất nếu host không backup

**EC3: 2 client gửi input đồng thời (race condition)**
- **Tình huống**: Team A và Team B cùng gửi attack proposal lên cùng 1 castle trong cùng millisecond
- **Xử lý**: Server nhận theo thứ tự ENet channel 0 (reliable ordered) — FIFO. Input đến trước xử lý trước
- **Kết quả**: Không có conflict — server là single-threaded authority

**EC4: Client gửi input khi PAUSED**
- **Tình huống**: Học sinh cố gửi quiz answer khi game đang PAUSED
- **Xử lý**: Server check Rule 6: `match_state != PLAYING` → reject, trả `input_rejected` về client
- **Kết quả**: Input bị drop, không có side effect

**EC5: IP thay đổi giữa disconnect và reconnect**
- **Tình huống**: Học sinh đổi thiết bị hoặc IP DHCP thay đổi
- **Xử lý**: Reconnect dùng `player_session_id` (UUID tạo lúc launch app) làm key nhận dạng — không dùng IP, không dùng display_name (có thể trùng). Server match theo `player_session_id`
- **Kết quả**: Reconnect thành công dù IP khác, miễn giữ cùng app session (UUID không đổi khi đổi WiFi, chỉ đổi khi restart app)

**EC6: Quá 10 client cố kết nối**
- **Tình huống**: 11 client cùng connect (nhập nhầm IP hoặc test)
- **Xử lý**: Server check `MAX_CLIENTS = 10`. Client thứ 11 nhận reject với message "Phòng đã đủ người"
- **Kết quả**: Server không quá tải — hard cap enforced

---

## 6. Dependencies

**Upstream (hệ thống này phụ thuộc vào):**

1. **Match State Machine** (design/gdd/match-state-machine.md)
   - Cung cấp: `match_state` hiện tại để validate input (Rule 6)
   - Lắng nghe: tất cả state transition events để include trong state snapshot

2. **Team Management** (design/gdd/team-management.md)
   - Cung cấp: `player_id` lookup để validate reconnect (EC1, EC5)
   - Nhận: `player_connection_changed(player_id, status)` khi connect/disconnect

3. **Resource Management** (design/gdd/resource-management.md)
   - Cung cấp: wood/stone/iron/gold per team → include trong state snapshot

4. **Occupancy System** (design/gdd/occupancy-system.md)
   - Cung cấp: castle ownership, tokens → include trong state snapshot

**Downstream (hệ thống được phụ thuộc bởi):**

1. **Input System** (design/gdd/input-system.md)
   - Nhận input từ client qua RPC: quiz answer, veto, purchase proposal, attack proposal
   - Networking Layer là transport layer — Input System là business logic layer

2. **Team Management** (design/gdd/team-management.md)
   - Nhận: `on_player_connected(player_id)` / `on_player_disconnected(player_id)`

3. **UI/HUD System** (design/gdd/ui-hud-system.md)
   - Nhận: state snapshot khi connect/reconnect để render toàn bộ UI từ đầu

4. **Tất cả gameplay systems** (gián tiếp)
   - Nhận broadcast events từ server thông qua Networking Layer

---

## 7. Tuning Knobs

| Thông Số | Default | Safe Range | Gameplay Impact |
|----------|---------|-----------|-----------------|
| **SERVER_PORT** | 7777 | 1024 - 65535 | Port ENet lắng nghe. Đổi nếu port bị chặn bởi firewall trường. |
| **MAX_CLIENTS** | 10 | 2 - 20 | Số client tối đa kết nối đồng thời (9 students + 1 host). |
| **RECONNECT_INTERVAL_SEC** | 2.0 | 0.5 - 5.0 | Thời gian giữa các lần retry reconnect. Thấp = nhanh nhưng spam server. |
| **RECONNECT_TIMEOUT_SEC** | 30 | 10 - 120 | Tổng thời gian retry trước khi báo lỗi. 30s = 15 lần thử (với interval 2s). |
| **SNAPSHOT_ON_RECONNECT** | TRUE | TRUE / FALSE | FALSE = reconnect không gửi snapshot (debug only). |
| **INPUT_VALIDATION_STRICT** | TRUE | TRUE / FALSE | FALSE = server không reject input ngoài PLAYING state (debug only). |
| **CHANNEL_COUNT** | 2 | 1 - 4 | Số ENet channel. Channel 0 = ordered events. Channel 1 = snapshots/heartbeat. |

---

## 8. Acceptance Criteria

**Match Config Broadcast:**
- [ ] Host nhấn "Mở Lobby" → `rpc_match_config_received(khoi_id)` được gửi đến tất cả clients
- [ ] Tất cả clients (kể cả host) navigate sang Lobby sau khi nhận `rpc_match_config_received`
- [ ] `GameState.selected_khoi` được set đúng trên tất cả peers
- [ ] Client kết nối sau khi broadcast vẫn nhận `selected_khoi` qua state snapshot

**Connection:**
- [ ] Host chọn "Host Match" → server khởi động trên `SERVER_PORT`, hiển thị IP
- [ ] Client nhập IP + "Join" → kết nối trong < 2 giây trên LAN
- [ ] Server reject client thứ 11+ với message "Phòng đã đủ người"
- [ ] Client nhận state snapshot ngay sau khi connect thành công

**Reconnect:**
- [ ] Client detect disconnect → hiển thị "Đang kết nối lại..."
- [ ] Client retry mỗi `RECONNECT_INTERVAL_SEC`, tối đa `RECONNECT_TIMEOUT_SEC`
- [ ] Server nhận reconnect → restore team assignment theo `player_id`
- [ ] Server gửi full state snapshot sau reconnect
- [ ] Reconnect thành công dù IP client thay đổi (nhận dạng bằng `player_id`)
- [ ] Sau `RECONNECT_TIMEOUT_SEC`: hiển thị lỗi "Không thể kết nối"

**Event Broadcast:**
- [ ] Server broadcast game events đến tất cả clients sau khi xử lý logic
- [ ] Clients không tự apply logic — chỉ apply khi nhận broadcast
- [ ] Thứ tự events đảm bảo FIFO (ENet channel 0 reliable ordered)
- [ ] Input đến đồng thời: server xử lý theo thứ tự nhận được

**Input Validation:**
- [ ] Server reject input ngoài PLAYING state → `input_rejected` về client
- [ ] Input từ DISCONNECTED player bị ignore

**State Snapshot:**
- [ ] Snapshot chứa đầy đủ: match_state, match_elapsed, teams, castles, resources, tokens
- [ ] Snapshot được gửi khi: connect, reconnect
- [ ] Client render đúng UI từ snapshot không cần context trước đó

**Edge Cases:**
- [ ] [EC1] Reconnect khi PLAYING → nhận snapshot với match_elapsed đúng
- [ ] [EC2] Host crash → clients hiển thị "Kết nối bị mất", retry tự động
- [ ] [EC3] Race condition input → FIFO server-side, không conflict
- [ ] [EC4] Input khi PAUSED → rejected, không side effect
- [ ] [EC5] IP thay đổi → reconnect thành công theo player_id
- [ ] [EC6] Client thứ 11 → rejected với thông báo rõ ràng

---
