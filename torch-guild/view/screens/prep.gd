class_name PrepScreen
## 원정: 의뢰를 고르거나, 경기 날에는 상대를 살피고 떠난다.


static func danger_word(avg: float, danger: int) -> Array:
	var d := avg - World.suggested(danger)
	if d >= 8:
		return ["쉬움", UI.GOOD]
	if d >= -3:
		return ["알맞음", UI.BLUE]
	return ["위험", UI.TORCH] if d >= -11 else ["무모함", UI.BAD]


static func party_abil(w: World) -> float:
	var t := 0.0
	for id in w.s.party:
		t += w.hero(id).abil
	return t / World.PARTY


static func page(m: Control) -> Control:
	var w: World = m.w
	var s := w.s
	s.party = s.party.filter(func(id): return s.heroes.has(id) and w.can_go(s.heroes[id]))
	var league := w.is_match_day()
	if not league and (m.job < 0 or m.job >= s.contracts.size() or s.contracts[m.job].done):
		m.job = -1
		for i in s.contracts.size():
			if not s.contracts[i].done:
				m.job = i
				break
	var left: Control
	if league:
		left = _rival(m)
	else:
		var v := UI.col([], 8)
		for i in s.contracts.size():
			v.add_child(_job(m, i))
		left = UI.fill(UI.titled("의뢰", [UI.scroll(v, "jobs")], 8, [UI.small("7일마다 바뀝니다")], "delve"))
	UI.grow(left, 1.12)
	# 오른쪽: 파티
	var cond := TacticsScreen.cond(m)
	var party: Array = s.party.map(func(id): return w.hero(id))
	var syn := World.synergies(party)
	var tags := HFlowContainer.new()
	tags.add_theme_constant_override("h_separation", 6)
	tags.add_theme_constant_override("v_separation", 6)
	for x in syn:
		tags.add_child(UI.panel(UI.label("%s%s%s" % [x.name, " 공격 +%d" % x.atk if x.atk else "", " 체력 +%d" % x.hp if x.hp else ""], UI.GOOD, 17), "inset", 9, 3))
	if syn.is_empty():
		tags.add_child(UI.small("조합 효과 없음"))
	var plans := UI.row([UI.fixed(UI.small("작전"), 40)], 6)
	for k in DB.world.plans:
		var b := UI.button("%s %d" % [DB.world.plans[k].name, s.fam[k]], m.act(func(): s.plan = k))
		UI.dress(b, "on" if s.plan == k else "btn", 8)
		plans.add_child(UI.grow(b))
	var warn := UI.col([], 5)
	var cd: Dictionary = DB.world.conditions[cond]
	warn.add_child(_note("clock" if cond == "none" else "bolt", "%s: %s" % [cd.name, cd.desc], UI.DIM if cond == "none" else UI.TORCH))
	if s.party.size() < World.PARTY and s.party.size() > 0:
		warn.add_child(_note("cross", "네 명이 차지 않았습니다. 모자란 채로도 떠날 수 있습니다", UI.BAD))
	var tired := party.filter(func(h): return h.fatigue >= 60)
	if tired.size():
		warn.add_child(_note("heart", "%s 지쳐 있습니다. 제 힘을 내지 못합니다" % DB.j(tired[0].short, "이/가"), UI.TORCH))
	if party.size() and not party.any(func(h): return People.role(h) in ["healer", "support"]):
		warn.add_child(_note("healer", "치유할 사람이 없습니다", UI.TORCH))
	var ready: bool = s.party.size() > 0 and not s.game_over and (league or m.job >= 0)
	var go := UI.button("출전한다" if league else "떠난다", m.depart, ready, true, "tactics" if league else "delve")
	# 나갈 수 있는 사람이 한 명도 없으면 기권할 수밖에 없다
	if league and not w.my_heroes().any(w.can_go):
		go = UI.button("기권한다", func():
			w.finish_round(false)
			w.save_game()
			m.play("lose")
			m.show_screen("league"), true, true, "cross")
		ready = false
		warn.add_child(_note("cross", "싸울 수 있는 단원이 한 명도 없습니다", UI.BAD))
	go.custom_minimum_size.y = 62
	go.add_theme_font_override("font", UI.title)
	go.add_theme_font_size_override("font_size", 26)
	go.hot = ready
	go.cue = "clang"
	var right := UI.fill(UI.grow(UI.titled("떠날 사람", [TacticsScreen.slots(m, 158), tags, plans, UI.rule(), UI.fill(UI.scroll(warn, "warn")), UI.row([UI.button("세부 전술", m.go("tactics")), UI.grow(go)])], 10,
		[UI.button("알아서 고르기", m.act(func(): s.party = w.auto_party(cond)))], "squad")))
	return UI.row([left, right], 12)


static func _note(ic: String, t: String, c: Color) -> Control:
	return UI.row([UI.icon(ic, 17, c), UI.label(t, c if c != UI.DIM else UI.TEXT, 19, true)], 8)


static func _job(m: Control, i: int) -> Control:
	var w: World = m.w
	var c: Dictionary = w.s.contracts[i]
	var cd: Dictionary = DB.world.conditions[c.cond]
	var dw := danger_word(party_abil(w), c.danger)
	var on: bool = i == m.job
	var pic := Control.new()
	pic.custom_minimum_size = Vector2(148, 92)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pic.draw.connect(func():
		pic.draw_texture_rect_region(Art.scene(c.region), Rect2(Vector2.ZERO, pic.size), Rect2(172, 10, 296, 184), Color(0.35, 0.35, 0.35) if c.done else (Color.WHITE if on else Color(0.72, 0.72, 0.72)))
		pic.draw_rect(Rect2(Vector2.ZERO, pic.size), UI.GOLD if on else Color("4a4238"), false, 1.5))
	var skulls := UI.row([], 1)
	for q in 10:
		skulls.add_child(UI.icon("skull", 13, (UI.BAD if c.danger >= 7 else (UI.TORCH if c.danger >= 4 else UI.GOLD)) if q < c.danger else Color(1, 1, 1, 0.09)))
	var boss: Dictionary = DB.monsters[DB.region(c.region).boss]
	var v := UI.grow(UI.col([UI.row([UI.grow(UI.head(DB.region(c.region).name, 23, UI.DIM if c.done else UI.TEXT)), UI.label("다녀옴" if c.done else dw[0], UI.LOW if c.done else dw[1], 19)]),
		UI.row([skulls, UI.gap(), UI.icon("coin", 17), UI.label(UI.num(c.gold), UI.GOLD, 19)], 5),
		UI.row([UI.small("방 %d개 · 우두머리 %s" % [c.rooms, boss.name]), UI.gap(), UI.label(cd.name, UI.DIM if c.cond == "none" else UI.TORCH, 18)])], 3))
	var kids := UI.col([UI.row([pic, v], 14)], 8)
	if on and not c.done:
		kids.add_child(UI.small("\"%s\"" % DB.region(c.region).text, UI.DIM, true))
	var b := UI.card(kids, func():
		m.job = i
		m.play("paper")
		m.rebuild(), on, 0, "btn", 10, 9)
	b.disabled = c.done
	return b


# ---------- 상대 분석 ----------

static func _rival(m: Control) -> Control:
	var w: World = m.w
	var opp := w.rival()
	var g: Dictionary = w.s.guilds[opp]
	var c := w.league_contract()
	var od := w.win_odds(opp)
	var top := UI.row([Crest.make(opp, 74), UI.grow(UI.col([UI.head(g.name, 28, UI.TEXT), UI.small("%d위 · %d승 %d패 · 기량 %d (우리 %d)" % [w.rank(g), g.w, g.l, w.strength(opp), w.strength(w.s.me)]), UI.row([UI.form_dots(g.form), UI.small("최근 경기")] if g.form.size() else [UI.small("시즌 첫 경기")])], 2)),
		UI.col([UI.center(UI.small("승산")), UI.center(UI.head("%d%%" % od, 34, UI.GOOD if od >= 55 else (UI.TEXT if od >= 40 else UI.BAD)))], -4)], 14)
	var v := UI.col([], 5)
	var foes := w.guild_heroes(opp).slice(0, World.PARTY)
	for h in foes:
		var on: bool = m.target == h.id
		var kn := People.know(w, h)
		var note: Array = People.report(w, h)[0]
		var b := UI.button("노리는 중" if on else "노리기", func():
			m.target = -1 if on else h.id
			m.play("clang")
			m.rebuild(), true, false, "training")
		UI.dress(b, "main" if on else "btn", 10)
		b.custom_minimum_size = Vector2(122, 44)
		v.add_child(UI.panel(UI.row([UI.face(h.cls, 54, UI.TORCH if on else UI.ROLE[People.role(h)].darkened(0.2)),
			UI.grow(UI.col([UI.row([UI.label(h.name, UI.TEXT, 19), UI.icon(People.role(h), 15, UI.ROLE[People.role(h)]), UI.small(DB.classes[h.cls].name)], 6), UI.row([UI.small(note[0], UI.TEXT if kn >= 25 else UI.LOW), UI.small("평점 %.1f" % People.form(h) if h.ratings.size() else "")], 10)], 0)),
			UI.stars(People.stars(w, People.read(w, h, "abil")), 16) if kn >= 25 else UI.label("?", UI.LOW, 20), b], 12), "plain", 10, 7))
	var tip := _advice(w, foes, c)
	var ad: Variant = w.s.staff.aide
	var kids: Array = [top, UI.rule(), UI.small("두 길드가 같은 방 두 개를 지난 뒤, 마지막 방에서 맞붙습니다. 덜 다친 쪽이 유리합니다.", UI.DIM, true), UI.scroll(v, "foes"),
		UI.panel(UI.row([UI.icon("support", 24), UI.col([UI.small("부관 %s" % ad.name if ad != null else "부관 자리가 비어 있습니다"), UI.label(tip, UI.TEXT, 19, true)], 0)], 12), "hot", 14, 9)]
	kids[4].get_child(0).get_child(1).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return UI.fill(UI.titled("상대 분석", kids, 8, [UI.small("%s · %s" % [DB.region(c.region).name, DB.world.conditions[c.cond].name], UI.TORCH)], "eye"))


static func _advice(w: World, foes: Array, c: Dictionary) -> String:
	var healer := foes.filter(func(h): return People.role(h) in ["healer", "support"])
	var back := foes.filter(func(h): return DB.classes[h.cls].range > 100)
	if c.cond != "none":
		return "%s 싸움입니다. %s." % [DB.world.conditions[c.cond].name, DB.world.conditions[c.cond].tip]
	if healer.size():
		return "%s 살아 있으면 싸움이 길어집니다. 먼저 노리십시오." % DB.j(healer[0].short, "이/가")
	if back.size() >= 3:
		return "뒷줄에 힘이 몰려 있습니다. 근접 단원에게 뒷줄을 노리라고 하십시오."
	return "앞줄이 단단합니다. 약해진 적부터 쓰러뜨리는 편이 낫습니다."
