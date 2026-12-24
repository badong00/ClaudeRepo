class_name TitleScreen
## 첫 화면


static func page(m: Control) -> void:
	var b: Control = m.body
	var line := Control.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(line)
	var ids := ["rogue", "cleric", "fighter", "wizard", "ranger"]
	for i in ids.size():
		var a := Actor.make(ids[i], Vector2(240, 260), "idle", 1.5 - absi(i - 2) * 0.12)
		a.position = Vector2(120 + i * 200, 352 - absi(i - 2) * 12)
		a.size = Vector2(240, 260)
		a.modulate = Color(0.62, 0.58, 0.62) if i != 2 else Color(0.85, 0.82, 0.8)
		line.add_child(a)
	var t := UI.center(UI.head("횃불 길드", 104, Color("e8dcc4")))
	t.add_theme_constant_override("outline_size", 14)
	t.add_theme_color_override("font_outline_color", Color(0.03, 0.02, 0.03, 0.9))
	t.position = Vector2(0, 54)
	t.size = Vector2(1280, 130)
	b.add_child(t)
	var sub := UI.center(UI.label("돌아오지 못한 이름까지, 모두 길드장의 몫이다", UI.GOLD, 23))
	sub.position = Vector2(0, 188)
	sub.size = Vector2(1280, 34)
	sub.add_theme_constant_override("outline_size", 8)
	sub.add_theme_color_override("font_outline_color", Color(0.03, 0.02, 0.03, 0.8))
	b.add_child(sub)
	var edit := LineEdit.new()
	edit.text = "횃불"
	edit.max_length = 10
	edit.custom_minimum_size = Vector2(200, 54)
	edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	# 글꼴에 없는 글자는 받지 않는다
	edit.text_changed.connect(func(v: String):
		var out := ""
		for ch in v:
			if UI.title.has_char(ch.unicode_at(0)):
				out += ch
		if out != v:
			edit.text = out
			edit.caret_column = out.length())
	var fresh := func():
		var n := edit.text.strip_edges()
		m.w = World.new()
		Count.last = {}
		Gauge.last = {}
		m.letter = -1
		m.w.new_game(n if n != "" else "횃불", randi())
		m.w.save_game()
		m.fx.doors("%s 길드" % m.w.me().name, "첫해의 봄, 여섯 사람이 서약했다", func(): m.show_screen("inbox"))
	var has := World.has_save()
	var start := UI.button("새 길드 세우기", func():
		if World.has_save():
			m.popup("새 길드를 세울까요?", ["지금 저장된 길드의 기록은 사라집니다."], [["새로 세운다", fresh, "hold"], ["그만둔다", func(): pass]])
		else:
			fresh.call(), true, not has, "guild")
	start.custom_minimum_size.y = 54
	var kids: Array = [UI.label("길드 이름", UI.DIM), edit, start]
	if has:
		var go := UI.button("이어하기", func():
			m.w = World.new()
			Count.last = {}
			Gauge.last = {}
			if m.w.load_game():
				m.fx.doors("%s 길드" % m.w.me().name, "%d년 %d일" % [m.w.s.year, m.w.s.day], func(): m.show_screen("inbox"), false)
			else:
				m.toast("저장 파일을 읽지 못했습니다"), true, true, "delve")
		go.hot = true
		go.custom_minimum_size.y = 54
		kids.append(go)
	else:
		start.hot = true
	var box := UI.panel(UI.row(kids, 14), "panel", 20, 14)
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	box.offset_bottom = -34
	b.add_child(box)
	if m.fresh:
		for x in [[t, 0.0, -26.0], [sub, 0.35, 12.0], [line, 0.15, 0.0], [box, 0.55, 40.0]]:
			var n: Control = x[0]
			n.offset_transform_enabled = true
			n.offset_transform_visual_only = true
			n.modulate.a = 0
			var tw := n.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tw.tween_property(n, "modulate:a", 1.0, 0.7).set_delay(x[1])
			tw.tween_property(n, "offset_transform_position", Vector2.ZERO, 0.8).from(Vector2(0, x[2])).set_delay(x[1])
