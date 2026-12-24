class_name FX
extends Control
## 화면 전체에 걸친 움직임: 알림, 하루가 넘어감, 문이 닫히고 열림, 날아가는 동전, 번쩍임.

var main: Control
var plates: Array = []
var over: Control        # 화면을 막는 연출
var hurry := false


func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	z_index = 50


func wait(sec: float) -> void:
	await get_tree().create_timer(sec * (0.12 if hurry else 1.0)).timeout


# ---------- 알림 ----------

func toast(text: String, ic := "torch", tone := UI.GOLD) -> void:
	var p := UI.panel(UI.row([UI.icon("delve" if ic == "torch" else ic, 24, tone), UI.label(text, UI.TEXT, 20)], 12), "tip", 18, 10)
	p.offset_transform_enabled = true
	p.offset_transform_visual_only = true
	p.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(p)
	p.reset_size()
	plates = plates.filter(func(x): return is_instance_valid(x))
	for o in plates:
		o.create_tween().tween_property(o, "position:y", o.position.y - p.size.y - 8, 0.18).set_trans(Tween.TRANS_CUBIC)
	plates.append(p)
	p.position = Vector2(1262 - p.size.x, 700 - p.size.y)
	var tw := p.create_tween()
	tw.tween_property(p, "offset_transform_position", Vector2.ZERO, 0.32).from(Vector2(p.size.x + 40, 0)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(1.4 + text.length() * 0.05)
	tw.tween_property(p, "offset_transform_position", Vector2(p.size.x + 40, 0), 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_callback(p.queue_free)


# ---------- 짧은 효과 ----------

## 아이콘 몇 개가 한곳에서 다른 곳으로 날아간다.
func fly(ic: String, from: Vector2, to: Vector2, n := 6, c := UI.GOLD) -> void:
	for i in n:
		var t := UI.icon(ic, 26, c)
		t.position = from - Vector2(13, 13)
		add_child(t)
		var mid := from.lerp(to, 0.4) + Vector2(randf_range(-90, 90), randf_range(-120, -30))
		var tw := t.create_tween()
		tw.tween_interval(i * 0.045)
		tw.tween_method(func(k: float): t.position = from.lerp(mid, k).lerp(mid.lerp(to, k), k) - Vector2(13, 13), 0.0, 1.0, 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tw.tween_callback(t.queue_free)


## 불티가 튀는 고리
func burst(at: Vector2, c := UI.TORCH, n := 14, r := 90.0) -> void:
	var o := Control.new()
	o.position = at
	o.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(o)
	var bits := []
	for i in n:
		bits.append([Vector2.from_angle(TAU * i / n + randf() * 0.3), randf_range(0.5, 1.0), randf_range(2, 4.5)])
	var k := [0.0]
	o.draw.connect(func():
		var v: float = k[0]
		o.draw_arc(Vector2.ZERO, r * 0.8 * v, 0, TAU, 40, Color(c, (1 - v) * 0.7), 3, true)
		for b in bits:
			o.draw_circle(b[0] * r * b[1] * v, b[2] * (1 - v), Color(c.lightened(0.3), 1 - v), true, -1, true))
	var tw := o.create_tween()
	tw.tween_method(func(v: float):
		k[0] = v
		o.queue_redraw(), 0.0, 1.0, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_callback(o.queue_free)


func flash(c := Color(1, 0.9, 0.7, 0.5), sec := 0.3) -> void:
	var r := ColorRect.new()
	r.color = c
	r.set_anchors_preset(PRESET_FULL_RECT)
	r.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(r)
	var tw := r.create_tween()
	tw.tween_property(r, "color:a", 0.0, sec)
	tw.tween_callback(r.queue_free)


# ---------- 화면을 막는 연출 ----------

func _cover() -> Control:
	hurry = false
	var c := Control.new()
	c.set_anchors_preset(PRESET_FULL_RECT)
	c.mouse_filter = MOUSE_FILTER_STOP
	c.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed:
			hurry = true
			Engine.time_scale = maxf(Engine.time_scale, 1.0))
	add_child(c)
	over = c
	return c


## 하루가 넘어간다. lines: 밤사이 일어난 일
func night(day: int, next_: int, year: int, lines: Array) -> void:
	var c := _cover()
	var k := [0.0]
	c.draw.connect(func():
		var v: float = k[0]
		var a := sin(clampf(v, 0, 1) * PI)
		c.draw_rect(Rect2(0, 0, 1280, 720), Color(0.01, 0.01, 0.03, 0.72 * minf(1, a * 2)))
		var y := 360.0
		for i in 2:
			var h := 92.0 * minf(1, a * 1.6)
			c.draw_polygon(PackedVector2Array([Vector2(0, y - h), Vector2(1280, y - h), Vector2(1280, y + h), Vector2(0, y + h)]),
				PackedColorArray([Color("0c0b10"), Color("0c0b10"), Color("1c1613"), Color("1c1613")]))
			break
		for q in [-1, 1]:
			var h2: float = 92.0 * minf(1, a * 1.6) * q
			c.draw_rect(Rect2(640 - 640 * minf(1, a * 1.8), y + h2 - 1, 1280 * minf(1, a * 1.8), 2), UI.GOLD)
		# 달이 지고 해가 뜬다
		var arc := lerpf(PI * 1.12, -PI * 0.12, v)
		var o := Vector2(640, y + 30)
		c.draw_texture_rect(Art.icon("moon"), Rect2(o + Vector2(cos(arc) * 420, -sin(arc) * 100) - Vector2(17, 17), Vector2(34, 34)), false, Color(0.75, 0.82, 0.95, minf(1, a * 1.6)))
		var gl := Art.icon("glow")
		c.draw_texture_rect(gl, Rect2(0, y - 92, 1280, 184), false, Color(1, 0.5, 0.2, 0.22 * v * a)))
	var d := UI.head("%d일" % day, 58, UI.TEXT)
	d.offset_transform_enabled = true
	d.size = Vector2(300, 80)
	d.position = Vector2(490, 304)
	UI.center(d)
	c.add_child(d)
	var y_ := UI.center(UI.small("%d년" % year))
	y_.size = Vector2(300, 24)
	y_.position = Vector2(490, 392)
	c.add_child(y_)
	d.modulate.a = 0
	y_.modulate.a = 0
	var tw := c.create_tween()
	tw.tween_method(func(v: float):
		k[0] = v
		c.queue_redraw(), 0.0, 0.5, 0.2)
	tw.parallel().tween_property(d, "modulate:a", 1.0, 0.14)
	tw.parallel().tween_property(y_, "modulate:a", 1.0, 0.14)
	await wait(0.2)
	main.play("tab")
	var tr := d.create_tween()
	tr.tween_property(d, "offset_transform_position", Vector2(0, -34), 0.1).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tr.parallel().tween_property(d, "modulate:a", 0.0, 0.1)
	tr.tween_callback(func(): d.text = "%d일" % next_)
	tr.tween_property(d, "offset_transform_position", Vector2.ZERO, 0.2).from(Vector2(0, 34)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tr.parallel().tween_property(d, "modulate:a", 1.0, 0.12)
	await wait(0.34)
	if lines.size():
		var v := UI.col([], 3)
		v.position = Vector2(340, 466)
		v.size = Vector2(600, 0)
		c.add_child(v)
		for i in mini(5, lines.size()):
			var l := UI.center(UI.label(lines[i], UI.TEXT, 20))
			l.offset_transform_enabled = true
			v.add_child(l)
			var t2 := l.create_tween().set_parallel()
			t2.tween_property(l, "modulate:a", 1.0, 0.16).from(0.0)
			t2.tween_property(l, "offset_transform_position", Vector2.ZERO, 0.2).from(Vector2(0, 12))
			await wait(0.2)
		await wait(0.75)
		v.create_tween().tween_property(v, "modulate:a", 0.0, 0.14)
	if not is_instance_valid(c):
		return
	var t3 := c.create_tween()
	t3.tween_method(func(v2: float):
		k[0] = v2
		c.queue_redraw(), 0.5, 1.0, 0.2)
	t3.parallel().tween_property(d, "modulate:a", 0.0, 0.14)
	t3.parallel().tween_property(y_, "modulate:a", 0.0, 0.14)
	await wait(0.2)
	c.queue_free()


## 무거운 문이 닫히고, 그 사이에 화면을 바꾼 뒤, 다시 열린다.
func doors(name_: String, sub: String, mid: Callable, long := true) -> void:
	var c := _cover()
	var k := [0.0]
	c.draw.connect(func():
		for q in 2:
			var x: float = (-644.0 + 644.0 * k[0]) if q == 0 else (1284.0 - 644.0 * k[0])
			var r := Rect2(x, 0, 640, 720)
			c.draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, 0), r.end, Vector2(r.position.x, 720)]), PackedColorArray([Color("241a14"), Color("2e2119"), Color("17100d"), Color("110c0a")]))
			for i in 8:
				c.draw_rect(Rect2(x + i * 80, 0, 2.5, 720), Color(0, 0, 0, 0.55))
				c.draw_rect(Rect2(x + i * 80 + 3, 0, 1, 720), Color(1, 0.85, 0.6, 0.05))
			for y in [92, 556]:
				c.draw_rect(Rect2(x, y, 640, 72), Color("1b1a1d"))
				c.draw_rect(Rect2(x, y, 640, 2), Color("6a6058"))
				c.draw_rect(Rect2(x, y + 70, 640, 2), Color("0a090a"))
				for i in 8:
					var p := Vector2(x + 40 + i * 80, y + 36)
					c.draw_circle(p + Vector2(0, 2), 9, Color(0, 0, 0, 0.6), true, -1, true)
					c.draw_circle(p, 8, Color("5c544c"), true, -1, true)
					c.draw_circle(p - Vector2(2, 2.4), 3, Color("a89a86"), true, -1, true)
			var e: float = r.end.x - 10 if q == 0 else r.position.x
			c.draw_rect(Rect2(e, 0, 10, 720), Color("4a3a24"))
			c.draw_rect(Rect2(e + (9 if q == 0 else 0), 0, 1.5, 720), Color("c9a25a")))
	var t := UI.center(UI.head(name_, 60, UI.TEXT))
	t.size = Vector2(1280, 80)
	t.position = Vector2(0, 280)
	t.offset_transform_enabled = true
	t.offset_transform_pivot_ratio = Vector2(0.5, 0.5)
	t.modulate.a = 0
	c.add_child(t)
	var u := UI.center(UI.label(sub, UI.GOLD, 22))
	u.size = Vector2(1280, 40)
	u.position = Vector2(0, 372)
	u.modulate.a = 0
	c.add_child(u)
	main.play("door")
	var tw := c.create_tween()
	tw.tween_method(func(v: float):
		k[0] = v
		c.queue_redraw(), 0.0, 1.0, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await wait(0.42)
	mid.call()
	main.shake(7)
	if name_ != "":
		var t2 := t.create_tween().set_parallel()
		t2.tween_property(t, "modulate:a", 1.0, 0.3)
		t2.tween_property(t, "offset_transform_scale", Vector2.ONE, 0.9).from(Vector2(1.08, 1.08)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		t2.tween_property(u, "modulate:a", 1.0, 0.4).set_delay(0.3)
		await wait(1.5 if long else 0.7)
	else:
		await wait(0.1)
	if not is_instance_valid(c):
		return
	var t3 := c.create_tween()
	t3.tween_property(t, "modulate:a", 0.0, 0.12)
	t3.parallel().tween_property(u, "modulate:a", 0.0, 0.12)
	t3.tween_method(func(v: float):
		k[0] = v
		c.queue_redraw(), 1.0, 0.0, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	t3.tween_callback(c.queue_free)
	await wait(0.62)


## 밀랍 인장을 찍는다.
func seal(at: Vector2, done: Callable) -> void:
	var c := _cover()
	var s := TextureRect.new()
	s.texture = Art.icon("seal")
	s.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	s.size = Vector2(170, 170)
	s.position = at - Vector2(85, 85)
	s.modulate = Color(0.86, 0.2, 0.15, 0)
	s.pivot_offset = Vector2(85, 85)
	s.rotation = -0.18
	c.add_child(s)
	var tw := s.create_tween()
	tw.tween_property(s, "scale", Vector2.ONE, 0.2).from(Vector2(2.6, 2.6)).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(s, "modulate:a", 1.0, 0.12)
	await wait(0.2)
	main.play("stamp")
	main.shake(9)
	burst(at, Color("d8503a"), 18, 150)
	await wait(0.75)
	c.queue_free()
	done.call()
