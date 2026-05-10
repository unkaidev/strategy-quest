# Anti-Cheat

**Last Updated**: 2026-04-05 (Approved)
**Status**: TIER 4 #5 | ✅ Approved

---

## Decisions Locked

| Gap | Quyết định |
|-----|-----------|
| G1 | Threat model: network tampering + quiz peeking + speed hack |
| G2 | Server authority (đã có) + rate limiting + sequence number validation |
| G3 | Không check quiz answer timing — trust client |
| G4 | Cheat log riêng: `cheat_log_YYYYMMDD_HHMMSS.json` |
| G5 | Minimal scope — phù hợp game giáo dục LAN, không overcomplicate |

---

## 1. Overview

Hệ thống Anti-Cheat bảo vệ StrategyQuest khỏi 3 loại gian lận chính trong môi trường lớp học LAN: **network tampering** (giả mạo hoặc replay RPC packets), **quiz peeking** (xem đáp án trước khi trả lời), và **speed hack** (gửi input với tần suất bất thường). Scope là **minimal** — phù hợp với threat level thấp của game giáo dục. Kiến trúc server-authoritative từ Networking Layer đã là nền tảng chống gian lận mạnh nhất: client không thể tự apply game logic. Anti-Cheat bổ sung thêm 2 lớp nhẹ: **rate limiting** (chặn flood RPC) và **sequence number validation** (chặn packet replay/duplicate). Mọi vi phạm được ghi vào **cheat log riêng** để giáo viên xem xét sau trận — không tự động kick học sinh (tránh false positive trong môi trường học tập).

---

## 2. Player Fantasy

Anti-Cheat là hệ thống **vô hình với học sinh** — không có thông báo "đang kiểm tra gian lận", không có màn hình cảnh báo đáng sợ. Học sinh trải nghiệm game bình thường; chỉ khi cố tình can thiệp mạng hay dùng tool bên ngoài mới bị phát hiện.

Với **giáo viên**, sau mỗi trận có thể mở `cheat_log` để xem: "Team Xanh gửi 47 RPC trong 1 giây lúc T=3:24" — thông tin cụ thể để quyết định có cần can thiệp hay không. Giáo viên là người phán xét cuối cùng, không phải hệ thống tự động. Trong môi trường học tập, **trust và giáo dục quan trọng hơn enforcement cứng nhắc**.

---

## 3. Detailed Rules

**Rule 1: Server Authority (Foundation)**
- Mọi game logic chạy trên server — client không thể tự thay đổi state
- Client chỉ gửi input (intent), không gửi outcome
- Server validate và apply tất cả outcomes trước khi broadcast
- Vi phạm: client gửi outcome trực tiếp → server reject + log

**Rule 2: Rate Limiting**
- Server theo dõi số RPC nhận từ mỗi `peer_id` trong 1 giây sliding window
- Ngưỡng: `MAX_RPC_PER_SECOND` (default 10) — bình thường học sinh gửi < 3 RPC/giây
- Vi phạm: vượt ngưỡng → input bị drop + cheat log entry
- Không kick — chỉ drop input và log

**Rule 3: Sequence Number Validation**
- Mỗi RPC từ client mang `seq_num` tăng dần (monotonic)
- Server track `last_seq[peer_id]` per client
- Vi phạm: `seq_num <= last_seq[peer_id]` → duplicate/replay detected → drop + log
- Reset `seq_num` về 0 khi reconnect (vì đây là session mới)

**Rule 4: Quiz Peeking Prevention**
- Quiz questions chỉ gửi đến đúng client đang làm quiz (targeted RPC, không broadcast)
- Correct answer **không bao giờ gửi xuống client** cho đến khi quiz kết thúc
- Server validate answer server-side — client chỉ gửi answer_index (0-3), không nhận correct_index trước
- Vi phạm không thể xảy ra qua mạng nếu correct answer chưa được gửi xuống

**Rule 5: Speed Hack Detection**
- Server so sánh `client_timestamp` trong RPC với `server_time`
- Nếu `|client_timestamp - server_time| > TIMESTAMP_TOLERANCE_MS`: log cảnh báo
- Không reject input (có thể do clock drift) — chỉ log để giáo viên xem xét
- Nếu cùng client vi phạm ≥ `SPEED_HACK_LOG_THRESHOLD` lần: escalate log severity

**Rule 6: Cheat Log**
- Vi phạm được ghi vào `cheat_log_YYYYMMDD_HHMMSS.json` (tạo lúc match start)
- Mỗi entry: `{ timestamp, peer_id, player_session_id, display_name, violation_type, details }`
- Giáo viên xem log sau trận — không có popup trong game
- Log được tạo ngay cả khi không có vi phạm (empty array) để xác nhận hệ thống chạy

---

## 4. Formulas

**Formula 1: Rate Limiting — Sliding Window**
```
rpc_timestamps[peer_id] = circular_buffer()

ON rpc_received(peer_id, rpc):
  now = server_time()
  
  // Early-exit: nếu buffer đã đầy → drop ngay, không push thêm (tránh unbounded growth)
  IF rpc_timestamps[peer_id].size() > MAX_RPC_PER_SECOND:
    log_violation(peer_id, "RATE_LIMIT", { count: rpc_timestamps[peer_id].size(), window: "1s" })
    DROP rpc
    RETURN
  
  rpc_timestamps[peer_id].push(now)
  
  // Xóa timestamps cũ hơn 1 giây
  rpc_timestamps[peer_id].remove_older_than(now - 1.0)
  
  count = rpc_timestamps[peer_id].size()
  IF count > MAX_RPC_PER_SECOND:
    log_violation(peer_id, "RATE_LIMIT", { count, window: "1s" })
    DROP rpc
  ELSE:
    process(rpc)
```

---

**Formula 2: Sequence Number Validation**
```
last_seq = {}  // peer_id → last accepted seq_num

ON rpc_received(peer_id, rpc):
  seq = rpc.seq_num
  IF seq <= last_seq.get(peer_id, -1):
    log_violation(peer_id, "REPLAY_DUPLICATE", { seq, last: last_seq[peer_id] })
    DROP rpc
  ELSE:
    last_seq[peer_id] = seq
    process(rpc)
```

---

**Formula 3: Speed Hack Detection**
```
speed_hack_count = {}  // peer_id → violation count

ON rpc_received(peer_id, rpc):
  drift = abs(rpc.client_timestamp - server_time())
  IF drift > TIMESTAMP_TOLERANCE_MS:
    speed_hack_count[peer_id] += 1
    severity = "WARNING"
    IF speed_hack_count[peer_id] >= SPEED_HACK_LOG_THRESHOLD:
      severity = "HIGH"
    log_violation(peer_id, "SPEED_HACK", { drift_ms: drift, count: speed_hack_count[peer_id], severity })
    // Không DROP — chỉ log
```

---

**Formula 4: Cheat Log Entry**
```json
{
  "match_id": "match_20260405_143022",
  "violations": [
    {
      "timestamp": 1743859234.5,
      "match_elapsed_sec": 124.5,
      "peer_id": 3,
      "player_session_id": "uuid-abc-123",
      "display_name": "Nguyễn Văn A",
      "team": "TEAM_B",
      "violation_type": "RATE_LIMIT",
      "severity": "WARNING",
      "details": { "rpc_count": 47, "window_sec": 1 }
    }
  ]
}
```

---

## 5. Edge Cases

**EC1: False positive rate limiting — học sinh bấm nhanh**
- **Tình huống**: Học sinh vội vàng gửi nhiều input hợp lệ (veto + quiz answer) trong 1 giây
- **Xử lý**: Ngưỡng `MAX_RPC_PER_SECOND = 10` — bình thường tối đa 2-3 RPC/giây. Nếu học sinh gửi 5-9 RPC/giây: không vi phạm. Chỉ log nếu > 10
- **Kết quả**: False positive rate thấp ở ngưỡng 10 — legitimate gameplay không bao giờ vượt

**EC2: Clock drift tự nhiên giữa client và server**
- **Tình huống**: Laptop học sinh có clock lệch 200ms so với server do NTP không sync
- **Xử lý**: `TIMESTAMP_TOLERANCE_MS = 500` — drift < 500ms không log. 200ms drift = bình thường, không vi phạm
- **Kết quả**: Chỉ flag khi drift > 500ms — dấu hiệu rõ ràng của speed manipulation

**EC3: Reconnect reset seq_num**
- **Tình huống**: Học sinh disconnect rồi reconnect — seq_num bắt đầu lại từ 0
- **Xử lý**: Khi reconnect confirm, server reset `last_seq[peer_id] = -1`. Seq_num 0 từ reconnect = hợp lệ
- **Kết quả**: Không false positive sau reconnect

**EC4: Cheat log file không ghi được**
- **Tình huống**: Disk full hoặc permission error khi tạo cheat log
- **Xử lý**: Log violations vào in-memory buffer. Sau match, thử ghi lại. Nếu vẫn thất bại: hiển thị cảnh báo cho host. Match không bị ảnh hưởng
- **Kết quả**: Anti-cheat detection vẫn hoạt động dù log file bị lỗi

**EC5: Server authority bypass — client gửi RPC không hợp lệ**
- **Tình huống**: Học sinh dùng Godot debug console gửi RPC trực tiếp với fake data
- **Xử lý**: Server validate tất cả input theo game rules (Rule 6 Networking Layer). Fake data không pass validation → reject + log với `violation_type: "INVALID_INPUT"`
- **Kết quả**: Server authority là defense cuối cùng — không thể bypass bằng fake RPC

---

## 6. Dependencies

**Upstream (hệ thống này phụ thuộc vào):**

1. **Networking Layer** (design/gdd/networking-layer.md)
   - Cung cấp: `peer_id`, `player_session_id` per RPC
   - Anti-Cheat hook vào RPC pipeline trước khi Input System xử lý
   - Cung cấp: `server_time()` để so sánh với `client_timestamp`

2. **Match State Machine** (design/gdd/match-state-machine.md)
   - Lắng nghe: `on_match_start()` → khởi tạo rate limit counters, seq trackers, cheat log file
   - Lắng nghe: `on_match_end()` → flush cheat log xuống disk
   - Lắng nghe: `on_lobby_open()` → reset tất cả counters

3. **Team Management** (design/gdd/team-management.md)
   - Cung cấp: `display_name`, `team_id` theo `player_session_id` → để ghi vào cheat log entry

**Downstream (hệ thống được phụ thuộc bởi):**

1. **Input System** (design/gdd/input-system.md)
   - Anti-Cheat là middleware: RPC → Anti-Cheat validate → Input System process
   - Input System chỉ nhận input đã pass Anti-Cheat

2. **Scoring & Ranking** (design/gdd/scoring-ranking.md)
   - Cheat log được tạo song song với match log (cùng triggered bởi `on_match_end()`)
   - Không ảnh hưởng scoring logic

---

## 7. Tuning Knobs

| Thông Số | Default | Safe Range | Gameplay Impact |
|----------|---------|-----------|-----------------|
| **MAX_RPC_PER_SECOND** | 10 | 5 - 50 | Ngưỡng rate limit. Thấp = bắt chặt hơn nhưng nguy cơ false positive. 10 = safe cho classroom. |
| **TIMESTAMP_TOLERANCE_MS** | 500 | 100 - 2000 | Drift cho phép giữa client/server clock. 500ms = chấp nhận clock không sync tốt. |
| **SPEED_HACK_LOG_THRESHOLD** | 5 | 1 - 20 | Số lần drift vượt tolerance trước khi escalate severity lên HIGH. |
| **CHEAT_LOG_DIRECTORY** | `user://cheat_logs/` | Đường dẫn hợp lệ | Thư mục lưu cheat log trên máy host. |
| **ANTI_CHEAT_ENABLED** | TRUE | TRUE / FALSE | FALSE = tắt toàn bộ anti-cheat (debug/test only). |
| **LOG_EMPTY_SESSIONS** | TRUE | TRUE / FALSE | TRUE = tạo cheat log ngay cả khi không có vi phạm (xác nhận system chạy). |

---

## 8. Acceptance Criteria

**Rate Limiting:**
- [ ] Server reject + log khi client gửi > `MAX_RPC_PER_SECOND` RPC trong 1 giây sliding window
- [ ] Input hợp lệ (< ngưỡng) không bị drop
- [ ] Sau khi rate limit triggered, input tiếp theo trong giây tiếp theo được xử lý bình thường

**Sequence Number Validation:**
- [ ] Server reject + log khi `seq_num <= last_seq[peer_id]`
- [ ] Seq_num tăng dần hợp lệ: không bị drop
- [ ] Reconnect → reset `last_seq[peer_id] = -1` → seq_num 0 được accept

**Quiz Peeking Prevention:**
- [ ] Quiz question chỉ gửi đến peer_id của player đang làm quiz (targeted RPC)
- [ ] Correct answer không có trong bất kỳ packet nào gửi xuống client trước khi quiz kết thúc
- [ ] Server validate answer_index server-side

**Speed Hack Detection:**
- [ ] Server log khi `|client_timestamp - server_time| > TIMESTAMP_TOLERANCE_MS`
- [ ] Input KHÔNG bị drop khi timestamp violation (chỉ log)
- [ ] Sau `SPEED_HACK_LOG_THRESHOLD` violations: severity escalate lên HIGH

**Cheat Log:**
- [ ] Cheat log file tạo lúc `on_match_start()` tại `CHEAT_LOG_DIRECTORY`
- [ ] Mỗi violation entry có đầy đủ: timestamp, match_elapsed, player info, violation_type, details
- [ ] `LOG_EMPTY_SESSIONS = TRUE` → tạo file với `violations: []` khi không có vi phạm
- [ ] Lỗi ghi file → in-memory buffer + cảnh báo host, match không bị ảnh hưởng
- [ ] `ANTI_CHEAT_ENABLED = FALSE` → toàn bộ hệ thống bypass (debug only)

**Edge Cases:**
- [ ] [EC1] Ngưỡng 10 RPC/s → legitimate gameplay không bao giờ trigger false positive
- [ ] [EC2] Clock drift 200ms → không log (dưới TIMESTAMP_TOLERANCE_MS 500ms)
- [ ] [EC3] Reconnect → seq_num reset, không false positive
- [ ] [EC4] Log file error → detection vẫn chạy, cảnh báo host
- [ ] [EC5] Fake RPC → server authority reject trước khi Input System xử lý

---
