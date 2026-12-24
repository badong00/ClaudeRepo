class_name TacticsScreen
## 전술: 네 사람의 자리와 임무, 노릴 상대, 대장, 작전


static func page(m: Control) -> Control:
	var w: World = m.w
	var s := w.s
	s.party = s.party.filter(func(id): return s.heroes.has(id))
	var party: Array = s.party.map(func(id): return w.hero(id))
	var left := UI.col([slots(m, 132)], 10)
	for h in party:
		left.add_child(_orders(m, h))
	if party.is_empty():
		left.add_child(UI.small("위의 빈자리를 눌러 단원을 세우세요."))
	var lp := UI.fill(UI.grow(UI.titled("출전할 네 사람", [UI.scroll(left, "tac")], 8, [UI.button("알아서 고르기", m.act(func(): s.party = w.auto_party(cond(m))))], "tactics"), 1.35))
	# 작전
	var plans := UI.row([], 8)
	for k in DB.world.plans:
		var p: Dictionary = DB.world.plans[k]
		plans.add_child(UI.grow(UI.card(UI.col([UI.center(UI.label(p.name, UI.GOLD if s.plan == k else UI.TEXT, 21)), UI.center(UI.label("숙련 %d" % s.fam[k], UI.DIM, 17)), Gauge.make(s.fam[k], 100, UI.BLUE, 7, "fam_" + k)], 3), m.act(func():
			s.plan = k), s.plan == k, 0, "btn", 10, 8)))
	var cap := w.captain(party) if party.size() else {}
	var ld := UI.row([UI.icon("crown", 24), UI.grow(UI.small("대장" if s.captain >= 0 else "대장 (통솔이 가장 높은 사람)"))], 8)
	if not cap.is_empty():
		ld.add_child(UI.label("%s · 통솔 %d" % [cap.short, cap.attr.ldr], UI.TEXT, 19))
	var cb := UI.button("바꾸기", func(): _captain(m))
	cb.custom_minimum_size.y = 38
	ld.add_child(cb)
	var rp := UI.col([UI.titled("작전", [plans, UI.small(DB.world.plans[s.plan].desc, UI.DIM, true), ld, UI.row([UI.fixed(UI.small("결속"), 44), UI.grow(Gauge.make(s.cohesion, 100, UI.GOLD, 10, "coh")), UI.fixed(UI.label(str(int(s.cohesion)), UI.TEXT, 19), 34, 2)])], 8, [], "day")], 12)
	# 무엇이 힘을 바꾸는가
	var fs := UI.col([], 5)
	for h in party:
		var f := w.factors(h, party, w.is_match_day())
		var a := 0
		for x in f:
			a += x[1]
		fs.add_child(UI.row([UI.face(h.cls, 28), UI.grow(UI.label(h.short, UI.TEXT, 19)), UI.label("공격 %s%d%%" % ["+" if a >= 0 else "", a], UI.GOOD if a > 0 else (UI.BAD if a < 0 else UI.DIM), 19)], 8))
		for x in f:
			var t := []
			for i in 3:
				if x[i + 1]:
					t.append("%s %+d" % [["공격", "체력", "방어"][i], x[i + 1]])
			var bad: bool = x[1] + x[2] + x[3] < 0
			fs.add_child(UI.row([UI.wide(Control.new(), 30), UI.grow(UI.label(x[0], UI.DIM, 17)), UI.label(", ".join(t), UI.BAD if bad else UI.TEXT, 17)], 6))
	if party.is_empty():
		fs.add_child(UI.small("네 사람을 세우면 상성, 사기, 결속, 숙련이 힘에 얼마나 보태지는지 여기에 나옵니다.", UI.DIM, true))
	rp.add_child(UI.fill(UI.titled("힘을 더하고 빼는 것", [UI.scroll(fs, "fac")], 8, [], "bolt")))
	return UI.row([lp, UI.fill(UI.grow(rp))], 12)


static func cond(m: Control) -> String:
	var w: World = m.w
	if w.is_match_day():
		return w.league_contract().cond
	return w.s.contracts[m.job].cond if m.job >= 0 and m.job < w.s.contracts.size() else "none"


## 파티 네 칸. 누르면 사람을 고른다.
static func slots(m: Control, h_ := 132) -> Control:
	var w: World = m.w
	var r := UI.row([], 8)
	for i in World.PARTY:
		var id: int = w.s.party[i] if i < w.s.party.size() else -1
		var h := w.hero(id)
		var v := UI.col([], 1)
		if h.is_empty():
			v.add_child(UI.fill(Control.new()))
			v.add_child(_mid(UI.icon("squad", 34, UI.LOW)))
			v.add_child(UI.center(UI.small("빈자리")))
			v.add_child(UI.fill(Control.new()))
		else:
			var a := Actor.make(h.cls, Vector2(90, h_ - 62), "idle", 0.62 if h_ > 120 else 0.5)
			v.add_child(a)
			v.add_child(UI.center(UI.label(h.short, UI.TEXT, 19)))
			var st := SquadScreen.state_tag(w, h)
			v.add_child(UI.row([UI.gap(), UI.label(str(int(h.abil)), UI.GOLD, 17), UI.label(st[0], st[1], 16), UI.gap()], 6))
		var b := UI.card(v, func(): pick(m, i), false, h_, "btn", 4, 5)
		b.name = "slot%d" % i
		r.add_child(UI.grow(b))
	return r


static func _mid(c: Control) -> Control:
	c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return c


static func pick(m: Control, i: int) -> void:
	var w: World = m.w
	var s := w.s
	var c := cond(m)
	var v := UI.col([], 4)
	var dim := {}
	var hs := w.my_heroes()
	hs.sort_custom(func(a, b): return w.party_score(a, c) > w.party_score(b, c))
	if i < s.party.size():
		v.add_child(UI.button("자리를 비운다", func():
			s.party.remove_at(i)
			m.close(dim.d)
			w.save_game()
			m.rebuild(), true, false, "cross"))
	for h in hs:
		var st := SquadScreen.state_tag(w, h)
		var at: int = s.party.find(h.id)
		var b := UI.card(UI.row([Table.who(h, "출전" if at >= 0 else ""), UI.label(st[0], st[1], 18), UI.wide(Gauge.make(h.fatigue, 100, UI.tired_color(h.fatigue), 8), 60), UI.form_bars(h.ratings), UI.fixed(UI.label(str(int(h.abil)), UI.GOLD, 21), 34, 2)], 12), func():
			if at >= 0 and i < s.party.size():
				s.party[at] = s.party[i]
				s.party[i] = h.id
			elif i < s.party.size():
				s.party[i] = h.id
			elif at < 0:
				s.party.append(h.id)
			m.play("clang")
			m.close(dim.d)
			w.save_game()
			m.rebuild(), at == i, 54, "row")
		b.disabled = not w.can_go(h)
		if b.disabled:
			b.modulate.a = 0.45
		v.add_child(b)
	var sc := UI.scroll(v)
	sc.custom_minimum_size = Vector2(700, 420)
	dim.d = m.popup("누구를 세울까요?", [sc], [["닫기", func(): pass]], 740)


static func _orders(m: Control, h: Dictionary) -> Control:
	var w: World = m.w
	var r := UI.row([UI.face(h.cls, 40, UI.ROLE[People.role(h)].darkened(0.2)), UI.wide(UI.col([UI.label(h.short, UI.TEXT, 19), UI.label(DB.ROLE_NAME[People.role(h)], UI.DIM, 16)], 0), 82)], 8)
	for k in DB.manage.duties:
		var q: Dictionary = DB.manage.duties[k]
		var b := UI.button(q.name, m.act(func():
			h.duty = k
			return q.desc if k != "even" else ""))
		UI.dress(b, "on" if h.duty == k else "btn", 8)
		b.custom_minimum_size = Vector2(62, 42)
		b.add_theme_font_size_override("font_size", 19)
		r.add_child(b)
	r.add_child(UI.gap())
	var aims: Array = DB.manage.aims.keys()
	var ab := UI.button(DB.manage.aims[h.aim], m.act(func():
		h.aim = aims[(aims.find(h.aim) + 1) % aims.size()]), true, false, "training")
	ab.custom_minimum_size = Vector2(158, 42)
	ab.add_theme_font_size_override("font_size", 19)
	r.add_child(ab)
	return UI.panel(r, "plain", 10, 7)


static func _captain(m: Control) -> void:
	var w: World = m.w
	var v := UI.col([], 4)
	var dim := {}
	var hs := w.my_heroes()
	hs.sort_custom(func(a, b): return a.attr.ldr > b.attr.ldr)
	for h in hs:
		v.add_child(UI.card(UI.row([Table.who(h, People.hierarchy(w)[People.rank_of(w, h)][0]), UI.small("통솔"), UI.fixed(UI.label(str(int(h.attr.ldr)), UI.attr_color(h.attr.ldr), 21), 34, 2)], 12), func():
			var was := w.hero(w.s.captain)
			if not was.is_empty() and was.id != h.id:
				was.morale = maxi(0, was.morale - 8)
			w.s.captain = h.id
			m.close(dim.d)
			w.save_game()
			m.rebuild()
			m.toast("%s 이제 대장입니다" % DB.j(h.short, "이/가")), w.s.captain == h.id, 54, "row"))
	var sc := UI.scroll(v)
	sc.custom_minimum_size = Vector2(520, 400)
	dim.d = m.popup("누가 이끌까요?", [sc], [["닫기", func(): pass]], 580)
