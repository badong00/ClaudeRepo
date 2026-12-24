class_name BattleView
extends Control
## 전투 계산(Battle)을 따라 그리기만 한다. 결과에는 손대지 않는다.
## 멈칫, 느린 화면, 칼자국, 불티, 기술 이름판은 모두 여기서 만든 연출이다.

signal finished
signal cue(id: String)
signal say(text: String, tone: Color)

const OX := 90
const OY := 316
const TICK := 1.0 / Battle.TICK_RATE
const HOLY := ["healer", "support"]

var b: Battle
var speed := 1.0
var acc := 0.0
var time := 0.0
var look := {}         # 유닛 id → 화면용 상태
var pops: Array = []   # 숫자와 글자
var shots: Array = []
var rings: Array = []
var cuts: Array = []   # 칼자국
var bits: Array = []   # 불티
var done := false
var paused := false
var freeze := 0.0      # 맞는 순간의 멈칫
var slow := 0.0        # 느린 화면이 남은 시간
var ending := 0.0
var air: Control       # 글자와 막대
var glow: Control      # 빛
var plates := {}       # 편마다 하나씩 뜨는 기술 이름판


func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	glow = _layer(_draw_glow)
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.material = m
	air = _layer(_draw_air)


func _layer(f: Callable) -> Control:
	var c := Control.new()
	c.set_anchors_preset(PRESET_FULL_RECT)
	c.mouse_filter = MOUSE_FILTER_IGNORE
	c.texture_filter = TEXTURE_FILTER_LINEAR
	c.draw.connect(f)
	add_child(c)
	return c


func start(battle: Battle) -> void:
	b = battle
	look = {}
	for l in [pops, shots, rings, cuts, bits]:
		l.clear()
	done = false
	acc = 0
	freeze = 0
	slow = 0
	ending = 0
	if b == null:
		_redraw()
		return
	for u in b.units:
		var l := _look(u)
		l.enter = 1.0
	_redraw()


func _look(u: Dictionary) -> Dictionary:
	if not look.has(u.id):
		look[u.id] = {"anim": "idle", "t": 0.0, "flash": 0.0, "px": u.x, "py": u.y, "x": u.x, "y": u.y, "kick": Vector2.ZERO, "trail": float(u.hp), "nudge": Vector2.ZERO, "enter": 0.0, "low": false}
		if u.summoned:
			rings.append({"p": Vector2(OX + u.x / Battle.S, OY + u.y / Battle.S), "r": 60.0, "c": Color("b98aff"), "t": 0.0, "life": 0.5})
	return look[u.id]


func pos(u: Dictionary) -> Vector2:
	var l := _look(u)
	var k := clampf(acc / TICK, 0, 1)
	var e: float = l.enter * l.enter
	return Vector2(OX + lerpf(l.px, l.x, k) / Battle.S, OY + lerpf(l.py, l.y, k) / Battle.S) + l.kick + l.nudge + Vector2((-320 if u.side == 0 else 320) * e, 0)


func skip() -> void:
	if b == null or done:
		return
	b.run()
	for u in b.units:
		var l := _look(u)
		l.px = u.x
		l.py = u.y
		l.x = u.x
		l.y = u.y
		l.enter = 0.0
		l.anim = "idle" if u.alive else "death"
		l.t = 9.0
		l.trail = u.hp
	_finish()


func _finish() -> void:
	if not done:
		done = true
		finished.emit()


func _redraw() -> void:
	queue_redraw()
	air.queue_redraw()
	glow.queue_redraw()


func _process(dt: float) -> void:
	if b == null or paused:
		return
	time += dt
	if freeze > 0:
		freeze -= dt
		return
	slow = maxf(0, slow - dt)
	var d := dt * speed * (0.3 if slow > 0 else 1.0)
	var coming := false
	for u in b.units:
		var l := _look(u)
		if l.enter > 0:
			l.enter = maxf(0, l.enter - d * 1.5)
			coming = coming or not u.summoned
	if not b.over and not coming:
		acc += d
		while acc >= TICK and not b.over and freeze <= 0:
			acc -= TICK
			b.step()
			for u in b.units:
				var l := _look(u)
				l.px = l.x
				l.py = l.y
				l.x = u.x
				l.y = u.y
			for e in b.events:
				_event(e)
	elif b.over and not done:
		acc = TICK
		ending += dt * speed
		if ending > 1.3:
			_finish()
	for u in b.units:
		var l := _look(u)
		l.t += d
		l.flash = maxf(0, l.flash - d)
		l.kick = l.kick.lerp(Vector2.ZERO, 1.0 - exp(-d * 13))
		l.trail = maxf(u.hp, lerpf(l.trail, u.hp, 1.0 - exp(-d * 4)))
		if not u.alive:
			continue
		if l.anim in ["attack", "skill", "hurt"] and l.t > {"attack": 0.72, "skill": 0.8, "hurt": 0.26}[l.anim]:
			_play(l, "idle")
		if l.anim in ["idle", "run"]:
			var want := "run" if (u.moving and not b.over) or l.enter > 0 else "idle"
			if l.anim != want:
				_play(l, want)
	_spread(d)
	for list in [pops, shots, rings, cuts, bits]:
		for x in list:
			x.t += d
	for x in bits:
		x.p += x.v * d
		x.v.y += x.g * d
	pops = pops.filter(func(x): return x.t < x.life)
	shots = shots.filter(func(x): return x.t < x.life)
	rings = rings.filter(func(x): return x.t < x.life)
	cuts = cuts.filter(func(x): return x.t < x.life)
	bits = bits.filter(func(x): return x.t < x.life)
	_redraw()


## 엉겨 붙은 유닛을 화면에서만 조금 벌린다. 계산에는 영향이 없다.
func _spread(d: float) -> void:
	var on := b.units.filter(func(u): return u.alive)
	for u in on:
		var l := _look(u)
		var to := Vector2.ZERO
		for o in on:
			if o.id == u.id:
				continue
			var gap := Vector2(u.x - o.x, u.y - o.y) / Battle.S
			var need := 58.0 if u.side != o.side else 40.0
			var room := need * maxf(1, (u.scale + o.scale) * 0.44)
			# 같은 편은 앞뒤로 서도 몸이 가려지므로 더 멀리까지 옆으로 벌린다
			if absf(gap.x) < room and absf(gap.y) < (34 if u.side != o.side else 64):
				var way := signf(gap.x) if absf(gap.x) > 1 else (1.0 if u.id > o.id else -1.0)
				if u.side != o.side:
					way = -o.face if o.move == 0 else signf(gap.x + (-0.5 if u.side == 0 else 0.5))
				to.x += way * (room - absf(gap.x)) * 0.5
				if u.side == o.side and absf(gap.y) < 34:
					to.y += (1.0 if gap.y > 0 or (gap.y == 0 and u.id > o.id) else -1.0) * (34 - absf(gap.y)) * 0.5
		l.nudge = l.nudge.lerp(to.clamp(Vector2(-64, -24), Vector2(64, 24)), 1.0 - exp(-d * 6))


func _play(l: Dictionary, anim: String) -> void:
	l.anim = anim
	l.t = 0.0


func _pop(u: Dictionary, text: String, color: Color, size_ := 23, up := 0.0) -> void:
	pops.append({"p": pos(u) + Vector2(randf_range(-16, 16), -106 * u.scale - up), "text": text, "c": color, "t": 0.0, "life": 0.95, "size": size_, "x": randf_range(-22, 22)})


func _spray(at: Vector2, dir: float, c: Color, n: int, v := 220.0, g := 520.0, life := 0.45) -> void:
	for i in n:
		bits.append({"p": at, "v": Vector2(dir * randf_range(0.2, 1.0) * v + randf_range(-60, 60), randf_range(-1.0, 0.2) * v), "g": g, "c": c, "t": 0.0, "life": life * randf_range(0.6, 1.2), "s": randf_range(1.5, 3.6)})


func _chest(u: Dictionary) -> Vector2:
	return pos(u) + Vector2(0, -44 * u.scale)


func _event(e: Array) -> void:
	var u: Dictionary = b.units[e[1]] if e[0] != "end" and e[0] != "blast" else {}
	match e[0]:
		"attack":
			_play(_look(u), "attack")
		"hit":
			var t: Dictionary = b.units[e[2]]
			var l := _look(t)
			var at := _chest(t)
			l.flash = 0.11
			l.kick += Vector2((13.0 if e[4] else 5.0) * u.face / t.scale, 0)
			if e[4] and l.anim in ["idle", "run"]:
				_play(l, "hurt")
			_pop(t, UI.num(e[3]), Color("ffd27a") if e[4] else (Color("f0ece2") if t.side == 1 else Color("ff9a84")), 38 if e[4] else 22)
			if u.range <= 100:
				cuts.append({"p": at, "f": u.face, "a": randf_range(-0.7, 0.5), "c": Color("ffe9b8") if e[4] else Color("e8e4da"), "r": (64.0 if e[4] else 42.0) * maxf(1, u.scale * 0.85), "t": 0.0, "life": 0.17})
			_spray(at, u.face, Color("ffb45a") if t.shield <= 0 else Color("9fc4e8"), 9 if e[4] else 4)
			if e[4]:
				freeze = maxf(freeze, 0.055 / speed)
				_shake(5)
				cue.emit("crit")
			else:
				cue.emit("clang" if t.shield > 0 or t.role == "tank" else "hit")
			if t.side == 0 and not l.low and not t.summoned and t.alive and t.hp * 100 < t.max_hp * 28:
				l.low = true
				say.emit("%s 위태롭습니다" % DB.j(t.name, "이/가"), UI.TORCH)
		"miss", "dodge":
			var t: Dictionary = b.units[e[2]]
			_pop(t, "빗나감" if e[0] == "miss" else "회피", UI.DIM, 20)
			if e[0] == "dodge":
				_look(t).kick += Vector2(-16 * t.face, -5)
		"heal":
			var t: Dictionary = b.units[e[2]]
			_pop(t, "+%d" % e[3], UI.GOOD, 22)
			for i in 7:
				bits.append({"p": pos(t) + Vector2(randf_range(-22, 22), randf_range(-20, 0)), "v": Vector2(0, randf_range(-90, -40)), "g": 0.0, "c": Color("a8d878"), "t": 0.0, "life": randf_range(0.5, 0.9), "s": 2.6})
			cue.emit("heal")
		"shot":
			var t: Dictionary = b.units[e[2]]
			var kind := "arrow" if u.res == "stamina" and u.role != "magic" else ("holy" if u.role in HOLY else "bolt")
			var c: Color = {"arrow": Color("e8d8b8"), "holy": Color("ffe08a"), "bolt": Color("8ec8ff") if u.side == 0 else Color("c88aff")}[kind]
			shots.append({"a": _chest(u) + Vector2(26 * u.face, -6), "b": _chest(t), "c": c, "k": kind, "t": 0.0, "life": 0.15})
			cue.emit("shot" if kind == "arrow" else "cast")
		"skill":
			_play(_look(u), "skill")
			rings.append({"p": pos(u), "r": 70.0, "c": UI.TORCH, "t": 0.0, "life": 0.4})
			if (u.side == 0 and not u.summoned) or u.boss:
				_plate(u, e[2])
				if speed <= 2:
					slow = maxf(slow, 0.3)
			else:
				_pop(u, e[2], UI.TORCH, 21, 30)
			say.emit("%s의 %s!" % [u.name, e[2]], UI.GOLD if u.side == 0 else UI.BAD)
			cue.emit("skill")
		"blast":
			var at := Vector2(OX + e[1], OY + e[2])
			rings.append({"p": at, "r": 140.0, "c": Color("ff9a5a"), "t": 0.0, "life": 0.5})
			for i in 20:
				var v := Vector2.from_angle(randf() * TAU) * randf_range(80, 300)
				bits.append({"p": at + Vector2(0, -20), "v": Vector2(v.x, v.y * 0.5 - 120), "g": 380.0, "c": Color("ff9a4a"), "t": 0.0, "life": randf_range(0.4, 0.8), "s": randf_range(2, 5)})
			_shake(7)
		"shield":
			rings.append({"p": pos(u), "r": 48.0, "c": UI.BLUE, "t": 0.0, "life": 0.5})
			cue.emit("shield")
		"buff":
			rings.append({"p": pos(u), "r": 48.0, "c": Color("ffe27a"), "t": 0.0, "life": 0.5})
		"die":
			_play(_look(u), "death")
			_spray(_chest(u), -u.face, Color("7a5a50"), 12, 180)
			cue.emit("die")
			if u.summoned:
				return
			if u.boss:
				slow = 1.3
				_shake(14)
				cue.emit("boss")
				say.emit("%s 쓰러집니다!" % DB.j(u.name, "이/가"), UI.GOLD)
			elif u.side == 0:
				slow = maxf(slow, 0.5)
				_shake(8)
				say.emit("%s 쓰러졌습니다" % DB.j(u.name, "이/가"), UI.BAD)
			elif u.key >= 0:
				say.emit("%s 쓰러뜨렸습니다" % DB.j(u.name, "을/를"), UI.GOOD)


func _shake(n: float) -> void:
	get_parent().main.shake(n)


## 기술 이름판: 우리 편은 왼쪽, 우두머리는 오른쪽에서 미끄러져 들어온다.
func _plate(u: Dictionary, name_: String) -> void:
	var left: bool = u.side == 0
	if is_instance_valid(plates.get(left)):
		plates[left].queue_free()
	var c := Control.new()
	c.size = Vector2(420, 92)
	c.position = Vector2(0 if left else 860, 128)
	c.mouse_filter = MOUSE_FILTER_IGNORE
	c.offset_transform_enabled = true
	c.draw.connect(func():
		var d := 34.0
		var p := PackedVector2Array([Vector2(0, 0), Vector2(420, 0), Vector2(420 - d, 92), Vector2(0, 92)] if left else [Vector2(0, 0), Vector2(420, 0), Vector2(420, 92), Vector2(d, 92)])
		var a := Color("1c1512f2") if left else Color("2a1010f2")
		var z := Color(a, 0.15)
		c.draw_polygon(p, PackedColorArray([a, z, z, a] if left else [z, a, a, z]))
		var g := UI.GOLD if left else UI.BAD
		c.draw_polyline(PackedVector2Array([p[0], p[1]]), g, 1.6, true)
		c.draw_polyline(PackedVector2Array([p[3], p[2]]), g, 1.6, true))
	var f := UI.face(u.art, 84, UI.GOLD if left else UI.BAD)
	f.position = Vector2(26 if left else 310, 4)
	f.size = Vector2(84, 84)
	c.add_child(f)
	var t := UI.col([UI.label(u.name, UI.DIM, 18), UI.head(name_, 32, Color("ffe6b8") if left else Color("ffb8a0"))], -4)
	t.position = Vector2(124 if left else 70, 12)
	t.size = Vector2(230, 70)
	if not left:
		for q in t.get_children():
			q.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	c.add_child(t)
	add_child(c)
	plates[left] = c
	var off := Vector2(-440 if left else 440, 0)
	var tw := c.create_tween()
	tw.tween_property(c, "offset_transform_position", Vector2.ZERO, 0.17).from(off).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.85 / speed)
	tw.tween_property(c, "offset_transform_position", off, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_callback(c.queue_free)


# ---------- 그리기 ----------

func _draw() -> void:
	if b == null:
		return
	for r in rings:
		var k: float = r.t / r.life
		draw_set_transform(r.p, 0, Vector2(1, 0.36))
		draw_arc(Vector2.ZERO, r.r * (0.35 + 0.65 * sqrt(k)), 0, TAU, 40, Color(r.c, (1 - k) * 0.8), 6 * (1 - k) + 1.5, true)
	draw_set_transform(Vector2.ZERO)
	var list := b.units.filter(func(u): return u.alive or _look(u).t < 8)
	list.sort_custom(func(a, c): return a.y < c.y if a.alive == c.alive else not a.alive)
	for u in list:
		_unit(u)


func _scale(u: Dictionary) -> float:
	var k: float = roundf(Art.sheet(u.art).scale * u.scale * 2) / 2
	return maxf(1, k - 0.5) if u.summoned else k


func _unit(u: Dictionary) -> void:
	var l := _look(u)
	var s := Art.sheet(u.art)
	var k := _scale(u)
	var at := pos(u).round()
	var fade := 1.0 if u.alive else clampf(8 - l.t, 0, 1)
	draw_set_transform(at, 0, Vector2(1, 0.3))
	draw_circle(Vector2.ZERO, 14 * k, Color(0, 0, 0, 0.45 * fade))
	if u.alive:
		draw_arc(Vector2.ZERO, 14 * k, 0, TAU, 32, Color(UI.BLUE if u.side == 0 else Color("b8483a"), 0.5), 2.5, true)
	var a: Dictionary = s.anims[l.anim]
	var i := int(l.t * a.fps)
	if l.anim in ["idle", "run"]:
		i = (i + u.id) % int(a.n)
	draw_set_transform(at, 0, Vector2(u.face, 1))
	var tint := Color(1, 1, 1, fade)
	if l.flash > 0:
		tint = Color(2.6, 2.0, 1.7)
	elif u.stun > 0 and u.alive:
		tint = Color(0.55, 0.72, 1.15)
	elif not u.alive:
		tint = Color(0.62, 0.58, 0.6, fade)
	draw_texture_rect_region(s.tex, Rect2(-Vector2(s.foot[0], s.foot[1]) * k, Vector2(s.w, s.h) * k), Art.frame_rect(s, l.anim, i), tint)
	draw_set_transform(Vector2.ZERO)


func _draw_air() -> void:
	if b == null:
		return
	var f := get_theme_default_font()
	for u in b.units:
		if not u.alive or u.boss:
			continue
		var l := _look(u)
		var w := 62.0 if not u.summoned else 40.0
		var top := (pos(u) + Vector2(-w / 2, -Art.sheet(u.art).head * _scale(u) - 14)).round()
		air.draw_rect(Rect2(top - Vector2(1.5, 1.5), Vector2(w + 3, 11)), Color("0b090c"))
		air.draw_rect(Rect2(top, Vector2(w * l.trail / u.max_hp, 5)), Color("f2dcc0"))
		air.draw_rect(Rect2(top, Vector2(w * u.hp / u.max_hp, 5)), (UI.GOOD if u.hp * 100 >= u.max_hp * 28 else UI.TORCH) if u.side == 0 else Color("c4503e"))
		if u.shield > 0:
			air.draw_rect(Rect2(top, Vector2(minf(w, w * u.shield / u.max_hp), 2)), Color("cfe4ff"))
		air.draw_rect(Rect2(top + Vector2(0, 6), Vector2(w * u.energy / 1000.0, 2)), UI.GOLD if u.energy < 1000 else Color("fff0c8"))
		if u.key >= 0:
			var c := Color("e8dcc4") if u.side == 0 else Color("e8a898")
			var at := pos(u) + Vector2(-50, 19)
			air.draw_string_outline(f, at, u.name, HORIZONTAL_ALIGNMENT_CENTER, 100, 16, 5, Color(0.03, 0.02, 0.03, 0.85))
			air.draw_string(f, at, u.name, HORIZONTAL_ALIGNMENT_CENTER, 100, 16, c)
		if u.side == 1 and b.mark >= 0 and u.key == b.mark:
			var q := top + Vector2(w / 2, -12 + sin(time * 5) * 3)
			air.draw_colored_polygon(PackedVector2Array([q + Vector2(-9, -9), q + Vector2(9, -9), q + Vector2(0, 3)]), UI.TORCH)
	for p in pops:
		var k: float = p.t / p.life
		# 튀어나왔다가 자리를 잡고 떠오른다
		var z := 1.0 + 0.55 * maxf(0, 1 - k * 7)
		var at: Vector2 = p.p + Vector2(p.x * k, -46 * sqrt(k))
		var w := UI.title.get_string_size(p.text, HORIZONTAL_ALIGNMENT_LEFT, -1, p.size).x
		var a := 1.0 if k < 0.6 else 1.0 - (k - 0.6) / 0.4
		at.x = clampf(at.x, w / 2 + 4, size.x - w / 2 - 4)
		air.draw_set_transform(at, 0, Vector2(z, z))
		air.draw_string_outline(UI.title, Vector2(-w / 2, 0), p.text, HORIZONTAL_ALIGNMENT_LEFT, -1, p.size, 8, Color(0.05, 0.03, 0.05, a))
		air.draw_string(UI.title, Vector2(-w / 2, 0), p.text, HORIZONTAL_ALIGNMENT_LEFT, -1, p.size, Color(p.c, a))
	air.draw_set_transform(Vector2.ZERO)


func _draw_glow() -> void:
	if b == null:
		return
	var g := Art.icon("glow")
	for c in cuts:
		var k: float = c.t / c.life
		glow.draw_set_transform(c.p, c.a, Vector2(c.f, 0.62))
		var pts := PackedVector2Array()
		var cols := PackedColorArray()
		for i in 13:
			var t := -1.15 + 2.3 * minf(1, k * 1.7) * i / 12.0
			pts.append(Vector2.from_angle(t) * c.r)
			cols.append(Color(c.c, (1 - k) * i / 12.0))
		for i in range(12, -1, -1):
			var t := -1.15 + 2.3 * minf(1, k * 1.7) * i / 12.0
			pts.append(Vector2.from_angle(t) * c.r * (1.0 - 0.34 * sin(PI * i / 12.0)))
			cols.append(Color(c.c, 0))
		glow.draw_polygon(pts, cols)
	glow.draw_set_transform(Vector2.ZERO)
	for s in shots:
		var k: float = s.t / s.life
		var p: Vector2 = s.a.lerp(s.b, k)
		var dir: Vector2 = (s.b - s.a).normalized()
		if s.k == "arrow":
			p.y -= sin(k * PI) * 16
			glow.draw_line(p - dir * 34, p, Color(s.c, 0.95), 2.4, true)
			glow.draw_line(p - dir * 80, p - dir * 34, Color(s.c, 0.25), 1.4, true)
		else:
			for i in 5:
				var q := p - dir * i * 17
				var r := 21.0 - i * 3.4
				glow.draw_texture_rect(g, Rect2(q - Vector2(r, r), Vector2(r, r) * 2), false, Color(s.c, 0.95 - i * 0.18))
			glow.draw_circle(p, 5, Color.WHITE, true, -1, true)
	for x in bits:
		var k: float = x.t / x.life
		glow.draw_line(x.p, x.p - x.v * 0.028, Color(x.c, 1 - k), x.s * (1 - k * 0.6), true)
	for u in b.units:
		if not u.alive:
			continue
		var l := _look(u)
		if u.energy >= 1000 or l.anim == "skill":
			var r: float = 62.0 * u.scale
			glow.draw_texture_rect(g, Rect2(_chest(u) - Vector2(r, r * 1.2), Vector2(r, r * 1.2) * 2), false, Color(UI.TORCH if u.side == 0 else Color("d84a3a"), 0.16 + 0.08 * sin(time * 9)))
		if u.shield > 0:
			glow.draw_set_transform(_chest(u), 0, Vector2(1, 1.25))
			glow.draw_arc(Vector2.ZERO, 38 * u.scale, 0, TAU, 40, Color(0.6, 0.8, 1, 0.3), 2, true)
			glow.draw_set_transform(Vector2.ZERO)
		if u.rally > 0:
			glow.draw_texture_rect(g, Rect2(pos(u) - Vector2(34, 16), Vector2(68, 30)), false, Color(1, 0.7, 0.2, 0.4))
