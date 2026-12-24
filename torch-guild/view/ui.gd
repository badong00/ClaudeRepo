class_name UI
## 화면 부품. 색과 크기를 한곳에서 정한다.

const BG := Color("17141c")
const PANEL := Color("241f2c")
const PANEL2 := Color("312a3b")
const EDGE := Color("4a4058")
const TEXT := Color("efe7d8")
const DIM := Color("a99fb0")
const TORCH := Color("ffb347")
const GOOD := Color("8fd66f")
const BAD := Color("ff7a66")
const BLUE := Color("7fc4ff")
const RARE := [Color("c9c4cf"), Color("7fc4ff"), Color("d49bff"), Color("ffb347")]


static func theme() -> Theme:
	var t := Theme.new()
	t.default_font = load("res://assets/fonts/fusion-pixel-12px-proportional-ko.otf")
	t.default_font_size = 24
	t.set_color("font_color", "Label", TEXT)
	for st in [["normal", PANEL2, EDGE], ["hover", Color("40364d"), TORCH], ["pressed", Color("1d1824"), TORCH], ["disabled", Color("211d28"), Color("332c3d")]]:
		t.set_stylebox(st[0], "Button", box(st[1], st[2], 10, 6))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", Color("6f6678"))
	t.set_stylebox("normal", "LineEdit", box(BG, EDGE, 12, 8))
	t.set_stylebox("focus", "LineEdit", box(BG, TORCH, 12, 8))
	t.set_constant("separation", "HBoxContainer", 10)
	t.set_constant("separation", "VBoxContainer", 8)
	t.set_stylebox("panel", "PanelContainer", box(PANEL, EDGE, 14, 12))
	return t


static func box(bg: Color, edge: Color, px := 12, py := 10, w := 2) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = bg
	b.border_color = edge
	b.set_border_width_all(w)
	b.content_margin_left = px
	b.content_margin_right = px
	b.content_margin_top = py
	b.content_margin_bottom = py
	b.anti_aliasing = false
	return b


static func label(text: String, color := TEXT, size := 24, wrap := false) -> Label:
	var l := Label.new()
	l.text = keep_words(text) if wrap else text
	l.add_theme_color_override("font_color", color)
	l.add_theme_font_size_override("font_size", size)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


static func button(text: String, act: Callable, on := true, main := false) -> Button:
	var b := Button.new()
	b.text = text
	b.disabled = not on
	b.custom_minimum_size.y = 48
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	if main and on:
		b.add_theme_stylebox_override("normal", box(Color("8a4b1f"), TORCH, 16, 6))
		b.add_theme_stylebox_override("hover", box(Color("a85d28"), Color("ffe0a8"), 16, 6))
	b.pressed.connect(act)
	return b


static func row(kids: Array, sep := 10) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for k in kids:
		if k is Label:
			k.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(k)
	return h


static func col(kids: Array, sep := 8) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for k in kids:
		v.add_child(k)
	return v


static func panel(kid: Control, bg := PANEL, edge := EDGE) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(bg, edge, 14, 12))
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	p.add_child(kid)
	return p


static func titled(title: String, kids: Array, sep := 8) -> PanelContainer:
	return panel(col([label(title, TORCH)] + kids, sep))


static func grow(c: Control, ratio := 1.0) -> Control:
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_stretch_ratio = ratio
	return c


static func fill(c: Control) -> Control:
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return c


static func gap() -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return grow(c)


static func scroll(kid: Control) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_right", 10)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(grow(kid))
	s.add_child(grow(m))
	return fill(grow(s))


static func fixed(l: Control, w: int, right := false) -> Control:
	l.custom_minimum_size.x = w
	if l is Label:
		l.clip_text = true
		if right:
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return l


static func face(id: String, size := 64) -> TextureRect:
	var t := TextureRect.new()
	t.texture = Art.portrait(id)
	t.custom_minimum_size = Vector2(size, size)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


static func bar(value: float, top: float, color: Color, h := 12) -> ProgressBar:
	var p := ProgressBar.new()
	p.max_value = maxf(1, top)
	p.value = value
	p.show_percentage = false
	p.custom_minimum_size = Vector2(60, h)
	p.add_theme_stylebox_override("background", box(Color("120f16"), Color("120f16"), 0, 0))
	p.add_theme_stylebox_override("fill", box(color, Color("120f16"), 0, 0))
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


## 한글은 글자마다 줄이 바뀔 수 있어서, 낱말 안에 줄바꿈 금지 문자(U+2060)를 넣어 낱말째 넘긴다.
static func keep_words(text: String) -> String:
	var out := PackedStringArray()
	for word in text.split(" "):
		out.append("\u2060".join(word.split("")) if word.length() < 14 else word)
	return " ".join(out)


## 천 단위 쉼표
static func num(n: int) -> String:
	var t := str(absi(n))
	var out := ""
	while t.length() > 3:
		out = "," + t.right(3) + out
		t = t.left(-3)
	return ("-" if n < 0 else "") + t + out
