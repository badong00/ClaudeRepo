class_name Crest
extends Control
## 길드 문장. 길드 번호로 색, 무늬, 상징이 정해진다.

const FIELD := ["6a2420", "24405e", "2f4a30", "5a4a22", "3e2c52", "23464a", "54303c", "3a3a40"]
const METAL := ["c9a25a", "b9bcc4", "d8ccb0", "a8683a"]
const CHARGE := ["wolf", "tower", "crown", "raven", "moon", "anvil", "tactics", "star", "skull", "bolt"]
var no := 0
var mine := false


static func make(id: int, px := 40, p_mine := false) -> Crest:
	var c := Crest.new()
	c.no = id
	c.mine = p_mine
	c.custom_minimum_size = Vector2(px * 0.86, px)
	c.size_flags_vertical = SIZE_SHRINK_CENTER
	c.mouse_filter = MOUSE_FILTER_IGNORE
	return c


func _draw() -> void:
	var u := size.y / 40.0
	var o := Vector2(size.x / 2, 0)
	var h := absi(hash(no * 7919 + 13))
	var f := Color("7a3a1c" if mine else FIELD[h % 8])
	var f2 := Color("1d1815") if mine else Color(FIELD[(h / 8 + 3) % 8]).darkened(0.25)
	var m := Color("e2b866" if mine else METAL[(h / 64) % 4])
	var p := PackedVector2Array()
	for a in [[-16, 3], [0, 0.6], [16, 3], [16, 17]]:
		p.append(o + Vector2(a[0], a[1]) * u)
	for i in range(1, 9):
		p.append(o + Vector2(16 * cos(i * PI / 18), 17 + 21 * sin(i * PI / 18)) * u)
	p.append(o + Vector2(0, 39) * u)
	for i in range(8, 0, -1):
		p.append(o + Vector2(-16 * cos(i * PI / 18), 17 + 21 * sin(i * PI / 18)) * u)
	p.append(o + Vector2(-16, 17) * u)
	draw_colored_polygon(p, f)
	var cutter: PackedVector2Array
	match (h / 256) % 5:
		0:
			cutter = PackedVector2Array([o, o + Vector2(20, 0) * u, o + Vector2(20, 42) * u, o + Vector2(0, 42) * u])
		1:
			cutter = PackedVector2Array([o + Vector2(-20, 26) * u, o + Vector2(20, -2) * u, o + Vector2(20, 12) * u, o + Vector2(-20, 40) * u])
		2:
			cutter = PackedVector2Array([o + Vector2(-20, -2) * u, o + Vector2(20, -2) * u, o + Vector2(20, 11) * u, o + Vector2(-20, 11) * u])
		3:
			cutter = PackedVector2Array([o + Vector2(-20, 42) * u, o + Vector2(0, 16) * u, o + Vector2(20, 42) * u])
		_:
			cutter = PackedVector2Array([o + Vector2(-6, -2) * u, o + Vector2(6, -2) * u, o + Vector2(6, 42) * u, o + Vector2(-6, 42) * u])
	for q in Geometry2D.intersect_polygons(p, cutter):
		draw_colored_polygon(q, f2)
	var t := Art.icon("delve" if mine else CHARGE[(h / 1280) % CHARGE.size()])
	var s := 20.0 * u
	draw_texture_rect(t, Rect2(o + Vector2(-s / 2, 9 * u + 1.2 * u), Vector2(s, s)), false, Color(0, 0, 0, 0.55))
	draw_texture_rect(t, Rect2(o + Vector2(-s / 2, 9 * u), Vector2(s, s)), false, m)
	p.append(p[0])
	draw_polyline(p, Color("0c0a0b"), 3.4 * maxf(0.7, u), true)
	draw_polyline(p, m, 1.5 * maxf(0.7, u), true)
