extends SceneTree
## 모든 화면의 단추를 하나씩, 그리고 그때 뜨는 창의 단추까지 모두 눌러 본다. 스크립트 오류가 나면 실패다.
## python3 tools/gd.py tests/sweep.gd <조각 번호> <조각 수>
## 떠나기, 출전, 하루 넘기기는 화면이 길게 바뀌므로 monkey.gd 에 맡긴다.

const SKIP := ["떠난다", "출전한다", "기권한다"]
var main: Control
var snap: PackedByteArray
var presses := 0
var pages := 0
var done := {}


func _initialize() -> void:
	World.save_path = "user://test_sweep_%d.dat" % OS.get_process_id()
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.muted = true
	_live()
	snap = var_to_bytes(main.w.s)
	var a := OS.get_cmdline_user_args()
	var part := int(a[0]) if a.size() > 0 else 0
	var parts := int(a[1]) if a.size() > 1 else 1
	var w: World = main.w
	var mine: int = w.my_heroes()[0].id
	var other: int = w.guild_heroes(2)[0].id
	var fresh: int = w.s.market[0].id
	var list := []
	for id in ["inbox", "tactics", "training", "dynamics", "delve", "league", "chronicle"]:
		list.append([id, "", -1])
	# 편지는 할 수 있는 일이 다른 것만 하나씩
	var acts := {}
	for x in w.s.inbox:
		acts[str(x.acts.map(func(c): return c.f))] = x.no
	for no in acts.values():
		list.append(["inbox", "letter", no])
	for t in ["base", "attr", "stat", "deal"]:
		list.append(["squad", t, -1])
	for t in ["here", "rivals", "watch"]:
		list.append(["market", t, -1])
	for t in ["patron", "staff", "fac", "money", "store"]:
		list.append(["guild", t, -1])
	for h in [mine, other, fresh]:
		for t in ["report", "past", "gear", "mind"]:
			list.append(["squad" if h == mine else "market", t, h])
	list.append(["squad", "versus", mine])
	for i in list.size():
		if i % parts == part:
			await _page(list[i])
	DirAccess.remove_absolute(World.save_path)
	print("화면 %d곳, 단추 %d번, %d초" % [pages, presses, Time.get_ticks_msec() / 1000])
	print("RESULT: PASS")
	quit()


## 두 해쯤 지난 길드를 만든다. 무덤, 지난 시즌, 약속, 정찰, 편지, 재계약, 장비가 다 있어야 한다.
func _live() -> void:
	var w: World = main.w
	w.new_game("시험", 21)
	for i in 75:
		for x in Club.waiting(w):
			Club.respond(w, x, 0)
		for r in w.s.renewals.duplicate():
			Deal.quick(w, w.hero(r.id), "renew")
		w.s.renewals = []
		if w.is_match_day() or i % 5 == 0:
			var c: Dictionary = w.league_contract() if w.is_match_day() else w.s.contracts[0]
			var ids := w.auto_party(c.cond)
			if ids.size() == 4:
				var d := Delve.new(w, ids, c, "steady", w.rival() if w.is_match_day() else -1)
				while not d.ended:
					if d.room().type == "event":
						d.choose(0)
					else:
						var b := d.start_battle()
						b.run()
						d.finish_battle(b)
					if not d.ended:
						d.advance()
				d.conclude()
			elif w.is_match_day():
				w.finish_round(false)
		w.next_day()
	w.s.gold = 9000
	for h in w.s.market.duplicate():
		if w.my_heroes().size() < w.capacity() and w.s.market.size() > 2:
			Deal.quick(w, h, "sign")
	var hs := w.my_heroes()
	if w.s.graves.is_empty():
		var d := Delve.new(w, [hs[-1].id], w.s.contracts[0], "steady")
		while w.s.graves.is_empty():
			d._fate(hs[-1], {"dead": [], "lines": []})
		hs = w.my_heroes()
	w.s.items.append_array([w.make_item(3), w.make_item(5), w.make_item(7)])
	Club.scout(w, w.guild_heroes(2)[0])
	w.s.watch.append(w.guild_heroes(3)[0].id)
	w.s.renewals = [{"id": hs[1].id}]
	Club.mail(w, hs[0].name, "출전을 바랍니다", "시험", [{"t": "약속한다", "f": "promise"}, {"t": "달랜다", "f": "soothe"}, {"t": "영웅 보기", "f": "see", "id": hs[0].id}], true, hs[0].id)


func _open(p: Array) -> void:
	main.w.s = bytes_to_var(snap)
	main.tab = {}
	main.versus = -1
	main.detail = -1
	main.letter = -1
	main.screen = p[0]
	if p[1] == "letter":
		main.letter = p[2]
	elif p[2] >= 0:
		main.detail = p[2]
		main.tab.hero = "report" if p[1] == "versus" else p[1]
		if p[1] == "versus":
			main.versus = main.w.my_heroes()[1].id
	elif p[1] != "":
		main.tab[p[0]] = p[1]
	main.rebuild()


func _top() -> Node:
	var kids: Array = main.body.get_children().filter(func(c): return c is ColorRect and not c.is_queued_for_deletion())
	return kids[-1] if kids.size() else null


## 이미 눌러 본 단추는 다시 보지 않는다. 어디의 어떤 단추인지는 화면과 글자로 가린다.
func _new(where: String, b: Button) -> bool:
	var key := where + "/" + (b.text if b.text != "" else "%s%d" % [b.name if not b.name.begins_with("@") else "", int(b.size.x)])
	done[key] = done.get(key, 0) + 1
	return done[key] <= 1


## 누를 수 있는 단추. 같은 모양이 되풀이되는 목록은 앞의 둘만 본다.
func _buttons(at: Node) -> Array:
	var out := []
	var seen := {}
	for b in at.find_children("*", "Button", true, false):
		if b.disabled or b.is_queued_for_deletion() or not b.is_visible_in_tree() or SKIP.any(func(s): return b.text.begins_with(s)):
			continue
		var words: String = b.text if b.text != "" else "%s/%d" % [b.name if not b.name.begins_with("@") else "", int(b.size.x)]
		seen[words] = seen.get(words, 0) + 1
		if seen[words] <= 2:
			out.append(b)
	return out


func _press(b: Button) -> void:
	presses += 1
	if b is Hold:
		b.held.emit()
	else:
		b.pressed.emit()


func _page(p: Array) -> void:
	pages += 1
	print("  %d초 %s" % [Time.get_ticks_msec() / 1000, p])
	_open(p)
	await process_frame
	# 편지는 화면이 같고 답만 다르다
	var here: String = p[0] + ("hero" if p[2] >= 0 and p[1] != "letter" else "")
	var plan := []
	var all := _buttons(main.body)
	for i in all.size():
		if _new(here, all[i]):
			plan.append(i)
	for i in plan:
		_open(p)
		await process_frame
		var bs := _buttons(main.body)
		if i >= bs.size():
			continue
		var from: String = here + bs[i].text
		_press(bs[i])
		await process_frame
		var pop := _top()
		if pop == null:
			continue
		var first := true
		var todo := []
		for q in _buttons(pop).size():
			if _new(from, _buttons(pop)[q]):
				todo.append(q)
		for j in todo:
			if not first or not is_instance_valid(pop) or pop.is_queued_for_deletion():
				_open(p)
				await process_frame
				_press(_buttons(main.body)[i])
				await process_frame
				pop = _top()
			var qs := _buttons(pop) if pop != null else []
			if j < qs.size():
				first = false
				_press(qs[j])
				await process_frame
