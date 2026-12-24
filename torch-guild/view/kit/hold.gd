class_name Hold
extends Btn
## 길게 눌러야 되는 버튼. 되돌릴 수 없는 일에 쓴다.

signal held
signal tapped
var need := 0.75
var fill := 0.0
var down := false
var done := false       # 이번 누름은 이미 끝까지 채웠다
var paint := Color("e0762f")


func _ready() -> void:
	super()
	button_down.connect(func():
		down = true
		done = false)
	button_up.connect(func():
		if not done and fill > 0:
			tapped.emit()
		down = false)
	set_process(true)


func _process(dt: float) -> void:
	super(dt)
	if disabled:
		return
	var was := fill
	fill = clampf(fill + (dt / need if down else -dt * 3.5), 0, 1)
	if fill >= 1.0 and was < 1.0:
		down = false
		done = true
		held.emit()


func _draw() -> void:
	super()
	if fill > 0:
		var r := Rect2(3, 3, (size.x - 6) * fill, size.y - 6)
		draw_rect(r, Color(paint, 0.42))
		draw_rect(Rect2(r.end.x - 3, 3, 3, size.y - 6), Color(1, 0.86, 0.6))
