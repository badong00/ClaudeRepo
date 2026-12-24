class_name DelveScreen
extends Control
## 탐험 중 화면: 배경, 전투, 방 사이의 선택, 마지막 보고

var main: Control
var d: Delve
var bg: Backdrop
var view: BattleView
var top: Control
var foot: Control
var card: Control
var b: Battle


func _ready() -> void:
	bg = Backdrop.new()
	bg.set_anchors_preset(PRESET_FULL_RECT)
	add_child(bg)
	view = BattleView.new()
	view.set_anchors_preset(PRESET_FULL_RECT)
	view.mouse_filter = MOUSE_FILTER_IGNORE
	view.cue.connect(main.play)
	view.finished.connect(_battle_end)
	add_child(view)
	enter()


func _swap(old: Control, now: Control) -> Control:
	if old:
		old.queue_free()
	if now:
		add_child(now)
	return now


func enter() -> void:
	bg.setup(DB.region(d.c.region).color, d.c.cond if d.room().type != "duel" else "none", d.c.seed + d.idx)
	_header()
	card = _swap(card, null)
	if d.room().type == "event":
		b = null
		view.b = null
		view.queue_redraw()
		_event()
	else:
		b = d.start_battle()
		view.start(b)
	_footer()


func _header() -> void:
	var dots := UI.row([], 6)
	for i in d.rooms.size():
		var r: Dictionary = d.rooms[i]
		var name_: String = {"fight": "전투", "event": "사건", "boss": "우두머리", "duel": "대결"}[r.type]
		var on: bool = i == d.idx
		var c := UI.TORCH if on else (UI.DIM if i < d.idx else UI.TEXT)
		dots.add_child(UI.panel(UI.label(name_, c), Color("4a3324") if on else UI.PANEL, UI.TORCH if on else UI.EDGE))
	var sp := UI.button("%d배속" % int(view.speed), func():
		view.speed = {1.0: 2.0, 2.0: 4.0, 4.0: 1.0}[view.speed]
		_header())
	var sk := UI.button("결과 보기", func():
		if b != null and not view.done:
			view.skip())
	var bar := UI.row([UI.label("%s · %s" % [DB.region(d.c.region).name, DB.world.conditions[d.c.cond].name], UI.TORCH), UI.gap(), dots, UI.gap(), sp, sk], 12)
	bar.set_anchors_and_offsets_preset(PRESET_TOP_WIDE, PRESET_MODE_MINSIZE, 14)
	top = _swap(top, bar)


func _footer() -> void:
	var r := UI.row([], 10)
	for id in d.party:
		var h := d.w.hero(id)
		if h.is_empty():
			continue
		var dead := d.down.has(id)
		var v := UI.grow(UI.col([UI.row([UI.grow(UI.label(h.name.split(" ")[1], UI.DIM if dead else UI.TEXT)), UI.label("쓰러짐" if dead else DB.classes[h.cls].name, UI.BAD if dead else UI.DIM)]),
			UI.bar(d.hp[id], d.max_hp[id], UI.GOOD, 14)], 4))
		v.get_child(1).name = "hp%d" % id
		var p := UI.panel(UI.row([UI.face(h.cls, 56), v]))
		if dead:
			p.modulate = Color(0.7, 0.6, 0.65)
		r.add_child(UI.grow(p))
	r.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE, PRESET_MODE_MINSIZE, 14)
	r.grow_vertical = GROW_DIRECTION_BEGIN
	foot = _swap(foot, r)


func _process(_dt: float) -> void:
	if b == null or foot == null:
		return
	for u in b.units:
		if u.key >= 0 and u.side == 0:
			var p: ProgressBar = foot.find_child("hp%d" % u.key, true, false)
			if p:
				p.value = u.hp


func _battle_end() -> void:
	d.finish_battle(b)
	main.play("win" if b.winner == 0 else "lose")
	await get_tree().create_timer(0.9 / view.speed).timeout
	if not is_inside_tree():
		return
	b = null
	_footer()
	if d.ended:
		_report()
	else:
		_between("방을 지났습니다", ["모은 골드 %d" % d.gold + (", 장비 %d개" % d.items.size() if d.items.size() else "")] if d.rival < 0 else ["경쟁 길드도 같은 방을 지났습니다. 남은 체력 %d%%" % d.rival_hp_pct()])


func _card(title: String, kids: Array, y := 0.42) -> void:
	var p := UI.panel(UI.col([UI.label(title, UI.TORCH, 36)] + kids, 12), Color("241f2cf2"), UI.TORCH)
	p.custom_minimum_size.x = 660
	p.anchor_left = 0.5
	p.anchor_right = 0.5
	p.anchor_top = y
	p.anchor_bottom = y
	p.grow_horizontal = GROW_DIRECTION_BOTH
	p.grow_vertical = GROW_DIRECTION_BOTH
	card = _swap(card, p)


func _event() -> void:
	var ev: Dictionary = d.room().event
	var kids: Array = [UI.label(ev.text, UI.TEXT, 24, true)]
	for i in ev.choices.size():
		var ch: Dictionary = ev.choices[i]
		var odds := ""
		if ch.has("check"):
			odds = "  (성공 %d%%)" % d.check_chance(ch.check)
		elif ch.has("chance"):
			odds = "  (성공 %d%%)" % ch.chance
		var btn := UI.button(ch.label + odds, func():
			main.play("click")
			var msg := d.choose(i)
			_footer()
			_between(ev.title, [msg]))
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		kids.append(btn)
	_card(ev.title, kids)


## 방과 방 사이: 이 게임에서 가장 중요한 선택
func _between(title: String, lines: Array) -> void:
	var kids: Array = lines.map(func(t): return UI.label(t, UI.TEXT, 24, true))
	var next: Dictionary = d.rooms[d.idx + 1]
	kids.append(UI.label("다음 방: %s" % {"fight": "전투", "event": "사건", "boss": "우두머리 " + next.name, "duel": next.name}[next.type], UI.BAD if next.type in ["boss", "duel"] else UI.DIM))
	var btns := UI.row([UI.button("전진", func():
		main.play("click")
		d.advance()
		enter(), true, true)], 12)
	if d.can_camp():
		btns.add_child(UI.button("야영 (체력 +35%, 피로 +10)", func():
			main.play("heal")
			d.camp()
			_footer()
			_between("모닥불을 피웠습니다", ["모두 숨을 골랐습니다. 야영은 탐험마다 한 번입니다."])))
	if d.rival < 0:
		btns.add_child(UI.button("철수 (골드 %d)" % (d.gold * 80 / 100), func():
			main.play("click")
			d.retreat()
			_report()))
	kids.append(btns)
	_card(title, kids, 0.27)


func _report() -> void:
	var before := d.party.map(func(id): return d.w.hero(id).duplicate())
	var rep := d.conclude()
	var head := {"clear": "승리!" if d.rival >= 0 else "토벌 성공!", "retreat": "무사히 철수했습니다", "wipe": "패배했습니다" if d.rival >= 0 else "전멸했습니다"}[rep.result] as String
	main.play("win" if rep.result == "clear" else "lose")
	var kids: Array = []
	if d.rival < 0:
		kids.append(UI.row([UI.label("골드"), UI.label("+%d" % rep.gold, UI.TORCH), UI.label("명성"), UI.label("+%d" % rep.fame, UI.BLUE)]))
	for it in rep.items:
		kids.append(UI.row([UI.label("얻은 장비", UI.DIM), UI.label(it.name, UI.RARE[it.rarity]), UI.label(main.item_text(it), UI.DIM)]))
	var r := UI.row([], 10)
	for h in before:
		var g: float = rep.growth.get(h.id, 0.0)
		var c := UI.col([UI.face(h.cls, 64), UI.label(h.name.split(" ")[1]), UI.label("능력 +%.1f" % g, UI.GOOD if g > 0.05 else UI.DIM)], 2)
		for i in [1, 2]:
			c.get_child(i).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		r.add_child(UI.grow(c))
	kids.append(r)
	for l in rep.lines:
		kids.append(UI.label(l, UI.BAD if "못했습니다" in l else UI.TEXT, 24, true))
	kids.append(UI.button("길드로 돌아가기", main.delve_done, true, true))
	_card(head, kids)
	d.w.save_game()
