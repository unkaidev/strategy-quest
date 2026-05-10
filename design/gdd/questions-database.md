# Questions Database System

> **Status**: In Design  
> **Author**: Claude + User  
> **Last Updated**: 2026-03-30  
> **Implements Pillar**: Educational Value, Accessible Complexity  

---

## 1. Overview

**Questions Database** là kho lưu trữ 300+ câu hỏi trắc nghiệm (đa môn: Toán, Lịch sử, Khoa học, v.v.), được organize theo difficulty level (Dễ/Trung bình/Khó) và subject category. Hệ thống này load toàn bộ câu hỏi trước trận thành dạng in-memory, cung cấp câu hỏi cho Quiz System theo yêu cầu. Nếu không có nó, game không thể hoạt động — mỗi trận cần tối thiểu 30+ câu hỏi để chơi được.

---

## 2. Player Fantasy

Người chơi cảm thấy **được thách thức bởi những câu hỏi chất lượng cao** mà:
- ✅ **Có ý nghĩa giáo dục** — dạy kiến thức thực, không phải random
- ✅ **Phù hợp độ khó** — dễ cho người mới, khó cho người chơi chiến lược
- ✅ **Đa dạng chủ đề** — Toán, Lịch sử, Khoa học, không nhàm chán
- ✅ **Công bằng** — không có câu hỏi lừa dối hoặc không rõ ràng

Hệ thống này là **invisible infrastructure** — người chơi không thấy "database", nhưng cảm thấy chất lượng của những câu hỏi được giao.

---

## 3. Detailed Design

### 3.1 Core Rules

**Tổng số & Phân bố:**
- Tổng **300+ câu hỏi** được lưu trữ (MVP: 30 câu test)
- Phân bố: **Dễ (40%) / Trung bình (40%) / Khó (20%)**

**Tổ Hợp Khối Thi Cấp 3 Việt Nam:**
- 11 khối thi chính: A (Tự nhiên), B (Y dược), C (Xã hội), D (Toán-Văn-Ngoại ngữ), H/K/M/T (Năng khiếu)
- **HOST (Giáo viên) chọn tổ hợp trước trận** (ví dụ: A00 = Toán+Lý+Hóa)
- Game chỉ load câu hỏi của 3 môn học trong tổ hợp đó (~100 câu/môn = 300 câu tổng)

**Câu hỏi Không Lặp Lại:**
- Trong cùng 1 trận (10 phút, ~20 câu hỏi), không lặp câu
- Best-of-3 (3 hiệp): Có thể lặp lại giữa các hiệp (acceptable)
- Nếu hết câu trong 1 môn, chọn từ môn khác

**Lưu Trữ & Bảo Mật (Mix 1 + 3):**
- Lưu dạng **JSON files**: `questions/khoi_A.json`, `questions/khoi_B.json`, v.v.
- **Load tất cả trước trận** (pre-load) vào memory
- **Câu hỏi mã hóa trong memory** — Người chơi không thể peek đáp án
- **Validate answer on server** — Client gửi answer, server xác thực (cần Networking System)
- Anti-cheat System sẽ monitor suspicious validation patterns

### 3.2 Question Structure

Mỗi câu hỏi được lưu dưới dạng JSON object với các trường sau:

```json
{
  "id": "Q001_TOAN_DE_01",
  "language": "VI",
  "subject": "Toan",
  "difficulty": "De",
  "question_text": "Tính giá trị của 2 + 2",
  "options": {
    "A": "3",
    "B": "4",
    "C": "5",
    "D": "6"
  },
  "correct_answer": "B",
  "explanation": "2 + 2 = 4 (cộng cơ bản)",
  "source": "SGK Toan 10",
  "encrypted_answer_hash": "hash_value_here"
}
```

**Giải thích các trường:**
- `id`: Định danh duy nhất cho câu hỏi (format: Q{number}_{subject}_{difficulty}_{index})
- `language`: Ngôn ngữ câu hỏi (VI = Tiếng Việt, EN = English) — dùng cho loader lọc câu theo game language setting
- `subject`: Môn học (Toan, Ly, Hoa, Sinh, Van, Su, Dia, Anh, GDCD, Tin)
- `difficulty`: Mức độ (De, TrungBinh, Kho)
- `question_text`: Nội dung câu hỏi (plain text hoặc markdown)
- `options`: 4 đáp án (A, B, C, D)
- `correct_answer`: Đáp án đúng (A, B, C, hoặc D)
- `explanation`: Giải thích đáp án (cho học sinh xem sau khi trả lời sai)
- `source`: Nguồn tham khảo (SGK, tài liệu, v.v.) — giúp xác thực chất lượng
- `encrypted_answer_hash`: Hash của đáp án đúng — dùng cho validation on server (mã hóa để không peek trong memory)

### 3.3 Difficulty System

Hệ thống phân loại 3 mức độ khó:

**Dễ (40% — 120 câu/tổ hợp):**
- Câu hỏi cơ bản từ SGK, kiến thức định nghĩa, công thức trực tiếp, không cần suy luận phức tạp
- Ví dụ: "Công thức tính diện tích hình tròn là gì?"
- Mục đích: Cho phép học sinh dễ kiếm tài nguyên, có thể bypass câu khó bằng vũ khí

**Trung bình (40% — 120 câu/tổ hợp):**
- Câu hỏi kết hợp kiến thức, cần tính toán 1-2 bước, có thể có bẫy nhỏ
- Ví dụ: "Giải phương trình 2x + 3 = 7"
- Mục đích: Thử thách cơ bản, yêu cầu suy nghĩ

**Khó (20% — 60 câu/tổ hợp):**
- Câu hỏi tư duy cao, ứng dụng kiến thức vào tình huống thực tế, kết hợp nhiều kiến thức
- Ví dụ: "Phân tích nguyên nhân chiến tranh thế giới thứ nhất"
- Mục đích: Thử thách chiến lược, dành cho đội có kiến thức vững

### 3.4 Loading & Caching

**Timeline Loading:**
- **Pre-match Setup**: HOST chọn khối thi + thêm/sửa/xóa câu hỏi trong màn Pre-match Setup
- **"Mở Lobby"**: Host broadcast `match_config { khoi_id }` → clients nhận biết khối thi
- **Match Start** (`on_match_start()`): Questions Database load file của khối đã chọn vào memory
- **Per-Question**: Shuffle & serve câu hỏi random từ pool đã load

**Load Location & Priority:**
```
1. user://questions/khoi_X.json  ← file giáo viên tự soạn/sửa (Pre-match Setup ghi)
2. res://assets/questions/khoi_X.json  ← file gốc bundled (fallback)
3. dataset rỗng  ← nếu cả 2 không tồn tại
```
- Parse JSON → Dictionary in-memory
- Chỉ load khối thi được chọn (không load tất cả 11 khối)

**Randomization:**
- Mỗi trận, shuffle câu của khối đã chọn để tránh lặp lại thứ tự
- Track câu đã dùng trong trận hiện tại → không serve lại

**Cache Invalidation:**
- Cache chỉ load tại `on_match_start()` — sau đó không reload trong trận
- Giáo viên sửa câu hỏi trong Pre-match Setup (trước match) → tự động được dùng vì load xảy ra sau khi setup xong
- Không cần restart game để áp dụng câu hỏi mới

### 3.5 Interactions with Other Systems

**↔️ Quiz System:**
- Quiz System gọi: `QuestionDB.getNextQuestion(blockType, subject, difficulty)`
- Questions DB trả về: `{ questionId, questionText, options, encryptedAnswerHash }`
- Quiz System hiển thị câu hỏi, người chơi trả lời

**↔️ Networking Layer (Server-side):**
- Client gửi: `{ questionId, answerSubmitted }`
- Server gọi: `QuestionDB.validateAnswer(questionId, answerSubmitted)`
- Questions DB trả về: `{ isCorrect, explanation, questionText }`
- Server gửi lại cho client

**↔️ Anti-cheat System:**
- Anti-cheat monitor thời gian: `validateTime < 1 second` → suspicious
- Anti-cheat log: `{ playerId, questionId, responseTime, isCorrect }`
- Nếu pattern lạ, flag để review

---

## 4. Formulas

**1. Question Selection Algorithm:**
```
selectedQuestion = random(allQuestionsInBlock - usedQuestions)
usedQuestions.add(selectedQuestion.id)
```
- Mỗi trận, không serve câu đã dùng
- Nếu hết câu, reset usedQuestions để serve lại (acceptable cho best-of-3)

**2. Answer Validation (Server-side):**
```
storedHash = questionData.encryptedAnswerHash
inputHash = SHA256(playerAnswer + questionId + SECRET_KEY)
isCorrect = (inputHash == storedHash)
```
- Client không thấy đáp án (mã hóa)
- Server validate bằng hash match

**3. Difficulty Distribution:**
```
easyCount = totalQuestions * 0.4       // 40%
mediumCount = totalQuestions * 0.4     // 40%
hardCount = totalQuestions * 0.2       // 20%
```

---

## 5. Edge Cases

**1. Hết câu hỏi trong 1 môn:**
- Nếu usedQuestions của 1 môn đã dùng hết tất cả câu
- Chọn từ môn khác trong tổ hợp (fallback)
- Nếu tất cả 3 môn hết, reset usedQuestions để serve lại

**2. Người chơi không trả lời trong 30s:**
- Timeout → auto-submit với answer = "TIMEOUT"
- Validate: isCorrect = false
- Tính như trả lời sai

**3. Câu hỏi có duplicate options (2 option giống nhau):**
- Validation check khi upload JSON (dev/teacher tool)
- Nếu detect duplicate, reject file upload với error message
- Prevent phát sinh trong game

**4. questionId không tìm thấy:**
- Server call validateAnswer(questionId) nhưng questionId không tồn tại
- Log error: `"Question not found: {questionId}"`
- Return: `{ isCorrect: false, explanation: "Câu hỏi không tìm thấy" }`
- Skip câu hỏi, serve câu hỏi mới

**5. Server SECRET_KEY bị lộ & Rotation Process:**
- Nếu SECRET_KEY bị crack, hash có thể bị forge
- **SECRET_KEY Rotation Process:**
  1. Generate new SECRET_KEY (every 30 days, or after suspected compromise)
  2. Store both OLD_KEY và NEW_KEY trên server (transition period: 7 ngày)
  3. All new validations use NEW_KEY: `inputHash = SHA256(answer + questionId + NEW_KEY)`
  4. Accept both old & new hashes during transition (backward compatibility):
     - If `inputHash == SHA256(...OLD_KEY)` → accept (old answer)
     - If `inputHash == SHA256(...NEW_KEY)` → accept (new answer)
  5. After transition period (7 ngày): Delete OLD_KEY, client-side update recommended
  6. Log all KEY_ROTATION events: `{ timestamp, old_key_hash, new_key_hash, affected_question_count }`
- Mitigate: Rotate SECRET_KEY định kỳ (mỗi tháng) hoặc khi suspected compromise
- Impact: Zero downtime rotation, maintain answer validation continuity

---

## 6. Dependencies

**Upstream Dependencies (Questions DB phụ thuộc vào):**
- ✅ **NONE** — Đây là foundation system, không phụ thuộc hệ thống nào

**Downstream Dependencies (Hệ thống phụ thuộc vào Questions DB):**
- **Quiz System** — Gọi `getNextQuestion()` để lấy câu hỏi
- **Networking Layer** — Gọi `validateAnswer()` server-side để xác thực
- **Anti-cheat System** — Monitor validate patterns, detect anomalies

**Data Flow:**
```
Questions DB (JSON files)
  ↓
Quiz System (display question)
  ↓
Player answers
  ↓
Networking Layer (submit to server)
  ↓
Questions DB.validateAnswer() (server)
  ↓
Anti-cheat System (log & monitor)
```

---

## 7. Tuning Knobs

**1. totalQuestionsPerBlock**
- Mô tả: Tổng số câu hỏi cho mỗi khối thi
- Default: 300 câu
- Range: 100-500 câu (min 100 để không lặp lại, max 500 để không quá nặng)
- Tác dụng: Tăng → nhiều câu, ít lặp lại; Giảm → ít câu, có thể lặp

**2. difficultyDistribution**
- Mô tả: Phân bố percentage cho Easy/Medium/Hard
- Default: 40% / 40% / 20%
- Range: Dễ (20-60%), Trung bình (20-60%), Khó (10-40%)
- Tác dụng: Tăng % Easy → game dễ hơn; Tăng % Hard → game khó hơn
- Lưu ý: Tổng phải = 100%

**3. questionCacheRefresh**
- Mô tả: Khi nào reload questions từ file
- Default: "on game restart" (reload khi game restart)
- Options: "on game restart" / "on match start" / "every 30 minutes"
- Tác dụng: "on match start" = teacher có thể add/remove question mà không restart game

**4. secretKeyRotationInterval**
- Mô tả: Bao lâu rotate SECRET_KEY cho validation
- Default: 30 ngày
- Range: 7-90 ngày
- Tác dụng: Bảo mật, tránh key bị crack

---

## 8. Acceptance Criteria

**Performance:**
1. Load tất cả 11 khối thi (3300 câu) trong < 3 giây
2. Load 1 khối thi (300 câu) trong < 500ms
3. getNextQuestion() response time < 10ms

**Functional:**
4. Không lặp câu hỏi trong cùng 1 trận (10 phút)
5. getNextQuestion() luôn trả về câu chưa dùng từ các câu available
6. validateAnswer() trả về isCorrect = true khi input match với correctAnswer
7. validateAnswer() trả về isCorrect = false khi input không match
8. Edge case: Hết câu 1 môn → fallback sang môn khác thành công
9. Edge case: Invalid questionId → return error + skip câu hỏi

**Security:**
10. Client memory không chứa plaintext correctAnswer (phải encrypted)
11. Server validation sử dụng SHA256 hash match, không compare plaintext
12. Duplicate options detect & reject khi upload JSON

**Data Integrity:**
13. JSON file validation: check format, required fields, no malformed JSON
14. Difficulty distribution match expected %: ±2% tolerance

**Integration:**
15. Quiz System successfully call getNextQuestion() & receive response
16. Networking Layer successfully call validateAnswer() & receive result
17. Anti-cheat monitor logs call validateAnswer() successfully

---

## 9. Open Questions & Clarifications

**1. Question Source & Validation:**
- ✅ **RESOLVED**: Câu hỏi từ **Crowdsource** (teacher/community upload)
- ✅ **RESOLVED**: **AI-powered validation** check chất lượng câu hỏi
- ✅ **RESOLVED**: Teacher có thể **chọn lọc, chỉnh sửa** câu hỏi trước khi upload
- Owner: Game Designer / Education Team

**2. Localization:**
- ✅ **RESOLVED**: Game support **Tiếng Việt + English**
- Questions DB structure: Mỗi câu có field `language: "VI" | "EN"`
- Loader: Load câu hỏi theo language setting của game
- Owner: Localization Lead
- Target resolution: Before Alpha

**3. Question Analytics & Auto-Balancing:**
- ✅ **RESOLVED**: Track statistics: câu nào hay sai nhất, quá dễ/khó
- ✅ **RESOLVED**: Tự động balance difficulty dựa trên analytics data
- Metrics: `answerSuccessRate`, `averageResponseTime`, `playerDifficultyRating`
- Auto-rebalance: Câu có successRate > 90% → downgrade difficulty; < 30% → upgrade difficulty
- Owner: Analytics Engineer / Game Designer
- Target resolution: Post-MVP (Analytics Engine)

**4. Offline Mode:**
- ✅ **RESOLVED**: Game **ALWAYS requires online** để validate answer on server
- Offline play: NOT supported
- Client must connect to server để submit answer
- Owner: Technical Director
- Implication: Networking System là CRITICAL dependency
