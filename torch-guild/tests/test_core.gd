extends SceneTree
## 규칙 시험: godot --headless --path . -s tests/test_core.gd

var fails := 0


func check(ok: bool, what: String) -> void:
	print(("  통과 " if ok else "  실패 ") + what)
	if not ok:
		fails += 1


func _init() -> void:
	DB.boot()
	World.save_path = "user://test_core.dat"
	var w := World.new()
	w.new_game("시험", 7)
	check(w.s.guilds.size() == 40 and w.my_heroes().size() == 6, "길드 40개, 우리 영웅 6명")
	for d in range(1, 6):
		var seen := {}
		for r in w.s.schedule[d]:
			for p in r:
				seen["%d-%d" % [mini(p[0], p[1]), maxi(p[0], p[1])]] = true
		check(seen.size() == 28, "%d부 일정: 모든 상대와 한 번씩" % d)

	var mk := func(sd: int, cond: String) -> Battle:
		var ours := w.my_heroes().slice(0, 4).map(func(h): return w.battle_spec(h, w.my_heroes().slice(0, 4), false))
		var foes := ["slime", "goblin", "goblin_archer", "spider"].map(func(m): return Delve.monster_spec(m, 1))
		return Battle.new(sd, ours, foes, cond)
	var a: Battle = mk.call(11, "none")
	var b: Battle = mk.call(11, "none")
	a.run()
	b.run()
	check(a.fingerprint() == b.fingerprint(), "같은 시드 = 같은 전투")
	var diff: Battle = mk.call(12, "none")
	diff.run()
	check(a.fingerprint() != diff.fingerprint(), "다른 시드 = 다른 전투")

	# 모든 직업의 기술이 실제로 나가는지
	for c in DB.class_list:
		var h := w.make_hero(c.id, 50, w.s.me)
		h.traits = []
		var bt := Battle.new(3, [w.battle_spec(h, [h], false)], [Delve.monster_spec("golem", 6), Delve.monster_spec("golem", 6)])
		bt.units[0].max_hp *= 20
		bt.units[0].hp = bt.units[0].max_hp / 2
		var used := false
		while not bt.over and not used:
			bt.step()
			used = bt.events.any(func(e): return e[0] == "skill" and e[1] == 0)
		check(used, "%s 기술: %s" % [c.name, c.skill_name])

	# 저장하고 불러오면 같은 상태, 이후 진행도 같다
	w.save_game()
	var w2 := World.new()
	check(w2.load_game(), "불러오기")
	check(var_to_str(w.s) == var_to_str(w2.s), "저장 = 불러온 상태")
	for i in 6:
		w.next_day()
		w2.next_day()
	check(var_to_str(w.s.market) == var_to_str(w2.s.market), "불러온 뒤 진행도 같음")
	check(w.is_match_day() and not w.next_day(), "경기 날에는 하루를 못 넘김")
	w.finish_round(true)
	check(w.round_no() == 2 and w.me().w == 1 and w.me().form == [true], "이기면 1승, 다음은 2차전")
	DirAccess.remove_absolute(World.save_path)

	# 편성 효과
	var party := ["paladin", "cleric", "fighter", "ranger"].map(func(k): return w.make_hero(k, 30, w.s.me))
	check(World.synergies(party).any(func(x): return x.name == "정석 편성"), "정석 편성 효과")
	# 장비를 벗기면 창고로 돌아온다
	var hh: Dictionary = w.my_heroes()[0]
	var it := w.make_item(5)
	w.s.items.append(it)
	w.equip(hh, it)
	check(w.s.items.is_empty() and hh.gear[it.slot] != null, "장비 장착")
	w.release(hh)
	check(w.s.items.size() == 1 and not w.s.heroes.has(hh.id), "떠나면 장비 반납")
	_people()
	_club()
	_deal()
	_match_day()
	_old_save()
	print("RESULT: %s" % ("PASS" if fails == 0 else "FAIL %d" % fails))
	quit(1 if fails else 0)


func _world(sd := 9) -> World:
	var w := World.new()
	w.new_game("시험", sd)
	return w


## 편지에 답하고 재계약을 받아들이며 하루를 보낸다.
func _pass(w: World, days: int) -> int:
	var done := 0
	for i in days:
		for m in Club.waiting(w):
			Club.respond(w, m, 0)
		for r in w.s.renewals.duplicate():
			if not Deal.quick(w, w.hero(r.id), "renew"):
				w.s.renewals = w.s.renewals.filter(func(x): return x.id != r.id)
				w.release(w.hero(r.id))
		if w.is_match_day():
			w.finish_round(i % 3 != 0)
		done += int(w.next_day())
	return done


func _people() -> void:
	var w := _world()
	var all: Array = w.s.heroes.values() + w.s.market
	check(all.all(func(h): return h.attr.size() == 18 and h.attr.values().all(func(v): return v >= 1 and v <= 20)), "모든 영웅의 능력치 18종이 1~20")
	check(all.all(func(h): return h.pot >= h.abil and h.hid.size() >= 6), "잠재력과 숨은 성향")
	check(w.my_heroes().all(func(h): return People.moods(w, h).size() == 6), "마음은 여섯 갈래")
	var far: Dictionary = w.guild_heroes(0)[0]
	check(People.seen(w, far, "str").is_empty(), "모르는 영웅의 능력치는 보이지 않음")
	far.know = 60
	var r := People.seen(w, far, "str")
	check(r.size() == 2 and r[0] <= int(far.attr.str) and int(far.attr.str) <= r[1], "반쯤 알면 범위로 보임")
	far.know = 100
	r = People.seen(w, far, "str")
	check(r[0] == r[1], "다 알면 정확한 값")
	var n := 0
	for g in People.hierarchy(w):
		n += g[1].size()
	check(n == w.my_heroes().size(), "위계에 모두 들어감")
	var h: Dictionary = w.my_heroes()[0]
	var a0: float = h.abil
	People.grow(h, 3.0)
	check(h.abil > a0 + 2 and absf(People.measure(h) - h.abil) < 1.5, "성장하면 능력치와 능력이 함께 오름")


func _club() -> void:
	var w := _world()
	var h: Dictionary = w.my_heroes()[1]
	Club.mail(w, h.name, "출전을 바랍니다", "시험", [{"t": "약속한다", "f": "promise"}, {"t": "달랜다", "f": "soothe"}], true, h.id)
	check(not w.next_day(), "답할 편지가 있으면 하루를 못 넘김")
	Club.respond(w, Club.waiting(w)[0], 0)
	check(w.s.promises.size() == 1 and w.next_day(), "약속하면 하루가 넘어감")
	var trust: int = h.trust
	_pass(w, 24)
	check(w.s.promises.is_empty() and h.trust < trust, "어긴 약속은 신뢰를 잃음")
	w = _world(4)
	h = w.my_heroes()[0]
	Club.mail(w, h.name, "출전을 바랍니다", "시험", [{"t": "약속한다", "f": "promise"}], true, h.id)
	Club.respond(w, Club.waiting(w)[0], 0)
	trust = h.trust
	for i in 2:
		var d := Delve.new(w, [h.id], w.s.contracts[i], "steady")
		d.retreat()
		d.conclude()
	check(w.s.promises.is_empty() and h.trust >= trust + 8, "지킨 약속은 신뢰를 얻음")
	var far: Dictionary = w.guild_heroes(2)[0]
	Club.scout(w, far)
	_pass(w, 5)
	check(far.know > 20, "정찰하면 날마다 더 알게 됨 (%d)" % far.know)
	w.s.gold = 1000
	var x: Dictionary = w.s.staff_pool[0]
	check(Club.hire(w, x) == "" and w.s.staff[x.seat].id == x.id and w.s.gold < 1000, "참모를 맞이함")
	check(w.s.patron.goals.size() == 3, "후원자의 과제 셋")
	_pass(w, 56)
	check(w.s.year == 2 and w.s.history.size() == 1 and w.s.history[0].goals.size() == 3, "해가 바뀌면 과제를 매김")


func _deal() -> void:
	var w := _world()
	w.s.gold = 5000
	var h: Dictionary = w.s.market[0]
	var d := Deal.new(w, h, "sign")
	check(not d.offer({"wage": 1, "years": 1, "squad": "young", "bonus": 0}) and d.patience < 3, "헐값은 거절하고 인내심이 줄어듦")
	var n := w.my_heroes().size()
	check(d.offer(d.want.duplicate()) and d.closed == "yes" and w.my_heroes().size() == n + 1 and w.s.gold == 5000 - d.fee, "바라는 대로면 입단")
	d = Deal.new(w, w.s.market[0], "sign")
	var gone: int = d.h.id
	for i in 3:
		d.offer({"wage": 1, "years": 1, "squad": "young", "bonus": 0})
	check(d.closed == "no" and not w.s.market.any(func(x): return x.id == gone), "인내심이 다하면 떠남")
	var far: Dictionary = w.guild_heroes(33)[2]
	d = Deal.new(w, far, "buy")
	check(d.stage == "guild" and d.offer({"fee": d.price}) and d.stage == "hero", "이적은 길드와 먼저 합의")
	check(d.offer(d.want.duplicate()) and far.guild == w.s.me and w.guild_heroes(33).size() == 6, "이적 뒤 상대 길드는 자리를 채움")
	var mine: Dictionary = w.my_heroes()[0]
	mine.contract = 1
	d = Deal.new(w, mine, "renew")
	for i in 3:
		d.offer({"wage": 1, "years": 1, "squad": "young", "bonus": 0})
	check(d.closed == "no" and w.s.heroes.has(mine.id), "서약이 남은 단원은 협상이 깨져도 남음")


func _match_day() -> void:
	var w := _world()
	w.s.party = w.auto_party()
	_pass(w, 6)
	var d := Delve.new(w, w.s.party, w.league_contract(), "steady", w.rival())
	var heard := d.talk("calm")
	check(heard.size() == 4 and heard.all(func(x): return x[1] >= -5 and x[1] <= 6), "연설은 사람마다 다르게 들림")
	var b := d.start_battle()
	check(b.shout("hold") and not b.shout("push") and b.units[0].shield > 0, "호령은 한 번 하면 잠시 쉼")
	b.plan[0] = "guard"
	b.run()
	d.finish_battle(b)
	while not d.ended:
		d.advance()
		var q := d.start_battle()
		q.run()
		d.finish_battle(q)
	var rep := d.conclude()
	check(rep.rate.size() == 4 and rep.rate.values().all(func(v): return v >= 3 and v <= 10) and rep.mvp >= 0 and rep.fights[0][2].size() > 0, "평점과 최우수, 전투의 흐름")
	check(w.s.played and not w.is_match_day(), "경기는 하루에 한 번")


## 첫 판에서 저장한 파일도 이어서 할 수 있다.
func _old_save() -> void:
	DirAccess.copy_absolute(ProjectSettings.globalize_path("res://tests/save_v1.dat"), ProjectSettings.globalize_path(World.save_path))
	var w := World.new()
	check(w.load_game() and w.s.version == 2, "옛 저장 파일을 읽음")
	check(w.my_heroes().size() == 6 and w.my_heroes().all(func(h): return h.attr.size() == 18), "옛 영웅에게 능력치가 생김")
	check(w.s.patron.goals.size() == 3 and w.me().name == "옛길드", "옛 길드에 후원자가 생김")
	var from := w.today()
	_pass(w, 70)
	check(w.today() > from + 60, "옛 저장으로 70일을 더 진행")
	DirAccess.remove_absolute(World.save_path)
