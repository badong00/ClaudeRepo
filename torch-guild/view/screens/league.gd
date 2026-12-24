class_name LeagueScreen
## 리그: 순위, 일정과 결과, 개인 순위


static func page(m: Control) -> Control:
	var w: World = m.w
	var d: int = m.tab.get("div", w.me().div)
	var divs := UI.row([], 4)
	for i in range(1, World.DIVISIONS + 1):
		var b := UI.button("%d부" % i, func():
			m.tab.div = i
			m.fresh = true
			m.rebuild())
		UI.dress(b, "on" if i == d else "tab", 12, 4)
		b.custom_minimum_size.y = 38
		divs.add_child(b)
	var t := w.table(d)
	var pos := {}
	for i in t.size():
		pos[t[i].id] = i + 1
	var cols := [["", 34, func(g): return [str(pos[g.id]), UI.GOOD if pos[g.id] <= 2 and d > 1 else (UI.BAD if pos[g.id] >= 7 and d < World.DIVISIONS else UI.DIM)], null, 1],
		["길드", -1, func(g): return UI.row([Crest.make(g.id, 36, g.mine), UI.grow(UI.label(g.name, UI.GOLD if g.mine else UI.TEXT, 20))], 12), null, 0],
		["최근", 84, func(g): return UI.form_dots(g.form), null, 0], ["승", 40, func(g): return str(g.w), null, 2], ["패", 40, func(g): return str(g.l), null, 2],
		["기량", 56, func(g): return [str(int(w.strength(g.id))), UI.DIM], null, 2], ["승점", 56, func(g): return [str(g.pts), UI.GOLD], null, 2]]
	var note := ("1·2위는 올라갑니다" if d > 1 else "1위는 온 땅의 으뜸이 됩니다") + (" · 7·8위는 내려갑니다" if d < World.DIVISIONS else "")
	var left := UI.fill(UI.grow(UI.titled("%d부 리그" % d, [Table.make(m, "league", cols, t, func(g): _guild(m, g), func(g): return g.mine, 56), UI.small(note)], 6, [divs], "league"), 1.25))
	# 일정
	var sch := UI.col([], 4)
	for r in World.ROUNDS:
		for p in w.s.schedule[d][r]:
			if d != w.me().div or not p.has(w.s.me):
				continue
			var o: int = p[0] if p[1] == w.s.me else p[1]
			var done: bool = r < w.me().form.size()
			sch.add_child(UI.row([UI.fixed(UI.small("%d차전" % (r + 1)), 60), Crest.make(o, 24), UI.grow(UI.label(w.s.guilds[o].name, UI.TEXT if not done else UI.DIM, 19)),
				UI.label(("승" if w.me().form[r] else "패") if done else "%d일" % ((r + 1) * World.WEEK), (UI.GOOD if w.me().form[r] else UI.BAD) if done else UI.DIM, 19)], 8))
	if sch.get_child_count() == 0:
		sch.add_child(UI.small("우리가 있는 리그를 고르면 일정이 보입니다."))
	var best := UI.row([], 16)
	for k in [["rate", "평점"], ["kills", "처치"]]:
		var v := UI.col([UI.label(k[1], UI.GOLD, 18)], 4)
		var ls := w.leaders(d, k[0], 5)
		for i in ls.size():
			var h: Dictionary = ls[i][0]
			var mine: bool = h.guild == w.s.me
			var c := UI.row([UI.face(h.cls, 28), UI.grow(UI.label(h.short, UI.GOLD if mine else UI.TEXT, 18)), UI.label("%.2f" % ls[i][1] if k[0] == "rate" else str(int(ls[i][1])), UI.TEXT, 18)], 6)
			v.add_child(UI.card(c, func(): m.open_hero(h.id), false, 34, "row", 4, 1))
		if ls.is_empty():
			v.add_child(UI.small("아직 경기 전입니다"))
		best.add_child(UI.grow(v))
	var right := UI.fill(UI.grow(UI.col([UI.titled("우리 일정", [sch], 6, [], "day"), UI.fill(UI.titled("눈에 띄는 단원", [best], 6, [], "star"))], 12)))
	return UI.row([left, right], 12)


static func _guild(m: Control, g: Dictionary) -> void:
	var w: World = m.w
	var v := UI.col([], 4)
	var dim := {}
	for h in w.guild_heroes(g.id):
		v.add_child(UI.card(UI.row([Table.who(h, "%d살" % h.age), UI.stars(People.stars(w, People.read(w, h, "abil")), 17), UI.form_bars(h.ratings), UI.fixed(UI.label("%.1f" % People.form(h) if h.ratings.size() else "-", UI.rate_color(People.form(h)), 19), 36, 2)], 12), func():
			m.close(dim.d)
			m.open_hero(h.id), false, 54, "row"))
	var sc := UI.scroll(v)
	sc.custom_minimum_size = Vector2(620, 350)
	dim.d = m.popup("", [UI.row([Crest.make(g.id, 64, g.mine), UI.col([UI.head(g.name, 28, UI.TEXT), UI.small("%d부 %d위 · 기량 %d" % [g.div, w.rank(g), w.strength(g.id)])], 0)], 14), UI.rule(), sc], [["닫기", func(): pass]], 680)
