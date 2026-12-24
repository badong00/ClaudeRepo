class_name DealView
extends ColorRect
## 협상 탁자. 조건을 움직이면 상대의 마음이 바로 움직이고, 길게 눌러 인장을 찍는다.

var m: Control
var d: Deal
var o := {}
var will: Gauge
var say: Label
var sum: Label
var box: PanelContainer
var seal: Hold


static func open(p_m: Control, h: Dictionary, kind: String) -> void:
	var v := DealView.new()
	v.m = p_m
	v.d = Deal.new(p_m.w, h, kind)
	v.color = Color(0, 0, 0, 0.78)
	v.set_anchors_preset(PRESET_FULL_RECT)
	p_m.body.add_child(v)
	p_m.play("paper")


func _ready() -> void:
	_fill(true)


func _reset() -> void:
	o = {"fee": roundi(d.price * 0.8)} if d.stage == "guild" else {"wage": int(d.want.wage * 0.85), "years": d.want.years, "squad": d.want.squad, "bonus": 0}


func _fill(first := false) -> void:
	if first:
		_reset()
	if box:
		box.queue_free()
	var h := d.h
	var w := d.w
	var guild := d.stage == "guild"
	# 왼쪽: 상대
	var who := UI.col([Actor.make(h.cls, Vector2(250, 190), "idle", 1.3), UI.center(UI.head(h.name, 25, UI.TEXT)), UI.center(UI.small("%s · %d살" % [DB.classes[h.cls].name, h.age])),
		UI.row([UI.grow(UI.small("기량")), UI.stars(People.stars(w, People.read(w, h, "abil")))]), UI.row([UI.grow(UI.small("잠재력")), UI.stars(People.stars(w, People.read(w, h, "pot")))]), UI.rule()], 6)
	if guild:
		who.add_child(UI.row([Crest.make(h.guild, 44), UI.label(w.s.guilds[h.guild].name, UI.TEXT, 20)], 10))
	var pt := UI.row([UI.grow(UI.small("인내심"))], 4)
	for i in 3:
		pt.add_child(UI.icon("delve", 24, UI.TORCH if i < d.patience else Color(1, 1, 1, 0.13)))
	who.add_child(pt)
	# 가운데: 조건
	say = UI.label(d.said, UI.INK, 21, true)
	var words := UI.panel(say, "letter", 18, 12)
	words.custom_minimum_size.y = 78
	var form := UI.col([], 12)
	if guild:
		form.add_child(_slider("이적료", "fee", int(d.price * 0.4), int(d.price * 1.3), 5, func(v): return "%s골드" % UI.num(v)))
		form.add_child(UI.small("상대가 부른 값은 %s골드입니다. 이적료를 맞춘 뒤 본인과 협상합니다." % UI.num(d.price), UI.DIM, true))
	else:
		form.add_child(_slider("주급", "wage", int(d.want.wage * 0.5), int(d.want.wage * 1.6) + 2, 1, func(v): return "%d골드" % v))
		form.add_child(_choice("서약 기간", "years", [[1, "1년"], [2, "2년"], [3, "3년"], [4, "4년"]]))
		form.add_child(_choice("약속할 자리", "squad", ["core", "first", "turn", "young"].map(func(k): return [k, DB.manage.squad[k].name])))
		form.add_child(_slider("계약금", "bonus", 0, int(d.want.wage * 12), 1, func(v): return "%s골드" % UI.num(v)))
		var hint := "%s 바라는 것: 주급 %d, %d년, %s" % [DB.j(h.short, "이/가"), d.want.wage, d.want.years, DB.manage.squad[d.want.squad].name]
		form.add_child(UI.small(hint if d.kind != "sign" or People.know(w, h) >= 25 else "바라는 조건은 이야기해 보아야 압니다.", UI.DIM, true))
	will = Gauge.make(d.score(o), 100, UI.GOOD, 16, "", 60)
	will.shown = 0
	sum = UI.label("", UI.TEXT, 20)
	seal = Hold.new()
	seal.text = "길게 눌러 제안한다" if guild else "길게 눌러 봉인한다"
	seal.icon = Art.icon("market")
	seal.need = 0.8
	seal.hot = true
	seal.custom_minimum_size = Vector2(250, 56)
	UI.dress(seal, "main", 20)
	seal.held.connect(_offer)
	seal.tapped.connect(func(): m.toast("손을 떼지 말고 끝까지 누르세요"))
	var foot := UI.row([UI.button("그대로 받아들인다", func():
		o = {"fee": d.price} if guild else d.want.duplicate()
		_fill()), UI.button("자리에서 일어난다", func(): _leave()), UI.gap(), seal], 10)
	var mid := UI.grow(UI.col([words, form, UI.fill(Control.new()), UI.row([UI.fixed(UI.small("상대의 마음"), 100), UI.grow(will)]), sum, foot], 11))
	var title_: String = {"sign": "입단 협상", "buy": "이적 협상", "renew": "재계약 협상"}[d.kind]
	box = UI.panel(UI.col([UI.row([UI.head(title_, 28), UI.gap(), UI.small("금고 %s골드" % UI.num(w.s.gold), UI.TEXT)]), UI.rule(), UI.fill(UI.row([UI.wide(who, 250), mid], 24))], 10), "panel", 26, 18)
	box.position = Vector2(170, 62)
	box.size = Vector2(940, 600)
	box.offset_transform_enabled = true
	box.offset_transform_visual_only = true
	box.offset_transform_pivot_ratio = Vector2(0.5, 0.5)
	add_child(box)
	if d.closed == "no":
		seal.disabled = true
		foot.get_child(0).disabled = true
	_feel()
	create_tween().tween_property(box, "offset_transform_position", Vector2.ZERO, 0.3).from(Vector2(0, 40 if o.size() else 0)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _feel() -> void:
	var v := d.score(o)
	will.color = UI.GOOD if v >= 60 else (UI.TORCH if v >= 40 else UI.BAD)
	will.set_value(v)
	will.queue_redraw()
	var t := d.total(o)
	sum.text = "지금 나가는 돈 %s골드%s" % [UI.num(t), "" if d.stage == "guild" else ", 그 뒤로 매주 %d골드" % o.wage]
	sum.add_theme_color_override("font_color", UI.BAD if t > d.w.s.gold else UI.TEXT)


func _slider(name_: String, key: String, lo: int, hi: int, step: int, fmt: Callable) -> Control:
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = maxi(lo + 1, hi)
	s.step = step
	s.value = o[key]
	s.custom_minimum_size = Vector2(200, 44)
	s.size_flags_vertical = SIZE_SHRINK_CENTER
	var val := UI.fixed(UI.label(fmt.call(o[key]), UI.GOLD, 21), 120, 2)
	s.value_changed.connect(func(v: float):
		o[key] = int(v)
		val.text = fmt.call(int(v))
		m.play("hover")
		_feel())
	var r := UI.row([UI.fixed(UI.label(name_, UI.TEXT, 20), 100)], 8)
	for q in [-1, 1]:
		var b := UI.button("-" if q < 0 else "+", func(): s.value += q * maxf(step, (hi - lo) / 40.0))
		b.custom_minimum_size = Vector2(44, 44)
		if q < 0:
			r.add_child(b)
			r.add_child(UI.grow(s))
		else:
			r.add_child(b)
	r.add_child(val)
	return r


func _choice(name_: String, key: String, items: Array) -> Control:
	var r := UI.row([UI.fixed(UI.label(name_, UI.TEXT, 20), 100)], 8)
	var bs := []
	for it in items:
		var b := UI.button(it[1], func():
			o[key] = it[0]
			for i in bs.size():
				UI.dress(bs[i], "on" if items[i][0] == o[key] else "btn", 10)
			_feel())
		UI.dress(b, "on" if it[0] == o[key] else "btn", 10)
		bs.append(b)
		r.add_child(UI.grow(b))
	return r


func _offer() -> void:
	var was := d.stage
	var ok := d.offer(o)
	if ok and d.closed == "yes":
		d.w.save_game()
		m.fx.seal(seal.get_global_rect().get_center() + Vector2(0, -20), func():
			var h := d.h
			var kind := d.kind
			queue_free()
			if kind == "renew":
				m.rebuild()
			else:
				m.open_hero(h.id)
			m.play("coin")
			m.toast("%s 서약서에 이름을 적었습니다" % DB.j(h.short, "이/가")))
		return
	if ok and was == "guild":
		m.play("coin")
		_reset()
		_fill()
		return
	# 거절: 상자가 흔들리고 촛불 하나가 꺼진다
	m.play("clang")
	d.w.save_game()
	_fill()
	var tw := create_tween()
	for i in 5:
		tw.tween_property(box, "offset_transform_position", Vector2([-14, 12, -8, 5, 0][i], 0), 0.05)
	if d.closed == "no":
		await get_tree().create_timer(1.4).timeout
		if is_inside_tree():
			_leave()


func _leave() -> void:
	queue_free()
	if d.closed == "no" and d.kind != "buy" and (d.w.find(d.h.id).is_empty() or d.kind == "sign"):
		m.detail = -1
	m.rebuild()
