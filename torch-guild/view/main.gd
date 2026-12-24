extends Control
## 길드 화면의 틀. 상태는 World에만 있고, 여기서는 누를 때마다 화면을 새로 그린다.
## 화면 하나하나는 view/screens/ 에 있다.

const MENU := [["inbox", "업무함"], ["squad", "선수단"], ["tactics", "전술"], ["training", "훈련"], ["dynamics", "분위기"], ["market", "영입"],
	["delve", "원정"], ["league", "리그"], ["guild", "길드"], ["chronicle", "연대기"]]

var w := World.new()
var screen := "title"
var body: Control
var stage: Stage
var fx: FX
var fresh := true        # 화면이 막 바뀌었는가 (등장 연출은 이때만)
var busy := false
var detail := -1         # 자세히 보는 영웅
var versus := -1         # 견줄 영웅
var letter := -1         # 읽는 편지
var job := -1            # 고른 의뢰
var target := -1         # 경기에서 집중해서 노릴 상대
var tab := {}            # 화면별로 고른 탭
var sorts := {}
var scrolls := {}
var players: Array = []
var song: AudioStreamPlayer
var muted := false
var last_cue := {}
var quake := 0.0
var gold_at := Vector2(860, 36)
var nav_y := -1.0


func _ready() -> void:
	DB.boot()
	theme = UI.theme()
	set_anchors_preset(PRESET_TOP_LEFT)
	size = Vector2(1280, 720)
	get_window().size_changed.connect(_fit)
	_fit()
	Btn.sound = play
	for i in 8:
		var p := AudioStreamPlayer.new()
		p.volume_db = -7
		add_child(p)
		players.append(p)
	song = AudioStreamPlayer.new()
	song.volume_db = -17
	add_child(song)
	stage = Stage.make("gate")
	add_child(stage)
	fx = FX.new()
	fx.main = self
	add_child(fx)
	show_screen("title")


## 세로로 든 휴대폰에서는 게임을 옆으로 눕혀 화면을 꽉 채운다. 휴대폰을 왼쪽으로 눕히면 바로 보인다.
func _fit() -> void:
	var win := get_window()
	var tall := DisplayServer.is_touchscreen_available() and win.size.y > win.size.x * 1.1
	var want := Vector2i(720, 1280) if tall else Vector2i(1280, 720)
	if win.content_scale_size != want:
		win.content_scale_size = want
		win.global_canvas_transform = Transform2D(PI / 2, Vector2(720, 0)) if tall else Transform2D.IDENTITY


func _process(dt: float) -> void:
	if quake > 0 and body:
		quake = maxf(0, quake - dt * 26)
		body.position = Vector2(randf_range(-quake, quake), randf_range(-quake, quake)) if quake > 0 else Vector2.ZERO


func shake(n: float) -> void:
	quake = maxf(quake, n)


func _unhandled_key_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_accept") and not busy and screen != "title" and not (body is DelveScreen) and not has_popup():
		var n := next_step()
		if n[3]:
			n[2].call()


# ---------- 소리 ----------

func play(id: String) -> void:
	var now := Time.get_ticks_msec()
	if muted or now - last_cue.get(id, -999) < 60:
		return
	last_cue[id] = now
	for p in players:
		if not p.playing:
			p.stream = Art.sound(id)
			p.pitch_scale = randf_range(0.94, 1.06) if id in ["hit", "shot", "clang", "crit"] else 1.0
			p.play()
			return


func music(id: String) -> void:
	if song.has_meta("id") and song.get_meta("id") == id and (song.playing or muted):
		return
	song.set_meta("id", id)
	song.stream = Art.sound(id)
	if not muted:
		song.play()


func set_mute(on: bool) -> void:
	muted = on
	if on:
		song.stop()
	elif song.stream:
		song.play()


# ---------- 화면 바꾸기 ----------

func show_screen(id: String) -> void:
	if id != screen:
		scrolls = {}
	screen = id
	detail = -1
	versus = -1
	fresh = true
	rebuild()


func go(id: String) -> Callable:
	return func(): show_screen(id)


func open_hero(id: int) -> void:
	detail = id
	versus = -1
	fresh = true
	rebuild()


func close_hero() -> void:
	detail = -1
	versus = -1
	fresh = true
	rebuild()


func pick_tab(id: String) -> void:
	tab[screen] = id
	scrolls = {}
	fresh = true
	rebuild()


func rebuild() -> void:
	if body:
		for s in body.find_children("*", "ScrollContainer", true, false):
			scrolls[s.name] = s.scroll_vertical
		body.queue_free()
	body = Control.new()
	body.set_anchors_preset(PRESET_FULL_RECT)
	add_child(body)
	move_child(body, stage.get_index() + 1)
	music("music_hall")
	if screen == "title":
		stage.dim = 1.0
		stage.change("gate", "none")
		TitleScreen.page(self)
		fresh = false
		return
	stage.dim = 0.4
	stage.change("hall", "none")
	UI.mid = World.TIER_ABIL[w.me().div] / 5.0
	var page: Control
	if detail >= 0 and not w.find(detail).is_empty():
		page = HeroPage.page(self, w.find(detail))
	else:
		detail = -1
		page = {"inbox": InboxScreen, "squad": SquadScreen, "tactics": TacticsScreen, "training": TrainingScreen, "dynamics": DynamicsScreen, "market": MarketScreen,
			"delve": PrepScreen, "league": LeagueScreen, "guild": GuildScreen, "chronicle": ChronicleScreen}[screen].page(self)
	page.position = Vector2(116, 80)
	page.size = Vector2(1152, 632)
	body.add_child(page)
	body.add_child(_nav())
	body.add_child(_top())
	for s in body.find_children("*", "ScrollContainer", true, false):
		if scrolls.has(s.name):
			s.set_deferred("scroll_vertical", scrolls[s.name])
	if fresh:
		UI.intro(page)
	fresh = false


## 일을 한 뒤 저장하고 다시 그린다. 글자를 돌려주면 알림으로 띄운다.
func act(f: Callable) -> Callable:
	return func():
		var msg: Variant = f.call()
		w.save_game()
		rebuild()
		if msg is String and msg != "":
			fx.toast(msg)


func toast(text: String) -> void:
	fx.toast(text)


# ---------- 틀 ----------

func _nav() -> Control:
	var v := UI.col([], 1)
	v.position = Vector2(12, 80)
	v.size = Vector2(94, 632)
	var now := -1
	for i in MENU.size():
		var it: Array = MENU[i]
		var on: bool = it[0] == screen
		if on:
			now = i
		var c := UI.col([UI.icon(it[0], 25, UI.GOLD if on else UI.DIM), UI.center(UI.label(it[1], UI.TEXT if on else UI.DIM, 16))], 0)
		c.get_child(0).size_flags_horizontal = SIZE_SHRINK_CENTER
		var b := UI.card(c, go(it[0]), false, 0, "tab", 2, 5)
		b.cue = "tab"
		b.add_theme_stylebox_override("hover", Iron.of("tab_on", 0, 0))
		b.custom_minimum_size = Vector2(94, 57)
		b.name = "nav_" + it[0]
		var n := _badge(it[0])
		if n > 0:
			b.draw.connect(func():
				b.draw_circle(Vector2(70, 12), 10, Color("8a2f24"), true, -1, true)
				b.draw_arc(Vector2(70, 12), 10, 0, TAU, 24, Color("e88a72"), 1.2, true)
				b.draw_string(theme.default_font, Vector2(60, 18), str(mini(n, 9)), HORIZONTAL_ALIGNMENT_CENTER, 20, 16, Color("ffe6d8")))
		v.add_child(b)
	v.add_child(UI.fill(Control.new()))
	var foot := UI.row([], 2)
	for x in [["mute" if muted else "sound", func():
		set_mute(not muted)
		rebuild()], ["back", go("title")]]:
		var b := UI.button("", x[1], true, false, x[0])
		b.name = "foot_" + x[0]
		b.custom_minimum_size = Vector2(46, 40)
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UI.dress(b, "tab", 4)
		foot.add_child(b)
	v.add_child(foot)
	# 고른 자리로 금빛 표시가 미끄러져 간다
	var mark := Control.new()
	mark.mouse_filter = MOUSE_FILTER_IGNORE
	mark.position = Vector2(8, 80)
	mark.draw.connect(func():
		mark.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(98, 0), Vector2(98, 57), Vector2(0, 57)]), PackedColorArray([Color(UI.TORCH, 0.3), Color(UI.TORCH, 0), Color(UI.TORCH, 0), Color(UI.TORCH, 0.3)]))
		mark.draw_rect(Rect2(0, 6, 3, 45), UI.TORCH))
	var to := 80.0 + now * 58
	mark.position.y = nav_y if nav_y > 0 else to
	mark.ready.connect(func(): mark.create_tween().tween_property(mark, "position:y", to, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))
	nav_y = to
	var o := Control.new()
	o.mouse_filter = MOUSE_FILTER_IGNORE
	o.set_anchors_preset(PRESET_FULL_RECT)
	o.add_child(mark)
	o.add_child(v)
	return o


func _badge(id: String) -> int:
	match id:
		"inbox":
			return w.s.inbox.filter(func(m): return not m.read or m.need).size()
		"squad":
			return w.s.renewals.size()
		"delve":
			return int(w.is_match_day())
	return 0


func _top() -> Control:
	var s := w.s
	var g := w.me()
	var rank := w.rank(g)
	var t := w.season_done()
	var left: int = World.WEEK - s.day % World.WEEK
	var when := "시즌이 끝났습니다" if t else ("오늘 경기" if w.is_match_day() else "경기까지 %d일" % left)
	var track := Control.new()
	track.custom_minimum_size = Vector2(232, 44)
	track.mouse_filter = MOUSE_FILTER_IGNORE
	track.draw.connect(func():
		var f := theme.default_font
		track.draw_string(f, Vector2(0, 17), "%d년 %d일" % [s.year, s.day], HORIZONTAL_ALIGNMENT_LEFT, -1, 19, UI.TEXT)
		track.draw_string(f, Vector2(0, 17), when, HORIZONTAL_ALIGNMENT_RIGHT, 232, 17, UI.TORCH if w.is_match_day() else UI.DIM)
		var y := 33.0
		track.draw_rect(Rect2(0, y - 1, 232, 2), Color(1, 0.9, 0.7, 0.16))
		track.draw_rect(Rect2(0, y - 1, 232.0 * s.day / World.YEAR_DAYS, 2), UI.GOLD)
		for i in range(1, 8):
			var x: float = 232.0 * i * World.WEEK / World.YEAR_DAYS
			var c := UI.LOW
			if i <= g.form.size():
				c = UI.GOOD if g.form[i - 1] else UI.BAD
			track.draw_colored_polygon(PackedVector2Array([Vector2(x, y - 6), Vector2(x + 6, y), Vector2(x, y + 6), Vector2(x - 6, y)]), c)
		var now: float = 232.0 * s.day / World.YEAR_DAYS
		track.draw_circle(Vector2(now, y), 4.5, Color("fff0d4"), true, -1, true))
	var conf := Club.trust_total(w)
	var gold := Count.make("gold", s.gold, func(v: float) -> String: return UI.num(roundi(v)), UI.TEXT if s.gold >= 0 else UI.BAD, 23)
	var n := next_step()
	var b := UI.button(n[0], n[2], n[3], n[3], n[1])
	b.cue = "stamp" if n[1] == "day" else "click"
	b.hot = n[3]
	b.custom_minimum_size = Vector2(198, 50)
	b.add_theme_font_override("font", UI.title)
	b.name = "next"
	var gi := UI.icon("coin", 25)
	gi.ready.connect(func(): (func():
		if is_instance_valid(gi):
			gold_at = gi.global_position + Vector2(12, 12)).call_deferred())
	var r := UI.row([Crest.make(g.id, 46, true), UI.grow(UI.col([UI.head(g.name, 23, UI.TEXT), UI.label("%d부 리그 %d위 · %d승 %d패" % [g.div, rank, g.w, g.l], UI.DIM, 17)], -6)), track, UI.wide(Control.new(), 2),
		gi, UI.wide(gold, 78), UI.icon("fame", 25, UI.BLUE), UI.wide(Count.make("fame", s.fame, func(v: float) -> String: return str(roundi(v)), UI.TEXT, 21), 44),
		UI.icon("crown", 23, UI.GOLD), UI.wide(UI.label(Club.letter(conf), UI.GOOD if conf >= 60 else (UI.TEXT if conf >= 44 else UI.BAD), 22), 34), b], 9)
	var p := UI.panel(r, "panel", 14, 5)
	p.position = Vector2(12, 8)
	p.size = Vector2(1256, 62)
	return p


## 오른쪽 위의 큰 버튼: [글자, 아이콘, 할 일, 누를 수 있는가]
func next_step() -> Array:
	var s := w.s
	if s.game_over:
		return ["새 길드 세우기", "guild", go("title"), true]
	if not s.renewals.is_empty():
		return ["재계약 %d명" % s.renewals.size(), "market", func():
			show_screen("squad")
			DealView.open(self, w.hero(s.renewals[0].id), "renew"), true]
	var wait := Club.waiting(w)
	if not wait.is_empty():
		return ["답할 편지 %d통" % wait.size(), "inbox", func():
			letter = wait[0].no
			show_screen("inbox"), true]
	if w.is_match_day():
		return ["출전 준비", "tactics", go("delve"), screen != "delve"]
	return ["하루 넘기기", "day", pass_day, true]


func pass_day() -> void:
	if busy:
		return
	busy = true
	var s := w.s
	var y: int = s.year
	var d: int = s.day
	var no: int = s.mail_no
	var hurt := w.my_heroes().filter(func(h): return h.wound > 0).map(func(h): return h.id)
	if not w.next_day():
		busy = false
		toast(w.hint()[0])
		return
	w.save_game()
	var lines := []
	if s.day % World.WEEK == 1:
		lines.append("한 주의 결산 %s골드" % UI.signed(s.last_net))
	for id in hurt:
		var h := w.hero(id)
		if not h.is_empty() and h.wound == 0:
			lines.append("%s 자리를 털고 일어났습니다" % DB.j(h.name, "이/가"))
	for m in s.inbox:
		if m.no >= no:
			lines.append(m.title)
	fx.night(d, s.day, s.year, lines if s.year == y else [])
	await get_tree().create_timer(0.35).timeout
	letter = -1
	fresh = true
	rebuild()
	if s.day % World.WEEK == 1 and s.last_net != 0:
		play("coin")
	await get_tree().create_timer(0.5).timeout
	busy = false
	if s.year != y:
		play("win")
		_year_popup()
	elif s.game_over:
		play("toll")
		popup("길드가 문을 닫았습니다", ["빚을 갚지 못한 지 석 주가 지났습니다. 단원들은 흩어지고, 간판은 내려졌습니다.", "그래도 연대기는 남습니다."], [["연대기 읽기", go("chronicle")]])


# ---------- 팝업 ----------

func has_popup() -> bool:
	return body.get_children().any(func(c): return c is ColorRect and not c.is_queued_for_deletion())


## choices: [[글자, 할 일], ...]
func popup(title: String, lines: Array, choices: Array, width := 660, seal := false) -> ColorRect:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0)
	dim.set_anchors_preset(PRESET_FULL_RECT)
	var kids: Array = [UI.head(title, 30), UI.rule()] if title != "" else []
	for l in lines:
		kids.append(l if l is Control else UI.label(l, UI.TEXT, UI.T, true))
	if choices.size():
		var btns := UI.row([], 12)
		for i in choices.size():
			var c: Array = choices[i]
			var f := func():
				close(dim)
				c[1].call()
			if c.size() > 2 and c[2] == "hold":
				var hb := Hold.new()
				hb.text = c[0]
				hb.custom_minimum_size.y = 48
				UI.dress(hb, "bad", 20)
				hb.held.connect(f)
				hb.tapped.connect(func(): toast("길게 눌러야 합니다"))
				btns.add_child(hb)
			else:
				btns.add_child(UI.button(c[0], f, true, i == 0))
		kids.append(btns)
	var p := UI.panel(UI.col(kids, 12), "panel", 26, 20)
	p.custom_minimum_size.x = width
	p.offset_transform_enabled = true
	p.offset_transform_pivot_ratio = Vector2(0.5, 0.5)
	p.offset_transform_visual_only = true
	var mid := CenterContainer.new()
	mid.set_anchors_preset(PRESET_FULL_RECT)
	mid.add_child(p)
	dim.add_child(mid)
	body.add_child(dim)
	play("paper")
	var tw := dim.create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(dim, "color:a", 0.72, 0.2).set_trans(Tween.TRANS_LINEAR)
	tw.tween_property(p, "offset_transform_scale", Vector2.ONE, 0.28).from(Vector2(0.9, 0.9))
	tw.tween_property(p, "modulate:a", 1.0, 0.16).from(0.0).set_trans(Tween.TRANS_LINEAR)
	return dim


func close(dim: Control) -> void:
	if is_instance_valid(dim):
		dim.queue_free()


func _year_popup() -> void:
	var h: Dictionary = w.s.history[-1]
	var word := "%d부 리그를 %d위로 마쳤습니다. %d승 %d패." % [h.div, h.rank, h.w, h.l]
	if w.me().div < h.div:
		word += " %d부로 올라갑니다." % w.me().div
	elif w.me().div > h.div:
		word += " %d부로 내려갑니다." % w.me().div
	if h.div == 1 and h.rank == 1:
		word += " 온 땅에서 가장 이름난 길드가 되었습니다."
	var kids: Array = [UI.label(word, UI.TEXT, UI.T, true)]
	for g in h.goals:
		kids.append(UI.row([UI.icon("check" if g[2] else "cross", 20, UI.GOOD if g[2] else UI.BAD), UI.fixed(UI.small(g[3]), 44), UI.grow(UI.label(g[0], UI.TEXT, 20)), UI.label(g[1], UI.GOOD if g[2] else UI.BAD, 20)]))
	if not h.best.is_empty():
		kids.append(UI.row([UI.face(h.best.cls, 54, UI.GOLD), UI.col([UI.small("올해의 단원"), UI.label("%s   평점 %.2f   출전 %d번" % [h.best.name, h.best.rate, h.best.apps], UI.GOLD, 20)], 0)], 12))
	if h.dead > 0:
		kids.append(UI.small("올해 %d명을 잃었습니다." % h.dead, UI.BAD))
	if not w.s.renewals.is_empty():
		kids.append(UI.small("서약이 끝난 단원이 %d명 있습니다." % w.s.renewals.size(), UI.TORCH))
	popup("%d년이 저물었습니다" % h.year, kids, [["새해를 맞는다", go("inbox")]], 700)


# ---------- 원정 ----------

func depart() -> void:
	if busy:
		return
	busy = true
	var league := w.is_match_day()
	var c: Dictionary = w.league_contract() if league else w.s.contracts[job]
	var d := Delve.new(w, w.s.party, c, w.s.plan, w.rival() if league else -1)
	d.mark = target
	target = -1
	var r := DB.region(c.region)
	var no := w.round_no()
	var sub: String = "리그 %d차전 · 상대 %s" % [no, w.s.guilds[d.rival].name] if league else r.text
	await fx.doors(r.name, sub, func():
		var v := DelveScreen.new()
		v.main = self
		v.d = d
		v.no = no
		v.set_anchors_preset(PRESET_FULL_RECT)
		body.queue_free()
		body = v
		add_child(v)
		move_child(v, stage.get_index() + 1))
	busy = false
	if body is DelveScreen:
		body.begin()


func delve_done() -> void:
	if busy:
		return
	busy = true
	w.save_game()
	var to := "league" if body.d.rival >= 0 else "inbox"
	await fx.doors("", "", func(): show_screen(to), false)
	busy = false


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
