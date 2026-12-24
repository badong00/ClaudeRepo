extends SceneTree
## 화면 버튼을 무작위로 누르며 오류를 찾는다: python3 tools/gd.py tests/monkey.gd <시드> [late|broke]
## late: 재계약과 은퇴가 몰린 연말에서 시작. broke: 빚이 쌓여 곧 해산하는 길드에서 시작.

var main: Control
var rng := RandomNumberGenerator.new()
var count := {}
var bad := 0


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	rng.seed = int(a[0]) if a.size() else 1
	seed(rng.seed)
	World.save_path = "user://test_monkey_%d.dat" % rng.seed
	if World.has_save():
		DirAccess.remove_absolute(World.save_path)
	Engine.time_scale = 30
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	main.muted = true
	_go()


func weight(b: Button) -> int:
	for k in [["하루 넘기기", 30], ["결과 보기", 60], ["전진", 40], ["출발", 25], ["출전", 60], ["자동 편성", 20], ["길드로 돌아가기", 60], ["바로 가기", 20],
			["새해", 60], ["수락", 12], ["흥정", 12], ["처음으로", 1], ["이어하기", 60], ["새 길드", 60], ["소리", 0], ["새로 시작", 20], ["내보내", 1], ["보내기", 3], ["배속", 1]]:
		if b.text.begins_with(k[0]):
			return k[1]
	return 4


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("  실패 ", what, " / ", main.w.s.year, "년 ", main.w.s.day, "일")


func _go() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 1:
		await process_frame
		main.w.new_game("시험", rng.seed)
		var s0: Dictionary = main.w.s
		if a[1] == "late":
			s0.day = 50
			s0.gold = 4000
			for h in main.w.my_heroes():
				h.contract = 1
				h.age = 36 if h.id % 2 else 28
		else:
			s0.gold = -3000
			s0.debt_weeks = 2
		main.show_screen("home")
	var t0 := Time.get_ticks_msec()
	var clicks := 0
	while Time.get_ticks_msec() - t0 < 32000 and bad < 5:
		await process_frame
		var pool := []
		var total := 0
		# 팝업이 떠 있으면 그 안의 버튼만 누를 수 있다
		var top: Node = main.body
		for c in main.body.get_children():
			if c is ColorRect and not c.is_queued_for_deletion():
				top = c
		for b in top.find_children("*", "Button", true, false):
			if not b.disabled and not b.is_queued_for_deletion() and b.is_visible_in_tree():
				var v := weight(b)
				total += v
				pool.append([b, total])
		if total == 0:
			continue
		var r := rng.randi_range(1, total)
		for p in pool:
			if r <= p[1]:
				var key: String = p[0].text.get_slice(" ", 0) if p[0].text != "" else "(목록)"
				count[key] = count.get(key, 0) + 1
				p[0].pressed.emit()
				clicks += 1
				break
		if main.screen == "title" or main.w.s.is_empty():
			continue
		var w: World = main.w
		check(w.my_heroes().size() <= w.capacity(), "숙소보다 영웅이 많음")
		check(w.s.gold is int and w.s.fame is int, "골드나 명성이 정수가 아님")
		for x in w.s.renewals:
			check(w.s.heroes.has(x.id), "없는 영웅의 재계약")
		for h in w.my_heroes():
			check(h.abil <= h.pot + 0.01 and h.fatigue >= 0 and h.wound >= 0, "영웅 수치가 이상함 " + h.name)
		if not (main.body is DelveScreen):
			for id in w.s.party:
				check(w.s.heroes.has(id), "없는 영웅이 파티에 있음")
	var s: Dictionary = main.w.s
	print("누름 %d번, %d년 %d일, %d부, 무덤 %d, 은퇴 %d, 해산 %s" % [clicks, s.year, s.day, main.w.me().div, s.graves.size(), s.mentors.size(), s.game_over])
	print(count)
	DirAccess.remove_absolute(World.save_path)
	print("RESULT: ", "PASS" if bad == 0 else "FAIL")
	quit(bad)
