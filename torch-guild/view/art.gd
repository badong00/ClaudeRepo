class_name Art
## 그림과 소리를 id로 찾는다. local_art/(따로 가져온 그림)가 있으면 그것을, 없으면 임시 그림을 쓴다.

const DIRS := ["res://local_art/", "res://assets/placeholder/"]
static var _sheets := {}
static var _sounds := {}


static func sheet(id: String) -> Dictionary:
	if _sheets.has(id):
		return _sheets[id]
	for d in DIRS:
		var info: Variant = null
		if FileAccess.file_exists(d + id + ".json"):
			info = JSON.parse_string(FileAccess.get_file_as_string(d + id + ".json"))
		var tex := _texture(d + id + ".png") if info != null else null
		if tex != null:
			info.tex = tex
			_sheets[id] = info
			return info
	push_error("그림이 없음: " + id)
	return sheet("slime")


## 편집기에서 가져오기(import)를 하지 않은 그림도 바로 읽는다.
static func _texture(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path)
	var file := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(file):
		return ImageTexture.create_from_image(Image.load_from_file(file))
	return null


static func frame_rect(info: Dictionary, anim: String, i: int) -> Rect2:
	var a: Dictionary = info.anims[anim]
	return Rect2(clampi(i, 0, int(a.n) - 1) * info.w, a.row * info.h, info.w, info.h)


static func portrait(id: String) -> Texture2D:
	var s := sheet(id)
	var t := AtlasTexture.new()
	t.atlas = s.tex
	t.region = Rect2(s.portrait[0], s.portrait[1], s.portrait[2], s.portrait[2])
	return t


static func sound(id: String) -> AudioStream:
	if not _sounds.has(id):
		_sounds[id] = load("res://assets/sfx/%s.wav" % id)
	return _sounds[id]
