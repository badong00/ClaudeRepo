class_name Actor
extends Control
## 메뉴에서 움직이는 인물 하나

var id := "fighter"
var anim := "idle"
var t := 0.0
var zoom := 1.0
var once := ""          # 한 번만 할 동작
var light := true


static func make(p_id: String, box: Vector2, p_anim := "idle", p_zoom := 1.0) -> Actor:
	var a := Actor.new()
	a.id = p_id
	a.anim = p_anim
	a.zoom = p_zoom
	a.custom_minimum_size = box
	a.mouse_filter = MOUSE_FILTER_IGNORE
	a.texture_filter = TEXTURE_FILTER_NEAREST
	a.t = randf() * 2
	return a


func act(what: String) -> void:
	once = what
	t = 0


func _process(dt: float) -> void:
	t += dt
	if once != "" and t * Art.sheet(id).anims[once].fps >= Art.sheet(id).anims[once].n:
		once = ""
		t = 0
	queue_redraw()


func _draw() -> void:
	var s := Art.sheet(id)
	var now := anim if once == "" else once
	var a: Dictionary = s.anims[now]
	var k: float = s.scale * zoom
	var at := Vector2(size.x / 2, size.y - 10 * zoom)
	if light:
		draw_texture_rect(Art.icon("glow"), Rect2(at - Vector2(70, 100) * zoom, Vector2(140, 130) * zoom), false, Color(1, 0.6, 0.28, 0.16))
	draw_set_transform(at, 0, Vector2(1, 0.28))
	draw_circle(Vector2.ZERO, 17 * k, Color(0, 0, 0, 0.45))
	draw_set_transform(Vector2.ZERO)
	draw_texture_rect_region(s.tex, Rect2(at - Vector2(s.foot[0], s.foot[1]) * k, Vector2(s.w, s.h) * k), Art.frame_rect(s, now, int(t * a.fps) % int(a.n)))
