class_name BattleView
extends Control
## 전투 계산(Battle)을 따라 그리기만 한다. 결과에는 손대지 않는다.

signal finished
signal cue(id: String)

const OX := 90
const OY := 322
const TICK := 1.0 / Battle.TICK_RATE

var b: Battle
var speed := 1.0
var acc := 0.0
var time := 0.0
var look := {}      # 유닛 id → 화면용 상태
var pops: Array = []  # 숫자와 글자
var shots: Array = []
var rings: Array = []
var done := false
var shake := 0.0


func start(battle: Battle) -> void:
	b = battle
	look = {}
	pops = []
	shots = []
	rings = []
	done = false
	acc = 0
	for u in b.units:
		_look(u)
	queue_redraw()


func _look(u: Dictionary) -> Dictionary:
	if not look.has(u.id):
		look[u.id] = {"anim": "idle", "t": 0.0, "flash": 0.0, "px": u.x, "py": u.y, "x": u.x, "y": u.y, "ghost": 0.0}
	return look[u.id]


func pos(u: Dictionary) -> Vector2:
	var l := _look(u)
	var k := clampf(acc / TICK, 0, 1)
	return Vector2(OX + lerpf(l.px, l.x, k) / Battle.S, OY + lerpf(l.py, l.y, k) / Battle.S)


func skip() -> void:
	b.run()
	for u in b.units:
		var l := _look(u)
		l.px = u.x
		l.py = u.y
		l.x = u.x
		l.y = u.y
		l.anim = "idle" if u.alive else "death"
		l.t = 9.0
	_finish()


func _finish() -> void:
	if not done:
		done = true
		finished.emit()


func _process(dt: float) -> void:
	if b == null:
		return
	var d := dt * speed
	time += d
	if not b.over:
		acc += d
		while acc >= TICK and not b.over:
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
	elif not done:
		acc = TICK
		_finish()
	for u in b.units:
		var l := _look(u)
		l.t += d
		l.flash = maxf(0, l.flash - d)
		if u.alive and l.anim == "attack" and l.t > 0.72:
			_play(l, "idle")
		if u.alive and l.anim != "attack":
			var want := "run" if u.moving and not b.over else "idle"
			if l.anim != want:
				_play(l, want)
	for list in [pops, shots, rings]:
		for x in list:
			x.t += d
	pops = pops.filter(func(x): return x.t < x.life)
	shots = shots.filter(func(x): return x.t < x.life)
	rings = rings.filter(func(x): return x.t < x.life)
	shake = maxf(0, shake - dt * 30)
	queue_redraw()


func _play(l: Dictionary, anim: String) -> void:
	l.anim = anim
	l.t = 0.0


func _pop(u: Dictionary, text: String, color: Color, size := 24, up := 0.0) -> void:
	pops.append({"p": pos(u) + Vector2(randf_range(-14, 14), -110 - up), "text": text, "c": color, "t": 0.0, "life": 0.9, "size": size})


func _event(e: Array) -> void:
	var u: Dictionary = b.units[e[1]] if e[0] != "end" and e[0] != "blast" else {}
	match e[0]:
		"attack":
			_play(_look(u), "attack")
		"hit":
			var t: Dictionary = b.units[e[2]]
			_look(t).flash = 0.1
			_pop(t, str(e[3]) + ("!" if e[4] else ""), Color("ffe27a") if e[4] else (TextColor.foe if t.side == 1 else TextColor.ally), 36 if e[4] else 24)
			if e[4]:
				shake = 5
			cue.emit("hit")
		"miss":
			_pop(b.units[e[2]], "빗나감", UI.DIM)
		"heal":
			_pop(b.units[e[2]], "+%d" % e[3], UI.GOOD)
			cue.emit("heal")
		"shot":
			var c := Color("ffd9a0") if u.res == "stamina" else Color("9fdcff")
			if u.role == "healer" or u.role == "support":
				c = Color("ffe27a")
			shots.append({"a": pos(u) + Vector2(24 * u.face, -56), "b": pos(b.units[e[2]]) + Vector2(0, -50), "c": c, "t": 0.0, "life": 0.13})
			cue.emit("shot")
		"skill":
			_play(_look(u), "attack")
			_pop(u, e[2], UI.TORCH, 24, 34)
			rings.append({"p": pos(u), "r": 60.0, "c": UI.TORCH, "t": 0.0, "life": 0.35})
			cue.emit("skill")
		"blast":
			rings.append({"p": Vector2(OX + e[1], OY + e[2]), "r": 130.0, "c": Color("ff9a5a"), "t": 0.0, "life": 0.45})
			shake = 6
		"shield":
			rings.append({"p": pos(u), "r": 46.0, "c": UI.BLUE, "t": 0.0, "life": 0.5})
		"buff":
			rings.append({"p": pos(u), "r": 46.0, "c": Color("ffe27a"), "t": 0.0, "life": 0.5})
		"die":
			_play(_look(u), "death")
			cue.emit("die")


class TextColor:
	const foe := Color("ffffff")
	const ally := Color("ff9a8a")


func _draw() -> void:
	if b == null:
		return
	var jolt := Vector2(randf_range(-shake, shake), randf_range(-shake, shake)).round()
	draw_set_transform(jolt)
	for r in rings:
		var k: float = r.t / r.life
		draw_set_transform(r.p + jolt, 0, Vector2(1, 0.4))
		draw_arc(Vector2.ZERO, r.r * (0.4 + 0.6 * k), 0, TAU, 28, Color(r.c, 1 - k), 8)
	draw_set_transform(jolt)
	var list := b.units.filter(func(u): return u.alive or _look(u).t < 6)
	list.sort_custom(func(a, c): return a.y < c.y if a.alive == c.alive else not a.alive)
	for u in list:
		_unit(u, jolt)
	for s in shots:
		var k: float = s.t / s.life
		var p: Vector2 = s.a.lerp(s.b, k)
		draw_line(p - (s.b - s.a).normalized() * 26, p, Color(s.c, 0.6), 4)
		draw_circle(p, 6, s.c)
	var f := get_theme_default_font()
	for p in pops:
		var k: float = p.t / p.life
		var at: Vector2 = p.p + Vector2(0, -34 * k)
		var w := f.get_string_size(p.text, HORIZONTAL_ALIGNMENT_LEFT, -1, p.size).x
		at.x = clampf(at.x - w / 2, 4, size.x - w - 4)
		var a := 1.0 if k < 0.6 else 1.0 - (k - 0.6) / 0.4
		draw_string_outline(f, at.round(), p.text, HORIZONTAL_ALIGNMENT_LEFT, -1, p.size, 8, Color(0.08, 0.06, 0.1, a))
		draw_string(f, at.round(), p.text, HORIZONTAL_ALIGNMENT_LEFT, -1, p.size, Color(p.c, a))


func _unit(u: Dictionary, jolt: Vector2) -> void:
	var l := _look(u)
	var s := Art.sheet(u.art)
	var k: float = roundf(s.scale * u.scale * 2) / 2
	if u.summoned:
		k = maxf(1, k - 1)
	var at := pos(u).round()
	var fade := 1.0 if u.alive else clampf(6 - l.t, 0, 1)
	draw_set_transform(at + jolt, 0, Vector2(1, 0.3))
	draw_circle(Vector2.ZERO, 13 * k, Color(0, 0, 0, 0.35 * fade))
	if u.alive:
		draw_arc(Vector2.ZERO, 14 * k, 0, TAU, 24, Color(UI.BLUE if u.side == 0 else UI.BAD, 0.55), 5)
	var a: Dictionary = s.anims[l.anim]
	var i := int(l.t * a.fps)
	if l.anim == "attack":
		i = int(l.t / 0.72 * a.n)
	elif l.anim != "death":
		i = (i + u.id) % int(a.n)
	draw_set_transform(at + jolt, 0, Vector2(u.face, 1))
	var tint := Color(1, 1, 1, fade)
	if l.flash > 0:
		tint = Color(2.4, 1.5, 1.4)
	elif u.stun > 0:
		tint = Color(0.6, 0.75, 1.15)
	draw_texture_rect_region(s.tex, Rect2(-Vector2(s.foot[0], s.foot[1]) * k, Vector2(s.w, s.h) * k), Art.frame_rect(s, l.anim, i), tint)
	draw_set_transform(jolt)
	if not u.alive:
		return
	var w := 120.0 if u.boss else 64.0
	var top := at + Vector2(-w / 2, -s.head * k - 16)
	draw_rect(Rect2(top - Vector2(2, 2), Vector2(w + 4, 14)), Color("120f16"))
	draw_rect(Rect2(top, Vector2(w * u.hp / u.max_hp, 6)), UI.GOOD if u.side == 0 else UI.BAD)
	if u.shield > 0:
		draw_rect(Rect2(top, Vector2(minf(w, w * u.shield / u.max_hp), 3)), Color.WHITE)
	draw_rect(Rect2(top + Vector2(0, 7), Vector2(w * u.energy / 1000.0, 3)), UI.TORCH)
