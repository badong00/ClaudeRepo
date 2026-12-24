class_name Btn
extends Button
## 손에 닿는 느낌이 있는 버튼. 올리면 떠오르며 아래에 불빛이 번지고, 누르면 가라앉았다가 튀어 오른다.

static var sound := Callable()    # main.play
var glow := 0.0
var hot := false                  # 가장 중요한 버튼: 테두리가 숨 쉬듯 빛난다
var line := true
var cue := "click"
var time := 0.0
var _tw: Tween


func _init() -> void:
	offset_transform_enabled = true
	offset_transform_pivot_ratio = Vector2(0.5, 0.5)
	mouse_filter = MOUSE_FILTER_PASS


func _ready() -> void:
	mouse_entered.connect(func(): _to(1.0, 1.0))
	mouse_exited.connect(func(): _to(0.0, 1.0))
	button_down.connect(func(): _to(1.0, 0.965, 0.05))
	button_up.connect(func(): _spring())
	pressed.connect(func():
		if sound.is_valid() and cue != "":
			sound.call(cue))
	set_process(hot)


func _to(g: float, s: float, sec := 0.14) -> void:
	if disabled or not is_inside_tree():
		return
	if _tw:
		_tw.kill()
	_tw = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tw.tween_method(func(v: float):
		glow = v
		queue_redraw(), glow, g, sec)
	_tw.tween_property(self, "offset_transform_scale", Vector2(s, s), sec)


func _spring() -> void:
	if not is_inside_tree():
		return
	if _tw:
		_tw.kill()
	_tw = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tw.tween_property(self, "offset_transform_scale", Vector2.ONE, 0.22)


func _process(dt: float) -> void:
	time += dt
	queue_redraw()


func _draw() -> void:
	if disabled:
		return
	if hot:
		var k := 0.5 + 0.5 * sin(time * 3.2)
		for i in 3:
			var q := Iron.shape(Rect2(Vector2.ZERO, size).grow(1.5 + i * 2.2), 8)
			q.append(q[0])
			draw_polyline(q, Color(1, 0.62, 0.25, (0.34 - i * 0.1) * (0.35 + 0.65 * k)), 2.0, true)
	if glow > 0.01 and line:
		var half := size.x * 0.46 * glow
		var y := size.y - 2.5
		var c := Color(1, 0.72, 0.36)
		draw_polygon(PackedVector2Array([Vector2(size.x / 2 - half, y), Vector2(size.x / 2, y - 1.6), Vector2(size.x / 2 + half, y), Vector2(size.x / 2, y + 1.6)]),
			PackedColorArray([Color(c, 0), Color(c, glow), Color(c, 0), Color(c, glow)]))
