class_name InboxScreen
## 업무함: 편지를 읽고 답한다. 오른쪽에는 다음 경기, 올해의 과제, 소식.


static func page(m: Control) -> Control:
	var w: World = m.w
	var box: Array = w.s.inbox
	var now := {}
	for x in box:
		if x.no == m.letter:
			now = x
	if now.is_empty():
		var need := box.filter(func(x): return x.need)
		var unread := box.filter(func(x): return not x.read)
		now = need[-1] if need.size() else (unread[-1] if unread.size() else (box[0] if box.size() else {}))
		if not now.is_empty():
			m.letter = now.no
	var list := UI.col([], 4)
	for x in box:
		list.add_child(_line(m, x, not now.is_empty() and x.no == now.no))
	if not now.is_empty():
		now.read = true
	if box.is_empty():
		list.add_child(UI.small("새 편지가 없습니다."))
	var left := UI.wide(UI.titled("업무함", [UI.scroll(list, "mails")], 8, [UI.small("%d통" % box.size())], "inbox"), 350)
	return UI.row([left, UI.grow(_letter(m, now)), UI.wide(_side(m), 292)], 12)


static func _when(w: World, x: Dictionary) -> String:
	var d: int = w.today() - ((x.year - 1) * World.YEAR_DAYS + x.day)
	return "오늘" if d <= 0 else ("어제" if d == 1 else ("%d일 전" % d if d < 30 else "%d년 %d일" % [x.year, x.day]))


static func _line(m: Control, x: Dictionary, on: bool) -> Control:
	var dot := UI.icon("inbox", 20, UI.TORCH if x.need else (UI.GOLD if not x.read else UI.LOW))
	var a := UI.small(x.from, UI.TORCH if x.need else UI.DIM)
	a.clip_text = true
	var t := UI.label(x.title, UI.TEXT if not x.read or x.need or on else UI.DIM, 19)
	t.clip_text = true
	var v := UI.grow(UI.col([UI.row([UI.grow(a), UI.label("답 필요" if x.need else _when(m.w, x), UI.TORCH if x.need else UI.LOW, 16)]), UI.grow(t)], -2))
	return UI.card(UI.row([dot, v], 10), func():
		m.letter = x.no
		m.play("paper")
		m.rebuild(), on, 62, "row", 10, 4)


static func _letter(m: Control, x: Dictionary) -> Control:
	if x.is_empty():
		return UI.fill(UI.panel(UI.label("책상이 비어 있습니다.", UI.DIM)))
	var w: World = m.w
	var h := w.find(x.hero) if x.hero >= 0 else {}
	var hd := UI.row([], 14)
	if not h.is_empty():
		hd.add_child(UI.face(h.cls, 72, Color("5a4630")))
	var tt := UI.label(x.title, UI.INK, 25, true)
	tt.add_theme_font_override("font", UI.title)
	hd.add_child(UI.grow(UI.col([UI.label(x.from, Color("6a4a2c"), 18), tt], 0)))
	var kids: Array = [hd, UI.rule(Color("5a4024"))]
	for p in x.body.split("\n\n"):
		kids.append(UI.label(p, UI.INK, 21, true))
	if x.done != "":
		kids.append(UI.rule(Color("5a4024")))
		kids.append(UI.label(x.done, Color("6a2a1c"), 20, true))
	var paper := UI.fill(UI.panel(UI.scroll(UI.col(kids, 12), "letter"), "letter", 26, 22))
	var acts := UI.col([], 7)
	for i in x.acts.size():
		var a: Dictionary = x.acts[i]
		var b := UI.button(a.t, _answer.bind(m, x, i))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size.y = 50
		b.icon = Art.icon("next")
		if a.f == "raise" or a.f == "keep" or a.f == "sell":
			b.disabled = h.is_empty() or h.guild != w.s.me
		if a.f == "hall" and a.fx.get("gold", 0) < 0 and w.s.gold < -a.fx.gold:
			b.disabled = true
		acts.add_child(b)
	return UI.fill(UI.col([paper, acts], 10))


static func _answer(m: Control, x: Dictionary, i: int) -> void:
	var w: World = m.w
	var a: Dictionary = x.acts[i]
	if a.f == "go":
		m.show_screen(a.a)
	elif a.f == "see":
		if w.find(a.id).is_empty():
			m.toast("이제 만날 수 없는 영웅입니다")
		else:
			m.open_hero(a.id)
	else:
		Club.respond(w, x, i)
		m.play("coin" if a.f == "sell" else "stamp")
		w.save_game()
		m.rebuild()
		m.toast("답장을 보냈습니다")


static func _side(m: Control) -> Control:
	var w: World = m.w
	var v := UI.col([], 12)
	var opp := w.rival()
	if opp >= 0:
		var g: Dictionary = w.s.guilds[opp]
		var c := w.league_contract()
		var od := w.win_odds(opp)
		var vs := UI.row([UI.grow(UI.col([_mid(Crest.make(w.s.me, 56, true)), UI.center(UI.label(w.me().name, UI.TEXT, 18))], 2)), UI.head("%d" % w.round_no() + "차전", 20, UI.DIM),
			UI.grow(UI.col([_mid(Crest.make(opp, 56)), UI.center(UI.label(g.name, UI.TEXT, 18))], 2))], 4)
		for i in [0, 2]:
			vs.get_child(i).get_child(1).clip_text = true
		var b := UI.card(UI.col([vs, UI.center(UI.small("%s · %s" % [DB.region(c.region).name, DB.world.conditions[c.cond].name])), Gauge.make(od, 100, UI.BLUE, 9, "odds"), UI.center(UI.small("승산 %d%%" % od, UI.TEXT))], 5), m.go("delve"), false, 0, "btn", 12, 10)
		v.add_child(UI.titled("다음 경기", [b], 8, [], "tactics"))
	var gs := UI.col([], 6)
	for g in w.s.patron.goals:
		var n := Club.goal_now(w, g)
		gs.add_child(UI.row([UI.icon("check" if n[1] else "clock", 18, UI.GOOD if n[1] else UI.DIM), UI.grow(UI.col([UI.small(g.text, UI.TEXT, true), UI.label("%s · 지금 %s" % [g.grade, n[0]], UI.DIM, 16)], -2))], 8))
	v.add_child(UI.titled("올해의 과제", [gs], 8, [], "crown"))
	var ns := UI.col([], 6)
	for n in w.s.news.slice(0, 10):
		ns.add_child(UI.small(n, UI.TEXT if ns.get_child_count() == 0 else UI.DIM, true))
	v.add_child(UI.fill(UI.titled("소식", [UI.scroll(ns)], 8, [], "chronicle")))
	return v


static func _mid(c: Control) -> Control:
	c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return c
