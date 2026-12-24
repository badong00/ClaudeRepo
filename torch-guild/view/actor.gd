class_name Actor
extends Control
## 메뉴에서 움직이는 도트 하나

var id := "fighter"
var anim := "idle"
var t := 0.0
var zoom := 1.0


static func make(p_id: String, size: Vector2, p_anim := "idle", p_zoom := 1.0) -> Actor:
	var a := Actor.new()
	a.id = p_id
	a.anim = p_anim
	a.zoom = p_zoom
	a.custom_minimum_size = size
	a.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return a


func _process(dt: float) -> void:
	t += dt
	queue_redraw()


func _draw() -> void:
	var s := Art.sheet(id)
	var a: Dictionary = s.anims[anim]
	var k: float = s.scale * zoom
	var at := Vector2(size.x / 2, size.y - 12)
	draw_set_transform(at, 0, Vector2(1, 0.3))
	draw_circle(Vector2.ZERO, 12 * k, Color(0, 0, 0, 0.35))
	draw_set_transform(Vector2.ZERO)
	draw_texture_rect_region(s.tex, Rect2(at - Vector2(s.foot[0], s.foot[1]) * k, Vector2(s.w, s.h) * k),
		Art.frame_rect(s, anim, int(t * a.fps) % int(a.n)))
