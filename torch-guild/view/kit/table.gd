class_name Table
## 줄을 눌러 고르고, 머리글을 눌러 정렬하는 표.
## cols: [[머리글, 너비(음수면 남는 폭), func(x) -> 글자 | [글자, 색] | Control, func(x) -> 정렬 값 | null, 정렬(0 왼쪽, 1 가운데, 2 오른쪽)], ...]


static func make(m: Control, key: String, cols: Array, items: Array, pick: Callable, on: Callable, h := 50) -> Control:
	var st: Array = m.sorts.get(key, [-1, true])
	if st[0] >= 0 and st[0] < cols.size():
		var f: Callable = cols[st[0]][3]
		items = items.duplicate()
		items.sort_custom(func(a, b):
			var x: Variant = f.call(a)
			var y: Variant = f.call(b)
			return (x > y if st[1] else x < y) if x != y else a.id < b.id)
	var sep := 12 if cols.size() < 14 else 4
	var hd := UI.row([], sep)
	for i in cols.size():
		var c: Array = cols[i]
		var b := UI.button(c[0] + (("↓" if st[1] else "↑") if st[0] == i else ""), func():
			m.sorts[key] = [i, not st[1]] if st[0] == i else [i, true]
			m.rebuild())
		b.cue = "tab"
		b.disabled = c[3] == null
		UI.dress(b, "tab", 0, 0)
		b.add_theme_stylebox_override("disabled", StyleBoxEmpty.new())
		b.add_theme_font_size_override("font_size", 17)
		b.add_theme_color_override("font_color", UI.GOLD if st[0] == i else UI.DIM)
		b.add_theme_color_override("font_disabled_color", UI.DIM)
		b.alignment = [HORIZONTAL_ALIGNMENT_LEFT, HORIZONTAL_ALIGNMENT_CENTER, HORIZONTAL_ALIGNMENT_RIGHT][c[4]]
		b.custom_minimum_size = Vector2(maxi(0, c[1]), 32)
		if c[1] < 0:
			UI.grow(b)
		hd.add_child(b)
	var hm := MarginContainer.new()
	hm.add_theme_constant_override("margin_left", 10)
	hm.add_theme_constant_override("margin_right", 20)
	hm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hm.add_child(hd)
	var list := UI.col([], 3)
	for i in items.size():
		var x: Variant = items[i]
		var r := UI.row([], sep)
		for c in cols:
			var v: Variant = c[2].call(x)
			var k: Control
			if v is Control:
				k = v
				k.custom_minimum_size.x = maxf(k.custom_minimum_size.x, c[1])
				if c[1] < 0:
					UI.grow(k)
				elif k.custom_minimum_size.x < c[1]:
					k.custom_minimum_size.x = c[1]
			else:
				k = UI.label(v[0] if v is Array else str(v), v[1] if v is Array else UI.TEXT, 19)
				k.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				if c[1] < 0:
					UI.grow(k)
				UI.fixed(k, maxi(0, c[1]), c[4])
			r.add_child(k)
		var b := UI.card(r, pick.bind(x), on.call(x), h, "row", 10, 3)
		list.add_child(b)
		if m.fresh:
			b.offset_transform_visual_only = true
			b.modulate.a = 0
			b.ready.connect(func():
				var tw := b.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
				tw.tween_property(b, "modulate:a", 1.0, 0.2).set_delay(0.1 + i * 0.025)
				tw.tween_property(b, "offset_transform_position", Vector2.ZERO, 0.3).from(Vector2(-18, 0)).set_delay(0.1 + i * 0.025))
	return UI.fill(UI.col([hm, UI.scroll(list, "t_" + key)], 2))


## 영웅 이름 칸: 얼굴, 이름, 직업
static func who(h: Dictionary, sub := "", tag := "") -> Control:
	var r := People.role(h)
	var nm := UI.row([UI.icon(tag, 15, UI.GOLD)] if tag != "" else [], 5)
	var name_: Label = UI.grow(UI.label(h.name, UI.TEXT, 19))
	var job: Label = UI.grow(UI.label(DB.classes[h.cls].name + (" · " + sub if sub != "" else ""), UI.DIM, 16))
	for l in [name_, job]:
		l.clip_text = true
	nm.add_child(name_)
	return UI.grow(UI.row([UI.face(h.cls, 42, UI.ROLE[r].darkened(0.2)), UI.grow(UI.col([nm, UI.row([UI.icon(r, 15, UI.ROLE[r]), job], 5)], -3))], 9))
