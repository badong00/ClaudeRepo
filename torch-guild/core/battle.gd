class_name Battle
extends RefCounted
## 전투 계산. 화면을 모르고, 정수만 쓴다. 같은 시드와 같은 편성이면 결과가 같다.
## 화면은 step()을 부를 때마다 units와 events를 읽어 그린다.

const TICK_RATE := 20
const MAX_TICKS := TICK_RATE * 75
const ARENA_W := 1100
const ARENA_H := 260
const S := 100  # 1px = 100

var rng := RandomNumberGenerator.new()
var units: Array = []
var events: Array = []  # 이번 틱에 생긴 일
var tick := 0
var over := false
var winner := -1  # 0 우리, 1 상대
var cond := "none"
var plan := ["steady", "steady"]
var mark := -1              # 집중해서 노릴 상대의 key
var flow: Array = []        # 0.5초마다 [우리 체력 ‰, 상대 체력 ‰]
var lead := 10              # 우리 대장의 통솔. 호령의 힘이 된다
var shout_at := 0           # 다음 호령을 할 수 있는 틱
var _next_id := 0

const SHOUT_GAP := TICK_RATE * 14


func _init(p_seed: int, side0: Array, side1: Array, p_cond := "none", plan0 := "steady", plan1 := "steady") -> void:
	rng.seed = p_seed
	cond = p_cond
	plan = [plan0, plan1]
	_place(side0, 0)
	_place(side1, 1)


func _place(specs: Array, side: int) -> void:
	var rows := {"front": [], "back": []}
	for sp in specs:
		rows["back" if sp.range > 100 else "front"].append(sp)
	for row in rows:
		var n: int = rows[row].size()
		for i in n:
			var x := 330 if row == "front" else 150
			var y := ARENA_H * (i + 1) / (n + 1)
			x += (i % 2) * -26
			_add(rows[row][i], side, x if side == 0 else ARENA_W - x, y)


func _add(sp: Dictionary, side: int, x: int, y: int) -> Dictionary:
	var u := {
		"id": _next_id, "side": side, "key": sp.get("key", -1), "name": sp.name, "art": sp.art, "role": sp.role,
		"hp": sp.hp, "max_hp": sp.max_hp, "atk": sp.atk, "def": sp.def, "cd": sp.cd, "range": sp.range,
		"move": sp.move, "res": sp.res, "skill": sp.skill, "skill_name": sp.skill_name, "pick": sp.pick,
		"summon": sp.get("summon", ""), "boss": sp.get("boss", false), "scale": sp.get("scale", 1.0),
		"traits": sp.get("traits", []), "x": x * S, "y": y * S, "face": 1 if side == 0 else -1,
		"wait": rng.randi_range(2, 14), "swing": 0, "swing_target": -1, "energy": 250, "shield": 0,
		"stun": 0, "slow": 0, "rally": 0, "taunt": 0, "alive": true, "summoned": sp.get("summoned", false),
		"life": sp.get("life", 0), "moving": false, "kills": 0, "dealt": 0, "healed": 0, "taken": 0, "crits": 0, "casts": 0, "fell": 0,
		"crit": sp.get("crit", 10), "evade": sp.get("evade", 0), "cmp": sp.get("cmp", 0), "dec": sp.get("dec", 0), "pos": sp.get("pos", 0), "mind": 0, "owner": -1,
	}
	_next_id += 1
	units.append(u)
	return u


## 전투 중의 호령. 대장의 통솔이 높을수록 세다.
func shout(kind: String) -> bool:
	if over or tick < shout_at:
		return false
	shout_at = tick + SHOUT_GAP
	for u in units:
		if not u.alive or u.side != 0:
			continue
		match kind:
			"push":
				u.rally = maxi(u.rally, 40 + lead * 5)
			"hold":
				u.shield = maxi(u.shield, u.max_hp * (5 + lead / 2) / 100)
			"focus":
				u.stun = 0
				u.energy = mini(1000, u.energy + 150 + lead * 18)
	return true


func run() -> int:
	while not over:
		step()
	return winner


func step() -> void:
	if over:
		return
	tick += 1
	events.clear()
	for u in units.duplicate():
		if u.alive:
			_think(u)
	var left := [0, 0]
	for u in units:
		if u.alive and not u.summoned:
			left[u.side] += 1
	if tick % 10 == 1:
		flow.append([_ratio(0), _ratio(1)])
	if left[1] == 0:
		_finish(0)
	elif left[0] == 0:
		_finish(1)
	elif tick >= MAX_TICKS:
		_finish(0 if _ratio(0) > _ratio(1) else 1)


func _finish(w: int) -> void:
	over = true
	winner = w
	events.append(["end", w])


func _ratio(side: int) -> int:
	var hp := 0
	var mx := 0
	for u in units:
		if u.side == side and not u.summoned:
			hp += maxi(0, u.hp)
			mx += u.max_hp
	return hp * 1000 / maxi(1, mx)


func _think(u: Dictionary) -> void:
	u.moving = false
	if u.summoned:
		u.life -= 1
		if u.life <= 0:
			_die(u, null)
			return
	for k in ["slow", "rally", "taunt"]:
		if u[k] > 0:
			u[k] -= 1
	if u.stun > 0:
		u.stun -= 1
		return
	var regen := 5
	if cond == "curse" and u.res == "mana" and not u.traits.has("ironwill"):
		regen = 3
	u.mind += u.dec
	regen += u.mind / 10
	u.mind = u.mind % 10
	u.energy = mini(1000, u.energy + regen)
	if u.wait > 0:
		u.wait -= 1
	if u.swing > 0:
		u.swing -= 1
		if u.swing == 0:
			_strike(u)
		return
	if u.energy >= 1000 and u.skill != "" and _use_skill(u):
		u.energy = 0
		u.wait = u.cd
		return
	var healing: bool = u.role == "healer"
	var t: Variant = _hurt_ally(u) if healing else null
	if t == null:
		t = _pick_enemy(u)
	if t == null:
		return
	u.face = 1 if t.x >= u.x else -1
	var gap := _dist(u, t)
	if gap <= u.range * S:
		if u.wait == 0:
			u.swing = 8
			u.swing_target = t.id
			u.wait = _cooldown(u)
			events.append(["attack", u.id, t.id])
	elif u.move > 0:
		_walk(u, t, gap)


func _cooldown(u: Dictionary) -> int:
	return u.cd * 125 / 100 if _bogged(u) else int(u.cd)


## 침수: 근접만 느려진다.
func _bogged(u: Dictionary) -> bool:
	return cond == "flood" and u.side == 0 and u.range <= 100 and not u.traits.has("waterfoot")


func _walk(u: Dictionary, t: Dictionary, gap: int) -> void:
	var sp: int = u.move * S / TICK_RATE
	if _bogged(u):
		sp = sp * 75 / 100
	if u.slow > 0:
		sp = sp / 2
	var dx: int = t.x - u.x
	var dy: int = t.y - u.y
	u.x += dx * sp / maxi(1, gap)
	u.y += dy * sp / maxi(1, gap)
	# 겹치지 않게 살짝 민다
	for o in units:
		if o.alive and o.id != u.id and absi(o.x - u.x) < 26 * S and absi(o.y - u.y) < 20 * S:
			u.y += 60 if u.y > o.y or (u.y == o.y and u.id > o.id) else -60
	u.x = clampi(u.x, 20 * S, (ARENA_W - 20) * S)
	u.y = clampi(u.y, 0, ARENA_H * S)
	u.moving = true


func _dist(a: Dictionary, b: Dictionary) -> int:
	var dx: int = absi(a.x - b.x)
	var dy: int = absi(a.y - b.y)
	return maxi(dx, dy) + mini(dx, dy) * 2 / 5  # 정수 근사


func _by_id(id: int) -> Dictionary:
	return units[id]


func _pick_enemy(u: Dictionary) -> Variant:
	var best: Variant = null
	var score := 1 << 60
	for t in units:
		if not t.alive or t.side == u.side:
			continue
		var s := _dist(u, t)
		if u.pick == "weak":
			s = t.hp * 60 + s / 4
		elif u.pick == "back":
			s = s / 4 + (0 if t.range > 100 else 60000)
		elif u.pick == "strong":
			s = s / 4 - t.atk * 400
		elif t.role == "tank":
			s -= 9000
		if u.side == 0 and mark >= 0 and t.key == mark:
			s -= 90000
		if t.taunt > 0:
			s -= 200000
		if s < score:
			score = s
			best = t
	return best


func _hurt_ally(u: Dictionary) -> Variant:
	var best: Variant = null
	var low := 82
	for t in units:
		if t.alive and t.side == u.side and not t.summoned:
			var r: int = t.hp * 100 / t.max_hp
			if r < low:
				low = r
				best = t
	return best


func _strike(u: Dictionary) -> void:
	var t := _by_id(u.swing_target)
	if not t.alive:
		return
	u.energy = mini(1000, u.energy + 45)
	if t.side == u.side:
		_heal(u, t, u.atk * 150 / 100)
		return
	if u.range > 100:
		events.append(["shot", u.id, t.id])
	if cond == "dark" and u.side == 0 and u.range > 100 and not u.traits.has("nighteye") and rng.randi_range(1, 100) <= 30:
		events.append(["miss", u.id, t.id])
		return
	if t.evade > 0 and rng.randi_range(1, 100) <= t.evade:
		events.append(["dodge", u.id, t.id])
		return
	_hit(u, t, 100)


func _hit(u: Dictionary, t: Dictionary, pct: int) -> int:
	if not t.alive:
		return 0
	var plan_u: Dictionary = DB.world.plans[plan[u.side]]
	var plan_t: Dictionary = DB.world.plans[plan[t.side]]
	var d: int = u.atk * pct / 100
	d = d * (100 + plan_u.atk) / 100 * (100 + plan_t.taken) / 100
	if u.rally > 0:
		d = d * 125 / 100
	if u.hp * 2 < u.max_hp:
		d = d * (100 + u.cmp * 2 + (15 if u.traits.has("brave") else 0)) / 100
	d = d * 100 / (100 + t.def)
	d = d * rng.randi_range(90, 110) / 100
	var crit: bool = rng.randi_range(1, 100) <= u.crit
	if crit:
		d = d * 3 / 2
	d = maxi(1, d)
	var by: Dictionary = units[u.owner] if u.owner >= 0 else u
	by.dealt += d
	by.crits += int(crit)
	t.taken += d
	t.energy = mini(1000, t.energy + 18)
	var absorbed := mini(d, t.shield)
	t.shield -= absorbed
	t.hp -= d - absorbed
	events.append(["hit", u.id, t.id, d, crit])
	if t.hp <= 0:
		by.kills += 1
		_die(t, u)
	return d


func _heal(u: Dictionary, t: Dictionary, amount: int) -> void:
	var a := mini(amount, t.max_hp - t.hp)
	if a <= 0 or not t.alive:
		return
	t.hp += a
	u.healed += a
	events.append(["heal", u.id, t.id, a])


func _die(t: Dictionary, by: Variant) -> void:
	t.alive = false
	t.hp = 0
	t.moving = false
	t.fell = tick
	events.append(["die", t.id, by.id if by != null else -1])


func _enemies(u: Dictionary) -> Array:
	return units.filter(func(t): return t.alive and t.side != u.side)


func _allies(u: Dictionary) -> Array:
	return units.filter(func(t): return t.alive and t.side == u.side)


func _use_skill(u: Dictionary) -> bool:
	var t: Variant = _pick_enemy(u)
	if t == null:
		return false
	var near: bool = _dist(u, t) <= (u.range + 20) * S
	match u.skill:
		"cleave":
			var hits := _enemies(u).filter(func(e): return _dist(u, e) <= 110 * S)
			if hits.is_empty():
				return false
			_say(u)
			for e in hits:
				_hit(u, e, 150)
		"nova":
			if not near:
				return false
			_say(u)
			events.append(["blast", t.x / S, t.y / S])
			for e in _enemies(u):
				if _dist(t, e) <= 130 * S:
					_hit(u, e, 130 - e.pos * 2)
		"burst":
			if not near:
				return false
			_say(u)
			_hit(u, t, 320)
		"stun":
			if not near:
				return false
			_say(u)
			_hit(u, t, 200)
			t.stun = 10 if t.boss else 30
		"stun_area":
			if not near:
				return false
			_say(u)
			events.append(["blast", t.x / S, t.y / S])
			for e in _enemies(u):
				if _dist(t, e) <= 120 * S:
					_hit(u, e, 80 - e.pos)
					e.stun = 8 if e.boss else 26
					e.slow = 60
		"drain":
			if not near:
				return false
			_say(u)
			_heal(u, u, _hit(u, t, 220) * 70 / 100)
		"guard":
			_say(u)
			for a in _allies(u):
				a.shield = maxi(a.shield, u.max_hp * 14 / 100)
				events.append(["shield", a.id])
		"taunt":
			_say(u)
			u.taunt = 80
			u.shield = maxi(u.shield, u.max_hp * 25 / 100)
			events.append(["shield", u.id])
		"mass_heal":
			var low := _allies(u).filter(func(a): return a.hp * 100 / a.max_hp < 80)
			if low.is_empty():
				return false
			_say(u)
			for a in _allies(u):
				_heal(u, a, u.atk * 260 / 100)
		"rally":
			_say(u)
			for a in _allies(u):
				a.rally = 120
				events.append(["buff", a.id])
		"summon":
			_say(u)
			_summon(u)
		_:
			return false
	return true


func _say(u: Dictionary) -> void:
	u.casts += 1
	events.append(["skill", u.id, u.skill_name])


func _summon(u: Dictionary) -> void:
	var m: Dictionary = DB.monsters[u.summon]
	var sp := {"name": m.name, "art": m.art, "role": "ranged", "hp": u.max_hp * 45 / 100, "max_hp": u.max_hp * 45 / 100,
		"atk": u.atk * 80 / 100, "def": m.def, "cd": m.cd, "range": m.range, "move": m.move, "res": "stamina",
		"skill": "", "skill_name": "", "pick": "near", "summoned": true, "life": TICK_RATE * 14}
	var s := _add(sp, u.side, clampi(u.x / S + 60 * u.face, 40, ARENA_W - 40), clampi(u.y / S + 24, 0, ARENA_H))
	s.owner = u.id
	events.append(["summon", s.id])


## 결과가 같은지 비교하기 위한 지문
func fingerprint() -> String:
	var parts := [tick, winner]
	for u in units:
		parts.append_array([u.id, u.hp, u.x, u.y, u.dealt])
	return str(parts).md5_text()
