class_name HeroPage
## 영웅 한 사람: 능력치 18종, 능력 도형, 보고서, 기록, 장비, 마음


static func page(m: Control, h: Dictionary) -> Control:
	var w: World = m.w
	var mine: bool = h.guild == w.s.me
	var kn := People.know(w, h)
	var head := UI.row([UI.button("목록", m.close_hero, true, false, "back")], 8)
	if mine:
		var hs := w.my_heroes()
		var i := hs.find(h)
		for d in [-1, 1]:
			var b := UI.button("", func(): m.open_hero(hs[posmod(i + d, hs.size())].id), hs.size() > 1, false, "back" if d < 0 else "next")
			b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			b.custom_minimum_size.x = 46
			head.add_child(b)
	head.add_child(UI.gap())
	head.add_child(UI.button("그만 견주기" if m.versus >= 0 else "견주기", func():
		if m.versus >= 0:
			m.versus = -1
			m.rebuild()
		else:
			_versus(m, h), true, false, "squad"))
	if mine:
		_mine_acts(m, h, head)
	else:
		_other_acts(m, h, head)
	return UI.col([head, UI.fill(UI.row([UI.wide(_left(m, h, kn), 292), UI.wide(_middle(m, h), 440), UI.grow(_right(m, h))], 12))], 10)


static func _mine_acts(m: Control, h: Dictionary, r: Control) -> void:
	var w: World = m.w
	r.add_child(UI.button("부르기", func(): _talk(m, h), true, false, "support"))
	r.add_child(UI.button("명단에서 내리기" if h.get("listed", false) else "이적 명단", m.act(func():
		h.listed = not h.get("listed", false)
		if h.listed:
			h.trust = maxi(0, h.trust - 6)
			return "다른 길드가 알게 됩니다. 본인도 알게 됩니다."
		return ""), true, false, "market"))
	if h.contract <= 1 and h.contract >= 0:
		var closed: bool = h.get("closed", 0) > w.today()
		r.add_child(UI.button("재계약은 나중에" if closed else "재계약", func(): DealView.open(m, h, "renew"), not closed, true))
	r.add_child(UI.button("내보내기", func(): SquadScreen._let_go(m, h)))


static func _other_acts(m: Control, h: Dictionary, r: Control) -> void:
	var w: World = m.w
	var on: bool = w.s.scouting.has(h.id)
	if People.know(w, h) < 100:
		r.add_child(UI.button("정찰 멈추기" if on else "정찰 보내기", m.act(func(): return Club.scout(w, h)), true, false, "eye"))
	var watched: bool = w.s.watch.has(h.id)
	r.add_child(UI.button("눈여겨보는 중" if watched else "눈여겨보기", m.act(func():
		if watched:
			w.s.watch.erase(h.id)
		else:
			w.s.watch.append(h.id))))
	var full := w.my_heroes().size() >= w.capacity()
	var closed: bool = h.get("closed", 0) > w.today()
	var b := UI.button("숙소가 찼습니다" if full else ("지금은 듣지 않습니다" if closed else ("협상하기" if h.guild < 0 else "이적 제안")), func(): DealView.open(m, h, "sign" if h.guild < 0 else "buy"), not full and not closed, true, "market")
	r.add_child(b)


# ---------- 왼쪽: 사람 ----------

static func _left(m: Control, h: Dictionary, kn: int) -> Control:
	var w: World = m.w
	var mine: bool = h.guild == w.s.me
	var a := Actor.make(h.cls, Vector2(250, 146), "idle", 1.05)
	a.ready.connect(func(): a.create_tween().tween_callback(a.act.bind("attack")).set_delay(0.45))
	var c: Dictionary = DB.classes[h.cls]
	var kids: Array = [a, UI.center(UI.head(h.name, 26, UI.TEXT)),
		UI.row([UI.gap(), UI.icon(c.role, 18, UI.ROLE[c.role]), UI.small("%s · %s · %d살" % [c.name, DB.ROLE_NAME[c.role], h.age]), UI.gap()], 6), UI.rule()]
	if mine:
		var sq := UI.button(DB.manage.squad[h.squad].name, func(): _squad_role(m, h))
		sq.custom_minimum_size.y = 34
		sq.add_theme_font_size_override("font_size", 18)
		kids.append(UI.row([UI.grow(UI.small("약속한 자리")), sq]))
	else:
		kids.append(UI.pair("소속", w.s.guilds[h.guild].name if h.guild >= 0 else ("견습생" if h.origin == "견습생" else "자유 계약")))
	kids.append(UI.row([UI.grow(UI.small("지금 기량")), UI.stars(People.stars(w, People.read(w, h, "abil"))) if kn >= 25 else UI.small("모름")]))
	kids.append(UI.row([UI.grow(UI.small("잠재력")), UI.stars(People.stars(w, People.read(w, h, "pot"))) if kn >= 25 else UI.small("모름")]))
	if mine:
		for x in [["피로", h.fatigue, UI.tired_color(h.fatigue), "%d" % h.fatigue], ["사기", h.morale, UI.mood_color(h.morale), People.morale_word(h.morale)], ["신뢰", h.trust, UI.mood_color(h.trust + 8), "%d" % h.trust]]:
			kids.append(UI.row([UI.fixed(UI.small(x[0]), 40), UI.grow(Gauge.make(x[1], 100, x[2], 10, "h%d%s" % [h.id, x[0]])), UI.fixed(UI.label(x[3], x[2], 17), 64, 2)], 8))
		var st := SquadScreen.state_tag(w, h)
		kids.append(UI.pair("상태", st[0], st[1]))
		kids.append(UI.pair("서약", "%d년 · 주급 %d" % [maxi(0, h.contract), h.wage], UI.TORCH if h.contract <= 1 else UI.TEXT))
	else:
		kids.append(UI.row([UI.fixed(UI.small("파악"), 40), UI.grow(Gauge.make(kn, 100, UI.BLUE, 10, "k%d" % h.id)), UI.fixed(UI.label(People.know_word(kn), UI.BLUE, 17), 96, 2)], 8))
		if kn >= 25:
			kids.append(UI.pair("추천", People.grade(w, h), UI.GOLD))
		kids.append(UI.pair("바라는 주급", "약 %d" % w.ask_wage(h)))
		kids.append(UI.pair("이적료" if h.guild >= 0 else "영입비", UI.num(w.price(h) if h.guild >= 0 else w.fee(h))))
	kids.append(UI.pair("고향", h.home))
	return UI.fill(UI.panel(UI.col(kids, 4)))


static func _squad_role(m: Control, h: Dictionary) -> void:
	var w: World = m.w
	var kids: Array = [UI.small("출전 비율이 약속에 못 미치면 불만이 쌓입니다. 자리를 낮추면 신뢰를 잃습니다.", UI.DIM, true)]
	var keys := ["core", "first", "turn", "young"]
	var dim := {}
	for k in keys:
		var q: Dictionary = DB.manage.squad[k]
		kids.append(UI.card(UI.row([UI.fixed(UI.label(q.name, UI.GOLD), 80), UI.grow(UI.small(q.desc)), UI.small("%d%%" % (q.share * 100), UI.TEXT)]), func():
			var d := keys.find(h.squad) - keys.find(k)
			m.close(dim.d)
			if d < 0:
				h.trust = maxi(0, h.trust + d * 9)
				h.morale = maxi(0, h.morale + d * 7)
			elif d > 0:
				h.trust = mini(100, h.trust + d * 5)
				h.morale = mini(100, h.morale + d * 5)
			h.squad = k
			w.save_game()
			m.rebuild(), h.squad == k, 50))
	dim.d = m.popup("%s의 자리" % h.short, kids, [["닫기", func(): pass]])


static func _talk(m: Control, h: Dictionary) -> void:
	var w: World = m.w
	var wait: int = h.get("talked", 0) - w.today()
	if wait > 0:
		m.toast("얼마 전에 이야기했습니다. %d일 뒤에 다시 부르세요" % wait)
		return
	var dim := {}
	var kids: Array = [UI.row([UI.face(h.cls, 72), UI.label("%s 방으로 들어와 자리에 앉습니다. 무슨 이야기를 하시겠습니까?" % DB.j(h.short, "이/가"), UI.TEXT, 21, true)], 14)]
	for t in Club.talks(w, h):
		var b := UI.button(t[0], func():
			var out := Club.talk(w, h, t[1])
			m.close(dim.d)
			w.save_game()
			m.rebuild()
			m.popup(h.name, [UI.row([UI.face(h.cls, 72), UI.label(out, UI.TEXT, 21, true)], 14), UI.row([UI.icon("heart", 20), UI.small("신뢰 %d · 사기 %s" % [h.trust, People.morale_word(h.morale)])])], [["돌려보낸다", func(): pass]]))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		kids.append(b)
	dim.d = m.popup("%s 불렀습니다" % DB.j(h.short, "을/를"), kids, [["그냥 돌려보낸다", func(): pass]])


static func _versus(m: Control, h: Dictionary) -> void:
	var w: World = m.w
	var v := UI.col([], 4)
	var dim := {}
	for o in w.my_heroes():
		if o.id != h.id:
			v.add_child(UI.card(UI.row([Table.who(o), UI.label(str(int(o.abil)), UI.GOLD)]), func():
				m.versus = o.id
				m.close(dim.d)
				m.fresh = true
				m.rebuild(), false, 54, "row"))
	var sc := UI.scroll(v)
	sc.custom_minimum_size = Vector2(520, 380)
	dim.d = m.popup("누구와 견줄까요?", [sc], [["닫기", func(): pass]], 560)


# ---------- 가운데: 능력치 ----------

static func _middle(m: Control, h: Dictionary) -> Control:
	var w: World = m.w
	var ws: Dictionary = DB.manage.weights[People.role(h)]
	var o := w.find(m.versus) if m.versus >= 0 else {}
	var cols := UI.row([], 8)
	for g in DB.manage.groups:
		var v := UI.col([UI.label(DB.manage.groups[g], UI.GOLD, 18)], 2)
		for a in DB.manage.attrs:
			if a.group == g:
				v.add_child(_attr(m, h, o, a, ws.get(a.id, 0)))
		cols.add_child(UI.grow(v))
	var sets: Array = [[Radar.read(w, h), UI.TORCH]]
	if not o.is_empty():
		sets.push_front([Radar.read(w, o), UI.BLUE])
	var rd := Radar.make(sets, 214)
	var side := UI.col([], 5)
	if not o.is_empty():
		side.add_child(UI.row([UI.icon("up", 14, UI.TORCH), UI.label(h.short, UI.TORCH, 19)], 6))
		side.add_child(UI.row([UI.icon("up", 14, UI.BLUE), UI.label(o.short, UI.BLUE, 19)], 6))
	if People.know(w, h) >= 100:
		var sp := w.battle_spec(h, [h], false)
		for x in [["체력", str(sp.max_hp)], ["공격", str(sp.atk)], ["방어", str(sp.def)], ["공격 간격", "%.2f초" % (sp.cd / float(Battle.TICK_RATE))], ["치명타", "%d%%" % sp.crit], ["회피", "%d%%" % sp.evade]]:
			side.add_child(UI.pair(x[0], x[1]))
	else:
		side.add_child(UI.small("더 살펴보아야 싸우는 힘을 가늠할 수 있습니다.", UI.DIM, true))
	var c: Dictionary = DB.classes[h.cls]
	return UI.fill(UI.panel(UI.col([cols, UI.rule(), UI.fill(UI.row([rd, UI.grow(side)], 6)), UI.rule(), UI.row([UI.icon("bolt", 20, UI.TORCH), UI.label(c.skill_name, UI.TORCH, 19), UI.small(c.desc, UI.DIM, true)], 8)], 8)))


static func _attr(m: Control, h: Dictionary, o: Dictionary, a: Dictionary, wt: int) -> Control:
	var w: World = m.w
	var r := People.seen(w, h, a.id)
	var t := "?" if r.is_empty() else (str(r[0]) if r[0] == r[1] else "%d-%d" % r)
	var c := UI.LOW if r.is_empty() else UI.attr_color((r[0] + r[1]) / 2.0)
	var row := UI.row([UI.grow(UI.label(a.name, UI.TEXT if wt >= 3 else UI.DIM, 18))], 3)
	if not o.is_empty() and r.size() and r[0] == r[1]:
		var q := People.seen(w, o, a.id)
		var d: int = r[0] - (q[0] if q.size() else r[0])
		if d != 0:
			row.add_child(UI.label("%+d" % d, UI.GOOD if d > 0 else UI.BAD, 16))
	elif h.guild == w.s.me:
		var d := int(h.attr[a.id]) - int(h.attr0[a.id])
		if d != 0:
			row.add_child(UI.icon("up" if d > 0 else "down", 11, UI.GOOD if d > 0 else UI.BAD))
	row.add_child(UI.fixed(UI.label(t, c, 20), 40 if t.length() > 3 else 26, 2))
	var b := UI.card(row, func(): m.toast("%s: %s" % [a.name, a.desc]), false, 31, "row", 7, 0)
	b.cue = "hover"
	if wt >= 4:
		b.add_theme_stylebox_override("normal", Iron.of("tab_on", 0, 0))
	return b


# ---------- 오른쪽 ----------

static func _right(m: Control, h: Dictionary) -> Control:
	var w: World = m.w
	var mine: bool = h.guild == w.s.me
	var items := [["report", "보고"], ["past", "기록"]] + ([["gear", "장비"], ["mind", "마음"]] if mine else [])
	var now: String = m.tab.get("hero", "report")
	if not mine and now in ["gear", "mind"]:
		now = "report"
	var v: Control = {"report": _report, "past": _past, "gear": _gear, "mind": _mind}[now].call(m, h)
	return UI.fill(UI.panel(UI.col([UI.tabs(items, now, func(t):
		m.tab.hero = t
		m.rebuild()), UI.rule(), UI.scroll(v, "hero_" + now)], 6)))


static func _report(m: Control, h: Dictionary) -> Control:
	var w: World = m.w
	var kn := People.know(w, h)
	var v := UI.col([], 7)
	var by: Variant = w.s.staff["coach" if h.guild == w.s.me else "scout"]
	v.add_child(UI.small("%s의 보고" % (by.name if by != null else ("부관" if h.guild == w.s.me else "떠도는 소문"))))
	if kn >= 60:
		v.add_child(UI.pair("성격", People.personality(h), UI.GOLD))
	for x in People.report(w, h):
		v.add_child(UI.row([UI.icon("check" if x[1] else "cross", 15, UI.GOOD if x[1] else UI.BAD), UI.label(x[0], UI.TEXT, 19, true)], 8))
	if kn >= 25 and h.traits.size():
		v.add_child(UI.rule())
		for t in h.traits:
			var tr: Dictionary = DB.world.traits[t]
			v.add_child(UI.row([UI.label(tr.name, UI.GOOD if tr.good else UI.BAD, 19), UI.small(tr.desc, UI.DIM, true)], 10))
	if h.guild == w.s.me:
		v.add_child(UI.rule())
		var g: Dictionary = DB.world.goals[h.goal]
		v.add_child(UI.row([UI.label("소원", UI.BLUE, 19), UI.small("%s (%s)" % [g.name, "이뤘다" if h.goal_done else "%d/%d" % [mini(h.stats[g.stat], g.need), g.need]], UI.DIM, true)], 10))
		if h.curve.size() > 1:
			v.add_child(UI.small("능력의 흐름 (주마다)"))
			v.add_child(Graph.make([[h.curve + [h.abil], UI.TORCH, "능력"]], 118))
		else:
			v.add_child(UI.small("첫 주가 지나면 성장 그래프가 그려집니다."))
	return v


static func _past(m: Control, h: Dictionary) -> Control:
	var v := UI.col([], 7)
	if h.ratings.size():
		var r := UI.row([], 4)
		for x in h.ratings:
			var b := UI.panel(UI.center(UI.label("%.1f" % x, UI.rate_color(x), 18)), "inset", 5, 3)
			r.add_child(b)
		v.add_child(UI.small("최근 평점"))
		v.add_child(r)
	var s: Dictionary = h.season
	v.add_child(UI.label("올해", UI.GOLD, 19))
	for x in [["출전", str(s.apps)], ["평점", "%.2f" % (s.sum / s.apps) if s.apps else "-"], ["처치", str(s.kills)], ["최우수", str(s.mvp)], ["준 피해", UI.num(s.dmg)], ["치유", UI.num(s.heal)]]:
		v.add_child(UI.pair(x[0], x[1]))
	v.add_child(UI.rule())
	v.add_child(UI.label("지나온 길", UI.GOLD, 19))
	if h.past.is_empty():
		v.add_child(UI.small("아직 남은 기록이 없습니다."))
	for i in range(h.past.size() - 1, -1, -1):
		var p: Dictionary = h.past[i]
		v.add_child(UI.row([UI.fixed(UI.small("%d년" % p.year), 44), UI.grow(UI.label("%s (%d부)" % [p.guild, p.div], UI.TEXT, 18)), UI.small("%d경기" % p.apps), UI.fixed(UI.label("%.2f" % p.rate, UI.rate_color(p.rate), 18), 46, 2)], 8))
	return v


static func _gear(m: Control, h: Dictionary) -> Control:
	var w: World = m.w
	var v := UI.col([], 8)
	for slot in ["weapon", "armor", "trinket"]:
		var it: Variant = h.gear[slot]
		var nm: String = {"weapon": "무기", "armor": "방어구", "trinket": "장신구"}[slot]
		v.add_child(UI.card(UI.row([UI.icon(slot, 34, UI.RARE[it.rarity] if it != null else UI.LOW), UI.grow(UI.col([UI.small(nm), UI.label(it.name if it != null else "비어 있음", UI.RARE[it.rarity] if it != null else UI.LOW, 20),
			UI.small(m.item_text(it) if it != null else "눌러서 고르기", UI.DIM, true)], 0)), UI.icon("next", 14, UI.DIM)], 12), func(): _pick_gear(m, h, slot)))
	v.add_child(UI.button("모두에게 가장 좋은 장비를", m.act(func():
		m.play("clang")
		return "장비 %d개를 바꿨습니다" % w.auto_equip()), true, false, "anvil"))
	return v


static func _pick_gear(m: Control, h: Dictionary, slot: String) -> void:
	var w: World = m.w
	var now: Variant = h.gear[slot]
	var v := UI.col([], 4)
	var dim := {}
	var pool: Array = w.s.items.filter(func(it): return it.slot == slot)
	pool.sort_custom(func(a, b): return a.atk + a.hp + a.def > b.atk + b.hp + b.def)
	for it in pool.slice(0, 30):
		var diff := UI.row([], 10)
		for k in [["atk", "공격"], ["hp", "체력"], ["def", "방어"]]:
			var d: int = it[k[0]] - (now[k[0]] if now != null else 0)
			if d != 0:
				diff.add_child(UI.label("%s %+d" % [k[1], d], UI.GOOD if d > 0 else UI.BAD, 18))
		v.add_child(UI.card(UI.row([UI.icon(slot, 28, UI.RARE[it.rarity]), UI.grow(UI.col([UI.label(it.name, UI.RARE[it.rarity], 20), UI.small(m.item_text(it))], 0)), diff], 12), func():
			w.equip(h, it)
			m.play("clang")
			m.close(dim.d)
			w.save_game()
			m.rebuild(), false, 62, "row"))
	if pool.is_empty():
		v.add_child(UI.small("창고에 맞는 장비가 없습니다. 원정에서 얻습니다."))
	var sc := UI.scroll(v)
	sc.custom_minimum_size = Vector2(680, 330)
	dim.d = m.popup("장비 고르기", [UI.small("지금: %s" % (now.name + "  " + m.item_text(now) if now != null else "없음"), UI.TEXT), sc], [["닫기", func(): pass]], 730)


static func _mind(m: Control, h: Dictionary) -> Control:
	var w: World = m.w
	var v := UI.col([], 8)
	for x in People.moods(w, h):
		var r := UI.row([UI.fixed(UI.label(x[0], UI.TEXT, 19), 66)], 8)
		r.add_child(face_mark(x[1]))
		r.add_child(UI.small(x[2], UI.DIM, true))
		v.add_child(r)
	v.add_child(UI.rule())
	v.add_child(UI.pair("위계", People.hierarchy(w)[People.rank_of(w, h)][0], UI.GOLD))
	for g in People.groups(w):
		if g[1].any(func(o): return o.id == h.id):
			v.add_child(UI.pair("무리", g[0]))
	var near := []
	for o in w.my_heroes():
		if o.id != h.id and w.bond(h.id, o.id) > 0:
			near.append([o, w.bond(h.id, o.id)])
	near.sort_custom(func(a, b): return a[1] > b[1])
	if near.size():
		v.add_child(UI.small("가까운 동료"))
	for x in near.slice(0, 5):
		v.add_child(UI.row([UI.face(x[0].cls, 32), UI.grow(UI.label(x[0].short, UI.TEXT, 19)), UI.wide(Gauge.make(minf(x[1], 5), 5, UI.GOLD if x[1] >= 5 else UI.BLUE, 8), 90), UI.fixed(UI.small("전우" if x[1] >= 5 else "%d/5" % x[1], UI.GOLD if x[1] >= 5 else UI.DIM), 40, 2)], 8))
	return v


## 만족도 표시: -2 ~ 2
static func face_mark(v: int) -> Control:
	return UI.icon(["down", "down", "check", "up", "up"][v + 2], 16, [UI.BAD, UI.TORCH, UI.DIM, UI.GOOD, Color("ffd27a")][v + 2])
