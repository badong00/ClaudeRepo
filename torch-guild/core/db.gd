class_name DB
## 데이터 표. data/*.json 을 한 번만 읽는다.

static var classes := {}
static var class_list: Array = []
static var monsters := {}
static var world := {}

const ROLE_NAME := {"tank": "탱커", "melee": "근접", "ranged": "원거리", "magic": "마법",
	"summon": "소환", "healer": "치유", "support": "지원", "control": "제어"}
const FAR_ROLES := ["ranged", "magic", "summon", "control"]


static func boot() -> void:
	if not classes.is_empty():
		return
	class_list = _read("res://data/classes.json")
	for c in class_list:
		classes[c.id] = c
	for m in _read("res://data/monsters.json"):
		monsters[m.id] = m
	world = _read("res://data/world.json")


static func _read(path: String) -> Variant:
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	assert(v != null, "데이터를 읽지 못함: " + path)
	return _ints(v)


## JSON 숫자는 모두 float로 읽히므로, 정수 값은 int로 되돌린다.
static func _ints(v: Variant) -> Variant:
	if v is float and v == floorf(v):
		return int(v)
	if v is Array:
		for i in v.size():
			v[i] = _ints(v[i])
	elif v is Dictionary:
		for k in v:
			v[k] = _ints(v[k])
	return v


static func region(id: String) -> Dictionary:
	for r in world.regions:
		if r.id == id:
			return r
	return {}
