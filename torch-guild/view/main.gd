extends Control
## 길드 화면. 상태는 World에만 있고, 여기서는 누를 때마다 화면을 새로 그린다.

const MENU := [["home", "홈"], ["heroes", "영웅"], ["market", "영입"], ["delve", "탐험"], ["guild", "길드"], ["chronicle", "연대기"]]

var w := World.new()
var screen := "title"
var body: Control
var sel := -1          # 고른 영웅
var job := -1          # 고른 의뢰 번호
var scrolls := {}
var players: Array = []
var muted := false
var last_cue := {}


func _ready() -> void:
	DB.boot()
	theme = UI.theme()
	for i in 6:
		var p := AudioStreamPlayer.new()
		p.volume_db = -8
		add_child(p)
		players.append(p)
	show_screen("title")


func play(id: String) -> void:
	var now := Time.get_ticks_msec()
	if muted or now - last_cue.get(id, -999) < 70:
		return
	last_cue[id] = now
	for p in players:
		if not p.playing:
			p.stream = Art.sound(id)
			p.play()
			return


func show_screen(id: String) -> void:
	if id != screen:
		scrolls = {}
	screen = id
	rebuild()


func rebuild() -> void:
	if body:
		for s in body.find_children("*", "ScrollContainer", true, false):
			scrolls[s.name] = s.scroll_vertical
		body.queue_free()
	body = Control.new()
	body.set_anchors_preset(PRESET_FULL_RECT)
	add_child(body)
	if screen == "title":
		_title()
		return
	var page: Control = call("_" + screen)
	var frame := UI.col([_top(), _hint(), UI.fill(UI.row([_nav(), UI.fill(UI.grow(page))], 14))], 10)
	frame.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 14)
	body.add_child(frame)
	for s in body.find_children("*", "ScrollContainer", true, false):
		if scrolls.has(s.name):
			s.set_deferred("scroll_vertical", scrolls[s.name])


## 누르면 소리를 내고, 일을 한 뒤 저장하고 다시 그린다.
func act(f: Callable) -> Callable:
	return func():
		play("click")
		var msg: Variant = f.call()
		w.save_game()
		rebuild()
		if msg is String and msg != "":
			toast(msg)


func go(id: String) -> Callable:
	return func():
		play("click")
		show_screen(id)


# ---------- 틀 ----------

func _title() -> void:
	var bg := Backdrop.new()
	bg.set_anchors_preset(PRESET_FULL_RECT)
	bg.setup("3b3026", "dark", 4)
	body.add_child(bg)
	var line := HBoxContainer.new()
	for id in ["cleric", "ranger", "wizard", "fighter", "rogue", "defender"]:
		line.add_child(Actor.make(id, Vector2(150, 200)))
	line.position = Vector2(190, 300)
	body.add_child(line)
	var t := UI.label("횃불 길드", UI.TORCH, 96)
	t.add_theme_constant_override("outline_size", 24)
	t.add_theme_color_override("font_outline_color", UI.BG)
	t.set_anchors_and_offsets_preset(PRESET_CENTER_TOP)
	t.grow_horizontal = GROW_DIRECTION_BOTH
	t.offset_top = 90
	body.add_child(t)
	var sub := UI.label("작은 길드를 이끌고 던전과 리그의 꼭대기로", UI.TEXT, 24)
	sub.set_anchors_and_offsets_preset(PRESET_CENTER_TOP)
	sub.grow_horizontal = GROW_DIRECTION_BOTH
	sub.offset_top = 206
	body.add_child(sub)
	var edit := LineEdit.new()
	edit.text = "횃불"
	edit.max_length = 10
	edit.custom_minimum_size = Vector2(220, 56)
	var fresh := func():
		var n := edit.text.strip_edges()
		w = World.new()
		w.new_game(n if n != "" else "횃불", randi())
		w.save_game()
		show_screen("home")
	var start := UI.button("새로 시작", func():
		play("click")
		if World.has_save():
			popup("새로 시작할까요?", ["지금 저장된 길드는 사라집니다."], [["새로 시작", fresh], ["그만두기", func(): pass]])
		else:
			fresh.call(), true, not World.has_save())
	var kids: Array = [UI.label("길드 이름"), edit, start]
	if World.has_save():
		kids.append(UI.button("이어하기", func():
			play("click")
			w = World.new()
			if w.load_game():
				show_screen("home")
			else:
				toast("저장 파일을 읽지 못했습니다."), true, true))
	var box := UI.panel(UI.row(kids, 14))
	box.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
	box.grow_horizontal = GROW_DIRECTION_BOTH
	box.grow_vertical = GROW_DIRECTION_BEGIN
	box.offset_bottom = -60
	body.add_child(box)


func _top() -> Control:
	var s := w.s
	var left: int = World.WEEK - s.day % World.WEEK
	var match_text := "시즌이 끝났습니다" if w.season_done() else ("오늘 경기" if w.is_match_day() else "경기까지 %d일" % (left if left < World.WEEK or s.played else 0))
	var go_day := UI.button("하루 넘기기", act(func():
		var y: int = s.year
		if not w.next_day():
			return "먼저 재계약을 정하세요." if not s.renewals.is_empty() else "오늘 경기를 먼저 치르세요."
		if s.year != y:
			play("win")
			_year_popup.call_deferred()
		return ""), not s.game_over and not w.is_match_day() and s.renewals.is_empty(), true)
	return UI.panel(UI.row([UI.label(s.guilds[s.me].name, UI.TORCH, 36), UI.label("%d부 리그" % w.me().div, UI.DIM), UI.gap(),
		UI.label("%d년 %d일" % [s.year, s.day]), UI.label(match_text, UI.BAD if w.is_match_day() else UI.DIM), UI.gap(),
		UI.label("골드", UI.DIM), UI.label(UI.num(s.gold), UI.TORCH if s.gold >= 0 else UI.BAD),
		UI.label("명성", UI.DIM), UI.label(str(s.fame), UI.BLUE), go_day], 14))


func _hint() -> Control:
	var h := w.hint()
	var kids: Array = [UI.label("지금 할 일", UI.TORCH), UI.grow(UI.label(h[0]))]
	if w.s.game_over:
		kids.append(UI.button("새 길드 세우기", go("title"), true, true))
	elif h[1] != screen:
		kids.append(UI.button("바로 가기", go(h[1])))
	var p := UI.panel(UI.row(kids, 16), Color("2b2220"), Color("7a4a25"))
	p.custom_minimum_size.y = 72  # 버튼이 없어도 높이가 같아야 메뉴가 움직이지 않는다
	return p


func _nav() -> Control:
	var v := UI.col([], 8)
	for m in MENU:
		var b := UI.button(m[1], go(m[0]), true, m[0] == screen)
		b.custom_minimum_size = Vector2(120, 58)
		v.add_child(b)
	var mute := UI.button("소리 끔" if muted else "소리 켬", func():
		muted = not muted
		rebuild())
	v.add_child(UI.fill(Control.new()))
	v.add_child(mute)
	v.add_child(UI.button("처음으로", go("title")))  # 누를 때마다 저장하므로 잃는 것이 없다
	return v


func toast(text: String) -> void:
	var p := UI.panel(UI.label(text), Color("3a2a1c"), UI.TORCH)
	p.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
	p.grow_horizontal = GROW_DIRECTION_BOTH
	p.grow_vertical = GROW_DIRECTION_BEGIN
	p.offset_bottom = -30
	p.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(p)
	var tw := create_tween()
	tw.tween_interval(2.2)
	tw.tween_property(p, "modulate:a", 0.0, 0.4)
	tw.tween_callback(p.queue_free)


## choices: [[글자, 할 일], ...]
func popup(title: String, lines: Array, choices: Array) -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.65)
	dim.set_anchors_preset(PRESET_FULL_RECT)
	var kids: Array = [UI.label(title, UI.TORCH, 36)]
	for l in lines:
		kids.append(l if l is Control else UI.label(l, UI.TEXT, 24, true))
	var btns := UI.row([], 12)
	for i in choices.size():
		var c: Array = choices[i]
		btns.add_child(UI.button(c[0], func():
			play("click")
			dim.queue_free()
			c[1].call(), true, i == 0))
	kids.append(btns)
	var p := UI.panel(UI.col(kids, 14), UI.PANEL, UI.TORCH)
	p.custom_minimum_size.x = 640
	var mid := CenterContainer.new()
	mid.set_anchors_preset(PRESET_FULL_RECT)
	mid.add_child(p)
	dim.add_child(mid)
	body.add_child(dim)


func _year_popup() -> void:
	var h: Dictionary = w.s.history[-1]
	var lines := ["%d부 리그를 %d위로 마쳤습니다." % [h.div, h.rank]]
	if w.me().div < h.div:
		lines.append("%d부 리그로 승격했습니다!" % w.me().div)
	elif w.me().div > h.div:
		lines.append("%d부 리그로 강등되었습니다." % w.me().div)
	if h.div == 1 and h.rank == 1:
		lines.append("온 땅에서 가장 이름난 길드가 되었습니다. 이야기는 계속할 수 있습니다.")
	if not w.s.renewals.is_empty():
		lines.append("계약이 끝난 영웅이 %d명 있습니다." % w.s.renewals.size())
	popup("%d년이 저물었습니다" % h.year, lines, [["새해 맞이하기", func(): show_screen("heroes" if not w.s.renewals.is_empty() else "home")]])


# ---------- 홈 ----------

func _home() -> Control:
	var rows: Array = [UI.row([UI.fixed(UI.label("순위", UI.DIM), 56), UI.grow(UI.label("길드", UI.DIM)), UI.fixed(UI.label("승-패", UI.DIM), 70, true), UI.fixed(UI.label("승점", UI.DIM), 60, true)])]
	var t := w.table(w.me().div)
	for i in t.size():
		var g: Dictionary = t[i]
		var c := UI.TORCH if g.mine else UI.TEXT
		var mark := UI.GOOD if i < 2 and g.div > 1 else (UI.BAD if i >= World.PER_DIV - 2 and g.div < World.DIVISIONS else UI.DIM)
		rows.append(UI.row([UI.fixed(UI.label(str(i + 1), mark), 56), UI.grow(UI.label(g.name, c)), UI.fixed(UI.label("%d-%d" % [g.w, g.l], c), 70, true), UI.fixed(UI.label(str(g.pts), c), 60, true)]))
	var note := "1·2위 승격" if w.me().div > 1 else "1위가 최고의 길드"
	if w.me().div < World.DIVISIONS:
		note += ", 7·8위 강등"
	rows.append(UI.label(note, UI.DIM))
	var league := UI.fill(UI.grow(UI.titled("%d부 리그" % w.me().div, rows, 6), 1.0))

	var opp := w.rival()
	var mt: Array = []
	if opp < 0:
		mt.append(UI.label("올해 경기는 모두 끝났습니다. 남은 날에는 탐험하거나 쉬세요.", UI.TEXT, 24, true))
	else:
		var c := w.league_contract()
		mt.append(UI.row([UI.label("상대"), UI.label(w.s.guilds[opp].name, UI.TORCH), UI.gap(), _power(w.strength(opp))]))
		mt.append(UI.label("%s · %s" % [DB.region(c.region).name, DB.world.conditions[c.cond].name]))
		mt.append(UI.label(DB.world.conditions[c.cond].tip, UI.DIM, 24, true))
	var money := [["후원금과 명성", w.income()], ["급여", -w.wages()], ["시설 유지비", -w.upkeep()]]
	var ms: Array = []
	for m in money:
		ms.append(UI.row([UI.grow(UI.label(m[0])), UI.label(("+" if m[1] > 0 else "") + UI.num(m[1]), UI.GOOD if m[1] > 0 else UI.BAD)]))
	var net := w.income() - w.wages() - w.upkeep()
	ms.append(UI.row([UI.grow(UI.label("7일마다 합계", UI.TORCH)), UI.label(("+" if net > 0 else "") + UI.num(net), UI.GOOD if net >= 0 else UI.BAD)]))
	var news: Array = []
	for n in w.s.news.slice(0, 12):
		news.append(UI.label(n, UI.TEXT if news.is_empty() else UI.DIM, 24, true))
	var right := UI.grow(UI.col([UI.titled("다음 경기", mt, 6), UI.titled("살림", ms, 6), UI.fill(UI.titled("소식", [UI.scroll(UI.col(news, 6))]))], 10), 1.25)
	return UI.row([league, right], 12)


func _power(v: float) -> Label:
	var d := v - w.strength(w.s.me)
	var word := "비슷함" if absf(d) < 4 else ("우리보다 강함" if d > 0 else "우리보다 약함")
	return UI.label(word, UI.DIM if absf(d) < 4 else (UI.BAD if d > 0 else UI.GOOD))


# ---------- 영웅 ----------

func _state_color(h: Dictionary) -> Color:
	return UI.BAD if h.wound > 0 or h.fatigue >= 85 else (UI.TORCH if h.fatigue >= 60 else UI.GOOD)


func hero_row(h: Dictionary, on: bool, act_: Callable, extra: Control = null) -> Control:
	var c: Dictionary = DB.classes[h.cls]
	var info := UI.col([UI.row([UI.grow(UI.label(h.name)), UI.label("능력 %d" % h.abil, UI.TORCH)]),
		UI.row([UI.grow(UI.label("%s · %s" % [c.name, DB.ROLE_NAME[c.role]], UI.DIM)), UI.label(w.hero_state(h), _state_color(h)) if extra == null else extra])], 2)
	var b := UI.button("", act_)
	b.custom_minimum_size.y = 84
	if on:
		b.add_theme_stylebox_override("normal", UI.box(Color("4a3324"), UI.TORCH))
	var r := UI.row([UI.face(h.cls, 64), UI.grow(info)], 12)
	r.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 8)
	b.add_child(r)
	return b


func _heroes() -> Control:
	var hs := w.my_heroes()
	if hs.is_empty():
		return UI.titled("영웅", [UI.label("아무도 없습니다. 영입에서 새 영웅을 찾으세요.")])
	if w.hero(sel).is_empty() or w.hero(sel).guild != w.s.me:
		sel = hs[0].id
	var list: Array = []
	for r in w.s.renewals:
		list.append(_renewal(r))
	for h in hs:
		list.append(hero_row(h, h.id == sel, func():
			play("click")
			sel = h.id
			rebuild()))
	var sc := UI.scroll(UI.col(list, 8))
	sc.name = "heroes"
	var left := UI.fill(UI.grow(UI.titled("영웅 %d/%d" % [hs.size(), w.capacity()], [sc]), 0.9))
	return UI.row([left, UI.fill(UI.grow(_hero_card(w.hero(sel)), 1.2))], 12)


func _renewal(r: Dictionary) -> Control:
	var h := w.hero(r.id)
	var kids: Array = [UI.row([UI.face(h.cls, 48), UI.col([UI.label("%s 재계약" % h.name, UI.TORCH), UI.label("주급 %d → %d 요구" % [h.wage, r.ask])], 2)]),
		UI.row([UI.button("수락", act(func(): return w.settle(r, "accept")), true, true)])]
	if not r.haggled:
		kids[1].add_child(UI.button("흥정 (성공 %d%%)" % w.haggle_chance(h), act(func(): return w.settle(r, "haggle"))))
	kids[1].add_child(UI.button("보내기", act(func(): return w.settle(r, "leave"))))
	return UI.panel(UI.col(kids), Color("33261c"), UI.TORCH)


func _hero_card(h: Dictionary) -> Control:
	var c: Dictionary = DB.classes[h.cls]
	var sp := w.battle_spec(h, [h], false)
	var top := UI.row([Actor.make(h.cls, Vector2(190, 160)), UI.grow(UI.col([
		UI.label(h.name, UI.TORCH, 36),
		UI.label("%s · %s · %d살" % [c.name, DB.ROLE_NAME[c.role], h.age], UI.DIM),
		UI.row([UI.fixed(UI.label("능력"), 60), UI.grow(UI.bar(h.abil, 100, UI.TORCH, 16)), UI.fixed(UI.label("%d / 최대 %d" % [h.abil, h.pot]), 150)]),
		UI.row([UI.fixed(UI.label("피로"), 60), UI.grow(UI.bar(h.fatigue, 100, UI.BAD, 16)), UI.fixed(UI.label("%d · %s" % [h.fatigue, w.hero_state(h)], _state_color(h)), 150)]),
		UI.row([UI.fixed(UI.label("사기"), 60), UI.grow(UI.bar(h.morale, 100, UI.BLUE, 16)), UI.fixed(UI.label(str(h.morale)), 150)])], 6))])
	var kids: Array = [top,
		UI.row([UI.label("체력 %d · 공격 %d · 방어 %d" % [sp.max_hp, sp.atk, sp.def]), UI.gap(), UI.label("주급 %d · 계약 %d년" % [h.wage, maxi(0, h.contract)], UI.DIM)]),
		UI.row([UI.label(c.skill_name, UI.TORCH), UI.label(c.desc, UI.TEXT, 24, true)])]
	for t in h.traits:
		var tr: Dictionary = DB.world.traits[t]
		kids.append(UI.row([UI.label(tr.name, UI.GOOD if tr.good else UI.BAD), UI.label(tr.desc, UI.DIM, 24, true)]))
	var g: Dictionary = DB.world.goals[h.goal]
	kids.append(UI.row([UI.label("소원", UI.BLUE), UI.label("%s (%s)" % [g.name, "이룸" if h.goal_done else "%d/%d" % [mini(h.stats[g.stat], g.need), g.need]], UI.DIM, 24, true)]))
	var gear: Array = []
	for slot in ["weapon", "armor", "trinket"]:
		var it: Variant = h.gear[slot]
		var nm: String = {"weapon": "무기", "armor": "방어구", "trinket": "장신구"}[slot]
		var b := UI.button("%s\n%s" % [nm, it.name if it != null else "비어 있음"], func(): _gear_popup(h, slot))
		if it != null:
			b.add_theme_color_override("font_color", UI.RARE[it.rarity])
		b.custom_minimum_size.y = 72
		b.clip_text = true
		gear.append(UI.grow(b))
	kids.append(UI.row(gear))
	kids.append(UI.row([UI.button("모두 자동 장착", act(func(): return "장비 %d개를 바꿨습니다." % w.auto_equip())), UI.gap(),
		UI.button("내보내기", func(): popup("%s 단원을 내보낼까요?" % h.name, ["되돌릴 수 없습니다. 장비는 창고로 돌아옵니다."],
			[["내보내기", act(func(): w.release(h))], ["그만두기", func(): pass]]))]))
	var sc := UI.scroll(UI.col(kids, 10))
	sc.name = "card"
	return UI.panel(sc)


func item_text(it: Dictionary) -> String:
	var out := []
	if it.atk:
		out.append("공격 +%d%%" % it.atk)
	if it.hp:
		out.append("체력 +%d%%" % it.hp)
	if it.def:
		out.append("방어 +%d%%" % it.def)
	if it.cond != "":
		out.append("죽을 위험 절반" if it.cond == "cold" else "%s 막음" % DB.world.conditions[it.cond].name)
	return ", ".join(out)


func _gear_popup(h: Dictionary, slot: String) -> void:
	play("click")
	var list: Array = []
	var pool: Array = w.s.items.filter(func(it): return it.slot == slot)
	pool.sort_custom(func(a, b): return a.rarity > b.rarity)
	for it in pool.slice(0, 30):
		var b := UI.button("%s   %s" % [it.name, item_text(it)], act(func(): w.equip(h, it)))
		b.add_theme_color_override("font_color", UI.RARE[it.rarity])
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		list.append(b)
	if list.is_empty():
		list.append(UI.label("창고에 맞는 장비가 없습니다. 탐험에서 얻을 수 있습니다.", UI.DIM))
	var sc := UI.scroll(UI.col(list))
	sc.custom_minimum_size = Vector2(700, 300)
	popup("장비 고르기", [sc], [["닫기", func(): pass]])


# ---------- 영입 ----------

func _market() -> Control:
	var list: Array = []
	for h in w.s.market:
		var c: Dictionary = DB.classes[h.cls]
		var tr := ", ".join(h.traits.map(func(t): return DB.world.traits[t].name))
		var name_row: Array = [UI.label(h.name)]
		if h.origin != "":
			name_row.append(UI.label(h.origin, UI.BLUE))
		var info := UI.grow(UI.col([UI.row(name_row),
			UI.label("%s · %s · %d살" % [c.name, DB.ROLE_NAME[c.role], h.age], UI.DIM),
			UI.label("특성: " + (tr if tr != "" else "없음"), UI.DIM)], 2), 1.3)
		var nums := UI.grow(UI.col([UI.row([UI.label("능력"), UI.label(str(int(h.abil)), UI.TORCH), UI.label("최대"), UI.label(str(int(h.pot)), UI.BLUE)]),
			UI.label("주급 %d" % h.wage, UI.DIM)], 2))
		var ok: bool = w.s.gold >= w.fee(h) and w.my_heroes().size() < w.capacity()
		list.append(UI.panel(UI.row([UI.face(h.cls, 80), info, nums, UI.button("영입 %d골드" % w.fee(h), act(func():
			var e := w.sign_hero(h)
			if e == "":
				play("coin")
				return "%s 단원이 들어왔습니다." % h.name
			return e), ok, ok)], 14), UI.PANEL2))
	if list.is_empty():
		list.append(UI.label("후보를 모두 만났습니다. 다음 주에 새로 찾아옵니다."))
	var sc := UI.scroll(UI.col(list, 10))
	sc.name = "market"
	return UI.fill(UI.titled("영입 후보 · 7일마다 바뀝니다 · 숙소 %d/%d" % [w.my_heroes().size(), w.capacity()], [sc]))


# ---------- 탐험 준비 ----------

static func danger_word(avg: float, danger: int) -> Array:
	var d := avg - World.suggested(danger)
	if d >= 8:
		return ["쉬움", UI.GOOD]
	if d >= -3:
		return ["알맞음", UI.BLUE]
	if d >= -11:
		return ["위험", UI.TORCH]
	return ["무모함", UI.BAD]


func party_abil() -> float:
	var t := 0.0
	for id in w.s.party:
		t += w.hero(id).abil
	return t / World.PARTY


func _delve() -> Control:
	var s := w.s
	s.party = s.party.filter(func(id): return s.heroes.has(id) and w.can_go(s.heroes[id]))
	var league := w.is_match_day()
	var jobs: Array = []
	if league:
		var c := w.league_contract()
		var opp := w.rival()
		jobs.append(UI.panel(UI.col([UI.label("리그 %d차전" % w.round_no(), UI.TORCH, 36), UI.row([UI.label("상대"), UI.label(s.guilds[opp].name, UI.TORCH), _power(w.strength(opp))]),
			UI.label("%s · %s" % [DB.region(c.region).name, DB.world.conditions[c.cond].name]), UI.label(DB.world.conditions[c.cond].desc, UI.DIM, 24, true),
			UI.label("두 길드가 같은 방 두 개를 지난 뒤, 마지막 방에서 맞붙습니다.", UI.DIM, 24, true)]), Color("33261c"), UI.TORCH))
	else:
		if job < 0 or job >= s.contracts.size() or s.contracts[job].done:
			job = -1
			for i in s.contracts.size():
				if not s.contracts[i].done:
					job = i
					break
		for i in s.contracts.size():
			jobs.append(_job(i))
	var left := UI.fill(UI.grow(UI.titled("오늘의 경기" if league else "의뢰 · 7일마다 바뀝니다", [UI.scroll(UI.col(jobs, 10))]), 1.0))

	var slots: Array = []
	for i in World.PARTY:
		if i < s.party.size():
			var h := w.hero(s.party[i])
			var b := UI.button("", act(func(): s.party.erase(h.id)))
			b.custom_minimum_size = Vector2(0, 108)
			var v := UI.col([UI.face(h.cls, 60), UI.label(h.name.split(" ")[1])], 2)
			v.get_child(1).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 8)
			b.add_child(v)
			slots.append(UI.grow(b))
		else:
			var e := UI.button("빈 자리", func(): pass, false)
			e.custom_minimum_size = Vector2(0, 108)
			slots.append(UI.grow(e))
	var cond: String = w.league_contract().cond if league else (s.contracts[job].cond if job >= 0 else "none")
	var syn := World.synergies(s.party.map(func(id): return w.hero(id)))
	var syn_text := "조합 효과 없음" if syn.is_empty() else ", ".join(syn.map(func(x): return x.name + (" 공격 +%d%%" % x.atk if x.atk else "") + (" 체력 +%d%%" % x.hp if x.hp else "")))
	var bench: Array = []
	for h in w.my_heroes():
		if s.party.has(h.id):
			continue
		var can: bool = w.can_go(h)
		bench.append(hero_row(h, false, act(func():
			if not can:
				return "지금은 나갈 수 없습니다: %s" % w.hero_state(h)
			if s.party.size() >= World.PARTY:
				return "네 명이 모두 찼습니다. 위에서 한 명을 눌러 빼세요."
			s.party.append(h.id)
			return "")))
	if bench.is_empty():
		bench.append(UI.label("남은 영웅이 없습니다.", UI.DIM))
	var plans: Array = [UI.label("작전", UI.DIM)]
	for k in DB.world.plans:
		var b := UI.button(DB.world.plans[k].name, act(func(): s.plan = k), true, s.plan == k)
		plans.append(b)
	var ready: bool = s.party.size() > 0 and not s.game_over and (league or job >= 0)
	var sc := UI.scroll(UI.col(bench, 8))
	sc.name = "bench"
	var start := UI.button("출전" if league else "출발", _depart, ready, true)
	start.custom_minimum_size = Vector2(150, 56)
	plans.append_array([UI.gap(), start])
	var tail: Array = [UI.row(plans)]
	if s.plan != "steady":
		tail.push_front(UI.label("%s 작전: %s" % [DB.world.plans[s.plan].name, DB.world.plans[s.plan].desc], UI.DIM))
	var right := UI.fill(UI.grow(UI.panel(UI.col([UI.row([UI.label("파티 %d/%d" % [s.party.size(), World.PARTY], UI.TORCH), UI.gap(), UI.button("자동 편성", act(func(): s.party = w.auto_party(cond)))]),
		UI.row(slots), UI.label(syn_text, UI.DIM if syn.is_empty() else UI.GOOD, 24, true), sc] + tail, 10)), 1.15))
	return UI.row([left, right], 12)


func _job(i: int) -> Control:
	var c: Dictionary = w.s.contracts[i]
	var cd: Dictionary = DB.world.conditions[c.cond]
	var dw := danger_word(party_abil(), c.danger)
	var b := UI.button("", func():
		play("click")
		job = i
		rebuild(), not c.done)
	b.custom_minimum_size.y = 124
	if i == job:
		b.add_theme_stylebox_override("normal", UI.box(Color("4a3324"), UI.TORCH))
	var v := UI.col([UI.row([UI.grow(UI.label(DB.region(c.region).name, UI.TORCH if not c.done else UI.DIM)), UI.label("다녀옴" if c.done else dw[0], UI.DIM if c.done else dw[1])]),
		UI.row([UI.label("위험도 %d · 방 %d개" % [c.danger, c.rooms], UI.DIM), UI.gap(), UI.label("%d골드" % c.gold, UI.TORCH)]),
		UI.label("%s: %s" % [cd.name, cd.desc], UI.TEXT if c.cond != "none" else UI.DIM, 24, true)], 4)
	v.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 12)
	b.add_child(v)
	return b


func _depart() -> void:
	play("click")
	var league := w.is_match_day()
	var d := Delve.new(w, w.s.party, w.league_contract() if league else w.s.contracts[job], w.s.plan, w.rival() if league else -1)
	var v := DelveScreen.new()
	v.main = self
	v.d = d
	v.set_anchors_preset(PRESET_FULL_RECT)
	body.queue_free()
	body = v
	add_child(v)


func delve_done() -> void:
	w.save_game()
	show_screen("home")


# ---------- 길드 ----------

func _guild() -> Control:
	var list: Array = []
	for k in DB.world.facilities:
		var f: Dictionary = DB.world.facilities[k]
		var lv: int = w.s.fac[k]
		var full := lv >= 5
		list.append(UI.panel(UI.row([UI.grow(UI.col([UI.row([UI.label(f.name, UI.TORCH), UI.label("%d단계" % lv, UI.TEXT if lv else UI.DIM)]), UI.label(f.desc, UI.DIM, 24, true)], 2)),
			UI.button("완성" if full else "올리기 %s골드" % UI.num(w.fac_cost(k)), act(func():
				var e := w.upgrade(k)
				if e == "":
					play("coin")
				return e), not full and w.s.gold >= w.fac_cost(k))]), UI.PANEL2))
	var fac := UI.fill(UI.grow(UI.titled("시설 · 단계마다 유지비 9골드", [UI.scroll(UI.col(list))]), 1.25))
	var inv: Array = []
	for it in w.s.items:
		var l := UI.label(it.name, UI.RARE[it.rarity])
		inv.append(UI.row([UI.grow(UI.col([l, UI.label(item_text(it), UI.DIM)], 0)), UI.button("팔기 %d" % it.price, act(func():
			play("coin")
			w.sell(it)))]))
	if inv.is_empty():
		inv.append(UI.label("비어 있습니다.", UI.DIM))
	var ment: Array = []
	for m in w.s.mentors:
		ment.append(UI.label("%s · %s 스승" % [m.name, DB.classes[m.cls].name]))
	if ment.is_empty():
		ment.append(UI.label("은퇴한 영웅은 스승이 되어, 같은 직업 후배의 성장을 15% 돕습니다.", UI.DIM, 24, true))
	var si := UI.scroll(UI.col(inv))
	si.name = "inv"
	var right := UI.grow(UI.col([UI.fill(UI.titled("창고", [si])), UI.titled("스승", ment)], 10))
	return UI.row([fac, right], 12)


# ---------- 연대기 ----------

func _chronicle() -> Control:
	var tone := {"죽음": UI.BAD, "승격": UI.GOOD, "우승": UI.TORCH, "강등": UI.BAD, "소원": UI.BLUE, "전우": UI.BLUE}
	var log: Array = []
	for i in range(w.s.log.size() - 1, maxi(-1, w.s.log.size() - 81), -1):
		var e: Dictionary = w.s.log[i]
		log.append(UI.row([UI.fixed(UI.label("%d년 %d일" % [e.year, e.day], UI.DIM), 110), UI.fixed(UI.label(e.kind, tone.get(e.kind, UI.TEXT)), 76), UI.label(e.text, UI.TEXT, 24, true)]))
	var graves: Array = []
	for g in w.s.graves:
		graves.push_front(UI.row([UI.face(g.cls, 56), UI.col([UI.label(g.name), UI.label("%s · %d살 · %s" % [DB.classes[g.cls].name, g.age, g.where], UI.DIM)], 0)]))
	if graves.is_empty():
		graves.append(UI.label("아직 아무도 잃지 않았습니다.", UI.DIM))
	var hist: Array = []
	for h in w.s.history:
		hist.push_front(UI.label("%d년 · %d부 %d위" % [h.year, h.div, h.rank], UI.TORCH if h.rank == 1 else UI.TEXT))
	if hist.is_empty():
		hist.append(UI.label("첫 시즌을 치르는 중입니다.", UI.DIM))
	return UI.row([UI.fill(UI.grow(UI.titled("길드 이야기", [UI.scroll(UI.col(log))]), 1.6)),
		UI.grow(UI.col([UI.fill(UI.titled("떠난 이들", [UI.scroll(UI.col(graves))])), UI.fill(UI.titled("지난 시즌", [UI.scroll(UI.col(hist))]))], 10))], 12)
