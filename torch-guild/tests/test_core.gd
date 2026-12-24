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
	print("RESULT: %s" % ("PASS" if fails == 0 else "FAIL %d" % fails))
	quit(1 if fails else 0)
