## CharacterProfile — Static data provider cho 3 roles trong StrategyQuest.
## Cung cấp lore text (VI/EN), display names, và portrait path builder.
## Không phải node — chỉ dùng static methods, không cần instantiate.
class_name CharacterProfile

# ---------------------------------------------------------------------------
# Constants
# ---------------------------------------------------------------------------

## Danh sách role hợp lệ. "scholar" là fallback mặc định.
const VALID_ROLES: Array[String] = ["scholar", "warrior", "mage"]

## Fallback khi role_id không hợp lệ.
const FALLBACK_ROLE: String = "scholar"

## Base path cho portrait placeholder. Convention: portrait_{role}_{team}.png
## Ví dụ: res://assets/art/ui/portraits/placeholder/portrait_scholar_red.png
const PORTRAIT_BASE_PATH: String = "res://assets/art/ui/portraits/placeholder/"

## Fallback portrait khi file không tồn tại.
const PORTRAIT_FALLBACK: String = "res://assets/art/ui/portraits/placeholder/portrait_scholar_red.png"

## Tên màu team dùng trong filename portrait (khớp với asset naming convention của Art Director).
const TEAM_COLOR_NAMES: Dictionary = {
	GameState.TeamID.RED:    "red",
	GameState.TeamID.BLUE:   "blue",
	GameState.TeamID.YELLOW: "yellow",
	GameState.TeamID.NONE:   "red",
}

## Bảng dữ liệu tĩnh cho từng role.
## Cấu trúc: role_id → { "name": { "VI": ..., "EN": ... }, "lore": { "VI": ..., "EN": ... } }
## Lore tối đa 150 ký tự mỗi ngôn ngữ.
const ROLE_DATA: Dictionary = {
	"scholar": {
		"name": {
			"VI": "Học Giả",
			"EN": "Scholar",
		},
		"lore": {
			"VI": "Người tri thức của đội, luôn chuẩn bị kỹ lưỡng trước mỗi trận đấu. Kiến thức sâu rộng giúp trả lời nhanh và chính xác mọi câu hỏi.",
			"EN": "The team's knowledge keeper, always prepared for battle. Broad expertise enables quick, accurate answers under pressure.",
		},
	},
	"warrior": {
		"name": {
			"VI": "Chiến Binh",
			"EN": "Warrior",
		},
		"lore": {
			"VI": "Tiên phong xung trận, Chiến Binh không ngại đối mặt với thử thách khó nhất. Tinh thần thép và phản xạ nhanh là vũ khí sắc bén nhất.",
			"EN": "First into the fray, the Warrior never backs down from the hardest challenges. Iron will and sharp reflexes are their greatest weapons.",
		},
	},
	"mage": {
		"name": {
			"VI": "Pháp Sư",
			"EN": "Mage",
		},
		"lore": {
			"VI": "Bậc thầy của phép thuật, Pháp Sư nắm giữ bí ẩn cổ đại. Trí tuệ sâu xa và sức mạnh huyền bí giúp vượt qua mọi câu đố khó nhất.",
			"EN": "A master of arcane arts, the Mage holds ancient secrets. Profound intellect and mystical power illuminate even the darkest questions.",
		},
	},
}

# ---------------------------------------------------------------------------
# Public API — Static Methods
# ---------------------------------------------------------------------------

## Trả về tên hiển thị của role theo ngôn ngữ.
## Fallback: "scholar" nếu role_id không hợp lệ; "VI" nếu lang không tồn tại.
static func get_role_display_name(role_id: String, lang: String = "VI") -> String:
	var safe_role := role_id if role_id in ROLE_DATA else FALLBACK_ROLE
	var names: Dictionary = (ROLE_DATA[safe_role] as Dictionary).get("name", {}) as Dictionary
	return names.get(lang, names.get("VI", safe_role)) as String


## Trả về lore text của role theo ngôn ngữ (tối đa 150 ký tự).
static func get_role_lore(role_id: String, lang: String = "VI") -> String:
	var safe_role := role_id if role_id in ROLE_DATA else FALLBACK_ROLE
	var lore: Dictionary = (ROLE_DATA[safe_role] as Dictionary).get("lore", {}) as Dictionary
	return lore.get(lang, lore.get("VI", "")) as String


## Build đường dẫn portrait theo convention portrait_{role_id}_{team_color}.png.
## Kiểm tra file tồn tại với ResourceLoader.exists() — trả về fallback nếu thiếu asset.
static func get_portrait_path(role_id: String, team_id: GameState.TeamID) -> String:
	var safe_role := role_id if role_id in VALID_ROLES else FALLBACK_ROLE
	var color_name: String = TEAM_COLOR_NAMES.get(team_id, "red") as String
	var path := PORTRAIT_BASE_PATH + "portrait_" + safe_role + "_" + color_name + ".png"
	if ResourceLoader.exists(path):
		return path
	return PORTRAIT_FALLBACK


## Kiểm tra role_id có hợp lệ không. Dùng khi validate GameState.players dict.
static func is_valid_role(role_id: String) -> bool:
	return role_id in VALID_ROLES
