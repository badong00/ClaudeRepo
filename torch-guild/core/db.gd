class_name DB
## 데이터 표. data/*.json 을 한 번만 읽는다.

static var classes := {}
static var class_list: Array = []
static var monsters := {}
static var world := {}
static var manage := {}
static var _attr := {}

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
	manage = _read("res://data/manage.json")
	for a in manage.attrs:
		_attr[a.id] = a
	People.boot()


static func attr(id: String) -> Dictionary:
	return _attr[id]


## 받침에 맞는 조사를 붙인다: j("카엘", "이/가") → "카엘이"
static func j(word: String, pair: String) -> String:
	var two := pair.split("/")
	var c := word.unicode_at(word.length() - 1) if word != "" else 0
	var last := (c - 0xAC00) % 28 if c >= 0xAC00 and c <= 0xD7A3 else 0
	if pair == "으로/로" and last == 8:
		last = 0
	return word + (two[0] if last else two[1])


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
