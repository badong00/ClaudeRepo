class_name Gauge
extends Control
## 막대. 값이 바뀌면 밝은 부분이 먼저 움직이고, 잔상이 뒤따라 온다.

static var last := {}
var value := 0.0
var shown := 0.0
var trail := 0.0
var top := 100.0
var color := Color.WHITE
var key := ""
var mark := -1.0      # 눈금 표시


static func make(v: float, p_top: float, c: Color, h := 10, p_key := "", p_mark := -1.0) -> Gauge:
	var g := Gauge.new()
	g.top = maxf(0.001, p_top)
	g.color = c
	g.key = p_key
	g.mark = p_mark
	g.custom_minimum_size = Vector2(40, h)
	g.size_flags_vertical = SIZE_SHRINK_CENTER
	g.mouse_filter = MOUSE_FILTER_IGNORE
	g.value = v
	g.shown = last.get(p_key, 0.0) if p_key != "" else v
	g.trail = g.shown
	if p_key != "":
		last[p_key] = v
	return g


func set_value(v: float) -> void:
	if not is_equal_approx(v, value):
		value = v
		set_process(true)


func _process(dt: float) -> void:
	shown = lerpf(shown, value, 1.0 - exp(-dt * 11))
	trail = lerpf(trail, value, 1.0 - exp(-dt * 3.2)) if trail > value else shown
	if absf(shown - value) < top * 0.001 and absf(trail - value) < top * 0.002:
		shown = value
		trail = value
		set_process(false)
	queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r, Color("0a090b"))
	var i := r.grow(-1.5)
	var w := i.size.x
	if trail > shown:
		draw_rect(Rect2(i.position, Vector2(w * clampf(trail / top, 0, 1), i.size.y)), Color(1, 0.93, 0.8, 0.6))
	var f := Rect2(i.position, Vector2(w * clampf(shown / top, 0, 1), i.size.y))
	if f.size.x > 0.5:
		draw_polygon(PackedVector2Array([f.position, Vector2(f.end.x, f.position.y), f.end, Vector2(f.position.x, f.end.y)]),
			PackedColorArray([color.lightened(0.16), color.lightened(0.16), color.darkened(0.3), color.darkened(0.3)]))
		draw_rect(Rect2(f.end.x - 1.5, f.position.y, 1.5, f.size.y), color.lightened(0.55))
	if mark >= 0:
		draw_rect(Rect2(i.position.x + w * clampf(mark / top, 0, 1) - 1, -1, 2, size.y + 2), Color("ddd3c2"))
	draw_rect(r, Color(0.36, 0.32, 0.28), false, 1.0)
