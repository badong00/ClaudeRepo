class_name DelveScreen
extends Control
## 원정과 경기: 출전 연설, 전투와 호령, 방 사이의 선택, 마지막 보고

var main: Control
var d: Delve
var view: BattleView
var top: Control
var foot: Control
var card: Control
var boss: Control
var line: Label         # 상황 해설
var b: Battle
var cards := {}         # 영웅 id → {bar, num, box}
var cmds: Array = []
var camp_ := false
var no := 0             # 리그 경기 번호


func _ready() -> void:
	main.stage.dim = 1.0
	main.stage.change(d.c.region, d.c.cond)
	main.music("music_battle")
	view = BattleView.new()
	view.set_anchors_preset(PRESET_FULL_RECT)
	view.mouse_filter = MOUSE_FILTER_IGNORE
	view.cue.connect(main.play)
	view.finished.connect(_battle_end)
	view.say.connect(_comment)
	add_child(view)
	line = UI.center(UI.label("", UI.TEXT, 21))
	line.position = Vector2(240, 572)
	line.size = Vector2(800, 30)
	line.add_theme_constant_override("outline_size", 7)
	line.add_theme_color_override("font_outline_color", Color(0.03, 0.02, 0.03, 0.9))
	line.offset_transform_enabled = true
	add_child(line)
	_header()
	_footer()


func begin() -> void:
	if d.rival >= 0:
		_versus()
	else:
		_speech()


func _swap(old: Control, now: Control) -> Control:
	if is_instance_valid(old):
		old.queue_free()
	if now:
		add_child(now)
	return now


func _pop_in(p: Control, from := Vector2(0, 34)) -> void:
	p.offset_transform_enabled = true
	p.offset_transform_visual_only = true
	var tw := p.create_tween().set_parallel()
	tw.tween_property(p, "offset_transform_position", Vector2.ZERO, 0.32).from(from).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(p, "modulate:a", 1.0, 0.18).from(0.0)


# ---------- 맞대결 소개와 연설 ----------

func _versus() -> void:
	main.play("boss")
	var w := d.w
	var c := Control.new()
	c.set_anchors_preset(PRESET_FULL_RECT)
	var foes := w.guild_heroes(d.rival).slice(0, World.PARTY)
	for q in 2:
		var ours := q == 0
		var g: Dictionary = w.me() if ours else w.s.guilds[d.rival]
		var team: Array = d.party.map(func(id): return w.hero(id)) if ours else foes
		var line_ := UI.row([], 6)
		for h in team:
			line_.add_child(UI.col([UI.face(h.cls, 76, UI.BLUE if ours else UI.BAD), UI.center(UI.label(h.short, UI.TEXT, 18))], 2))
		var v := UI.col([Crest.make(g.id, 150, ours), UI.center(UI.head(g.name, 40, UI.TEXT)), UI.center(UI.small("%d승 %d패 · 기량 %d" % [g.w, g.l, w.strength(g.id)], UI.GOLD)), line_], 8)
		v.get_child(0).size_flags_horizontal = SIZE_SHRINK_CENTER
		line_.alignment = BoxContainer.ALIGNMENT_CENTER
		var p := UI.panel(v, "panel", 24, 20)
		p.position = Vector2(84 if ours else 720, 130)
		p.size = Vector2(476, 390)
		c.add_child(p)
		_pop_in(p, Vector2(-500 if ours else 500, 0))
	var vs := UI.center(UI.head("대", 96, UI.TORCH))
	vs.position = Vector2(560, 240)
	vs.size = Vector2(160, 130)
	vs.offset_transform_enabled = true
	vs.offset_transform_pivot_ratio = Vector2(0.5, 0.5)
	vs.modulate.a = 0
	c.add_child(vs)
	var tw := vs.create_tween()
	tw.tween_interval(0.35)
	tw.tween_callback(func():
		main.play("clang")
		main.shake(10)
		main.fx.burst(Vector2(640, 306), UI.TORCH, 22, 190))
	tw.tween_property(vs, "offset_transform_scale", Vector2.ONE, 0.22).from(Vector2(3, 3)).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(vs, "modulate:a", 1.0, 0.1)
	var go := UI.button("단원들 앞에 선다", _speech, true, true, "support")
	go.position = Vector2(500, 540)
	go.size = Vector2(280, 54)
	go.hot = true
	c.add_child(go)
	card = _swap(card, c)


func _speech() -> void:
	var kids: Array = [UI.small("문 앞에서 무슨 말을 하시겠습니까? 같은 말도 사람마다 다르게 듣습니다.")]
	for k in DB.manage.tones:
		var t: Dictionary = DB.manage.tones[k]
		kids.append(UI.card(UI.row([UI.fixed(UI.label(t.name, UI.GOLD, 21), 100), UI.label("\"%s\"" % t.say, UI.TEXT, 20, true)], 10), func():
			main.play("skill")
			_heard(d.talk(k)), false, 58, "btn"))
	kids.append(UI.button("말없이 들어간다", func(): _open_room()))
	_card("문 앞에서", kids, 0.475, 740)


func _heard(out: Array) -> void:
	var r := UI.row([], 12)
	for i in out.size():
		var h: Dictionary = out[i][0]
		var v: int = out[i][1]
		var c := UI.GOOD if v >= 2 else (UI.DIM if v >= 0 else UI.BAD)
		var p := UI.panel(UI.col([Actor.make(h.cls, Vector2(120, 116), "idle", 0.85), UI.center(UI.label(h.short, UI.TEXT, 20)), UI.center(UI.label(out[i][2], c, 17)), UI.center(UI.label("힘 %+d%%" % v if v else "그대로", c, 19))], 2), "plain", 8, 8)
		p.modulate.a = 0
		var tw := p.create_tween()
		tw.tween_interval(0.15 + i * 0.22)
		tw.tween_callback(func():
			main.play("heal" if v >= 2 else "click")
			p.get_child(0).get_child(0).act("skill" if v >= 5 else ("hurt" if v < 0 else "attack")))
		tw.tween_property(p, "modulate:a", 1.0, 0.16)
		r.add_child(UI.grow(p))
	_card("", [r, UI.button("문을 연다", _open_room, true, true, "delve")], 0.42, 740)


func _open_room() -> void:
	card = _swap(card, null)
	enter()


# ---------- 방 ----------

func enter() -> void:
	main.stage.change(d.c.region, d.c.cond if d.room().type != "duel" else "none")
	card = _swap(card, null)
	boss = _swap(boss, null)
	if d.room().type == "event":
		b = null
		view.start(null)
		_header()
		_footer()
		_event()
		return
	b = d.start_battle()
	view.start(b)
	_header()
	_footer()
	if d.room().type == "boss":
		_boss_bar()
		main.play("boss")
		main.shake(8)
		_banner(d.room().name, DB.region(d.c.region).name + "의 주인", UI.BAD, 1.3)
	elif d.room().type == "duel":
		_banner("마지막 방", "%s의 남은 체력 %d%%" % [d.w.s.guilds[d.rival].name, d.rival_hp_pct()], UI.TORCH, 1.1)
	else:
		_banner("%d번째 방" % (d.idx + 1), DB.world.conditions[d.c.cond].name if d.c.cond != "none" else "적이 다가옵니다", UI.GOLD, 0.7)


## 화면을 가로지르는 큰 글자
func _banner(big: String, sub: String, c: Color, sec: float) -> void:
	var o := Control.new()
	o.set_anchors_preset(PRESET_FULL_RECT)
	o.mouse_filter = MOUSE_FILTER_IGNORE
	var k := [0.0]
	o.draw.connect(func():
		var h: float = 66 * k[0]
		var z := Color(0.02, 0.015, 0.02, 0.0)
		var a := Color(0.02, 0.015, 0.02, 0.86)
		for q in 2:
			o.draw_polygon(PackedVector2Array([Vector2(640, 224 - h), Vector2(1280 * q, 224 - h), Vector2(1280 * q, 224 + h), Vector2(640, 224 + h)]), PackedColorArray([a, z, z, a]))
			o.draw_polygon(PackedVector2Array([Vector2(640, 224 - h), Vector2(1280 * q, 224 - h), Vector2(1280 * q, 225.5 - h), Vector2(640, 225.5 - h)]), PackedColorArray([c, Color(c, 0), Color(c, 0), c]))
			o.draw_polygon(PackedVector2Array([Vector2(640, 224 + h), Vector2(1280 * q, 224 + h), Vector2(1280 * q, 225.5 + h), Vector2(640, 225.5 + h)]), PackedColorArray([c, Color(c, 0), Color(c, 0), c])))
	var t := UI.center(UI.head(big, 56, c.lightened(0.25)))
	t.position = Vector2(0, 166)
	t.size = Vector2(1280, 76)
	t.offset_transform_enabled = true
	t.offset_transform_pivot_ratio = Vector2(0.5, 0.5)
	o.add_child(t)
	var u := UI.center(UI.label(sub, UI.TEXT, 21))
	u.position = Vector2(0, 240)
	u.size = Vector2(1280, 32)
	o.add_child(u)
	add_child(o)
	var tw := o.create_tween()
	tw.tween_method(func(v: float):
		k[0] = v
		o.queue_redraw(), 0.0, 1.0, 0.16)
	tw.parallel().tween_property(t, "offset_transform_scale", Vector2.ONE, 0.26).from(Vector2(1.7, 1.7)).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(o, "modulate:a", 1.0, 0.12).from(0.0)
	tw.tween_interval(sec / view.speed)
	tw.tween_property(o, "modulate:a", 0.0, 0.2)
	tw.tween_callback(o.queue_free)


func _header() -> void:
	var path := Control.new()
	path.custom_minimum_size = Vector2(118 * d.rooms.size(), 44)
	path.mouse_filter = MOUSE_FILTER_IGNORE
	var names := {"fight": "전투", "event": "갈림길", "boss": "우두머리", "duel": "대결"}
	var ics := {"fight": "melee", "event": "day", "boss": "skull", "duel": "tactics"}
	path.draw.connect(func():
		var f := theme_font()
		for i in d.rooms.size():
			var x := 118.0 * i + 22
			var c := UI.TORCH if i == d.idx else (UI.GOOD if i < d.idx else UI.LOW)
			if i:
				path.draw_line(Vector2(x - 34, 22), Vector2(x - 20, 22), Color(c, 0.8), 2)
			path.draw_circle(Vector2(x, 22), 17, Color("120f11"), true, -1, true)
			path.draw_arc(Vector2(x, 22), 17, 0, TAU, 32, c, 2.0, true)
			path.draw_texture_rect(Art.icon(ics[d.rooms[i].type] if i >= d.idx else "check"), Rect2(x - 10, 12, 20, 20), false, c)
			path.draw_string(f, Vector2(x + 23, 28), names[d.rooms[i].type], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, UI.TEXT if i == d.idx else UI.DIM))
	var sp := UI.button("%d배속" % int(view.speed), func():
		view.speed = {1.0: 2.0, 2.0: 4.0, 4.0: 1.0}[view.speed]
		_header(), true, false, "fast")
	var ps := UI.button("계속" if view.paused else "멈춤", func():
		view.paused = not view.paused
		_header())
	var sk := UI.button("결과 보기", func():
		if b != null and not view.done:
			view.paused = false
			view.skip())
	var where := UI.col([UI.head(DB.region(d.c.region).name, 24, UI.TEXT), UI.label(DB.world.conditions[d.c.cond].name if d.rival < 0 else "리그 %d차전 · %s" % [no, d.w.s.guilds[d.rival].name], UI.TORCH if d.c.cond != "none" or d.rival >= 0 else UI.DIM, 17)], -4)
	path.size_flags_vertical = SIZE_SHRINK_CENTER
	var p := UI.panel(UI.row([where, UI.gap(), path, UI.gap()] + ([ps, sp, sk] if b != null else [UI.wide(Control.new(), 200)]), 8), "panel", 16, 6)
	p.position = Vector2(12, 8)
	p.size = Vector2(1256, 62)
	top = _swap(top, p)


func theme_font() -> Font:
	return get_theme_default_font()


## 아래: 네 사람의 체력과 명령
func _footer() -> void:
	cards = {}
	cmds = []
	var r := UI.row([], 8)
	for id in d.party:
		var h := d.w.hero(id)
		if h.is_empty():
			continue
		var dead := d.down.has(id)
		var g := Gauge.make(0 if dead else d.hp[id], d.max_hp[id], UI.GOOD, 13)
		var e := Gauge.make(0, 1000, UI.GOLD, 6)
		var n := UI.label("쓰러짐" if dead else "%d" % d.hp[id], UI.BAD if dead else UI.DIM, 17)
		var p := UI.panel(UI.row([UI.face(h.cls, 64, UI.BAD if dead else Color("5a5046")), UI.grow(UI.col([UI.row([UI.grow(UI.label(h.short, UI.DIM if dead else UI.TEXT, 20)), n], 4), g, e, UI.label(DB.classes[h.cls].skill_name, UI.DIM, 16)], 3))], 10), "panel", 9, 8)
		if dead:
			p.modulate = Color(0.62, 0.55, 0.58)
		cards[id] = {"bar": g, "energy": e, "num": n, "box": p}
		r.add_child(UI.grow(p))
	if b != null:
		var plans := UI.row([], 4)
		for k in DB.world.plans:
			var on: bool = b.plan[0] == k
			var q := UI.button(DB.world.plans[k].name, func():
				b.plan[0] = k
				main.play("click")
				_comment("작전을 %s 바꿉니다" % DB.j(DB.world.plans[k].name, "으로/로"), UI.GOLD)
				_footer())
			UI.dress(q, "on" if on else "btn", 6)
			q.custom_minimum_size = Vector2(76, 42)
			q.add_theme_font_size_override("font_size", 19)
			plans.add_child(UI.grow(q))
		var sh := UI.row([], 4)
		for x in [["push", "몰아쳐라"], ["hold", "버텨라"], ["focus", "침착하게"]]:
			var q := UI.button(x[1], func(): _shout(x[0], x[1]))
			UI.dress(q, "main", 6)
			q.custom_minimum_size = Vector2(76, 42)
			q.add_theme_font_size_override("font_size", 19)
			q.name = "shout_" + x[0]
			cmds.append(q)
			sh.add_child(UI.grow(q))
		r.add_child(UI.wide(UI.panel(UI.col([plans, sh], 5), "panel", 8, 7), 268))
	r.position = Vector2(12, 610)
	r.size = Vector2(1256, 102)
	foot = _swap(foot, r)
	_live()


func _shout(id: String, text: String) -> void:
	if b == null or not b.shout(id):
		return
	main.play("skill")
	main.shake(4)
	for u in b.units:
		if u.alive and u.side == 0:
			view.rings.append({"p": view.pos(u), "r": 80.0, "c": {"push": UI.TORCH, "hold": UI.BLUE, "focus": UI.GOLD}[id], "t": 0.0, "life": 0.5})
	var cap := d.w.captain(d.alive().map(func(i): return d.w.hero(i)))
	_comment("\"%s!\" %s 외칩니다" % [text, DB.j(cap.short, "이/가")], UI.TORCH)


func _comment(text: String, c: Color) -> void:
	line.text = text
	line.add_theme_color_override("font_color", c.lightened(0.15))
	var tw := line.create_tween()
	tw.tween_property(line, "offset_transform_position", Vector2.ZERO, 0.16).from(Vector2(0, 12))


func _process(_dt: float) -> void:
	if b != null and foot != null:
		_live()


func _live() -> void:
	if b == null:
		return
	for u in b.units:
		if u.side == 0 and cards.has(u.key):
			var c: Dictionary = cards[u.key]
			c.bar.set_value(u.hp)
			c.energy.set_value(u.energy)
			c.num.text = str(u.hp) if u.alive else "쓰러짐"
			var low: bool = u.alive and u.hp * 100 < u.max_hp * 28
			c.bar.color = UI.GOOD if not low else UI.BAD
			c.box.modulate = Color(0.62, 0.55, 0.58) if not u.alive else (Color(1.0 + 0.35 * absf(sin(view.time * 6)), 0.85, 0.82) if low else Color.WHITE)
		if u.boss and is_instance_valid(boss):
			boss.get_meta("bar").set_value(u.hp)
	var left := maxi(0, b.shout_at - b.tick)
	for q in cmds:
		if is_instance_valid(q):
			q.disabled = left > 0 or b.over


func _boss_bar() -> void:
	var u: Dictionary = b.units.filter(func(x): return x.boss)[0]
	var g := Gauge.make(u.hp, u.max_hp, Color("b23c2e"), 18)
	g.shown = 0
	var v := UI.col([UI.row([UI.icon("skull", 22, UI.BAD), UI.head(u.name, 23, UI.TEXT), UI.gap(), UI.small(u.skill_name, UI.BAD)], 8), g], 3)
	v.position = Vector2(330, 88)
	v.size = Vector2(620, 50)
	v.set_meta("bar", g)
	boss = _swap(boss, v)
	move_child(boss, view.get_index() + 1)


func _battle_end() -> void:
	d.finish_battle(b)
	var won := d.result != "wipe"
	line.text = ""
	main.play("win" if won and d.ended else ("lose" if not won else "stamp"))
	if d.ended:
		_banner("승리" if won else "패배", "", UI.GOLD if won else UI.BAD, 1.0)
		if won:
			main.fx.flash(Color(1, 0.85, 0.5, 0.35), 0.5)
		await get_tree().create_timer(1.35).timeout
	else:
		await get_tree().create_timer(0.25 / view.speed).timeout
	if not is_inside_tree():
		return
	b = null
	boss = _swap(boss, null)
	_header()
	_footer()
	if d.ended:
		_report()
	else:
		var got := "모은 골드 %s%s" % [UI.num(d.gold), ", 장비 %d개" % d.items.size() if d.items.size() else ""]
		_between("방을 지났습니다", [got] if d.rival < 0 else ["%s도 같은 방을 지났습니다. 남은 체력 %d%%" % [d.w.s.guilds[d.rival].name, d.rival_hp_pct()]])


func _card(title: String, kids: Array, y := 0.42, width := 660) -> void:
	var p := UI.panel(UI.col(([UI.head(title, 32), UI.rule()] if title != "" else []) + kids, 12), "panel", 26, 20)
	p.custom_minimum_size.x = width
	p.anchor_left = 0.5
	p.anchor_right = 0.5
	p.anchor_top = y
	p.anchor_bottom = y
	p.grow_horizontal = GROW_DIRECTION_BOTH
	p.grow_vertical = GROW_DIRECTION_BOTH
	card = _swap(card, p)
	_pop_in(p)
	main.play("paper")


func _event() -> void:
	var ev: Dictionary = d.room().event
	# 네 사람이 왼쪽에 서서 기다린다
	var o := Control.new()
	o.set_anchors_preset(PRESET_FULL_RECT)
	var al := d.alive()
	for i in al.size():
		var a := Actor.make(d.w.hero(al[i]).cls, Vector2(200, 200), "idle", 1.0)
		a.position = Vector2(20 + (i % 2) * 130 + (i / 2) * 60, 260 + (i / 2) * 105)
		a.size = Vector2(200, 200)
		o.add_child(a)
		_pop_in(a, Vector2(-300 - i * 40, 0))
	var kids: Array = [UI.head(ev.title, 32), UI.rule(), UI.label(ev.text, UI.TEXT, 22, true)]
	for i in ev.choices.size():
		var ch: Dictionary = ev.choices[i]
		var odds := -1
		if ch.has("check"):
			odds = d.check_chance(ch.check)
		elif ch.has("chance"):
			odds = ch.chance
		var r := UI.row([UI.label(ch.label, UI.TEXT, 21, true)], 10)
		if odds >= 0:
			if ch.has("check"):
				r.add_child(UI.icon(ch.check, 20))
			r.add_child(UI.wide(Gauge.make(odds, 100, UI.GOOD if odds >= 60 else (UI.TORCH if odds >= 40 else UI.BAD), 9), 70))
			r.add_child(UI.fixed(UI.label("%d%%" % odds, UI.TEXT, 19), 44, 2))
		kids.append(UI.card(r, func():
			var msg := d.choose(i)
			var bad := msg.begins_with("실패")
			main.play("lose" if bad else "coin")
			if bad:
				main.shake(9)
				main.fx.flash(Color(0.8, 0.15, 0.1, 0.4), 0.4)
			_footer()
			_between(ev.title, [msg]), false, 52))
	var p := UI.panel(UI.col(kids, 12), "panel", 26, 20)
	p.position = Vector2(520, 130)
	p.custom_minimum_size = Vector2(700, 0)
	o.add_child(p)
	_pop_in(p, Vector2(60, 0))
	card = _swap(card, o)
	main.play("paper")


## 방과 방 사이: 이 게임에서 가장 중요한 선택
func _between(title: String, lines: Array) -> void:
	view.start(null)
	var next: Dictionary = d.rooms[d.idx + 1]
	var strong: bool = next.type in ["boss", "duel"]
	var o := Control.new()
	o.set_anchors_preset(PRESET_FULL_RECT)
	var al := d.alive()
	for i in al.size():
		var a := Actor.make(d.w.hero(al[i]).cls, Vector2(200, 200), "idle", 1.0)
		a.position = Vector2(280 + i * 170, 384 + (i % 2) * 16)
		a.size = Vector2(200, 200)
		o.add_child(a)
	if camp_:
		var fire := Control.new()
		fire.position = Vector2(640, 566)
		fire.texture_filter = TEXTURE_FILTER_LINEAR
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		fire.material = m
		fire.draw.connect(func():
			var t := Time.get_ticks_msec() / 1000.0
			var g := Art.icon("glow")
			fire.draw_texture_rect(g, Rect2(-320, -260, 640, 420), false, Color(1, 0.5, 0.18, 0.3 + 0.05 * sin(t * 8)))
			for q in 8:
				var z := fposmod(t * (1.2 + q * 0.11) + q * 0.17, 1.0)
				var s := 26.0 * (1 - z)
				fire.draw_texture_rect(g, Rect2(sin(t * 5 + q) * 9 - s, -z * 66 - s, s * 2, s * 2), false, Color(1, 0.7 - z * 0.4, 0.25, 0.8 * (1 - z))))
		var tm := Timer.new()
		tm.wait_time = 0.04
		tm.autostart = true
		tm.timeout.connect(fire.queue_redraw)
		fire.add_child(tm)
		o.add_child(fire)
	var kids: Array = [UI.head(title, 30), UI.rule()] + lines.map(func(t): return UI.label(t, UI.TEXT, 21, true))
	kids.append(UI.row([UI.icon({"fight": "melee", "event": "day", "boss": "skull", "duel": "tactics"}[next.type], 24, UI.BAD if strong else UI.GOLD), UI.label("다음 방: %s" % {"fight": "전투", "event": "갈림길", "boss": "우두머리 " + next.name, "duel": next.name}[next.type], UI.BAD if strong else UI.TEXT, 21)]))
	var go := UI.button("전진", func():
		main.play("door")
		camp_ = false
		d.advance()
		enter(), true, true, "delve")
	go.hot = true
	var btns := UI.row([UI.grow(go)], 10)
	if d.can_camp():
		btns.add_child(UI.grow(UI.button("야영 (체력 +35%, 피로 +10)", func():
			main.play("heal")
			d.camp()
			camp_ = true
			_footer()
			_between("모닥불을 피웠습니다", ["모두 숨을 골랐습니다. 야영은 원정마다 한 번입니다."]), true, false, "camp"), 1.5))
	if d.rival < 0:
		btns.add_child(UI.grow(UI.button("철수 (골드 %s)" % UI.num(d.gold * 80 / 100), func():
			d.retreat()
			_report(), true, false, "back"), 1.2))
	kids.append(btns)
	var p := UI.panel(UI.col(kids, 12), "panel", 26, 18)
	p.position = Vector2(270, 100)
	p.custom_minimum_size = Vector2(740, 0)
	o.add_child(p)
	_pop_in(p)
	card = _swap(card, o)
	main.play("paper")


# ---------- 보고 ----------

func _report() -> void:
	b = null
	view.start(null)
	line.text = ""
	var team := d.party.map(func(id): return d.w.hero(id).duplicate(true))
	var rep := d.conclude()
	d.w.save_game()
	var won: bool = rep.result == "clear"
	main.music("music_hall")
	main.play("win" if won else ("paper" if rep.result == "retreat" else "lose"))
	foot = _swap(foot, null)
	var title: String = {"clear": "승리" if d.rival >= 0 else "토벌 성공", "retreat": "철수", "wipe": "패배" if d.rival >= 0 else "전멸"}[rep.result]
	var steps: Array = []       # 하나씩 나타날 것들
	# 머리: 결과와 전투의 흐름
	var gain := UI.row([], 8)
	if d.rival < 0:
		for x in [["coin", rep.gold, "골드", UI.GOLD], ["fame", rep.fame, "명성", UI.BLUE]]:
			gain.add_child(UI.icon(x[0], 24, x[3]))
			gain.add_child(Count.make("", x[1], func(v: float) -> String: return "+%s" % UI.num(roundi(v)), x[3], 24, 0))
	else:
		gain.add_child(UI.label("승점 +3" if won else "승점 없음", UI.GOLD if won else UI.DIM, 23))
	var last: Array = rep.fights[-1] if rep.fights.size() else []
	var hd := UI.row([UI.col([UI.head(title, 42, UI.GOLD if won else (UI.TEXT if rep.result == "retreat" else UI.BAD)), gain], 0), UI.gap()], 20)
	if last.size() and last[2].size() > 3:
		var g := Graph.make([[last[2].map(func(f): return f[0]), UI.BLUE, "우리"], [last[2].map(func(f): return f[1]), Color("b8483a"), "상대"]], 68, 0, 1000)
		g.split = true
		hd.add_child(UI.wide(UI.col([UI.small("%s의 흐름 · %d초 · 위쪽이 우리 우세" % [last[0] if d.rival < 0 else "마지막 방", last[1]]), g], 0), 520))
	steps.append(hd)
	steps.append(UI.rule())
	# 사람마다
	var cap := {"dmg": 1.0, "heal": 1.0, "taken": 1.0}
	for h in team:
		for k in cap:
			cap[k] = maxf(cap[k], rep.log[h.id][k])
	for h in team:
		var r: float = rep.rate[h.id]
		var g: Dictionary = rep.log[h.id]
		var gone: bool = rep.dead.has(h.name)
		var up: float = rep.growth.get(h.id, 0.0)
		var rt := Count.make("", r, func(v: float) -> String: return "%.1f" % v, UI.rate_color(r), 30, 0)
		rt.add_theme_font_override("font", UI.title)
		var nm := UI.row([UI.label(h.short, UI.TEXT, 21)], 6)
		if rep.mvp == h.id:
			nm.add_child(UI.icon("star", 20, Color("ffd27a")))
			nm.add_child(UI.label("최우수", Color("ffd27a"), 17))
		if gone:
			nm.add_child(UI.label("돌아오지 못함", UI.BAD, 17))
		elif d.down.has(h.id):
			nm.add_child(UI.label("부상 %d일" % d.w.hero(h.id).wound, UI.TORCH, 17))
		var bars := UI.row([], 12)
		for x in [["피해", "dmg", Color("c8705a")], ["치유", "heal", UI.GOOD], ["견딤", "taken", UI.BLUE]]:
			bars.add_child(UI.grow(UI.col([UI.row([UI.grow(UI.label(x[0], UI.DIM, 16)), UI.label(UI.num(g[x[1]]), UI.TEXT, 17)], 2), _late(Gauge.make(g[x[1]], cap[x[1]], x[2], 8), steps.size())], 0)))
		var row := UI.panel(UI.row([UI.face(h.cls, 46, Color("ffd27a") if rep.mvp == h.id else (UI.BAD if gone else Color("5a5046"))), UI.wide(UI.col([nm, UI.small("쓰러뜨린 적 %d · 급소 %d · 기술 %d" % [g.kills, g.crits, g.casts])], 0), 270), UI.grow(bars), UI.fixed(UI.label("성장 +%.2f" % up if up > 0.005 else "성장 없음", UI.GOOD if up > 0.1 else UI.DIM, 18), 98, 2), UI.fixed(rt, 62, 2)], 14), "hot" if rep.mvp == h.id else "plain", 12, 5)
		steps.append(row)
	for it in rep.items:
		steps.append(UI.row([UI.icon(it.slot, 28, UI.RARE[it.rarity]), UI.label(it.name, UI.RARE[it.rarity], 21), UI.small(main.item_text(it))], 12))
	var notes := UI.col([], 0)
	for l in rep.lines:
		notes.add_child(UI.label(l, UI.BAD if "못했습니다" in l or "잃은" in l else UI.TORCH, 20, true))
	for l in rep.notes:
		notes.add_child(UI.small(l, UI.DIM, true))
	steps.append(notes)
	var end := UI.button("길드로 돌아간다", func(): _farewell(team.filter(func(h): return rep.dead.has(h.name))), true, true, "back")
	end.custom_minimum_size.y = 52
	var box := UI.col(steps, 5)
	var sc := UI.scroll(box, "report")
	var p := UI.panel(UI.col([sc, end], 10), "panel", 24, 16)
	p.position = Vector2(120, 78)
	p.size = Vector2(1040, 634)
	card = _swap(card, p)
	_pop_in(p)
	for i in steps.size():
		var c: Control = steps[i]
		c.modulate.a = 0
		c.offset_transform_enabled = true
		var tw := c.create_tween()
		tw.tween_interval(0.15 + i * 0.17)
		if i >= 2 and i < 2 + team.size():
			tw.tween_callback(main.play.bind("tab"))
		tw.tween_property(c, "modulate:a", 1.0, 0.16)
		tw.parallel().tween_property(c, "offset_transform_position", Vector2.ZERO, 0.26).from(Vector2(-40, 0)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## 막대가 줄이 나타난 뒤에 차오르게 한다.
func _late(g: Gauge, i: int) -> Gauge:
	var v := g.value
	g.value = 0
	g.shown = 0
	g.trail = 0
	g.ready.connect(func(): g.create_tween().tween_callback(func(): g.set_value(v)).set_delay(0.3 + i * 0.17))
	return g


## 숨진 단원을 한 사람씩 배웅한다.
func _farewell(dead: Array) -> void:
	if dead.is_empty():
		main.delve_done()
		return
	var h: Dictionary = dead[0]
	main.stage.dim = 0.35
	main.play("toll")
	var a := Actor.make(h.cls, Vector2(320, 190), "idle", 1.4)
	a.modulate = Color(0.55, 0.57, 0.7)
	_card("", [a, UI.center(UI.head(h.name, 38, UI.TEXT)), UI.center(UI.label("%s · %d살 · %s 사람" % [DB.classes[h.cls].name, h.age, h.home], UI.GOLD, 21)), UI.rule(),
		UI.center(UI.label("%s에서 돌아오지 못했습니다." % DB.region(d.c.region).name, UI.TEXT, 22)),
		UI.center(UI.small("원정 %d번 · 쓰러뜨린 적 %d · %d년에 서약" % [h.stats.delves, h.stats.kills + d.kills.get(h.id, 0), h.joined])), UI.button("이름을 새긴다", func(): _farewell(dead.slice(1)), true, true)], 0.46, 560)
