extends SceneTree
## 실제 화면을 눌러 가며 사진을 찍는다.
## xvfb-run -a godot --path . --fixed-fps 30 -s tests/tour.gd -- <저장 폴더> <menu|people|delve|match|year>

var dir := ""
var main: Control


func wait(sec: float) -> void:
	await create_timer(sec).timeout


func shot(name_: String, sec := 0.7) -> void:
	await wait(sec)
	for i in 2:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [dir, name_])
	print("SHOT ", name_)


## 글자나 이름이 맞는 버튼을 찾아 진짜 마우스 클릭을 보낸다.
func press(what: String, nth := 0) -> bool:
	for i in 2:
		await process_frame
	for b in main.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and not b.disabled and not b.is_queued_for_deletion() and (b.text.begins_with(what) if b.text != "" else b.name == what):
			if nth > 0:
				nth -= 1
				continue
			if b is Hold:
				b.held.emit()
			else:
				await click(b.get_global_rect().get_center())
			return true
	print("BUTTON? ", what)
	return false


func click(at: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		e.global_position = at
		root.push_input(e, true)
		await process_frame


func rows(i: int) -> void:
	await process_frame
	var t: Array = main.body.find_children("t_*", "ScrollContainer", true, false)
	var bs: Array = t[0].find_children("*", "Button", true, false).filter(func(b): return b.size.x > 400)
	await click(bs[i].get_global_rect().position + Vector2(90, 20))


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	dir = a[0]
	seed(3)
	World.save_path = "user://test_tour_%s.dat" % a[1]
	if World.has_save():
		DirAccess.remove_absolute(World.save_path)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	if a[1] == "title":
		await shot("00_title", 2.0)
	else:
		main.w.new_game("횃불", 3)
		main.show_screen("inbox")
	await call(a[1])
	DirAccess.remove_absolute(World.save_path)
	print("TOUR DONE")
	quit()


func title() -> void:
	await press("새 길드 세우기")
	await shot("01_doors", 0.9)
	await shot("02_inbox", 2.2)
	await press("하루 넘기기")
	await shot("03_night", 0.45)
	await shot("04_night", 0.5)
	await shot("05_after", 1.6)


func menu() -> void:
	for id in ["inbox", "tactics", "training", "dynamics", "delve", "league", "chronicle"]:
		main.show_screen(id)
		await shot("10_" + id, 1.0)
	main.show_screen("guild")
	for t in ["patron", "staff", "fac", "money", "store"]:
		main.pick_tab(t)
		await shot("11_guild_" + t, 0.9)


func people() -> void:
	main.show_screen("squad")
	for t in ["base", "attr", "stat", "deal"]:
		main.pick_tab(t)
		await shot("20_squad_" + t, 0.9)
	await rows(0)
	await shot("21_hero", 1.2)
	for t in ["past", "gear", "mind"]:
		main.tab.hero = t
		main.rebuild()
		await shot("22_hero_" + t)
	main.tab.hero = "report"
	main.versus = main.w.my_heroes()[1].id
	main.rebuild()
	await shot("23_versus", 0.8)
	await press("부르기")
	await shot("24_talk")
	main.show_screen("market")
	for t in ["here", "rivals", "watch"]:
		main.pick_tab(t)
		await shot("25_market_" + t, 0.9)
	main.pick_tab("rivals")
	await rows(3)
	await shot("26_other", 1.0)
	main.pick_tab("here")
	main.detail = -1
	main.rebuild()
	await rows(0)
	await press("협상하기")
	await shot("27_deal", 0.8)
	await press("길게 눌러")
	await shot("28_deal_no", 0.8)
	await press("그대로 받아들인다")
	await press("길게 눌러")
	await shot("29_seal", 0.4)
	await shot("30_signed", 1.6)


func fight_through(tag: String) -> void:
	var seen := {}
	for n in 24:
		var v: Control = main.body
		if not (v is DelveScreen):
			return
		if v.d.ended:
			await shot(tag + "_report", 3.6)
			while main.body is DelveScreen and (await press("길드로 돌아간다") or await press("이름을 새긴다")):
				await wait(0.5)
				if not main.busy and main.body is DelveScreen:
					await shot(tag + "_grave", 0.6)
			await wait(1.6)
			return
		if v.b != null:
			if not seen.has(v.d.idx):
				seen[v.d.idx] = true
				await shot("%s_room%d_in" % [tag, v.d.idx], 0.5)
				await wait(1.7)
				for k in 3:
					await shot("%s_room%d_%d" % [tag, v.d.idx, k], 0.75)
				await press("몰아쳐라")
				await shot("%s_room%d_shout" % [tag, v.d.idx], 0.2)
				for k in 240:
					await process_frame
					if v.b == null or v.b.over or not v.view.plates.is_empty():
						break
				await shot("%s_room%d_cut" % [tag, v.d.idx], 0.3)
			await press("결과 보기")
			await wait(1.8)
			continue
		if v.d.room().type == "event" and not seen.has("e%d" % v.d.idx):
			seen["e%d" % v.d.idx] = true
			await shot(tag + "_event", 0.8)
			var bs: Array = v.card.find_children("*", "Button", true, false)
			await click(bs[-1].get_global_rect().get_center())
			await wait(0.4)
		if not seen.has("camp") and v.d.can_camp() and v.d.idx > 0:
			seen["camp"] = true
			await shot(tag + "_between")
			await press("야영")
			await shot(tag + "_camp")
		await press("전진")
		await wait(0.3)


func delve() -> void:
	main.show_screen("delve")
	await press("알아서 고르기")
	await shot("40_prep", 0.6)
	await press("떠난다")
	await shot("41_doors", 1.0)
	await shot("42_speech", 1.9)
	var c: Array = main.body.card.find_children("*", "Button", true, false)
	await click(c[1].get_global_rect().get_center())
	await shot("43_heard", 1.6)
	await press("문을 연다")
	await fight_through("44")
	await shot("45_back", 0.8)


func match() -> void:
	main.w.s.day = 7
	main.w.s.party = main.w.auto_party()
	main.show_screen("delve")
	await press("노리기")
	await shot("50_rival", 0.8)
	await press("출전한다")
	await wait(3.0)
	await shot("51_versus", 1.2)
	await press("단원들 앞에")
	await press("말없이")
	await fight_through("52")
	await shot("53_back", 0.8)


func year() -> void:
	var w: World = main.w
	for i in 300:
		if w.s.year > 2 and w.s.day > 20:
			break
		for m in w.s.inbox:
			if m.need:
				Club.respond(w, m, 0)
		for r in w.s.renewals.duplicate():
			Deal.quick(w, w.hero(r.id), "renew")
		w.s.renewals = []
		var c: Dictionary = w.league_contract() if w.is_match_day() else {}
		if c.is_empty() and w.s.delve_day < w.today() - 4:
			for x in w.s.contracts:
				if not x.done and c.is_empty():
					c = x
			w.s.delve_day = w.today()
		if not c.is_empty():
			w.s.party = w.auto_party(c.cond)
			if w.s.party.is_empty():
				if w.is_match_day():
					w.finish_round(false)
				w.next_day()
				continue
			var d := Delve.new(w, w.s.party, c, w.s.plan, w.rival() if w.is_match_day() else -1)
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
		w.next_day()
	for id in ["inbox", "squad", "dynamics", "chronicle", "league", "training", "tactics"]:
		main.show_screen(id)
		await shot("60_" + id, 1.0)
	main.show_screen("guild")
	main.pick_tab("store")
	await shot("61_store", 0.9)
	main.open_hero(w.my_heroes()[0].id)
	await shot("62_hero", 1.2)
	main._year_popup()
	await shot("63_year", 0.8)
