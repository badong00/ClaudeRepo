class_name Radar
extends Control
## 능력 도형. 한 사람 또는 두 사람을 겹쳐 견준다.

const AXES := [["공세", {"best": 0.7, "crit": 0.3}], ["수비", {"guard": 0.6, "brv": 0.4}], ["체력", {"vit": 0.6, "str": 0.2, "sta": 0.2}],
	["기동", {"agi": 0.4, "spd": 0.35, "evade": 0.25}], ["판단", {"dec": 0.4, "cmp": 0.3, "pos": 0.3}], ["지도", {"ldr": 0.55, "team": 0.45}]]
var sets: Array = []     # [[값 6개, 색], ...]
var k := 0.0


static func read(w: World, h: Dictionary) -> Array:
	var at := func(key: String) -> float:
		var r := People.seen(w, h, key)
		return 0.0 if r.is_empty() else (r[0] + r[1]) / 2.0
	var out := []
	for a in AXES:
		var v := 0.0
		for p in a[1]:
			v += a[1][p] * (maxf(maxf(at.call("skill"), at.call("aim")), at.call("spell")) if p == "best" else at.call(p))
		out.append(v)
	return out


static func make(p_sets: Array, px := 210) -> Radar:
	var r := Radar.new()
	r.sets = p_sets
	r.custom_minimum_size = Vector2(px + 40, px)
	r.mouse_filter = MOUSE_FILTER_IGNORE
	return r


func _ready() -> void:
	create_tween().tween_method(func(v: float):
		k = v
		queue_redraw(), 0.0, 1.0, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _draw() -> void:
	var c := size / 2 + Vector2(0, 4)
	var top := clampf(UI.mid * 2.1, 9, 20)      # 지금 리그에 맞춘 크기
	var R := minf(size.x / 2 - 34, size.y / 2 - 20)
	var at := func(i: int, v: float) -> Vector2: return c + Vector2.from_angle(-PI / 2 + i * TAU / 6) * R * v
	for ring in 4:
		var p := PackedVector2Array()
		for i in 7:
			p.append(at.call(i % 6, (ring + 1) / 4.0))
		if ring == 3:
			draw_colored_polygon(p.slice(0, 6), Color(0, 0, 0, 0.35))
		draw_polyline(p, Color(1, 0.9, 0.7, 0.1 + 0.05 * ring), 1.0, true)
	for i in 6:
		draw_line(c, at.call(i, 1.0), Color(1, 0.9, 0.7, 0.09), 1.0, true)
	for s in sets:
		var p := PackedVector2Array()
		for i in 6:
			p.append(at.call(i, maxf(0.04, pow(clampf(s[0][i] / top, 0, 1), 0.8) * k)))
		draw_colored_polygon(p, Color(s[1], 0.22))
		p.append(p[0])
		draw_polyline(p, s[1], 2.0, true)
		for i in 6:
			draw_circle(p[i], 3, s[1], true, -1, true)
	var f := get_theme_default_font()
	for i in 6:
		var t: String = AXES[i][0]
		var q: Vector2 = at.call(i, 1.0) + Vector2.from_angle(-PI / 2 + i * TAU / 6) * 18
		draw_string(f, q + Vector2(-16, 6), t, HORIZONTAL_ALIGNMENT_CENTER, 32, 16, Color("a89e90"))
