class_name DynamicsScreen
## 분위기: 누가 길드를 이끄는가, 무엇이 마음에 드는가


static func page(m: Control) -> Control:
	var w: World = m.w
	var at := People.atmosphere(w)
	var su := People.support(w)
	var g := UI.row([], 12)
	for x in [["결속", w.s.cohesion, "함께 싸운 만큼 단단해집니다"], ["분위기", at, "영향력이 큰 사람의 사기가 더 크게 듭니다"], ["길드장의 신뢰", su, "약속을 지키면 오르고 어기면 무너집니다"]]:
		var word: String = "굳건함" if x[1] >= 78 else ("좋음" if x[1] >= 62 else ("보통" if x[1] >= 46 else ("흔들림" if x[1] >= 30 else "무너짐")))
		g.add_child(UI.grow(UI.panel(UI.col([UI.row([UI.grow(UI.label(x[0], UI.TEXT, 20)), UI.label(word, UI.mood_color(x[1]), 20)]), Gauge.make(x[1], 100, UI.mood_color(x[1]), 12, "dyn_" + x[0]), UI.small(x[2])], 5), "panel", 14, 9)))
	# 위계 피라미드
	var hi := People.hierarchy(w)
	var py := UI.col([], 6)
	for i in 4:
		var r := UI.row([], 6)
		r.alignment = BoxContainer.ALIGNMENT_CENTER
		for h in hi[i][1]:
			var c := UI.col([TacticsScreen._mid(UI.face(h.cls, [50, 42, 38, 34][i], UI.mood_color(h.morale))), UI.center(UI.label(h.short, UI.TEXT, 17))], 0)
			var b := UI.card(c, func(): m.open_hero(h.id), false, 0, "tab", 6, 2)
			b.add_theme_stylebox_override("hover", Iron.of("tab_on", 0, 0))
			b.custom_minimum_size.x = 74
			r.add_child(b)
		if hi[i][1].is_empty():
			r.add_child(UI.small("없음", UI.LOW))
		py.add_child(UI.row([UI.fixed(UI.label(hi[i][0], UI.GOLD if i == 0 else UI.DIM, 18), 62), UI.grow(r)], 4))
		if i < 3:
			py.add_child(UI.rule(Color(UI.GOLD, 0.4)))
	var gs := UI.col([], 6)
	for x in People.groups(w):
		var fs := UI.row([], 3)
		for h in x[1]:
			fs.add_child(UI.face(h.cls, 32))
		gs.add_child(UI.row([UI.grow(UI.label(x[0], UI.TEXT, 18)), fs], 8))
	var wait: int = w.s.met - w.today()
	var left := UI.wide(UI.col([UI.titled("위계", [py], 6, [], "crown"), UI.fill(UI.titled("무리", [UI.scroll(gs, "grp")], 6, [], "dynamics"))], 12), 384)
	# 만족도 표
	var keys := ["출전", "약속", "급여", "성장", "길드", "길드장"]
	var cols: Array = [["영웅", -1, func(h): return Table.who(h, People.personality(h)), func(h): return h.name, 0],
		["사기", 78, func(h): return [People.morale_word(h.morale), UI.mood_color(h.morale)], func(h): return h.morale, 0]]
	var mood := {}
	for h in w.my_heroes():
		mood[h.id] = People.moods(w, h)
	for i in keys.size():
		cols.append([keys[i], 45, func(h):
			var c := CenterContainer.new()
			c.mouse_filter = Control.MOUSE_FILTER_IGNORE
			c.add_child(HeroPage.face_mark(mood[h.id][i][1]))
			return c, func(h): return mood[h.id][i][1], 1])
	cols.append(["신뢰", 62, func(h): return Gauge.make(h.trust, 100, UI.mood_color(h.trust + 8), 9), func(h): return h.trust, 0])
	var meet := UI.button("%d일 뒤에 다시" % wait if wait > 0 else "모두 불러 모으기", func(): _meet(m), wait <= 0, wait <= 0, "support")
	var right := UI.fill(UI.grow(UI.titled("단원의 마음", [Table.make(m, "mood", cols, w.my_heroes(), func(h):
		m.tab.hero = "mind"
		m.open_hero(h.id), func(_h): return false, 52)], 6, [meet], "heart")))
	return UI.col([g, UI.fill(UI.row([left, right], 12))], 12)


static func _meet(m: Control) -> void:
	var w: World = m.w
	var dim := {}
	var kids: Array = [UI.label("모두 화롯가에 모였습니다. 어떤 말을 하시겠습니까?", UI.TEXT, 21, true)]
	for k in DB.manage.tones:
		var t: Dictionary = DB.manage.tones[k]
		kids.append(UI.card(UI.row([UI.fixed(UI.label(t.name, UI.GOLD, 20), 96), UI.label("\"%s\"" % t.say, UI.TEXT, 19, true)], 10), func():
			var out := Club.meeting(w, k)
			m.close(dim.d)
			w.save_game()
			m.rebuild()
			show_reactions(m, out), false, 58, "row"))
	dim.d = m.popup("길드 모임", kids, [["그만둔다", func(): pass]], 700)


static func show_reactions(m: Control, out: Array) -> void:
	var v := UI.col([], 5)
	for x in out:
		var h: Dictionary = x[0]
		v.add_child(UI.row([UI.face(h.cls, 38), UI.grow(UI.label(h.short, UI.TEXT, 20)), HeroPage.face_mark(clampi(signi(x[1]) * (2 if absi(x[1]) >= 5 else 1), -2, 2)),
			UI.fixed(UI.label("마음이 움직였다" if x[1] >= 5 else ("고개를 끄덕인다" if x[1] > 0 else ("별다른 기색이 없다" if x[1] == 0 else "표정이 굳었다")), UI.GOOD if x[1] > 0 else (UI.DIM if x[1] == 0 else UI.BAD), 19), 160)], 12))
	var sc := UI.scroll(v)
	sc.custom_minimum_size = Vector2(500, mini(400, out.size() * 44))
	m.popup("반응", [sc], [["흩어진다", func(): pass]], 560)
