class_name Count
extends Label
## 숫자가 굴러가는 글자. 같은 key의 지난 값에서 새 값으로 올라간다.

static var last := {}
var fmt: Callable
var from := 0.0
var to := 0.0
var delay := 0.0


static func make(key: String, v: float, p_fmt: Callable, color: Color, px := 21, start := NAN) -> Count:
	var l := Count.new()
	l.fmt = p_fmt
	l.from = last.get(key, v) if is_nan(start) else start
	l.to = v
	last[key] = v
	l.text = p_fmt.call(v)
	l.add_theme_color_override("font_color", color)
	l.add_theme_font_size_override("font_size", px)
	l.mouse_filter = MOUSE_FILTER_IGNORE
	l.offset_transform_enabled = true
	l.offset_transform_pivot_ratio = Vector2(0.5, 0.5)
	return l


func _ready() -> void:
	if is_equal_approx(from, to):
		return
	text = fmt.call(from)
	var base := get_theme_color("font_color")
	var tw := create_tween()
	if delay > 0:
		tw.tween_interval(delay)
	tw.tween_method(func(v: float): text = fmt.call(v), from, to, 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_method(func(c: Color): add_theme_color_override("font_color", c), Color("a8d080") if to > from else Color("ff7a60"), base, 1.0)
	tw.parallel().tween_property(self, "offset_transform_scale", Vector2.ONE, 0.4).from(Vector2(1.18, 1.18)).set_trans(Tween.TRANS_BACK)
