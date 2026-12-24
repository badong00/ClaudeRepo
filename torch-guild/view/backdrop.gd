class_name Backdrop
extends Control
## 던전 배경. 지역 색으로 벽돌과 바닥을 그린다.

var color := Color("2c3b2a")
var cond := "none"
var salt := 1


func setup(p_color: String, p_cond: String, p_salt: int) -> void:
	color = Color(p_color)
	cond = p_cond
	salt = p_salt
	queue_redraw()


func _draw() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = salt
	var horizon := 300.0
	draw_rect(Rect2(Vector2.ZERO, size), color.darkened(0.55))
	for y in range(64, int(horizon), 32):
		var off := 32 if (y / 32) % 2 else 0
		for x in range(-off, int(size.x), 64):
			var k := r.randf_range(-0.08, 0.1)
			var c := color.lightened(k) if k > 0 else color.darkened(-k)
			draw_rect(Rect2(x + 2, y + 2, 60, 28), c.darkened(0.25))
			draw_rect(Rect2(x + 2, y + 2, 60, 4), c.darkened(0.08))
	for x in range(110, int(size.x), 353):
		draw_rect(Rect2(x, 64, 58, horizon - 60), color.darkened(0.1))
		draw_rect(Rect2(x + 40, 64, 18, horizon - 60), color.darkened(0.4))
		draw_rect(Rect2(x - 8, horizon - 22, 74, 22), color.lightened(0.08))
	draw_rect(Rect2(0, horizon, size.x, size.y - horizon), color.darkened(0.3))
	var y := horizon
	var h := 26.0
	while y < size.y:
		var w := h * 3.4
		var x := -w * r.randf()
		while x < size.x:
			var k := r.randf_range(0.18, 0.32)
			draw_rect(Rect2(x + 2, y + 2, w - 4, h - 4), color.darkened(k))
			if r.randf() < 0.12:
				draw_rect(Rect2(x + w * 0.3, y + h * 0.4, w * 0.25, 4), color.darkened(0.5))
			x += w
		y += h
		h += 7
	draw_rect(Rect2(0, horizon, size.x, 6), color.darkened(0.6))
	match cond:
		"flood":
			for i in 60:
				var p := Vector2(r.randf() * size.x, r.randf_range(horizon + 14, size.y))
				draw_rect(Rect2(p, Vector2(r.randf_range(40, 150), 4)), Color(0.55, 0.8, 1, 0.28))
			draw_rect(Rect2(0, horizon, size.x, size.y), Color(0.2, 0.45, 0.7, 0.25))
		"dark":
			draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0.04, 0.42))
		"curse":
			for i in 26:
				var p := Vector2(r.randf() * size.x, r.randf_range(horizon + 10, size.y))
				draw_rect(Rect2(p, Vector2(28, 4)), Color(0.8, 0.35, 1, 0.45))
				draw_rect(Rect2(p + Vector2(12, -8), Vector2(4, 20)), Color(0.8, 0.35, 1, 0.45))
		"cold":
			for i in 220:
				draw_rect(Rect2(r.randf() * size.x, r.randf() * size.y, 4, 4), Color(0.9, 0.97, 1, 0.5))
