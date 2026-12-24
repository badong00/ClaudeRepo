class_name Stage
extends Control
## 배경: 미리 그린 풍경 위에 횃불의 일렁임, 안개, 불티나 눈을 얹는다.

var id := "hall"
var cond := "none"
var dim := 1.0
var time := 0.0
var bits: Array = []
var add: Control
var rng := RandomNumberGenerator.new()


static func make(p_id: String, p_dim := 1.0, p_cond := "none") -> Stage:
	var s := Stage.new()
	s.id = p_id
	s.dim = p_dim
	s.cond = p_cond
	s.set_anchors_preset(PRESET_FULL_RECT)
	s.mouse_filter = MOUSE_FILTER_IGNORE
	return s


func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	add = Control.new()
	add.texture_filter = TEXTURE_FILTER_LINEAR
	add.set_anchors_preset(PRESET_FULL_RECT)
	add.mouse_filter = MOUSE_FILTER_IGNORE
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	add.material = m
	add.draw.connect(_glow)
	add_child(add)
	for i in 44 if cond == "cold" else 26:
		bits.append({"p": Vector2(rng.randf() * 1280, rng.randf() * 720), "v": rng.randf_range(0.5, 1.3), "s": rng.randf_range(0, TAU)})


func change(p_id: String, p_cond: String) -> void:
	id = p_id
	cond = p_cond
	queue_redraw()


func _process(dt: float) -> void:
	time += dt
	for b in bits:
		if cond == "cold":
			b.p += Vector2(-60 + 30 * sin(time + b.s), 95) * b.v * dt
		else:
			b.p += Vector2(14 * sin(time * 1.3 + b.s), -34) * b.v * dt
		if b.p.y < -8:
			b.p = Vector2(rng.randf() * 1280, 728)
		elif b.p.y > 730:
			b.p = Vector2(rng.randf() * 1400, -6)
	add.queue_redraw()


func _draw() -> void:
	draw_texture_rect(Art.scene(id), Rect2(0, 0, 1280, 720), false, Color(dim, dim, dim))
	match cond:
		"dark":
			draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0.02, 0.5))
		"flood":
			draw_rect(Rect2(0, 330, 1280, 390), Color(0.16, 0.36, 0.44, 0.3))
		"curse":
			draw_rect(Rect2(0, 0, 1280, 720), Color(0.2, 0.02, 0.24, 0.24))
		"cold":
			draw_rect(Rect2(0, 0, 1280, 720), Color(0.4, 0.55, 0.75, 0.08))


func _glow() -> void:
	var g := Art.icon("glow")
	for i in Art.lights(id).size():
		var l: Array = Art.lights(id)[i]
		var k := 0.8 + 0.12 * sin(time * 7.3 + i * 2.1) + 0.1 * sin(time * 17.0 + i * 5.7)
		var r: float = l[2] * (1.0 + 0.06 * sin(time * 9 + i))
		var c := Color(l[3])
		add.draw_texture_rect(g, Rect2(l[0] - r, l[1] - r, r * 2, r * 2), false, Color(c, 0.3 * k * dim))
		if l[4] in ["torch", "fire"]:
			var big := 1.0 if l[4] == "torch" else 2.4
			for q in 5:
				var t := fposmod(time * (1.5 + q * 0.17) + q * 0.21, 1.0)
				var p := Vector2(l[0] + sin(time * 6 + q * 1.9) * 3 * big * (1 - t), l[1] - 4 - t * 24 * big)
				var s := (15.0 - 11 * t) * big
				add.draw_texture_rect(g, Rect2(p - Vector2(s, s * 1.4), Vector2(s * 2, s * 2.8)), false, Color(c.lerp(Color(1, 0.95, 0.7), 0.5 - 0.4 * t), (0.75 - 0.6 * t) * dim))
	var fog := Art.icon("fog")
	for i in 2:
		var x := fposmod(time * (9 + i * 7) + i * 400, 1536.0)
		for q in 2:
			add.draw_texture_rect(fog, Rect2(x - 1536 * (1 - q), 270 + i * 120, 1536, 260), false, Color(0.55, 0.6, 0.7, (0.11 if cond != "flood" else 0.18) * dim))
	for b in bits:
		var c := Color(0.85, 0.93, 1, 0.55) if cond == "cold" else (Color(0.85, 0.4, 1, 0.5) if cond == "curse" else Color(1, 0.55, 0.22, 0.5))
		var a := 0.6 + 0.4 * sin(time * 5 + b.s)
		add.draw_rect(Rect2(b.p, Vector2(3, 3) * b.v), Color(c, c.a * a * dim))
