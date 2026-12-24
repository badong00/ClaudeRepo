class_name UI
## 화면 부품. 색과 크기를 한곳에서 정한다.

const BG := Color("0e0d0f")
const PANEL := Color("1a181b")
const TEXT := Color("ddd3c2")
const DIM := Color("968c80")
const LOW := Color("635c55")
const GOLD := Color("c9a25a")
const TORCH := Color("e88a42")
const GOOD := Color("8fb56a")
const BAD := Color("d0604a")
const BLUE := Color("7d9db8")
const INK := Color("2a2019")
const RARE := [Color("bdb4a8"), Color("7fa8c8"), Color("b08acb"), Color("e2b866")]
const ROLE := {"melee": Color("c8705a"), "tank": Color("8fa3b8"), "ranged": Color("9db56c"), "magic": Color("d08a4a"), "summon": Color("8fb8a0"), "control": Color("a88ac4"), "healer": Color("dcc88a"), "support": Color("c48aa0")}
const T := 21
const S := 18
static var body: Font
static var title: Font


static var mid := 4.4          # 우리 리그의 평균 능력치


static func theme() -> Theme:
	var t := Theme.new()
	body = load("res://assets/fonts/hahmlet-body.woff2")
	title = load("res://assets/fonts/hahmlet-title.woff2")
	t.default_font = body
	t.default_font_size = T
	t.set_color("font_color", "Label", TEXT)
	t.set_constant("line_spacing", "Label", 2)
	for st in [["normal", "btn"], ["hover", "btn_hover"], ["pressed", "btn_down"], ["disabled", "btn_off"]]:
		t.set_stylebox(st[0], "Button", Iron.of(st[1], 14, 6))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", Color("fff0d4"))
	t.set_color("font_pressed_color", "Button", GOLD)
	t.set_color("font_disabled_color", "Button", LOW)
	t.set_color("icon_normal_color", "Button", GOLD)
	t.set_color("icon_hover_color", "Button", Color("ffe0a0"))
	t.set_color("icon_pressed_color", "Button", TORCH)
	t.set_color("icon_disabled_color", "Button", LOW)
	t.set_constant("icon_max_width", "Button", 24)
	t.set_constant("h_separation", "Button", 8)
	t.set_stylebox("normal", "LineEdit", Iron.of("inset", 14, 8))
	t.set_stylebox("focus", "LineEdit", Iron.of("on", 14, 8))
	t.set_color("font_color", "LineEdit", TEXT)
	t.set_color("caret_color", "LineEdit", TORCH)
	t.set_constant("separation", "HBoxContainer", 10)
	t.set_constant("separation", "VBoxContainer", 8)
	t.set_stylebox("panel", "PanelContainer", Iron.of("panel"))
	var rail := flat(Color("0a090b"), Color("4a4238"), 0, 4)
	t.set_stylebox("slider", "HSlider", rail)
	t.set_stylebox("grabber_area", "HSlider", flat(Color("8a5a2a"), Color("c9a25a"), 0, 4))
	t.set_stylebox("grabber_area_highlight", "HSlider", flat(Color("b8722e"), Color("ffd890"), 0, 4))
	for n in ["grabber", "grabber_highlight", "grabber_disabled"]:
		t.set_icon(n, "HSlider", Art.icon("knob"))
	var bar_ := flat(Color("5a5046"), Color("5a5046"), 3, 3, 0)
	t.set_stylebox("scroll", "VScrollBar", flat(Color("00000055"), Color("00000000"), 3, 3, 0))
	t.set_stylebox("grabber", "VScrollBar", bar_)
	t.set_stylebox("grabber_highlight", "VScrollBar", flat(GOLD, GOLD, 3, 3, 0))
	t.set_stylebox("grabber_pressed", "VScrollBar", flat(TORCH, TORCH, 3, 3, 0))
	return t


static func flat(bg: Color, edge: Color, px := 0, py := 0, w := 1) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = bg
	b.border_color = edge
	b.set_border_width_all(w)
	b.set_corner_radius_all(2)
	b.content_margin_left = px
	b.content_margin_right = px
	b.content_margin_top = py
	b.content_margin_bottom = py
	return b


# ---------- 글자 ----------

static func label(text: String, color := TEXT, px := T, wrap := false) -> Label:
	var l := Label.new()
	l.text = keep_words(text) if wrap else text
	l.add_theme_color_override("font_color", color)
	l.add_theme_font_size_override("font_size", px)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


static func small(text: String, color := DIM, wrap := false) -> Label:
	return label(text, color, S, wrap)


static func head(text: String, px := 28, color := GOLD) -> Label:
	var l := label(text, color, px)
	l.add_theme_font_override("font", title)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	l.add_theme_constant_override("shadow_offset_y", 2)
	return l


static func center(l: Label) -> Label:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


## 한글은 글자마다 줄이 바뀔 수 있어서, 낱말 안에 줄바꿈 금지 문자(U+2060)를 넣어 낱말째 넘긴다.
static func keep_words(text: String) -> String:
	var rows := PackedStringArray()
	for r in text.split("\n"):
		var out := PackedStringArray()
		for word in r.split(" "):
			out.append("\u2060".join(word.split("")) if word.length() < 14 else word)
		rows.append(" ".join(out))
	return "\n".join(rows)


## 천 단위 쉼표
static func num(n: int) -> String:
	var t := str(absi(n))
	var out := ""
	while t.length() > 3:
		out = "," + t.right(3) + out
		t = t.left(-3)
	return ("-" if n < 0 else "") + t + out


static func signed(n: int) -> String:
	return ("+" if n > 0 else "") + num(n)


# ---------- 버튼 ----------

static func button(text: String, act: Callable, on := true, main := false, ic := "") -> Btn:
	var b := Btn.new()
	b.text = text
	b.disabled = not on
	b.custom_minimum_size.y = 46
	if ic != "":
		b.icon = Art.icon(ic)
	if main and on:
		dress(b, "main", 18)
		b.add_theme_color_override("font_color", Color("fff0d4"))
		b.add_theme_color_override("icon_normal_color", Color("ffe6b8"))
	b.pressed.connect(act)
	return b


static func dress(b: Button, look: String, px := 14, py := 6) -> void:
	b.add_theme_stylebox_override("normal", Iron.of(look, px, py))
	b.add_theme_stylebox_override("hover", Iron.of("%s_hover" % look if Iron.LOOK.has(look + "_hover") else look, px, py))
	b.add_theme_stylebox_override("pressed", Iron.of("%s_down" % look if Iron.LOOK.has(look + "_down") else look, px, py))
	b.add_theme_stylebox_override("disabled", Iron.of("btn_off" if look != "row" else "row", px, py))


## 안에 다른 부품을 담는 버튼
static func card(kid: Control, act: Callable, on := false, h := 0, look := "btn", px := 12, py := 8) -> Btn:
	var b := Btn.new()
	dress(b, look, 0, 0)
	if on:
		for st in ["normal", "hover"]:
			b.add_theme_stylebox_override(st, Iron.of("row_on" if look == "row" else "on", 0, 0))
	b.pressed.connect(act)
	var m := MarginContainer.new()
	for side in ["left", "right"]:
		m.add_theme_constant_override("margin_" + side, px)
	for side in ["top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, py)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.add_child(kid)
	b.add_child(m)
	b.custom_minimum_size.y = h
	if h == 0:
		m.minimum_size_changed.connect(func(): b.custom_minimum_size.y = m.get_combined_minimum_size().y)
		b.ready.connect(func(): b.custom_minimum_size.y = m.get_combined_minimum_size().y)
	return b


static func tabs(items: Array, now: String, pick: Callable) -> HBoxContainer:
	var r := row([], 4)
	for it in items:
		var on: bool = it[0] == now
		var b := button(it[1], func(): pick.call(it[0]))
		b.cue = "tab"
		dress(b, "tab_on" if on else "tab", 16)
		b.add_theme_stylebox_override("hover", Iron.of("tab_on", 16, 6))
		b.add_theme_color_override("font_color", GOLD if on else DIM)
		b.custom_minimum_size.y = 40
		if on:
			b.draw.connect(func(): b.draw_rect(Rect2(8, b.size.y - 3, b.size.x - 16, 2), GOLD))
		r.add_child(b)
	return r


# ---------- 배치 ----------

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


static func panel(kid: Control, look := "panel", px := 14, py := 12) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Iron.of(look, px, py))
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	p.add_child(kid)
	return p


## 제목이 있는 판. 제목 옆에 부품을 놓을 수 있다.
static func titled(text: String, kids: Array, sep := 8, side: Array = [], ic := "") -> PanelContainer:
	var h := row([], 8)
	if ic != "":
		h.add_child(icon(ic, 22))
	h.add_child(head(text, 22))
	h.get_child(-1).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(gap())
	for s in side:
		if s is Label:
			s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(s)
	return panel(col([h, rule()] + kids, sep))


## 가운데가 밝은 가는 금줄
static func rule(c := GOLD) -> Control:
	var l := Control.new()
	l.custom_minimum_size.y = 3
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.draw.connect(func():
		l.draw_polygon(PackedVector2Array([Vector2(0, 1), Vector2(l.size.x, 1), Vector2(l.size.x, 2.2), Vector2(0, 2.2)]),
			PackedColorArray([Color(c, 0.55), Color(c, 0.03), Color(c, 0.03), Color(c, 0.55)])))
	return l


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


static func wide(c: Control, w: int) -> Control:
	c.custom_minimum_size.x = w
	return c


static func scroll(kid: Control, key := "") -> ScrollContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_right", 10)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(grow(kid))
	s.add_child(grow(m))
	if key != "":
		s.name = key
	return fill(grow(s))


static func fixed(l: Control, w: int, align := 0) -> Control:
	l.custom_minimum_size.x = w
	if l is Label:
		l.clip_text = true
		l.horizontal_alignment = [HORIZONTAL_ALIGNMENT_LEFT, HORIZONTAL_ALIGNMENT_CENTER, HORIZONTAL_ALIGNMENT_RIGHT][align]
	return l


static func pair(a: String, b: Variant, c := TEXT) -> HBoxContainer:
	var v: Control = b if b is Control else label(str(b), c, S + 1)
	return row([grow(small(a)), v])


# ---------- 그림 ----------

static func icon(id: String, px := 24, c := GOLD) -> TextureRect:
	var t := TextureRect.new()
	t.texture = Art.icon(id)
	t.custom_minimum_size = Vector2(px, px)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.modulate = c
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


## 틀에 끼운 얼굴
static func face(id: String, px := 48, edge := Color("5a5046")) -> Control:
	var f := Control.new()
	f.custom_minimum_size = Vector2(px, px)
	f.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	f.draw.connect(func():
		var r := Rect2(Vector2.ZERO, f.size)
		f.draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, 0), r.end, Vector2(0, r.end.y)]), PackedColorArray([Color("2e2722"), Color("2e2722"), Color("120f10"), Color("120f10")]))
		var t: AtlasTexture = Art.portrait(id)
		f.draw_texture_rect_region(t.atlas, r.grow(-1), t.region)
		f.draw_rect(r, edge, false, 1.6))
	return f


static func bar(v: float, top: float, c: Color, h := 10, key := "") -> Gauge:
	return Gauge.make(v, top, c, h, key)


static func stars(v: float, px := 18) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(px * 5 + 4, px)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		var t := Art.icon("star")
		for i in 5:
			c.draw_texture_rect(t, Rect2(i * px, 0, px, px), false, Color(1, 1, 1, 0.12))
			var k := clampf(v - i, 0, 1)
			if k > 0:
				c.draw_texture_rect_region(t, Rect2(i * px, 0, px * k, px), Rect2(0, 0, 64 * k, 64), GOLD))
	return c


# ---------- 뜻이 있는 색 ----------

## 지금 우리가 있는 리그의 평균과 견준 색. 숫자는 어디서나 같은 뜻이다.
static func attr_color(v: float) -> Color:
	if v >= minf(mid + 4.5, 18.5):
		return Color("ffd27a")
	if v >= minf(mid + 2.2, 17):
		return Color("b8cf7c")
	if v >= mid - 0.3:
		return Color("e6dfcc")
	return Color("a89f92") if v >= mid - 2.5 else Color("7d756d")


static func rate_color(v: float) -> Color:
	return LOW if v <= 0 else (Color("ffd27a") if v >= 8 else (GOOD if v >= 7 else (TEXT if v >= 6.4 else (TORCH if v >= 5.8 else BAD))))


static func mood_color(m: float) -> Color:
	return GOOD if m >= 74 else (Color("b8b07c") if m >= 60 else (TEXT if m >= 46 else (TORCH if m >= 32 else BAD)))


static func tired_color(f: float) -> Color:
	return BAD if f >= 70 else (TORCH if f >= 45 else GOOD)


## 최근 평점을 작은 막대로
static func form_bars(a: Array, h := 26) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(66, h)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		var v := a.slice(-5)
		for i in 5:
			var x := i * 13.0
			c.draw_rect(Rect2(x, h - 3, 10, 2), Color(1, 1, 1, 0.12))
			if i < v.size():
				var k := clampf((v[i] - 4.0) / 5.0, 0.12, 1)
				c.draw_rect(Rect2(x, h - 2 - (h - 4) * k, 10, (h - 4) * k), rate_color(v[i])))
	return c


## 승패 표시: 이긴 날은 채운 칸, 진 날은 빈 칸
static func form_dots(a: Array) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(82, 20)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		var v := a.slice(-5)
		for i in v.size():
			var r := Rect2(i * 16, 4, 12, 12)
			if v[i]:
				c.draw_rect(r, GOOD)
			else:
				c.draw_rect(r.grow(-1), BAD, false, 2))
	return c


## 판들이 아래에서 차례로 떠오른다.
static func intro(root: Control) -> void:
	var list := []
	_tops(root, list)
	for i in list.size():
		var p: Control = list[i]
		p.offset_transform_enabled = true
		p.offset_transform_visual_only = true
		p.modulate.a = 0
		var tw := p.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(p, "modulate:a", 1.0, 0.24).set_delay(i * 0.04)
		tw.tween_property(p, "offset_transform_position", Vector2.ZERO, 0.34).from(Vector2(0, 26)).set_delay(i * 0.04)


static func _tops(n: Node, out: Array) -> void:
	for c in n.get_children():
		if c is PanelContainer:
			out.append(c)
		else:
			_tops(c, out)
