class_name World
extends RefCounted
## 길드 경영 규칙. 상태는 전부 s(Dictionary) 하나에 있어 그대로 저장한다.

const YEAR_DAYS := 56
const WEEK := 7
const ROUNDS := 7
const DIVISIONS := 5          # 1부가 가장 높다
const PER_DIV := 8
const PARTY := 4
const TIER_ABIL := [0, 80, 66, 52, 37, 22]       # 부별 평균 능력
const TIER_INCOME := [0, 700, 500, 340, 225, 150] # 부별 주간 후원금
const PRIZE := [0, 1600, 1050, 700, 450, 300]
const DEBT_LIMIT := 4
const RARITY := ["평범한", "좋은", "빼어난", "전설의"]
static var save_path := "user://save.dat"  # 시험은 다른 곳에 저장한다

var s := {}
var rng := RandomNumberGenerator.new()


# ---------- 시작과 저장 ----------

func new_game(guild_name: String, p_seed: int) -> void:
	DB.boot()
	rng.seed = p_seed
	s = {"version": 1, "year": 1, "day": 1, "gold": 500, "fame": 10, "next_id": 1, "heroes": {}, "guilds": [],
		"items": [], "market": [], "contracts": [], "fac": {"lodge": 1, "yard": 0, "clinic": 0, "forge": 0, "scout": 0},
		"log": [], "graves": [], "mentors": [], "renewals": [], "debt_weeks": 0, "game_over": false, "bonds": {},
		"party": [], "plan": "steady", "history": [], "me": DIVISIONS * PER_DIV - 1, "crowns": 0, "delve_day": 0, "news": [], "champion": false}
	var names: Array = DB.world.guild_names.duplicate()
	_shuffle(names)
	for i in DIVISIONS * PER_DIV:
		var div := i / PER_DIV + 1
		var mine := i == DIVISIONS * PER_DIV - 1
		s.guilds.append({"id": i, "name": guild_name if mine else names[i % names.size()], "div": div, "mine": mine,
			"pts": 0, "w": 0, "l": 0, "edge": rng.randi_range(-4, 4)})
	for g in s.guilds:
		if not g.mine:
			for r in _party_roles():
				_add_hero(_class_of(r), TIER_ABIL[g.div] + g.edge + rng.randi_range(-5, 5), g.id)
	for r in ["tank", "healer", "melee", "ranged", "magic", "melee"]:
		var h := _add_hero(_class_of(r), rng.randi_range(20, 27), s.me)
		h.contract = rng.randi_range(2, 3)
		h.age = rng.randi_range(17, 25)
	s.party = my_heroes().slice(0, PARTY).map(func(h): return h.id)
	_refresh_market()
	_refresh_contracts()
	_new_schedule()
	chron("창단", "%s 길드가 문을 열었다. 여섯 명이 이름을 적었다." % guild_name)


func save_game() -> void:
	s.rng_state = str(rng.state)
	s.rng_seed = str(rng.seed)
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f:
		f.store_var(s)


static func has_save() -> bool:
	return FileAccess.file_exists(save_path)


func load_game() -> bool:
	DB.boot()
	var f := FileAccess.open(save_path, FileAccess.READ)
	if f == null:
		return false
	var v: Variant = f.get_var()
	if not (v is Dictionary) or v.get("version", 0) != 1:
		return false
	s = v
	rng.seed = int(s.rng_seed)
	rng.state = int(s.rng_state)
	return true


# ---------- 영웅 ----------

func _party_roles() -> Array:
	var far := ["ranged", "magic", "summon", "control"]
	return ["tank", "healer" if rng.randi() % 4 else "support", "melee", far[rng.randi() % 4], "melee", far[rng.randi() % 4]]


func _class_of(role: String) -> String:
	var pool := DB.class_list.filter(func(c): return c.role == role)
	return pool[rng.randi() % pool.size()].id


func make_hero(cls: String, abil: float, guild: int) -> Dictionary:
	var traits := []
	var keys: Array = DB.world.traits.keys()
	for i in (1 if rng.randi() % 100 < 45 else 2):
		var t: String = keys[rng.randi() % keys.size()]
		if not traits.has(t) and not (t == "frail" and traits.has("tough")) and not (t == "tough" and traits.has("frail")) \
				and not (t == "lazy" and traits.has("diligent")) and not (t == "diligent" and traits.has("lazy")):
			traits.append(t)
	var goals: Array = DB.world.goals.keys()
	var age := rng.randi_range(17, 31)
	var a := clampf(abil, 8, 97)
	var h := {"id": s.next_id, "name": _new_name(), "cls": cls, "age": age,
		"abil": a, "pot": clampf(a + rng.randi_range(4, 34) * clampf((34 - age) / 14.0, 0.1, 1.0), a, 99), "traits": traits,
		"goal": goals[rng.randi() % goals.size()], "goal_done": false, "morale": 65, "fatigue": 0, "wound": 0,
		"contract": rng.randi_range(1, 3), "guild": guild, "train": true, "joined": s.year, "peak": a,
		"stats": {"kills": 0, "bosses": 0, "delves": 0, "titles": 0, "wins": 0},
		"gear": {"weapon": null, "armor": null, "trinket": null}, "origin": ""}
	h.wage = fair_wage(h)
	s.next_id += 1
	return h


## 우리 영웅, 영입 후보와 이름이 겹치지 않게 짓는다. 전투에서는 이름만 보이기 때문이다.
func _new_name() -> String:
	var used := {}
	for h in my_heroes() + s.market:
		used[h.name.split(" ")[1]] = true
	var first: String = _pick(DB.world.first)
	while used.has(first):
		first = _pick(DB.world.first)
	return "%s %s" % [_pick(DB.world.last), first]


func _add_hero(cls: String, abil: float, guild: int) -> Dictionary:
	var h := make_hero(cls, abil, guild)
	s.heroes[h.id] = h
	return h


func hero(id: int) -> Dictionary:
	return s.heroes.get(id, {})


func my_heroes() -> Array:
	return guild_heroes(s.me)


func guild_heroes(g: int) -> Array:
	var a: Array = s.heroes.values().filter(func(h): return h.guild == g)
	a.sort_custom(func(x, y): return x.abil > y.abil if x.abil != y.abil else x.id < y.id)
	return a


func fair_wage(h: Dictionary) -> int:
	var w := 4.0 + pow(h.abil, 1.6) / 12.0
	if h.traits.has("loyal"):
		w *= 0.85
	if h.traits.has("greedy"):
		w *= 1.2
	return int(w)


func hero_state(h: Dictionary) -> String:
	if h.wound > 0:
		return "부상 %d일" % h.wound
	if h.fatigue >= 85:
		return "탈진"
	if h.fatigue >= 60:
		return "지침"
	return "좋음"


func can_go(h: Dictionary) -> bool:
	return h.wound == 0 and h.fatigue < 85


func capacity() -> int:
	return 6 + s.fac.lodge * 2


func wages() -> int:
	var t := 0
	for h in my_heroes():
		t += h.wage
	return t


func upkeep() -> int:
	var t := 10
	for k in s.fac:
		t += s.fac[k] * 9
	return t


func income() -> int:
	return TIER_INCOME[me().div] + mini(s.fame, 200)


func me() -> Dictionary:
	return s.guilds[s.me]


## 전투에 넣을 능력치
func battle_spec(h: Dictionary, party: Array, league: bool, hp_left := -1) -> Dictionary:
	var c: Dictionary = DB.classes[h.cls]
	var p: float = 0.40 + 0.012 * h.abil
	var atk := 100.0
	var hp := 100.0
	var df := 100.0
	for slot in h.gear:
		var it: Variant = h.gear[slot]
		if it != null:
			atk += it.atk
			hp += it.hp
			df += it.def
	if h.guild != s.me and h.guild >= 0:
		var g: int = 5 + (DIVISIONS - s.guilds[h.guild].div) * 5
		atk += g
		hp += g
		df += g
	if h.traits.has("tough"):
		hp += 10
	if h.traits.has("frail"):
		hp -= 10
	if league and h.traits.has("bigmatch"):
		atk += 12
	for o in party:
		if o.id != h.id and o.traits.has("leader"):
			atk += 4
		if o.id != h.id and bond(h.id, o.id) >= 5:
			atk += 3
			hp += 3
	for syn in synergies(party):
		atk += syn.atk
		hp += syn.hp
	if h.fatigue >= 60:
		atk -= 15
		hp -= 10
	var mx := int(c.hp * p * hp / 100.0)
	var tr: Array = h.traits.duplicate()
	if h.gear.trinket != null and h.gear.trinket.cond != "":
		tr.append({"dark": "nighteye", "flood": "waterfoot", "curse": "ironwill", "cold": "careful"}[h.gear.trinket.cond])
	return {"key": h.id, "name": h.name.split(" ")[1], "art": h.cls, "role": c.role, "hp": mx if hp_left < 0 else mini(mx, hp_left),
		"max_hp": mx, "atk": int(c.atk * p * atk / 100.0), "def": int(c.def * p * df / 100.0), "cd": c.cd, "range": c.range,
		"move": c.move, "res": c.res, "skill": c.skill, "skill_name": c.skill_name, "pick": c.pick,
		"summon": c.get("summon", ""), "traits": tr}


static func synergies(party: Array) -> Array:
	var out := []
	for syn in DB.world.synergies:
		var pool := party.map(func(h): return DB.classes[h.cls].role)
		var ok := true
		for need in syn.need:
			var at := -1
			for i in pool.size():
				if pool[i] == need or (need == "*far" and DB.FAR_ROLES.has(pool[i])):
					at = i
					break
			if at < 0:
				ok = false
				break
			pool.remove_at(at)
		if ok:
			out.append(syn)
	return out


func bond(a: int, b: int) -> int:
	return s.bonds.get("%d-%d" % [mini(a, b), maxi(a, b)], 0)


func add_bond(a: int, b: int) -> void:
	var k := "%d-%d" % [mini(a, b), maxi(a, b)]
	s.bonds[k] = s.bonds.get(k, 0) + 1
	if s.bonds[k] == 5:
		chron("전우", "%s, %s. 다섯 번을 함께 살아 돌아와 전우가 되었다." % [hero(a).name, hero(b).name])


## 자동 편성: 탱커, 치유, 나머지는 강한 순서
func auto_party(cond := "none") -> Array:
	var pool := my_heroes().filter(func(h): return can_go(h) and h.fatigue < 60)
	if pool.size() < PARTY:
		pool = my_heroes().filter(can_go)
	var val := func(h):
		var v: float = h.abil - h.fatigue * 0.1
		var c: Dictionary = DB.classes[h.cls]
		if (cond == "flood" and c.range <= 100) or (cond == "dark" and c.range > 100) or (cond == "curse" and c.res == "mana"):
			v -= 8
		return v
	pool.sort_custom(func(a, b): return val.call(a) > val.call(b))
	var out := []
	for want in [["tank"], ["healer", "support"]]:
		for h in pool:
			if want.has(DB.classes[h.cls].role) and not out.has(h.id):
				out.append(h.id)
				break
	for h in pool:
		if out.size() < PARTY and not out.has(h.id) and DB.classes[h.cls].role != "healer":
			out.append(h.id)
	for h in pool:
		if out.size() < PARTY and not out.has(h.id):
			out.append(h.id)
	return out


# ---------- 시간 ----------

func is_match_day() -> bool:
	return s.day % WEEK == 0 and s.day / WEEK <= ROUNDS and not s.played


func round_no() -> int:
	return mini(ROUNDS, (s.day - 1) / WEEK + 1)


func season_done() -> bool:
	return s.day > ROUNDS * WEEK


## 하루를 넘긴다. 리그 경기 날에는 경기를 먼저 치러야 한다.
func next_day() -> bool:
	if s.game_over or is_match_day() or not s.renewals.is_empty():
		return false
	for h in my_heroes():
		var q := 2 if h.traits.has("quickmend") else 1
		h.wound = maxi(0, h.wound - q - (s.fac.clinic + s.day % 2) / 2)
		h.fatigue = maxi(0, h.fatigue - (6 + s.fac.clinic * 2) * q)
	if s.day % WEEK == 0:
		_payday()
	s.day += 1
	s.played = false
	if s.day > YEAR_DAYS:
		_year_end()
	elif s.day % WEEK == 1:
		_refresh_market()
		_refresh_contracts()
	return true


func _payday() -> void:
	var net := income() - wages() - upkeep()
	s.gold += net
	s.last_net = net
	for h in my_heroes():
		train(h, 1.0 if h.wound == 0 else 0.2)
		h.morale = clampi(h.morale + (1 if s.gold >= 0 else -8), 0, 100)
	if s.gold < 0:
		s.debt_weeks += 1
		news("금고가 비었습니다. 적자 %d주째 (%d주가 되면 길드가 문을 닫습니다)" % [s.debt_weeks, DEBT_LIMIT])
		if s.debt_weeks >= DEBT_LIMIT:
			s.game_over = true
			chron("해산", "빚을 갚지 못한 길드는 %d년째 되던 해에 문을 닫았다." % s.year)
	else:
		s.debt_weeks = 0


func train(h: Dictionary, amount: float) -> void:
	var k: float = 0.02 * amount * (1.0 + s.fac.yard * 0.25)
	k *= 1.25 if h.age <= 23 else (0.8 if h.age <= 29 else 0.3)
	if h.traits.has("diligent"):
		k *= 1.3
	if h.traits.has("lazy"):
		k *= 0.75
	for m in s.mentors:
		if m.cls == h.cls:
			k *= 1.15
			break
	h.abil = minf(h.pot, h.abil + (h.pot - h.abil) * k)
	h.peak = maxf(h.peak, h.abil)


# ---------- 리그 ----------

func _new_schedule() -> void:
	s.played = false
	s.schedule = {}
	for d in range(1, DIVISIONS + 1):
		var ids := div_guilds(d).map(func(g): return g.id)
		_shuffle(ids)
		var rounds := []
		for r in ROUNDS:
			var pairs := []
			for i in PER_DIV / 2:
				pairs.append([ids[i], ids[PER_DIV - 1 - i]])
			rounds.append(pairs)
			ids.insert(1, ids.pop_back())
		s.schedule[d] = rounds
	for g in s.guilds:
		g.pts = 0
		g.w = 0
		g.l = 0


func div_guilds(d: int) -> Array:
	return s.guilds.filter(func(g): return g.div == d)


func table(d: int) -> Array:
	var a := div_guilds(d)
	a.sort_custom(func(x, y): return x.pts > y.pts if x.pts != y.pts else strength(x.id) > strength(y.id))
	return a


func strength(g: int) -> float:
	var top := guild_heroes(g).slice(0, PARTY)
	var t := 0.0
	for h in top:
		t += h.abil
	return t / PARTY


func rival() -> int:
	if season_done():
		return -1
	for p in s.schedule[me().div][round_no() - 1]:
		if p.has(s.me):
			return p[0] if p[1] == s.me else p[1]
	return -1


## 리그 경기에서 쓰는 던전. 두 길드가 같은 방을 지난 뒤 맞붙는다. 같은 날에는 늘 같은 던전이 나온다.
func league_contract() -> Dictionary:
	var r := round_no()
	var regs: Array = DB.world.regions
	var reg: Dictionary = regs[(r + s.year) % regs.size()]
	return {"region": reg.id, "cond": reg.conds[(r + s.year) % reg.conds.size()], "danger": clampi(roundi((TIER_ABIL[me().div] - 12) / 8.0), 1, 10),
		"rooms": 3, "gold": 0, "seed": hash([s.year, r, s.me, "league"]), "done": false}


## 우리 경기 결과를 적고, 같은 날 다른 경기들을 계산한다.
func finish_round(won: bool) -> void:
	var r := round_no() - 1
	var opp := rival()
	for d in s.schedule:
		for p in s.schedule[d][r]:
			var a: int = p[0]
			var b: int = p[1]
			var a_wins: bool
			if p.has(s.me):
				a_wins = won if a == s.me else not won
			else:
				a_wins = rng.randf() < 1.0 / (1.0 + pow(10.0, (strength(b) - strength(a)) / 18.0))
			var win: Dictionary = s.guilds[a if a_wins else b]
			var lose: Dictionary = s.guilds[b if a_wins else a]
			win.pts += 3
			win.w += 1
			lose.l += 1
	s.played = true
	s.fame += 3 if won else 0
	news("%d차전 %s: %s전" % [r + 1, "승리" if won else "패배", s.guilds[opp].name])


func _year_end() -> void:
	var d: int = me().div
	var rank := table(d).find(me()) + 1
	s.history.append({"year": s.year, "div": d, "rank": rank})
	var moves := []
	for div in range(1, DIVISIONS + 1):
		var t := table(div)
		if div > 1:
			moves.append([t[0], div - 1])
			moves.append([t[1], div - 1])
		if div < DIVISIONS:
			moves.append([t[PER_DIV - 1], div + 1])
			moves.append([t[PER_DIV - 2], div + 1])
	var prize: int = PRIZE[d] * (PER_DIV + 1 - rank) / PER_DIV
	s.gold += prize
	if rank == 1:
		s.fame += 25
		for h in my_heroes():
			h.stats.titles += 1
			_check_goal(h)
		if d == 1:
			s.crowns += 1
			s.champion = true
		chron("우승", "%d부 리그에서 우승했다.%s" % [d, " 온 땅이 이 길드의 이름을 불렀다." if d == 1 else ""])
	else:
		chron("시즌 끝", "%d부 리그를 %d위로 마쳤다. 상금 %d골드." % [d, rank, prize])
	for m in moves:
		m[0].div = m[1]
	if me().div < d:
		chron("승격", "%d부 리그로 올라갔다." % me().div)
	elif me().div > d:
		chron("강등", "%d부 리그로 내려갔다." % me().div)
	s.year += 1
	s.day = 1
	_age_everyone()
	_new_schedule()
	_refresh_market()
	_refresh_contracts()


func _age_everyone() -> void:
	for h in s.heroes.values():
		h.age += 1
		if h.age >= 33:
			h.abil = maxf(8, h.abil - rng.randf_range(0.5, 1.2) * (h.age - 31))
			h.pot = maxf(h.abil, h.pot - 2)
		var retire: bool = h.age >= 35 and rng.randi() % 100 < (h.age - 34) * 22
		if h.guild != s.me:
			if retire:
				s.heroes.erase(h.id)
				_replace_rival(h)
			else:
				h.abil = minf(h.pot, h.abil + (h.pot - h.abil) * 0.28)
				# 부 수준에 맞게 천천히 끌려간다 (승강한 길드의 전력 조정)
				h.abil = clampf(lerpf(h.abil, TIER_ABIL[s.guilds[h.guild].div] + s.guilds[h.guild].edge, 0.35), 8, 97)
				h.pot = maxf(h.pot, h.abil)
			continue
		if retire:
			_retire(h)
			continue
		h.contract -= 1
		if h.contract <= 0:
			s.renewals.append({"id": h.id, "ask": ask_wage(h), "haggled": false})


func _replace_rival(old: Dictionary) -> void:
	var g: Dictionary = s.guilds[old.guild]
	var h := _add_hero(_class_of(DB.classes[old.cls].role), TIER_ABIL[g.div] + g.edge + rng.randi_range(-8, 4), g.id)
	h.age = rng.randi_range(18, 24)


func _retire(h: Dictionary) -> void:
	remove_hero(h)
	s.mentors.append({"name": h.name, "cls": h.cls, "abil": int(h.peak), "year": s.year})
	chron("은퇴", "%s (%s)이 %d살에 칼을 내려놓았다. 이제 후배들을 가르친다." % [h.name, DB.classes[h.cls].name, h.age])
	s.heir = {"cls": h.cls, "name": h.name}


# ---------- 계약 ----------

func ask_wage(h: Dictionary) -> int:
	var k := 1.0
	if h.morale < 40:
		k = 1.25
	elif h.morale >= 80:
		k = 0.92
	return maxi(5, int(fair_wage(h) * k))


func haggle_chance(h: Dictionary) -> int:
	return clampi(35 + (h.morale - 55) / 2 + (20 if h.traits.has("loyal") else 0) - (20 if h.traits.has("greedy") else 0), 5, 90)


## how: accept / haggle / leave
func settle(renewal: Dictionary, how: String) -> String:
	var h := hero(renewal.id)
	if how == "haggle":
		renewal.haggled = true
		if rng.randi_range(1, 100) > haggle_chance(h):
			h.morale = maxi(0, h.morale - 12)
			renewal.ask = int(renewal.ask * 1.1)
			return "%s: 거절했습니다. 요구가 %d골드로 올랐습니다." % [h.name, renewal.ask]
		renewal.ask = int(renewal.ask * 0.85)
	s.renewals.erase(renewal)
	if how == "leave":
		release(h)
		return "%s 단원이 길드를 떠났습니다." % h.name
	h.wage = renewal.ask
	h.contract = 3 if h.age < 30 else 2
	h.morale = mini(100, h.morale + 6)
	return "%s: 주급 %d골드로 %d년 더 함께합니다." % [h.name, h.wage, h.contract]


func release(h: Dictionary) -> void:
	remove_hero(h)
	chron("작별", "%s 단원이 길드를 떠났다. 탐험 %d번을 함께했다." % [h.name, h.stats.delves])


# ---------- 영입과 시설 ----------

func _refresh_market() -> void:
	s.market = []
	var base: float = TIER_ABIL[me().div] + s.fac.scout * 2 + mini(8, s.fame / 40)
	for i in 5 + s.fac.scout / 2:
		var c: Dictionary = DB.class_list[rng.randi() % DB.class_list.size()]
		var h := make_hero(c.id, base + rng.randi_range(-10, 7), -1)
		if rng.randi() % 100 < 12 + s.fac.scout * 5:  # 원석: 지금은 약해도 잠재력이 크다
			h.age = rng.randi_range(16, 19)
			h.pot = clampf(h.pot + rng.randi_range(12, 26), h.abil, 99)
			h.origin = "원석"
		s.market.append(h)
	if s.has("heir"):
		var h := make_hero(s.heir.cls, base - 6, -1)
		h.age = 17
		h.pot = clampf(h.abil + 40, h.abil, 99)
		h.origin = "%s의 제자" % s.heir.name
		s.market.push_front(h)
		s.erase("heir")


func fee(h: Dictionary) -> int:
	return int(h.wage * 5 + maxf(0, h.pot - h.abil) * 2)


func sign_hero(h: Dictionary) -> String:
	if my_heroes().size() >= capacity():
		return "숙소가 가득 찼습니다."
	if s.gold < fee(h):
		return "골드가 모자랍니다."
	s.gold -= fee(h)
	s.market.erase(h)
	h.guild = s.me
	h.joined = s.year
	h.contract = 3
	s.heroes[h.id] = h
	chron("입단", "%s (%s, %d살)이 길드에 들어왔다.%s" % [h.name, DB.classes[h.cls].name, h.age, " " + h.origin + "." if h.origin != "" else ""])
	return ""


func fac_cost(k: String) -> int:
	return int(DB.world.facilities[k].cost * pow(1.8, s.fac[k]))


func upgrade(k: String) -> String:
	if s.fac[k] >= 5:
		return "더 올릴 수 없습니다."
	if s.gold < fac_cost(k):
		return "골드가 모자랍니다."
	s.gold -= fac_cost(k)
	s.fac[k] += 1
	news("%s %d단계 완성" % [DB.world.facilities[k].name, s.fac[k]])
	return ""


# ---------- 장비 ----------

func make_item(danger: int) -> Dictionary:
	var roll: int = rng.randi_range(1, 1000) + s.fac.forge * 25 + danger * 8
	var r := 0 if roll < 720 else (1 if roll < 950 else (2 if roll < 1060 else 3))
	var slot: String = ["weapon", "armor", "trinket"][rng.randi() % 3]
	var v: int = [6, 11, 17, 26][r]
	var it := {"id": s.next_id, "slot": slot, "rarity": r, "atk": 0, "hp": 0, "def": 0, "cond": ""}
	s.next_id += 1
	match slot:
		"weapon":
			it.atk = v
			it.name = _pick(["검", "창", "지팡이", "활", "망치"])
		"armor":
			it.def = v
			it.hp = v / 2
			it.name = _pick(["갑옷", "사슬옷", "망토", "방패"])
		"trinket":
			var c: String = _pick(["dark", "flood", "curse", "cold"])
			it.cond = c
			it.hp = v / 2
			it.name = {"dark": "등불", "flood": "방수 장화", "curse": "부적", "cold": "털목도리"}[c]
	it.name = "%s %s" % [RARITY[r], it.name]
	it.price = [25, 70, 180, 500][r]
	return it


func equip(h: Dictionary, it: Dictionary) -> void:
	if h.gear[it.slot] != null:
		s.items.append(h.gear[it.slot])
	h.gear[it.slot] = it
	s.items.erase(it)


## 우리 길드에서 영웅을 뺀다. 장비는 창고로, 재계약 목록에서도 지운다.
func remove_hero(h: Dictionary) -> void:
	_drop_gear(h)
	s.heroes.erase(h.id)
	s.party.erase(h.id)
	s.renewals = s.renewals.filter(func(r): return r.id != h.id)


func _drop_gear(h: Dictionary) -> void:
	for slot in h.gear:
		if h.gear[slot] != null:
			s.items.append(h.gear[slot])
			h.gear[slot] = null


## 능력이 높은 영웅부터 좋은 장비를 준다.
func auto_equip() -> int:
	var before := {}
	for h in my_heroes():
		for slot in h.gear:
			before["%d%s" % [h.id, slot]] = h.gear[slot].id if h.gear[slot] != null else -1
		_drop_gear(h)
	s.items.sort_custom(func(a, b): return a.rarity > b.rarity if a.rarity != b.rarity else a.id < b.id)
	for h in my_heroes():
		for slot in h.gear:
			for it in s.items:
				if it.slot == slot:
					equip(h, it)
					break
	var n := 0
	for h in my_heroes():
		for slot in h.gear:
			if (h.gear[slot].id if h.gear[slot] != null else -1) != before["%d%s" % [h.id, slot]]:
				n += 1
	return n


func sell(it: Dictionary) -> void:
	s.gold += it.price
	s.items.erase(it)


# ---------- 의뢰 ----------

func _refresh_contracts() -> void:
	s.contracts = []
	var base: float = (TIER_ABIL[me().div] - 12) / 8.0
	var regs: Array = DB.world.regions.duplicate()
	_shuffle(regs)
	for i in 3:
		var reg: Dictionary = regs[i]
		var danger := clampi(roundi(base) + i - 1, 1, 10)
		s.contracts.append({"region": reg.id, "cond": _pick(reg.conds), "danger": danger, "rooms": 4 + (1 if danger > 5 else 0),
			"gold": int(75 * pow(1.36, danger - 1)), "seed": rng.randi(), "done": false})


## 위험도에 알맞은 능력
static func suggested(danger: int) -> int:
	return 12 + danger * 8


func _check_goal(h: Dictionary) -> void:
	var g: Dictionary = DB.world.goals[h.goal]
	if not h.goal_done and h.stats[g.stat] >= g.need:
		h.goal_done = true
		h.pot = minf(99, h.pot + 6)
		h.morale = mini(100, h.morale + 25)
		chron("소원", "%s 단원이 평생의 소원을 이뤘다: %s." % [h.name, g.name])


# ---------- 기록 ----------

func chron(kind: String, text: String) -> void:
	s.log.append({"year": s.year, "day": s.day, "kind": kind, "text": text})
	news(text)


func news(text: String) -> void:
	s.news.push_front("%d년 %d일 · %s" % [s.year, s.day, text])
	if s.news.size() > 30:
		s.news.resize(30)


## 지금 할 일 한 줄. [문장, 갈 화면]
func hint() -> Array:
	if s.game_over:
		return ["길드가 문을 닫았습니다. 연대기에서 지난 이야기를 볼 수 있습니다.", "chronicle"]
	if not s.renewals.is_empty():
		return ["계약이 끝난 영웅이 있습니다. 재계약을 정해 주세요.", "heroes"]
	if my_heroes().filter(can_go).size() < PARTY:
		return ["나갈 수 있는 영웅이 4명보다 적습니다. 영입하거나 쉬게 하세요.", "market"]
	if is_match_day():
		return ["오늘은 리그 %d차전입니다. 파티를 정하고 출전하세요." % round_no(), "delve"]
	var fresh := my_heroes().filter(func(h): return can_go(h) and h.fatigue < 40).size()
	if fresh >= PARTY and s.contracts.any(func(c): return not c.done):
		return ["쌩쌩한 영웅이 %d명 있습니다. 탐험을 떠나 골드와 경험을 얻으세요." % fresh, "delve"]
	return ["영웅들이 쉬고 있습니다. 하루를 넘겨 피로를 푸세요.", "home"]


func _pick(a: Array) -> Variant:
	return a[rng.randi() % a.size()]


func _shuffle(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var t: Variant = a[i]
		a[i] = a[j]
		a[j] = t
