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
const TIER_INCOME := [0, 640, 460, 325, 225, 160] # 부별 주간 후원금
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
	s = {"version": 2, "year": 1, "day": 1, "gold": 500, "fame": 10, "next_id": 1, "heroes": {}, "guilds": [],
		"items": [], "market": [], "contracts": [], "fac": {"lodge": 1, "yard": 0, "clinic": 0, "forge": 0, "scout": 0},
		"log": [], "graves": [], "mentors": [], "renewals": [], "debt_weeks": 0, "game_over": false, "bonds": {},
		"party": [], "plan": "steady", "history": [], "me": DIVISIONS * PER_DIV - 1, "crowns": 0, "delve_day": 0, "news": [], "champion": false}
	s.merge(_fresh())
	var names: Array = DB.world.guild_names.duplicate()
	_shuffle(names)
	for i in DIVISIONS * PER_DIV:
		var div := i / PER_DIV + 1
		var mine := i == DIVISIONS * PER_DIV - 1
		s.guilds.append({"id": i, "name": guild_name if mine else names[i % names.size()], "div": div, "mine": mine,
			"pts": 0, "w": 0, "l": 0, "form": [], "edge": rng.randi_range(-4, 4)})
	for g in s.guilds:
		if not g.mine:
			for r in _party_roles():
				_add_hero(_class_of(r), TIER_ABIL[g.div] + g.edge + rng.randi_range(-5, 5), g.id)
	for r in ["tank", "healer", "melee", "ranged", "magic", "melee"]:
		var h := _add_hero(_class_of(r), rng.randi_range(20, 27), s.me)
		h.contract = rng.randi_range(2, 3)
		h.age = rng.randi_range(17, 25)
		h.squad = "first"
	s.party = auto_party()
	_refresh_market()
	_refresh_contracts()
	_new_schedule()
	_open_club()
	chron("창단", "%s 길드가 문을 열었다. 여섯 사람이 서약서에 이름을 적었다." % guild_name)


## 두 번째 판에서 늘어난 기록들
func _fresh() -> Dictionary:
	return {"inbox": [], "mail_no": 1, "outings": [], "outing_no": 0, "promises": [], "cohesion": 38.0, "fam": {"charge": 20.0, "steady": 45.0, "guard": 20.0},
		"captain": -1, "week": DB.manage.presets["균형"].duplicate(), "staff": {"aide": null, "coach": null, "medic": null, "scout": null, "quarter": null}, "staff_pool": [],
		"patron": {}, "year_log": {"dead": 0, "boss": 0, "clear": 0}, "scouting": [], "watch": [], "seen": [], "met": 0, "last_net": 0, "last_match": {}}


func _open_club() -> void:
	s.staff.aide = Club.make_staff(self, "aide", 2)
	Club.refresh_staff(self)
	Club.new_patron(self)
	Club.mail(self, s.patron.house, "후원을 약속하며", "\"%s.\"\n\n우리는 %s을 귀하게 여기오. 올해의 과제 세 가지를 적어 보내오. 하나는 반드시 이루시오." % [s.patron.word, DB.manage.ideals[s.patron.ideal]], [{"t": "과제 보기", "f": "go", "a": "guild"}])
	Club.mail(self, "부관 " + s.staff.aide.name, "부임 첫날에 드리는 말씀", "길드장님, 단원은 여섯이고 금고에는 %d골드가 있습니다.\n\n첫 리그 경기는 7일째입니다. 그 전에 원정을 한 번 다녀오면 급여를 치를 여유가 생깁니다. 피로가 쌓인 단원은 쉬게 하십시오. 죽은 단원은 돌아오지 않습니다." % s.gold, [{"t": "원정 고르기", "f": "go", "a": "delve"}, {"t": "선수단 보기", "f": "go", "a": "squad"}])


## 1년 1일부터 센 날수
func today() -> int:
	return (s.year - 1) * YEAR_DAYS + s.day


## 첫 판의 저장 파일을 지금 모양으로 옮긴다.
func _migrate() -> void:
	s.version = 2
	s.merge(_fresh())
	for g in s.guilds:
		g.form = []
	for h in s.heroes.values() + s.market:
		h.short = h.name.split(" ")[1]
		_flesh(h, h.abil)
	_open_club()
	Club.set_goals(self)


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
	if not (v is Dictionary) or not v.get("version", 0) in [1, 2]:
		return false
	s = v
	rng.seed = int(s.rng_seed)
	rng.state = int(s.rng_state)
	if s.version == 1:
		_migrate()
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
	var h := {"id": s.next_id, "name": new_name(), "cls": cls, "age": age,
		"abil": a, "pot": clampf(a + rng.randi_range(4, 34) * clampf((34 - age) / 14.0, 0.1, 1.0), a, 99), "traits": traits,
		"goal": goals[rng.randi() % goals.size()], "goal_done": false, "morale": 65, "fatigue": 0, "wound": 0,
		"contract": rng.randi_range(1, 3), "guild": guild, "train": true, "joined": s.year, "peak": a,
		"stats": {"kills": 0, "bosses": 0, "delves": 0, "titles": 0, "wins": 0},
		"gear": {"weapon": null, "armor": null, "trinket": null}, "origin": ""}
	h.short = h.name.split(" ")[0]
	_flesh(h, a)
	h.wage = fair_wage(h)
	s.next_id += 1
	return h


func _flesh(h: Dictionary, a: float) -> void:
	People.roll(h, a, rng)
	h.pot = maxf(h.pot, h.abil)
	h.merge({"home": _pick(DB.manage.towns), "squad": "first", "trust": 55, "word": 0, "ratings": [], "duty": "even", "aim": "auto", "focus": "auto", "load": "normal",
		"since": 0, "know": 100 if h.guild == s.me else rng.randi_range(0, 30), "curve": [snappedf(h.abil, 0.1)], "past": [], "away": 0, "mentor": -1, "season": _blank()})


static func _blank() -> Dictionary:
	return {"apps": 0, "sum": 0.0, "kills": 0, "dmg": 0, "heal": 0, "taken": 0, "mvp": 0}


## 우리 영웅, 영입 후보와 이름이 겹치지 않게 짓는다. 전투에서는 이름만 보이기 때문이다.
func new_name() -> String:
	var used := {}
	for h in my_heroes() + s.market:
		used[h.get("short", "")] = true
	var first: String = _pick(DB.world.first)
	while used.has(first):
		first = _pick(DB.world.first)
	return "%s %s" % [first, _pick(DB.world.last)]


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
	var w := 4.0 + pow(h.abil, 1.6) / 12.0 * (1.0 + maxf(0, h.abil - 45) / 45.0)
	if h.traits.has("loyal"):
		w *= 0.85
	if h.traits.has("greedy"):
		w *= 1.2
	return int(w)


func hero_state(h: Dictionary) -> String:
	if h.wound > 0:
		return "부상 %d일" % h.wound
	if h.away > 0:
		return "외출 %d일" % h.away
	if h.fatigue >= 85:
		return "탈진"
	if h.fatigue >= 60:
		return "지침"
	return "좋음"


func can_go(h: Dictionary) -> bool:
	return h.wound == 0 and h.away == 0 and h.fatigue < 85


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
	return t * (100 - Club.skill(self, "quarter") * 5 / 4) / 100


func stipend() -> int:
	return int(TIER_INCOME[me().div] * s.patron.mult * (0.86 + Club.trust_total(self) * 0.0024))


func income() -> int:
	return stipend() + mini(s.fame, 200)


## 한 주의 살림
func net() -> int:
	return income() - wages() - upkeep() - Club.staff_pay(self)


func me() -> Dictionary:
	return s.guilds[s.me]


## 전투력에 더하고 빼는 것들. [[이름, 공격, 체력, 방어], ...] 화면에도 그대로 보여 준다.
func factors(h: Dictionary, party: Array, league: bool) -> Array:
	var out := []
	var gear := [0, 0, 0]
	for slot in h.gear:
		var it: Variant = h.gear[slot]
		if it != null:
			gear = [gear[0] + it.atk, gear[1] + it.hp, gear[2] + it.def]
	out.append(["장비"] + gear)
	if h.guild != s.me and h.guild >= 0:
		var g: int = 13 + (DIVISIONS - s.guilds[h.guild].div) * 6
		out.append(["길드 장비", g, g, g])
	if h.traits.has("tough"):
		out.append(["강골", 0, 10, 0])
	if h.traits.has("frail"):
		out.append(["약골", 0, -10, 0])
	if league:
		var bm: int = (h.hid.big - 11) + (6 if h.traits.has("bigmatch") else 0)
		if absi(bm) >= 2:
			out.append(["큰 싸움", bm, 0, 0])
	var cap := captain(party)
	if not cap.is_empty() and party.size() > 1:
		var ld: int = int(cap.attr.ldr - 6) / 2 + (4 if cap.traits.has("leader") else 0)
		if ld != 0:
			out.append(["대장 %s의 통솔" % cap.short, ld, 0, ld])
	var tm := 0.0
	for o in party:
		tm += o.attr.team / party.size()
	var base: float = clampf(h.abil / 5.0 * 0.8, 4, 14)
	if absf(tm - base) >= 1 and party.size() > 1:
		out.append(["협동 평균 %d" % tm, clampi(int(tm - base), -6, 8), 0, 0])
	for o in party:
		if o.id != h.id and bond(h.id, o.id) >= 5:
			out.append(["전우 " + o.short, 3, 3, 0])
	for syn in synergies(party):
		out.append([syn.name, syn.atk, syn.hp, 0])
	if h.guild == s.me:
		var mo: int = (h.morale - 60) / 8
		if mo:
			out.append(["사기 " + People.morale_word(h.morale), mo, 0, 0])
		var co := int(s.cohesion - 50) / 10
		if co and party.size() > 1:
			out.append(["결속 %d" % s.cohesion, co, 0, co])
		var fa := int(s.fam[s.plan] - 50) / 10
		if fa:
			out.append(["작전 숙련 %d" % s.fam[s.plan], fa, 0, fa])
		var du: Dictionary = DB.manage.duties[h.duty]
		if h.duty != "even":
			out.append([du.name + " 임무", du.atk, du.hp, du.def])
	if h.fatigue >= 60:
		out.append(["지침", -15, -10, 0])
	return out.filter(func(x): return x[1] or x[2] or x[3])


func captain(party: Array) -> Dictionary:
	var best := {}
	for h in party:
		if h.id == s.captain:
			return h
		if best.is_empty() or h.attr.ldr > best.attr.ldr:
			best = h
	return best


## 전투에 넣을 능력치. form은 그날의 몸 상태와 출전 연설(%)
func battle_spec(h: Dictionary, party: Array, league: bool, hp_left := -1, form := 0) -> Dictionary:
	var c: Dictionary = DB.classes[h.cls]
	var atk := 100 + form
	var hp := 100
	var df := 100
	for f in factors(h, party, league):
		atk += f[1]
		hp += f[2]
		df += f[3]
	var p := func(parts: Dictionary) -> float:
		return 0.40 + 0.012 * People.eff(h, parts)
	var mx := int(c.hp * p.call({"vit": 0.72, "str": 0.28}) * hp / 100.0)
	var tr: Array = h.traits.duplicate()
	if h.gear.trinket != null and h.gear.trinket.cond != "":
		tr.append({"dark": "nighteye", "flood": "waterfoot", "curse": "ironwill", "cold": "careful"}[h.gear.trinket.cond])
	return {"key": h.id, "name": h.short, "art": h.cls, "role": c.role, "hp": mx if hp_left < 0 else mini(mx, hp_left),
		"max_hp": mx, "atk": int(c.atk * p.call(People.power_parts(h)) * atk / 100.0), "def": int(c.def * p.call({"guard": 0.7, "brv": 0.3}) * df / 100.0),
		"cd": maxi(8, roundi(c.cd * (1.0 - (h.attr.agi - 9) * 0.01))), "range": c.range, "move": roundi(c.move * (1.0 + (h.attr.spd - 9) * 0.015)), "res": c.res,
		"skill": c.skill, "skill_name": c.skill_name, "pick": h.aim if h.guild == s.me and h.aim != "auto" else c.pick, "summon": c.get("summon", ""), "traits": tr,
		"crit": roundi(2 + h.attr.crit * 0.8), "evade": roundi(maxf(0, h.attr.evade - 5) * 0.8), "cmp": int(h.attr.cmp) - 9, "dec": int(h.attr.dec) - 9, "pos": int(h.attr.pos) - 9}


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
		chron("전우", "%s, %s. 다섯 번을 함께 살아 돌아왔다. 이제 서로를 전우라 부른다." % [hero(a).name, hero(b).name])


## 자동 편성: 탱커, 치유, 나머지는 강한 순서
## 오늘 이 조건에서 얼마나 쓸모 있는가
func party_score(h: Dictionary, cond: String) -> float:
	var v: float = h.abil - h.fatigue * 0.1
	var c: Dictionary = DB.classes[h.cls]
	if (cond == "flood" and c.range <= 100) or (cond == "dark" and c.range > 100) or (cond == "curse" and c.res == "mana"):
		v -= 8
	return v


func auto_party(cond := "none") -> Array:
	var pool := my_heroes().filter(func(h): return can_go(h) and h.fatigue < 60)
	if pool.size() < PARTY:
		pool = my_heroes().filter(can_go)
	pool.sort_custom(func(a, b): return party_score(a, cond) > party_score(b, cond))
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


## 다음에 치를 경기 번호
func round_no() -> int:
	return mini(ROUNDS, (s.day - 1) / WEEK + 1 + int(s.played and s.day % WEEK == 0))


func season_done() -> bool:
	return s.day > ROUNDS * WEEK or (s.day == ROUNDS * WEEK and s.played)


## 하루를 넘긴다. 리그 경기 날에는 경기를 먼저 치러야 한다.
func next_day() -> bool:
	if s.game_over or is_match_day() or not s.renewals.is_empty() or not Club.waiting(self).is_empty():
		return false
	var md := Club.skill(self, "medic")
	for h in my_heroes():
		var q := 2 if h.traits.has("quickmend") else 1
		h.wound = maxi(0, h.wound - q - (s.fac.clinic + s.day % 2) / 2 - (1 if s.day % 20 < md else 0))
		h.fatigue = maxi(0, h.fatigue - (9 + s.fac.clinic * 2 + md / 5) * q)
	Club.train_day(self)
	Club.daily(self)
	if s.day % WEEK == 0:
		_payday()
	s.day += 1
	s.played = false
	if s.day > YEAR_DAYS:
		_year_end()
	elif s.day % WEEK == 1:
		_refresh_market()
		_refresh_contracts()
	if is_match_day():
		_briefing()
	return true


## 리그 경기 날 아침의 보고
func _briefing() -> void:
	var g: Dictionary = s.guilds[rival()]
	var c := league_contract()
	var top: Dictionary = guild_heroes(g.id)[0]
	for h in guild_heroes(g.id).slice(0, PARTY):
		h.know = maxi(h.get("know", 0), 26 + Club.skill(self, "aide"))
	var d := strength(g.id) - strength(s.me)
	Club.mail(self, "부관", "%d차전 상대: %s" % [round_no(), g.name], "장소는 %s, 조건은 %s입니다. %s\n\n가장 조심할 상대는 %s %s입니다. 우리가 이길 가능성은 %d%%쯤으로 봅니다." % [
		DB.region(c.region).name, DB.world.conditions[c.cond].name, DB.world.conditions[c.cond].tip, DB.classes[top.cls].name, top.name, win_odds(g.id)],
		[{"t": "상대 분석과 편성", "f": "go", "a": "delve"}], false, top.id)


func win_odds(g: int) -> int:
	return clampi(roundi(100.0 / (1.0 + pow(10.0, (strength(g) - strength(s.me) - 3) / 18.0))), 3, 97)


func _payday() -> void:
	s.last_net = net()
	s.gold += s.last_net
	for h in my_heroes():
		h.morale = clampi(h.morale + (-8 if s.gold < 0 else 0), 0, 100)
	Club.weekly(self)
	if s.gold < 0:
		s.debt_weeks += 1
		news("금고가 비었습니다. 적자 %d주째 (%d주가 되면 길드가 문을 닫습니다)" % [s.debt_weeks, DEBT_LIMIT])
		if s.debt_weeks >= DEBT_LIMIT:
			s.game_over = true
			chron("해산", "빚을 갚지 못한 길드는 %d년째 되던 해에 문을 닫았다." % s.year)
	else:
		s.debt_weeks = 0


## 훈련으로 자란다. amount 1이 한 주치 보통 훈련이다.
func train(h: Dictionary, amount: float, group := "") -> void:
	var k: float = 0.0145 * amount * (1.0 + s.fac.yard * 0.25) * (1.0 + Club.skill(self, "coach") * 0.025) * (0.75 + h.hid.prof * 0.023)
	k *= 1.25 if h.age <= 23 else (0.8 if h.age <= 29 else 0.3)
	if h.traits.has("diligent"):
		k *= 1.3
	if h.traits.has("lazy"):
		k *= 0.75
	for m in s.mentors:
		if m.cls == h.cls:
			k *= 1.15
			break
	var mt := hero(h.mentor)
	if not mt.is_empty() and mt.id != h.id:
		k *= 1.0 + 0.012 * (mt.attr.ldr + mt.hid.prof) * (1.0 if mt.cls == h.cls else (0.6 if People.role(mt) == People.role(h) else 0.3))
	People.grow(h, (h.pot - h.abil) * k, group)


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
		g.form = []


func div_guilds(d: int) -> Array:
	return s.guilds.filter(func(g): return g.div == d)


func table(d: int) -> Array:
	var a := div_guilds(d)
	var st := {}
	for g in a:
		st[g.id] = strength(g.id)
	a.sort_custom(func(x, y): return x.pts > y.pts if x.pts != y.pts else st[x.id] > st[y.id])
	return a


## 자기 부에서 몇 위인지
func rank(g: Dictionary) -> int:
	return table(g.div).find(g) + 1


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
			win.form.append(true)
			lose.form.append(false)
			for g in [win, lose]:
				if not g.mine:
					_rate_rival(g, g == win)
	s.played = true
	s.fame += 3 if won else 0
	news("%d차전 %s: %s전" % [r + 1, "승리" if won else "패배", s.guilds[opp].name])
	var up := strength(opp) - strength(s.me)
	Club.conf(self, "rank", clampf(6 + up * 0.35, 3, 12) if won else -clampf(5 - up * 0.35, 1.5, 10))
	s.cohesion = clampf(s.cohesion + (2.5 if won else -1.5), 0, 100)


## 우리가 보지 않은 경기의 평점과 처치 수
func _rate_rival(g: Dictionary, won: bool) -> void:
	var avg := strength(g.id)
	for h in guild_heroes(g.id).slice(0, PARTY):
		var r := clampf(6.7 + (0.45 if won else -0.35) + (h.abil - avg) * 0.045 + rng.randfn() * 0.42, 4.2, 9.8)
		var k := rng.randi_range(0, 4) if People.role(h) in ["melee", "ranged", "magic"] else rng.randi_range(0, 1)
		h.season.apps += 1
		h.season.sum += r
		h.season.kills += k
		h.season.mvp += int(r > 8.0)
		h.ratings = (h.ratings + [snappedf(r, 0.1)]).slice(-10)


## 우리 부의 개인 순위. key: rate / kills
func leaders(d: int, key: String, n := 6) -> Array:
	var need := maxi(1, me().w + me().l - 2) / 2
	var a := []
	for g in div_guilds(d):
		for h in guild_heroes(g.id):
			if h.season.apps > 0 and (key != "rate" or h.season.apps >= need):
				a.append([h, h.season.sum / h.season.apps if key == "rate" else float(h.season.kills)])
	a.sort_custom(func(x, y): return x[1] > y[1] if x[1] != y[1] else x[0].id < y[0].id)
	return a.slice(0, n)


func _year_end() -> void:
	var d: int = me().div
	var rank := table(d).find(me()) + 1
	var goals := Club.year_end(self)
	s.history.append({"year": s.year, "div": d, "rank": rank, "w": me().w, "l": me().l, "goals": goals, "dead": s.year_log.dead, "best": _best_of_year()})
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
	_close_season()
	s.year += 1
	s.day = 1
	_age_everyone()
	_new_schedule()
	Club.set_goals(self)
	_aspirants()
	_refresh_market()
	_refresh_contracts()


func _best_of_year() -> Dictionary:
	var best := {}
	for h in my_heroes():
		if h.season.apps >= 3 and (best.is_empty() or h.season.sum / h.season.apps > best.rate):
			best = {"name": h.name, "cls": h.cls, "rate": snappedf(h.season.sum / h.season.apps, 0.01), "apps": h.season.apps}
	return best


## 한 해의 기록을 경력으로 옮긴다.
func _close_season() -> void:
	for h in s.heroes.values():
		if h.season.apps > 0:
			h.past.append({"year": s.year, "guild": s.guilds[h.guild].name, "div": s.guilds[h.guild].div, "apps": h.season.apps, "rate": snappedf(h.season.sum / h.season.apps, 0.01),
				"kills": h.season.kills, "mvp": h.season.mvp, "abil": int(h.abil)})
			h.past = h.past.slice(-12)
		h.season = _blank()
		h.attr0 = h.attr.duplicate()


## 해마다 봄에 견습생이 문을 두드린다.
func _aspirants() -> void:
	var n := 2 + int(s.fac.yard >= 2) + int(s.fac.scout >= 2)
	var out := []
	for i in n:
		var c: Dictionary = DB.class_list[rng.randi() % DB.class_list.size()]
		var h := make_hero(c.id, maxf(8, TIER_ABIL[me().div] * 0.55 + rng.randi_range(-4, 5)), -1)
		h.age = rng.randi_range(15, 17)
		h.pot = clampf(h.abil + rng.randi_range(14, 38) + s.fac.yard * 2 + (22 if rng.randi() % 100 < 6 else 0), h.abil, 99)
		h.origin = "견습생"
		h.squad = "young"
		h.know = 45
		h.wage = maxi(4, fair_wage(h) * 7 / 10)
		s.market.push_front(h)
		out.append("%s, %d살 %s" % [h.name, h.age, DB.classes[h.cls].name])
	Club.mail(self, "교관" if Club.skill(self, "coach") else "부관", "올해의 견습생", "%s.\n\n영입비 없이 서약만으로 데려올 수 있습니다. 한 주가 지나면 다른 길드로 갑니다." % "\n".join(out), [{"t": "견습생 보기", "f": "go", "a": "market"}])


func _age_everyone() -> void:
	for h in s.heroes.values():
		h.age += 1
		if h.age >= 33:
			People.decline(h, rng.randf_range(0.16, 0.4) * (h.age - 31))
			h.pot = maxf(h.abil, h.pot - 2)
		var retire: bool = h.age >= 35 and rng.randi() % 100 < (h.age - 34) * 22
		if h.guild != s.me:
			if retire:
				s.heroes.erase(h.id)
				_replace_rival(h)
			else:
				var a := minf(h.pot, h.abil + (h.pot - h.abil) * 0.28)
				# 부 수준에 맞게 천천히 끌려간다 (승강한 길드의 전력 조정)
				People.fit(h, clampf(lerpf(a, TIER_ABIL[s.guilds[h.guild].div] + s.guilds[h.guild].edge, 0.35), 8, 97))
				h.pot = maxf(h.pot, h.abil)
			continue
		if retire:
			_retire(h)
			continue
		h.contract -= 1
		if h.contract <= 0:
			s.renewals.append({"id": h.id})


func _replace_rival(old: Dictionary) -> void:
	var g: Dictionary = s.guilds[old.guild]
	var h := _add_hero(_class_of(DB.classes[old.cls].role), TIER_ABIL[g.div] + g.edge + rng.randi_range(-8, 4), g.id)
	h.age = rng.randi_range(18, 24)


## 영웅이 떠난 길드의 빈자리를 채운다.
func refill(g: int, old: Dictionary) -> void:
	_replace_rival({"guild": g, "cls": old.cls})


func _retire(h: Dictionary) -> void:
	remove_hero(h)
	s.mentors.append({"name": h.name, "cls": h.cls, "abil": int(h.peak), "year": s.year})
	chron("은퇴", "%s, %s. %d살에 무기를 내려놓았다. 이제 후배들을 가르친다." % [h.name, DB.classes[h.cls].name, h.age])
	var r := People.role(h)
	var seat: String = "medic" if r in ["healer", "support"] else ("coach" if r in ["tank", "melee"] else "scout")
	var x := Club.make_staff(self, seat, 2)
	x.name = h.name
	x.age = h.age
	x.skill = clampi(int((h.attr.ldr + h.attr.dec) / 2.0 + 4), 5, 20)
	x.wage = maxi(4, x.wage * 3 / 4)
	x.past = "전 %s, 원정 %d번" % [DB.classes[h.cls].name, h.stats.delves]
	x.year = s.year
	s.staff_pool.push_front(x)
	Club.mail(self, h.name, "이제 내려놓을 때가 되었습니다", "손이 예전 같지 않습니다. 그래도 아는 것은 남았습니다. 원하신다면 %s 자리에서 길드를 돕겠습니다." % DB.manage.staff[seat].name, [{"t": "참모 보기", "f": "go", "a": "guild"}])
	s.heir = {"cls": h.cls, "name": h.name}


# ---------- 계약 ----------

func ask_wage(h: Dictionary) -> int:
	var k := 1.0
	if h.morale < 40:
		k = 1.25
	elif h.morale >= 80:
		k = 0.92
	return maxi(5, int(fair_wage(h) * k))


func release(h: Dictionary) -> void:
	remove_hero(h)
	chron("작별", "%s 길드를 떠났다. 원정 %d번을 함께했다." % [DB.j(h.name, "이/가"), h.stats.delves])


## 다른 길드에 보낸다.
func sell_hero(h: Dictionary, to: int, fee_: int) -> void:
	var rk := People.rank_of(self, h)
	remove_hero(h)
	s.gold += fee_
	h.guild = to
	h.know = 100
	h.contract = 3
	h.squad = "first"
	h.listed = false
	var out: Dictionary = guild_heroes(to)[-1]
	s.heroes.erase(out.id)
	s.heroes[h.id] = h
	s.cohesion = clampf(s.cohesion - (8 if rk <= 1 else 3), 0, 100)
	for o in my_heroes():
		if bond(o.id, h.id) >= 5 or rk == 0:
			o.morale = maxi(0, o.morale - 10)
	Club.conf(self, "moves", 3 if fee_ >= price(h) else -2)
	chron("이적", "%s %s 떠났다. 이적료 %d골드." % [DB.j(h.name, "이/가"), DB.j(s.guilds[to].name, "으로/로"), fee_])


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
		h.know = clampi(rng.randi_range(25, 50) + s.fac.scout * 6 + Club.skill(self, "scout"), 0, 90)
		h.squad = "first"
		s.market.append(h)
	if s.has("heir"):
		var h := make_hero(s.heir.cls, base - 6, -1)
		h.age = 17
		h.pot = clampf(h.abil + 40, h.abil, 99)
		h.origin = "%s의 제자" % s.heir.name
		s.market.push_front(h)
		s.erase("heir")


func fee(h: Dictionary) -> int:
	if h.origin == "견습생":
		return 0
	return int((fair_wage(h) * 5 + maxf(0, h.pot - h.abil) * 2) * (1.0 - Club.skill(self, "quarter") * 0.009))


## 다른 길드와 주고받을 때의 값
func price(h: Dictionary) -> int:
	var k := 1.55 + 0.2 * mini(3, h.contract)
	if h.age >= 30:
		k *= maxf(0.3, 1.0 - (h.age - 29) * 0.16)
	return maxi(20, int((fair_wage(h) * 5 + maxf(0, h.pot - h.abil) * 5) * k))


## 우리 길드, 다른 길드, 영입 후보를 모두 뒤져 찾는다.
func find(id: int) -> Dictionary:
	if s.heroes.has(id):
		return s.heroes[id]
	for h in s.market:
		if h.id == id:
			return h
	return {}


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
	it.price = [25, 70, 180, 500][r] * (100 + Club.skill(self, "quarter")) / 100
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
	s.promises = s.promises.filter(func(x): return x.id != h.id)
	for o in my_heroes():
		if o.mentor == h.id:
			o.mentor = -1
	if s.captain == h.id:
		s.captain = -1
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
			"gold": int(78 * pow(1.29, danger - 1)), "seed": rng.randi(), "done": false})


## 위험도에 알맞은 능력
static func suggested(danger: int) -> int:
	return 12 + danger * 8


func _check_goal(h: Dictionary) -> void:
	var g: Dictionary = DB.world.goals[h.goal]
	if not h.goal_done and h.stats[g.stat] >= g.need:
		h.goal_done = true
		h.pot = minf(99, h.pot + 6)
		h.morale = mini(100, h.morale + 25)
		chron("소원", "%s 평생의 소원을 이뤘다. %s." % [DB.j(h.name, "이/가"), g.name])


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
		return ["길드가 문을 닫았습니다. 연대기에 지난 이야기가 남아 있습니다", "chronicle"]
	if not s.renewals.is_empty():
		return ["서약이 끝난 단원 %d명과 재계약을 정해야 합니다" % s.renewals.size(), "squad"]
	if not Club.waiting(self).is_empty():
		return ["답을 기다리는 편지가 %d통 있습니다" % Club.waiting(self).size(), "inbox"]
	if is_match_day():
		return ["오늘은 리그 %d차전입니다. 편성을 마치고 출전하세요" % round_no(), "delve"]
	if my_heroes().filter(can_go).size() < PARTY:
		return ["나갈 수 있는 단원이 4명보다 적습니다", "market"]
	var fit := my_heroes().filter(func(h): return can_go(h) and h.fatigue < 40).size()
	if fit >= PARTY and s.contracts.any(func(c): return not c.done):
		return ["원정에 나설 수 있는 단원이 %d명입니다" % fit, "delve"]
	return ["단원들이 쉬고 있습니다. 하루를 넘기세요", ""]


func _pick(a: Array) -> Variant:
	return a[rng.randi() % a.size()]


func _shuffle(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var t: Variant = a[i]
		a[i] = a[j]
		a[j] = t
