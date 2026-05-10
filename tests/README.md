# Tests

## Cài đặt GUT (Godot Unit Test)

1. Tải GUT từ AssetLib trong Godot Editor (tìm "GUT")  
   hoặc: https://github.com/bitwes/Gut/releases (tải file .zip)
2. Giải nén vào `tests/addons/gut/`
3. Trong Project Settings → Plugins → bật GUT

## Chạy tests

```
# Trong Godot Editor:
Scene → Run → tests/gut_runner.tscn
```

## Cấu trúc

```
tests/
├── addons/gut/          ← GUT plugin (cài thủ công)
├── unit/
│   └── test_question_database.gd
└── gut_runner.tscn      ← Scene chạy tất cả tests
```
