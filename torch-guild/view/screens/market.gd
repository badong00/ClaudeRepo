class_name MarketScreen
## 영입: 찾아온 후보, 다른 길드의 영웅, 정찰대


static func _pool(m: Control, now: String) -> Array:
	var w: World = m.w
	if now == "here":
		return w.s.market
	var all: Array = w.s.heroes.values().filter(func(h): return h.guild != w.s.me) + w.s.market
	if now == "watch":
		return all.filter(func(h): return w.s.scouting.has(h.id) or w.s.watch.has(h.id) or h.get("know", 0) >= 60 and h.guild >= 0)
	var d: int = w.me().div
	var r: String = m.tab.get("role", "all")
	var out: Array = all.filter(func(h): return h.guild >= 0 and absi(w.s.guilds[h.guild].div - d) <= 1 and (r == "all" or People.role(h) == r))
	out.sort_custom(func(a, b): return _score(w, a) > _score(w, b))
	return out.slice(0, 40)


static func _score(w: World, h: Dictionary) -> float:
	return People.read(w, h, "abil") + maxf(0, People.read(w, h, "pot") - People.read(w, h, "abil")) * 0.3 - maxf(0, h.age - 30) * 2 + h.get("know", 0) * 0.02


static func page(m: Control) -> Control:
	var w: World = m.w
	var now: String = m.tab.get("market", "here")
	var hs := _pool(m, now)
	var unk := func(h: Dictionary, v: Variant): return v if People.know(w, h) >= 25 else ["?", UI.LOW]
	var cols := [["영웅", -1, func(h): return Table.who(h, h.origin if h.guild < 0 else w.s.guilds[h.guild].name, "eye" if w.s.scouting.has(h.id) else ("star" if w.s.watch.has(h.id) else "")), func(h): return h.name, 0],
		["나이", 48, func(h): return str(h.age), func(h): return h.age, 2],
		["기량", 96, func(h): return UI.stars(People.stars(w, People.read(w, h, "abil")), 18) if People.know(w, h) >= 25 else UI.label("?", UI.LOW, 19), func(h): return People.read(w, h, "abil"), 0],
		["잠재력", 96, func(h): return UI.stars(People.stars(w, People.read(w, h, "pot")), 18) if People.know(w, h) >= 25 else UI.label("?", UI.LOW, 19), func(h): return People.read(w, h, "pot"), 0],
		["파악", 82, func(h): return Gauge.make(People.know(w, h), 100, UI.BLUE, 8, "k%d" % h.id), func(h): return People.know(w, h), 0],
		["추천", 56, func(h): return unk.call(h, [People.grade(w, h), UI.GOLD]), func(h): return People.read(w, h, "abil") if People.know(w, h) >= 25 else 0.0, 1],
		["평점", 56, func(h): return ["%.2f" % (h.season.sum / h.season.apps) if h.season.apps else "-", UI.rate_color(h.season.sum / h.season.apps if h.season.apps else 0.0)], func(h): return h.season.sum / maxf(1, h.season.apps), 2],
		["주급", 60, func(h): return str(w.ask_wage(h)), func(h): return w.ask_wage(h), 2],
		["드는 돈", 82, func(h): return [UI.num(w.fee(h) if h.guild < 0 else w.price(h)), UI.TEXT if w.s.gold >= (w.fee(h) if h.guild < 0 else w.price(h)) else UI.BAD], func(h): return w.fee(h) if h.guild < 0 else w.price(h), 2]]
	var kids: Array = []
	match now:
		"here":
			kids.append(UI.row([UI.small("7일마다 새 얼굴이 찾아옵니다. 다음까지 %d일" % (World.WEEK - (w.s.day - 1) % World.WEEK)), UI.gap(), UI.small("숙소 %d/%d" % [w.my_heroes().size(), w.capacity()])]))
		"rivals":
			var r := UI.row([UI.small("역할")], 4)
			for k in ["all"] + UI.ROLE.keys():
				var b := UI.button("전체" if k == "all" else "", func():
					m.tab.role = k
					m.fresh = true
					m.rebuild(), true, false, "" if k == "all" else k)
				UI.dress(b, "on" if m.tab.get("role", "all") == k else "tab", 9, 4)
				b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
				b.custom_minimum_size = Vector2(46, 38)
				r.add_child(b)
			r.add_child(UI.gap())
			r.add_child(UI.small("위아래 한 단계 리그까지 보입니다"))
			kids.append(r)
		"watch":
			kids.append(UI.row([UI.small("정찰 중 %d/%d명 · 하루에 %d%%씩 파악합니다" % [w.s.scouting.size(), Club.slots(w), 9 + Club.skill(w, "scout") * 6 / 5]), UI.gap(), UI.small("정찰대장 %s" % (w.s.staff.scout.name if w.s.staff.scout != null else "자리 비어 있음"))]))
	kids.append(Table.make(m, "market_" + now, cols, hs, func(h): m.open_hero(h.id), func(_h): return false, 52))
	if hs.is_empty():
		kids.append(UI.center(UI.small({"here": "후보를 모두 만났습니다. 다음 주에 새로 찾아옵니다.", "rivals": "조건에 맞는 영웅이 없습니다.", "watch": "아직 아무도 살피지 않았습니다. 영웅을 눌러 정찰을 보내세요."}[now])))
	return UI.fill(UI.titled("영입", kids, 6, [UI.tabs([["here", "찾아온 후보"], ["rivals", "다른 길드"], ["watch", "정찰대"]], now, m.pick_tab)], "market"))
