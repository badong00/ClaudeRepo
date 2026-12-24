class_name Delve
extends RefCounted
## 탐험 한 번. 방을 차례로 지나며, 방 사이에서 전진·야영·철수를 고른다.
## 리그 경기도 같은 규칙이고, 마지막 방에서 경쟁 길드와 맞붙는다.

const MOB_HP := 110
const MOB_ATK := 105

var w: World
var party: Array = []       # 영웅 id
var c := {}
var plan := "steady"
var rival := -1
var rooms: Array = []
var idx := 0
var hp := {}                # 영웅 id → 남은 체력
var max_hp := {}
var down: Array = []        # 쓰러진 영웅
var gold := 0
var fame := 0
var items: Array = []
var kills := {}
var camped := false
var power := 0              # 이번 탐험 동안 공격력 보너스 %
var ended := false
var result := ""            # clear / retreat / wipe
var rng := RandomNumberGenerator.new()
var rival_left := {}


func _init(world: World, ids: Array, contract: Dictionary, p_plan: String, p_rival := -1) -> void:
	w = world
	party = ids.duplicate()
	c = contract
	plan = p_plan
	rival = p_rival
	rng.seed = c.seed
	for id in party:
		var sp := w.battle_spec(w.hero(id), _heroes(), rival >= 0)
		hp[id] = sp.max_hp
		max_hp[id] = sp.max_hp
		kills[id] = 0
	_build()


func _heroes() -> Array:
	return party.map(func(id): return w.hero(id))


func _build() -> void:
	if rival >= 0:
		rooms = [_fight(0.55), _fight(0.7), {"type": "duel", "name": "마지막 방: %s" % w.s.guilds[rival].name}]
		_run_rival()
		return
	var n: int = c.rooms
	for i in n:
		if i == n - 1:
			rooms.append(_boss())
		elif i % 2 == 1:
			var ev: Array = DB.world.events
			rooms.append({"type": "event", "name": "갈림길", "event": ev[rng.randi() % ev.size()]})
		else:
			rooms.append(_fight(0.8 + i * 0.1))


func _fight(k: float) -> Dictionary:
	var reg := DB.region(c.region)
	var budget := int(11 * k)
	var mobs := []
	while budget > 0 and mobs.size() < 6:
		var m: Dictionary = DB.monsters[reg.mobs[rng.randi() % reg.mobs.size()]]
		if m.cost > budget + 1:
			budget -= 1
			continue
		budget -= m.cost
		mobs.append(m.id)
	if mobs.is_empty():
		mobs = [reg.mobs[0], reg.mobs[0]]
	return {"type": "fight", "name": "전투", "mobs": mobs}


func _boss() -> Dictionary:
	var reg := DB.region(c.region)
	return {"type": "boss", "name": DB.monsters[reg.boss].name, "mobs": [reg.boss]}


func room() -> Dictionary:
	return rooms[idx]


func alive() -> Array:
	return party.filter(func(id): return not down.has(id))


static func monster_spec(id: String, danger: int) -> Dictionary:
	var m: Dictionary = DB.monsters[id]
	var p := 0.40 + 0.012 * World.suggested(danger)
	var o := m.duplicate()
	o.max_hp = int(m.hp * p * MOB_HP / 100)
	o.hp = o.max_hp
	o.atk = int(m.atk * p * MOB_ATK / 100)
	o.def = int(m.def * p)
	return o


func start_battle() -> Battle:
	var ours := []
	for id in alive():
		var sp := w.battle_spec(w.hero(id), alive().map(func(i): return w.hero(i)), rival >= 0, hp[id])
		sp.atk = sp.atk * (100 + power) / 100
		ours.append(sp)
	var foes := []
	var r := room()
	if r.type == "duel":
		foes = _rival_specs(rival_left)
		return Battle.new(rng.randi(), ours, foes, "none", plan, "steady")
	for m in r.mobs:
		foes.append(monster_spec(m, c.danger))
	return Battle.new(rng.randi(), ours, foes, c.cond, plan, "steady")


## 전투 결과를 탐험에 반영한다.
func finish_battle(b: Battle) -> void:
	for u in b.units:
		if u.side != 0 or u.key < 0:
			continue
		kills[u.key] += u.kills
		hp[u.key] = u.hp
		if not u.alive and not down.has(u.key):
			down.append(u.key)
	if b.winner != 0:
		_end("wipe")
		return
	if room().type == "duel":
		_end("clear")
		return
	if rival < 0:
		var boss: bool = room().type == "boss"
		gold += c.gold * (45 if boss else 20) / 100
		if boss or rng.randi() % 100 < 30:
			items.append(w.make_item(c.danger))
		if boss:
			fame += 1 + c.danger / 2
			for id in alive():
				w.hero(id).stats.bosses += 1
	_after_room()


func _after_room() -> void:
	if idx >= rooms.size() - 1:
		_end("clear")


## 사건 방. 고른 결과를 문장으로 돌려준다.
func choose(i: int) -> String:
	var ch: Dictionary = room().event.choices[i]
	var ok := true
	if ch.has("check"):
		ok = rng.randi() % 100 < check_chance(ch.check)
	elif ch.has("chance"):
		ok = rng.randi() % 100 < ch.chance
	var fx: Dictionary = ch.win if ok or not ch.has("lose") else ch.lose
	var out := []
	for k in fx:
		var v: int = fx[k]
		match k:
			"gold":
				var g: int = v * c.gold / 100
				gold += g
				out.append("골드 +%d" % g)
			"item":
				items.append(w.make_item(c.danger + 2))
				out.append("%s 획득" % items[-1].name)
			"hurt":
				for id in alive():
					hp[id] = maxi(1, hp[id] - max_hp[id] * v / 100)
				out.append("모두 체력 -%d%%" % v)
			"heal":
				_heal(v)
				out.append("모두 체력 +%d%%" % v)
			"fame":
				fame += v
				out.append("명성 +%d" % v)
			"morale":
				for id in alive():
					var h := w.hero(id)
					h.morale = clampi(h.morale + v, 0, 100)
				out.append("사기 %+d" % v)
			"fatigue":
				for id in alive():
					w.hero(id).fatigue += v
				out.append("피로 +%d" % v)
			"power":
				power += v
				out.append("이번 탐험 공격력 +%d%%" % v)
	var head := "아무 일도 일어나지 않았습니다."
	if not out.is_empty():
		head = ("성공! " if ok else "실패… ") if ch.has("lose") else ""
	_after_room()
	return head + ", ".join(out)


## 판정: 맞는 역할이 있으면 유리하다. 능력이 위험도보다 높을수록 잘 된다.
func check_chance(role: String) -> int:
	var best := -1.0
	for id in alive():
		var h := w.hero(id)
		var r: String = DB.classes[h.cls].role
		if r == role or (role == "magic" and DB.classes[h.cls].res == "mana") or (role == "healer" and r == "support"):
			best = maxf(best, h.abil)
	if best < 0:
		return 20
	return clampi(65 + int(best - World.suggested(c.danger)), 30, 95)


func _heal(pct: int) -> void:
	for id in alive():
		hp[id] = mini(max_hp[id], hp[id] + max_hp[id] * pct / 100)


func can_camp() -> bool:
	return not camped and rival < 0


func camp() -> void:
	camped = true
	_heal(35)
	for id in alive():
		w.hero(id).fatigue += 10


func advance() -> void:
	idx += 1


func retreat() -> void:
	_end("retreat")


func _end(r: String) -> void:
	ended = true
	result = r


# ---------- 경쟁 길드 ----------

func _rival_specs(left: Dictionary) -> Array:
	var team := w.guild_heroes(rival).slice(0, World.PARTY)
	var out := []
	for h in team:
		if left.get(h.id, 1) > 0:
			out.append(w.battle_spec(h, team, true, left.get(h.id, -1)))
	return out


## 상대도 같은 방을 지나온다. 계산만 하고 화면에는 결과만 보인다.
func _run_rival() -> void:
	for r in rooms:
		if r.type != "fight":
			continue
		var foes: Array = r.mobs.map(func(m): return monster_spec(m, c.danger))
		var b := Battle.new(rng.randi(), _rival_specs(rival_left), foes, c.cond, "steady", "steady")
		b.run()
		for u in b.units:
			if u.side == 0 and u.key >= 0:
				# 몬스터 방에서 쓰러져도 마지막 방에는 약한 몸으로 나온다
				rival_left[u.key] = maxi(u.hp, u.max_hp / 4)


func rival_hp_pct() -> int:
	var a := 0
	var m := 0
	for sp in _rival_specs(rival_left):
		a += sp.hp
		m += sp.max_hp
	return a * 100 / maxi(1, m)


# ---------- 마무리 ----------

## 길드에 결과를 반영하고 보고서를 돌려준다.
func conclude() -> Dictionary:
	var rep := {"result": result, "lines": [], "gold": 0, "items": items, "fame": fame, "dead": [], "growth": {}}
	if result == "retreat":
		gold = gold * 80 / 100
	elif result == "wipe":
		gold = gold * 30 / 100
		items = []
		rep.items = items
	for h in _heroes():
		if h.traits.has("greedy") and not down.has(h.id):
			gold = gold * 108 / 100
	rep.gold = gold
	w.s.gold += gold
	w.s.fame += fame
	w.s.items.append_array(items)
	var won := result == "clear"
	for h in _heroes():
		var before: float = h.abil
		h.stats.delves += 0 if down.has(h.id) else 1
		h.stats.kills += kills[h.id]
		if rival >= 0 and won:
			h.stats.wins += 1
		h.fatigue = mini(100, h.fatigue + (26 if rival >= 0 else 20 + idx * 4) + (8 if c.cond == "cold" else 0))
		h.morale = clampi(h.morale + (5 if won else (-6 if result == "wipe" else 0)), 0, 100)
		var gain: float = 0.3 + 0.15 * idx + maxf(0, World.suggested(c.danger) - h.abil) * 0.03
		h.abil = minf(h.pot, h.abil + gain * clampf((h.pot - h.abil) / 20.0, 0.05, 1.0))
		h.peak = maxf(h.peak, h.abil)
		rep.growth[h.id] = h.abil - before
	for id in down:
		_fate(w.hero(id), rep)
	var safe := party.filter(func(id): return not down.has(id) and w.s.heroes.has(id))
	for i in safe.size():
		for j in range(i + 1, safe.size()):
			w.add_bond(safe[i], safe[j])
	for id in party:
		if w.s.heroes.has(id):
			w._check_goal(w.hero(id))
	if rival >= 0:
		w.finish_round(won)
	else:
		c.done = true
		var reg := DB.region(c.region)
		if won:
			w.news("%s 토벌 성공, 골드 +%d" % [reg.name, gold])
		else:
			w.news("%s 탐험 %s, 골드 +%d" % [reg.name, "철수" if result == "retreat" else "실패", gold])
	return rep


func death_chance(h: Dictionary) -> int:
	var p := 4.0 if rival >= 0 else (18.0 if result == "wipe" else 10.0)
	if h.traits.has("careful") or (h.gear.trinket != null and h.gear.trinket.cond == "cold"):
		p *= 0.5
	if c.cond == "cold":
		p *= 1.5
	p *= 1.0 - 0.12 * w.s.fac.clinic
	return roundi(p)


func _fate(h: Dictionary, rep: Dictionary) -> void:
	if rng.randi() % 100 < death_chance(h):
		var where: String = DB.region(c.region).name
		rep.dead.append(h.name)
		rep.lines.append("%s 단원이 돌아오지 못했습니다." % h.name)
		for o in w.my_heroes():
			if o.id != h.id and w.bond(o.id, h.id) >= 5:
				o.morale = maxi(0, o.morale - 30)
				rep.lines.append("전우를 잃은 %s 단원이 깊이 슬퍼합니다." % o.name)
			elif o.id != h.id:
				o.morale = maxi(0, o.morale - 8)
		w.s.graves.append({"name": h.name, "cls": h.cls, "age": h.age, "year": w.s.year, "where": where, "stats": h.stats.duplicate(),
			"abil": int(h.peak)})
		w.remove_hero(h)
		w.chron("죽음", "%s (%s, %d살)이 %s에서 숨을 거뒀다. 탐험 %d번, 괴물 %d마리." % [h.name, DB.classes[h.cls].name, h.age, where, h.stats.delves, h.stats.kills])
	else:
		h.wound = rng.randi_range(5, 18)
		rep.lines.append("%s 단원이 다쳤습니다. (%d일)" % [h.name, h.wound])
