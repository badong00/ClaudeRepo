class_name Graph
extends Control
## 선 그래프. 왼쪽부터 그려지며 나타난다. lines: [[값들, 색, 이름], ...]

var lines: Array = []
var lo := 0.0
var hi := 1.0
var split := false       # 두 값의 우세를 위아래로 채운다 (전투 흐름)
var marks: Array = []    # [자리(0~1), 글자]
var k := 0.0


static func make(p_lines: Array, h := 130, p_lo := NAN, p_hi := NAN) -> Graph:
	var g := Graph.new()
	g.lines = p_lines
	g.custom_minimum_size = Vector2(100, h)
	g.mouse_filter = MOUSE_FILTER_IGNORE
	var a := INF
	var b := -INF
	for l in p_lines:
		for v in l[0]:
			a = minf(a, v)
			b = maxf(b, v)
	g.lo = p_lo if not is_nan(p_lo) else a - maxf(1, (b - a) * 0.15)
	g.hi = p_hi if not is_nan(p_hi) else b + maxf(1, (b - a) * 0.15)
	return g


func _ready() -> void:
	create_tween().tween_method(func(v: float):
		k = v
		queue_redraw(), 0.0, 1.0, 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _draw() -> void:
	var f := get_theme_default_font()
	var r := Rect2(38, 6, size.x - 44, size.y - 14)
	draw_rect(r, Color(0, 0, 0, 0.32))
	if not split:
		for i in 3:
			var v := lerpf(lo, hi, i / 2.0)
			var y := lerpf(r.end.y, r.position.y, i / 2.0)
			draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), Color(1, 0.9, 0.7, 0.1), 1)
			draw_string(f, Vector2(0, y + 6), str(roundi(v)), HORIZONTAL_ALIGNMENT_RIGHT, 32, 15, Color("8c8378"))
	for m in marks:
		var x: float = lerpf(r.position.x, r.end.x, m[0])
		draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), Color(1, 0.9, 0.7, 0.18), 1)
	if split:
		_flow(r)
		return
	for l in lines:
		var vs: Array = l[0]
		if vs.size() < 2:
			if vs.size() == 1:
				draw_circle(Vector2(r.position.x + 4, lerpf(r.end.y, r.position.y, (vs[0] - lo) / (hi - lo))), 3, l[1])
			continue
		var p := PackedVector2Array()
		for i in vs.size():
			var t := i / float(vs.size() - 1)
			if t > k:
				break
			p.append(Vector2(lerpf(r.position.x, r.end.x, t), lerpf(r.end.y, r.position.y, clampf((vs[i] - lo) / (hi - lo), 0, 1))))
		if p.size() > 1:
			draw_polyline(p, l[1], 2.2, true)
			draw_circle(p[-1], 3.4, l[1], true, -1, true)


## 위는 우리, 아래는 상대의 우세
func _flow(r: Rect2) -> void:
	var a: Array = lines[0][0]
	var b: Array = lines[1][0]
	var mid := r.get_center().y
	var n := mini(a.size(), b.size())
	for i in n:
		var t := i / float(maxi(1, n - 1))
		if t > k:
			break
		var d := clampf((a[i] - b[i]) / 700.0, -1, 1)
		var w := maxf(2, r.size.x / n - 1)
		var h: float = absf(d) * r.size.y * 0.48
		draw_rect(Rect2(r.position.x + t * (r.size.x - w), mid - h if d > 0 else mid, w, h), lines[0][1] if d > 0 else lines[1][1])
	draw_line(Vector2(r.position.x, mid), Vector2(r.end.x, mid), Color("8c8378"), 1)
