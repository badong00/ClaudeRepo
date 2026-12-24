class_name TrainingScreen
## 훈련: 한 주의 계획표와 한 사람 한 사람의 훈련


static func page(m: Control) -> Control:
	var w: World = m.w
	var s := w.s
	var today: int = (s.day - 1) % World.WEEK
	var days := UI.row([], 8)
	var load_ := 0
	var grow_ := {"fight": 0.0, "body": 0.0, "mind": 0.0}
	for i in World.WEEK:
		var v: Control
		var match_ := i == World.WEEK - 1
		var se: Dictionary = {} if match_ else DB.manage.sessions[s.week[i]]
		var ic: String = "league" if match_ else {"rest": "moon", "body": "heart", "arms": "weapon", "mind": "chronicle", "drill": "tactics", "spar": "melee", "bond": "camp"}[s.week[i]]
		var c: Color = UI.TORCH if match_ else ({"fight": Color("c8705a"), "body": Color("9db56c"), "mind": UI.BLUE, "all": UI.GOLD}.get(se.group, UI.DIM))
		v = UI.col([UI.center(UI.label("%d일째" % (i + 1), UI.TEXT if i == today else UI.DIM, 17)), TacticsScreen._mid(UI.icon(ic, 34, c)), UI.center(UI.label("경기" if match_ else se.short, UI.TEXT, 20))], 4)
		if not match_:
			load_ += maxi(0, se.load)
			for g in grow_:
				if se.group == g or se.group == "all":
					grow_[g] += se.grow
			v.add_child(Gauge.make(maxf(0, se.load), 14, UI.TORCH if se.load >= 10 else UI.GOLD, 6))
		var b := UI.card(v, (func(): m.toast("리그가 열리는 날입니다")) if match_ else (func(): _pick(m, i)), i == today, 126, "btn", 6, 8)
		days.add_child(UI.grow(b))
	var pre := UI.row([UI.small("한 주를 통째로")], 6)
	for k in DB.manage.presets:
		var b := UI.button(k, m.act(func(): s.week = DB.manage.presets[k].duplicate()))
		UI.dress(b, "on" if s.week == DB.manage.presets[k] else "btn", 12)
		b.custom_minimum_size.y = 40
		pre.add_child(b)
	pre.add_child(UI.gap())
	for g in grow_:
		pre.add_child(UI.row([UI.small(DB.manage.groups[g]), UI.wide(Gauge.make(grow_[g], 4, {"fight": Color("c8705a"), "body": Color("9db56c"), "mind": UI.BLUE}[g], 8, "tg_" + g), 52)], 5))
	pre.add_child(UI.row([UI.small("부담"), UI.label("가벼움" if load_ < 16 else ("알맞음" if load_ < 30 else "무거움"), UI.GOOD if load_ < 16 else (UI.TEXT if load_ < 30 else UI.TORCH), 18)], 5))
	var co: Variant = s.staff.coach
	var top := UI.titled("이번 주 계획", [days, pre], 8, [UI.small("교관 %s · 훈련장 %d단계" % ["%s (%d)" % [co.name, co.skill] if co != null else "자리 비어 있음", s.fac.yard])], "training")
	var cyc := func(h: Dictionary, f: String, opt: Dictionary) -> Control:
		var keys: Array = opt.keys()
		var o: Variant = opt[h[f]]
		var b := UI.button(o.name if o is Dictionary else o, m.act(func(): h[f] = keys[(keys.find(h[f]) + 1) % keys.size()]))
		b.custom_minimum_size.y = 38
		b.add_theme_font_size_override("font_size", 18)
		if h[f] in ["hard"]:
			b.add_theme_color_override("font_color", UI.TORCH)
		return b
	var cols := [["영웅", -1, func(h): return Table.who(h, "", ""), func(h): return h.name, 0],
		["중점", 132, func(h): return cyc.call(h, "focus", DB.manage.focus), null, 0],
		["강도", 124, func(h): return cyc.call(h, "load", DB.manage.loads), null, 0],
		["피로", 90, func(h): return Gauge.make(h.fatigue, 100, UI.tired_color(h.fatigue), 9, "f%d" % h.id), func(h): return h.fatigue, 0],
		["이번 달 성장", 96, func(h):
			var g := _month(h)
			return ["%+.1f" % snappedf(g, 0.1) if absf(g) >= 0.05 else "0.0", UI.GOOD if g > 0.3 else (UI.DIM if g > -0.05 else UI.BAD)], func(h): return _month(h), 2],
		["능력", 52, func(h): return [str(int(h.abil)), UI.GOLD], func(h): return h.abil, 2],
		["훈련 태도", 96, func(h): return ["모범" if h.hid.prof >= 15 else ("성실" if h.hid.prof >= 11 else ("보통" if h.hid.prof >= 7 else "게으름")), UI.GOOD if h.hid.prof >= 11 else (UI.TEXT if h.hid.prof >= 7 else UI.BAD)], func(h): return h.hid.prof, 1],
		["스승", 128, func(h):
			var mt := w.hero(h.mentor)
			var b := UI.button(mt.short if not mt.is_empty() else "없음", func(): _mentor(m, h))
			b.custom_minimum_size.y = 38
			b.add_theme_font_size_override("font_size", 18)
			return b, null, 0]]
	return UI.col([top, UI.fill(UI.titled("한 사람씩", [Table.make(m, "training", cols, w.my_heroes(), func(h): m.open_hero(h.id), func(_h): return false, 52)], 6, [], "squad"))], 12)


static func _month(h: Dictionary) -> float:
	return h.abil - h.curve[maxi(0, h.curve.size() - 4)]


static func _pick(m: Control, i: int) -> void:
	var w: World = m.w
	var dim := {}
	var kids: Array = []
	for k in DB.manage.sessions:
		var se: Dictionary = DB.manage.sessions[k]
		kids.append(UI.card(UI.row([UI.fixed(UI.label(se.name, UI.GOLD if w.s.week[i] == k else UI.TEXT, 20), 110), UI.grow(UI.small(se.desc)), UI.small("피로 %+d" % se.load, UI.TORCH if se.load >= 10 else UI.DIM)], 12), func():
			w.s.week[i] = k
			m.close(dim.d)
			w.save_game()
			m.rebuild(), w.s.week[i] == k, 46, "row"))
	dim.d = m.popup("%d일째에는 무엇을 할까요?" % (i + 1), kids, [["닫기", func(): pass]], 640)


static func _mentor(m: Control, h: Dictionary) -> void:
	var w: World = m.w
	var v := UI.col([UI.small("스승은 통솔과 성실함이 높을수록, 직업이 같을수록 더 잘 가르칩니다.", UI.DIM, true)], 4)
	var dim := {}
	var set_ := func(id: int):
		h.mentor = id
		m.close(dim.d)
		w.save_game()
		m.rebuild()
	v.add_child(UI.button("스승 없이", func(): set_.call(-1)))
	for o in w.my_heroes():
		if o.id == h.id or o.age <= h.age or o.mentor == h.id:
			continue
		var k: float = 1.2 * (o.attr.ldr + o.hid.prof) * (1.0 if o.cls == h.cls else (0.6 if People.role(o) == People.role(h) else 0.3))
		v.add_child(UI.card(UI.row([Table.who(o, "%d살" % o.age), UI.label("성장 +%d%%" % k, UI.GOOD, 19)], 12), func(): set_.call(o.id), h.mentor == o.id, 54, "row"))
	var sc := UI.scroll(v)
	sc.custom_minimum_size = Vector2(540, 380)
	dim.d = m.popup("%s의 스승" % h.short, [sc], [["닫기", func(): pass]], 600)
