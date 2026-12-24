class_name SquadScreen
## 선수단: 정렬하고 견주는 표

const SHORT := {"skill": "무기", "aim": "사격", "spell": "주문", "guard": "방어", "crit": "급소", "evade": "회피", "str": "힘", "vit": "활력", "sta": "지구", "agi": "민첩", "spd": "속도", "mend": "회복",
	"cmp": "침착", "brv": "용맹", "dec": "판단", "team": "협동", "ldr": "통솔", "pos": "위치"}


static func state_tag(w: World, h: Dictionary) -> Array:
	var t := w.hero_state(h)
	return [t, UI.BAD if h.wound > 0 else (UI.TORCH if h.away > 0 or h.fatigue >= 60 else UI.GOOD)]


static func page(m: Control) -> Control:
	var w: World = m.w
	var hs := w.my_heroes()
	var now: String = m.tab.get("squad", "base")
	var who := ["영웅", -1, func(h): return Table.who(h, "", "crown" if w.captain(w.my_heroes()).id == h.id else ("training" if h.mentor >= 0 else "")), func(h): return h.name, 0]
	var cols: Array = [who]
	match now:
		"base":
			cols.append_array([["자리", 64, func(h): return DB.manage.squad[h.squad].name, func(h): return -["core", "first", "turn", "young"].find(h.squad), 0],
				["상태", 92, func(h): return state_tag(w, h), func(h): return -h.wound * 100 - h.fatigue, 0],
				["피로", 82, func(h): return Gauge.make(h.fatigue, 100, UI.tired_color(h.fatigue), 9, "f%d" % h.id), func(h): return h.fatigue, 0],
				["사기", 84, func(h): return [People.morale_word(h.morale), UI.mood_color(h.morale)], func(h): return h.morale, 0],
				["능력", 52, func(h): return [str(int(h.abil)), UI.GOLD], func(h): return h.abil, 2],
				["기량 / 잠재", 200, func(h): return UI.row([UI.stars(People.stars(w, h.abil), 17), UI.stars(People.stars(w, People.read(w, h, "pot")), 17)], 14), func(h): return People.read(w, h, "pot"), 0],
				["최근 평점", 122, func(h): return UI.row([UI.form_bars(h.ratings), UI.label("%.1f" % People.form(h) if h.ratings.size() else "-", UI.rate_color(People.form(h)), 19)], 6), func(h): return People.form(h), 0],
				["나이", 46, func(h): return str(h.age), func(h): return h.age, 2],
				["서약", 50, func(h): return ["%d년" % maxi(0, h.contract), UI.TORCH if h.contract <= 1 else UI.TEXT], func(h): return h.contract, 2]])
		"attr":
			for a in DB.manage.attrs:
				cols.append([SHORT[a.id], 41, func(h): return [str(int(h.attr[a.id])), UI.attr_color(h.attr[a.id])], func(h): return h.attr[a.id], 1])
		"stat":
			var f := func(k: String): return func(h): return h.season[k]
			cols.append_array([["출전", 70, func(h): return str(h.season.apps), f.call("apps"), 2],
				["평점", 80, func(h): return ["%.2f" % (h.season.sum / h.season.apps) if h.season.apps else "-", UI.rate_color(h.season.sum / h.season.apps if h.season.apps else 0.0)], func(h): return h.season.sum / maxf(1, h.season.apps), 2],
				["최우수", 80, func(h): return str(h.season.mvp), f.call("mvp"), 2], ["처치", 80, func(h): return str(h.season.kills), f.call("kills"), 2],
				["준 피해", 110, func(h): return UI.num(h.season.dmg), f.call("dmg"), 2], ["치유", 110, func(h): return UI.num(h.season.heal), f.call("heal"), 2],
				["받은 피해", 110, func(h): return UI.num(h.season.taken), f.call("taken"), 2], ["통산 원정", 90, func(h): return str(h.stats.delves), func(h): return h.stats.delves, 2]])
		"deal":
			cols.append_array([["자리", 70, func(h): return DB.manage.squad[h.squad].name, func(h): return -["core", "first", "turn", "young"].find(h.squad), 0],
				["주급", 80, func(h): return str(h.wage), func(h): return h.wage, 2], ["제값", 80, func(h): return [str(w.fair_wage(h)), UI.DIM], func(h): return w.fair_wage(h), 2],
				["서약", 80, func(h): return ["%d년" % maxi(0, h.contract), UI.TORCH if h.contract <= 1 else UI.TEXT], func(h): return h.contract, 2],
				["이적료", 100, func(h): return UI.num(int(w.price(h) * 0.8)), func(h): return w.price(h), 2],
				["신뢰", 130, func(h): return Gauge.make(h.trust, 100, UI.mood_color(h.trust + 8), 9), func(h): return h.trust, 0],
				["위계", 90, func(h): return People.hierarchy(w)[People.rank_of(w, h)][0], func(h): return People.influence(w, h), 0],
				["이적 명단", 90, func(h): return ["올림", UI.TORCH] if h.get("listed", false) else ["-", UI.LOW], func(h): return int(h.get("listed", false)), 1]])
	if not m.sorts.has("squad"):
		m.sorts["squad"] = [5, true]
	var key := "squad" if now == "base" else "squad_" + now
	var kids: Array = []
	for r in w.s.renewals:
		var h := w.hero(r.id)
		kids.append(UI.panel(UI.row([UI.icon("market", 26, UI.TORCH), UI.face(h.cls, 44), UI.grow(UI.label("%s의 서약이 끝났습니다" % h.name, UI.TEXT, 20)),
			UI.button("협상하기", func(): DealView.open(m, h, "renew"), true, true), UI.button("보내 준다", func(): _let_go(m, h, true))]), "hot", 14, 8))
	kids.append(Table.make(m, key, cols, hs, func(h): m.open_hero(h.id), func(_h): return false, 52))
	return UI.fill(UI.titled("선수단", kids, 6, [UI.tabs([["base", "기본"], ["attr", "능력치"], ["stat", "기록"], ["deal", "계약"]], now, m.pick_tab), UI.small("숙소 %d/%d" % [hs.size(), w.capacity()])], "squad"))


static func _let_go(m: Control, h: Dictionary, renewal := false) -> void:
	var w: World = m.w
	m.popup("%s 보낼까요?" % DB.j(h.name, "을/를"), [UI.row([UI.face(h.cls, 64), UI.label("돌아오지 않습니다. 장비는 창고에 두고 갑니다.%s" % (" 원정 %d번을 함께했습니다." % h.stats.delves if h.stats.delves else ""), UI.TEXT, 21, true)], 14)],
		[["보낸다", func():
			if renewal:
				w.s.renewals = w.s.renewals.filter(func(r): return r.id != h.id)
			w.release(h)
			m.detail = -1
			w.save_game()
			m.rebuild(), "hold"], ["그만둔다", func(): pass]])
