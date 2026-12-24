class_name GuildScreen
## 길드: 후원자, 참모, 시설, 재정, 창고


static func page(m: Control) -> Control:
	var now: String = m.tab.get("guild", "patron")
	var v: Control = {"patron": _patron, "staff": _staff, "fac": _fac, "money": _money, "store": _store}[now].call(m)
	return UI.fill(UI.titled("길드", [UI.fill(v)], 10, [UI.tabs([["patron", "후원자"], ["staff", "참모"], ["fac", "시설"], ["money", "재정"], ["store", "창고"]], now, m.pick_tab)], "guild"))


static func _patron(m: Control) -> Control:
	var w: World = m.w
	var p: Dictionary = w.s.patron
	var t := Club.trust_total(w)
	var left := UI.col([UI.head(p.house, 28, UI.TEXT), UI.label("\"%s\"" % p.word, UI.GOLD, 21, true), UI.pair("귀하게 여기는 것", DB.manage.ideals[p.ideal]), UI.pair("후원을 시작한 해", "%d년" % p.since), UI.pair("주마다 보내는 돈", "%d골드" % w.stipend(), UI.GOLD),
		UI.rule(), UI.row([UI.grow(UI.small("신임")), UI.head(Club.letter(t), 34, UI.GOOD if t >= 60 else (UI.TEXT if t >= 44 else UI.BAD))]), Gauge.make(t, 100, UI.GOOD if t >= 60 else (UI.GOLD if t >= 44 else UI.BAD), 14, "conf", 24), UI.pair("길드장의 자리", Club.safe_word(t)),
		UI.small("신임이 24 아래로 떨어지면 후원을 거둡니다. 새 후원자는 더 적은 돈으로 시작합니다.", UI.DIM, true)], 8)
	var parts := UI.col([UI.label("무엇을 보고 있는가", UI.GOLD, 20)], 9)
	for k in Club.CONF:
		var c: float = p.conf[k]
		parts.add_child(UI.row([UI.fixed(UI.label(Club.CONF[k], UI.TEXT, 20), 56), UI.grow(Gauge.make(c, 100, UI.GOOD if c >= 60 else (UI.GOLD if c >= 40 else UI.BAD), 11, "conf_" + k)), UI.fixed(UI.label(Club.letter(c), UI.TEXT, 20), 36, 2)], 10))
	parts.add_child(UI.rule())
	parts.add_child(UI.label("올해의 과제", UI.GOLD, 20))
	for g in p.goals:
		var n := Club.goal_now(w, g)
		parts.add_child(UI.panel(UI.row([UI.icon("check" if n[1] else "clock", 22, UI.GOOD if n[1] else UI.DIM), UI.fixed(UI.small(g.grade, UI.TORCH if g.grade == "필수" else UI.DIM), 40), UI.grow(UI.label(g.text, UI.TEXT, 20)), UI.label("지금 " + n[0], UI.GOOD if n[1] else UI.DIM, 19)], 10), "plain", 12, 8))
	return UI.row([UI.wide(left, 400), UI.grow(UI.scroll(parts, "patron"))], 28)


static func _staff(m: Control) -> Control:
	var w: World = m.w
	var a := UI.col([UI.label("우리 참모", UI.GOLD, 20)], 6)
	for k in DB.manage.staff:
		var st: Dictionary = DB.manage.staff[k]
		var x: Variant = w.s.staff[k]
		var info := UI.grow(UI.col([UI.row([UI.label(st.name, UI.GOLD, 19), UI.label(x.name if x != null else "비어 있음", UI.TEXT if x != null else UI.LOW, 20)], 8), UI.small(st.desc if x == null or x.past == "" else x.past, UI.DIM, true)], 0))
		var r := UI.row([info], 12)
		if x != null:
			r.add_child(UI.col([UI.row([UI.small("실력"), UI.fixed(UI.label(str(int(x.skill)), UI.attr_color(x.skill), 21), 28, 2)]), UI.small("주급 %d" % x.wage)], 0))
		a.add_child(UI.panel(r, "plain", 12, 8))
	var b := UI.col([UI.row([UI.grow(UI.label("자리를 찾는 사람들", UI.GOLD, 20)), UI.small("주마다 바뀝니다")])], 6)
	for x in w.s.staff_pool:
		var cur := Club.skill(w, x.seat)
		var d: int = x.skill - cur
		b.add_child(UI.panel(UI.row([UI.grow(UI.col([UI.row([UI.label(DB.manage.staff[x.seat].name, UI.GOLD, 19), UI.label(x.name, UI.TEXT, 20)], 8), UI.small(x.past if x.past != "" else "%d살 · 주급 %d" % [x.age, x.wage])], 0)),
			UI.label(str(int(x.skill)), UI.attr_color(x.skill), 22), UI.fixed(UI.label("%+d" % d, UI.GOOD if d > 0 else UI.BAD, 18), 34, 2),
			UI.button("맞이한다 %d" % (x.wage * 4), m.act(func():
				var e := Club.hire(w, x)
				if e == "":
					m.play("stamp")
					return "%s 합류했습니다" % DB.j(x.name, "이/가")
				return e), w.s.gold >= x.wage * 4, d > 0)], 10), "plain", 12, 8))
	return UI.row([UI.grow(UI.scroll(a, "st_a")), UI.grow(UI.scroll(b, "st_b"))], 20)


static func _fac(m: Control) -> Control:
	var w: World = m.w
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 12)
	var ic := {"lodge": "moon", "yard": "training", "clinic": "healer", "forge": "anvil", "scout": "eye"}
	for k in DB.world.facilities:
		var f: Dictionary = DB.world.facilities[k]
		var lv: int = w.s.fac[k]
		var full := lv >= 5
		var steps := UI.row([], 4)
		for i in 5:
			steps.add_child(UI.wide(Gauge.make(1.0 if i < lv else 0.0, 1, UI.GOLD, 9, "fac_%s%d" % [k, i]), 40))
		var b := UI.button("완성" if full else "올리기 %s" % UI.num(w.fac_cost(k)), m.act(func():
			var e := w.upgrade(k)
			if e == "":
				m.play("stamp")
				m.shake(5)
				return "%s %d단계가 되었습니다" % [DB.j(f.name, "이/가"), w.s.fac[k]]
			return e), not full and w.s.gold >= w.fac_cost(k), true, "" if full else "coin")
		g.add_child(UI.grow(UI.panel(UI.row([UI.icon(ic[k], 46, UI.GOLD if lv else UI.LOW), UI.grow(UI.col([UI.row([UI.label(f.name, UI.TEXT, 22), UI.small("%d단계" % lv)]), steps, UI.small(f.desc, UI.DIM, true), b], 6))], 16), "plain", 16, 12)))
	return UI.scroll(UI.col([UI.small("단계마다 한 주에 9골드의 유지비가 듭니다. 병참관이 있으면 줄어듭니다."), UI.grow(g)], 10), "fac_list")


static func _money(m: Control) -> Control:
	var w: World = m.w
	var v := UI.col([UI.label("한 주의 장부", UI.GOLD, 20)], 9)
	var rows := [["후원금", w.stipend()], ["명성으로 들어오는 돈", mini(w.s.fame, 200)], ["단원 급여", -w.wages()], ["참모 급여", -Club.staff_pay(w)], ["시설 유지비", -w.upkeep()]]
	var top := 1.0
	for r in rows:
		top = maxf(top, absf(r[1]))
	for r in rows:
		v.add_child(UI.row([UI.fixed(UI.label(r[0], UI.TEXT, 20), 190), UI.grow(Gauge.make(absf(r[1]), top, UI.GOOD if r[1] > 0 else UI.BAD, 12, "mn_" + r[0])), UI.fixed(UI.label(UI.signed(r[1]), UI.GOOD if r[1] > 0 else UI.BAD, 20), 90, 2)], 12))
	v.add_child(UI.rule())
	var n := w.net()
	v.add_child(UI.row([UI.grow(UI.label("7일마다 남는 돈", UI.GOLD, 21)), UI.head(UI.signed(n), 28, UI.GOOD if n >= 0 else UI.BAD)]))
	v.add_child(UI.small(("이대로면 %d주 뒤에 금고가 빕니다." % (w.s.gold / maxi(1, -n)) if n < 0 and w.s.gold > 0 else "의뢰와 상금은 여기에 들어 있지 않습니다.") + (" 빚이 %d주 이어지면 길드는 문을 닫습니다." % World.DEBT_LIMIT), UI.TORCH if n < 0 else UI.DIM, true))
	var ws := UI.col([UI.label("누구에게 얼마를 주는가", UI.GOLD, 20)], 5)
	var hs := w.my_heroes()
	hs.sort_custom(func(a, b): return a.wage > b.wage)
	for h in hs:
		var f := w.fair_wage(h)
		ws.add_child(UI.row([UI.face(h.cls, 32), UI.fixed(UI.label(h.short, UI.TEXT, 19), 90), UI.grow(Gauge.make(h.wage, maxf(1, hs[0].wage), UI.GOLD, 9)), UI.fixed(UI.label(str(h.wage), UI.TEXT, 19), 48, 2), UI.fixed(UI.label("제값 %d" % f, UI.TORCH if h.wage < f * 0.85 else UI.DIM, 17), 78, 2)], 10))
	return UI.row([UI.grow(v), UI.grow(UI.scroll(ws, "wages"))], 28)


static func _store(m: Control) -> Control:
	var w: World = m.w
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 8)
	var its: Array = w.s.items.duplicate()
	its.sort_custom(func(a, b): return a.rarity > b.rarity if a.rarity != b.rarity else a.price > b.price)
	for it in its:
		var b := UI.button("팔기 %d" % it.price, func(): pass, true, false, "coin")
		b.pressed.connect(func():
			m.fx.fly("coin", b.get_global_rect().get_center(), m.gold_at, 6 + it.rarity * 3)
			w.sell(it)
			m.play("coin")
			w.save_game()
			m.rebuild())
		g.add_child(UI.grow(UI.panel(UI.row([UI.icon(it.slot, 32, UI.RARE[it.rarity]), UI.grow(UI.col([UI.label(it.name, UI.RARE[it.rarity], 20), UI.small(m.item_text(it), UI.DIM, true)], 0)), b], 12), "plain", 12, 8)))
	if its.is_empty():
		return UI.col([UI.small("비어 있습니다. 원정에서 얻은 장비가 이곳에 쌓입니다.")])
	return UI.col([UI.row([UI.small("장비 %d점" % its.size()), UI.gap(), UI.button("모두에게 가장 좋은 장비를", m.act(func():
		m.play("clang")
		return "장비 %d개를 바꿨습니다" % w.auto_equip()), true, false, "anvil")]), UI.scroll(UI.grow(g), "inv")], 10)
