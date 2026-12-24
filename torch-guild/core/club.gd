class_name Club
## 길드 운영: 업무함, 참모, 후원자, 정찰, 이적 제안, 약속, 대화, 주간 훈련.

const CONF := {"rank": "성적", "deeds": "원정", "money": "재정", "people": "단원", "moves": "영입"}
const CONF_W := {"rank": 0.38, "deeds": 0.18, "money": 0.18, "people": 0.16, "moves": 0.1}


static func skill(w: World, seat: String) -> int:
	return 0 if w.s.staff[seat] == null else int(w.s.staff[seat].skill)


# ---------- 업무함 ----------

static func mail(w: World, from: String, title: String, body: String, acts := [], need := false, id := -1) -> void:
	w.s.inbox.push_front({"no": w.s.mail_no, "year": w.s.year, "day": w.s.day, "from": from, "title": title, "body": body, "acts": acts,
		"need": need, "read": false, "hero": id, "done": ""})
	w.s.mail_no += 1
	var keep: Array = w.s.inbox.filter(func(m): return m.need)
	while w.s.inbox.size() > 40 + keep.size():
		for i in range(w.s.inbox.size() - 1, -1, -1):
			if not w.s.inbox[i].need:
				w.s.inbox.remove_at(i)
				break


static func waiting(w: World) -> Array:
	return w.s.inbox.filter(func(m): return m.need)


## 편지에 답한다. 돌려주는 문장은 그 결과다.
static func respond(w: World, m: Dictionary, i: int) -> String:
	var a: Dictionary = m.acts[i]
	var h := w.hero(m.hero)
	m.need = false
	m.acts = []
	var out := ""
	if h.is_empty() and a.f in ["promise", "soothe", "refuse", "sell", "raise", "keep"]:
		m.done = "이미 길드에 없는 단원입니다."
		return m.done
	match a.f:
		"promise":
			w.s.promises.append({"id": h.id, "need": 2, "have": 0, "due": w.today() + 21})
			h.trust = mini(100, h.trust + 5)
			h.morale = mini(100, h.morale + 5)
			out = "21일 안에 두 번 출전시키겠다고 약속했습니다. 어기면 크게 실망합니다."
		"soothe":
			var ok: bool = w.rng.randi_range(1, 100) <= clampi(30 + h.trust / 2 + (h.hid.temp - 10) * 2, 10, 90)
			h.trust = clampi(h.trust + (3 if ok else -6), 0, 100)
			h.morale = clampi(h.morale + (4 if ok else -6), 0, 100)
			out = ("%s 고개를 끄덕였습니다. 당분간은 기다리겠다고 합니다." if ok else "%s 말없이 자리를 떴습니다.") % DB.j(h.short, "은/는")
		"refuse":
			h.trust = maxi(0, h.trust - 12)
			h.morale = maxi(0, h.morale - 12)
			out = "%s 문을 세게 닫고 나갔습니다." % DB.j(h.short, "이/가")
		"sell", "raise":
			var fee: int = a.fee
			if a.f == "raise":
				if w.rng.randi() % 100 < 45:
					fee = fee * 125 / 100
					out = "상대가 받아들였습니다. "
				else:
					m.done = "상대가 제안을 거두었습니다."
					return m.done
			out += "%s %s 떠났습니다. 이적료 %d골드를 받았습니다." % [DB.j(h.name, "이/가"), DB.j(w.s.guilds[a.to].name, "으로/로"), fee]
			w.sell_hero(h, a.to, fee)
		"keep":
			var hurt: bool = h.hid.amb >= 14 and w.s.guilds[a.to].div < w.me().div
			h.trust = clampi(h.trust + (-6 if hurt else 3), 0, 100)
			out = "더 큰 길드로 갈 기회를 막았다고 느낍니다." if hurt else "남아 달라는 말에 마음이 놓인 듯합니다."
		"hall":
			out = _hall_fx(w, a.fx, m.get("a", -1), m.get("b", -1))
		_:
			out = ""
	m.done = out
	return out


# ---------- 날마다 ----------

static func daily(w: World) -> void:
	var s := w.s
	for p in s.promises.duplicate():
		if w.today() > p.due or w.hero(p.id).is_empty():
			s.promises.erase(p)
			var h := w.hero(p.id)
			if not h.is_empty():
				h.word = maxi(-2, h.get("word", 0) - 2)
				h.trust = maxi(0, h.trust - 18)
				h.morale = maxi(0, h.morale - 14)
				mail(w, h.name, "약속은 지켜지지 않았습니다", "21일을 기다렸습니다. 그동안 저를 부르신 적은 %d번입니다. 이제는 말씀을 믿기 어렵습니다." % p.have, [], false, h.id)
	for id in s.scouting.duplicate():
		var h: Dictionary = w.find(id)
		if h.is_empty() or h.guild == s.me:
			s.scouting.erase(id)
			continue
		h.know = mini(100, h.get("know", 0) + 9 + skill(w, "scout") * 6 / 5)
		if h.know >= 100:
			s.scouting.erase(id)
			var rep := People.report(w, h)
			mail(w, "정찰대", "정찰 보고: %s, 추천 %s" % [h.name, People.grade(w, h)], "%s, %d살. %s 성격입니다.\n\n%s" % [DB.classes[h.cls].name, h.age, People.personality(h),
				"\n".join(rep.map(func(x): return ("+ " if x[1] else "- ") + x[0]))], [{"t": "영웅 보기", "f": "see", "id": h.id}], false, h.id)
	for h in w.my_heroes():
		h.away = maxi(0, h.get("away", 0) - 1)


static func slots(w: World) -> int:
	return 1 + skill(w, "scout") / 6 + w.s.fac.scout / 2


static func scout(w: World, h: Dictionary) -> String:
	if w.s.scouting.has(h.id):
		w.s.scouting.erase(h.id)
		return "정찰을 멈췄습니다."
	if w.s.scouting.size() >= slots(w):
		return "정찰대가 모두 나가 있습니다. 동시에 %d명까지 살핍니다." % slots(w)
	w.s.scouting.append(h.id)
	return "%s 살피기 시작했습니다." % DB.j(h.short, "을/를")


## 오늘의 훈련을 모두에게 적용한다.
static func train_day(w: World) -> void:
	var s := w.s
	var d: int = (s.day - 1) % World.WEEK
	if d >= 6:
		return
	var se: Dictionary = DB.manage.sessions[s.week[d]]
	s.fam[s.plan] = minf(100, s.fam[s.plan] + se.fam * (1.0 + skill(w, "aide") / 40.0))
	s.cohesion = minf(100, s.cohesion + se.coh * (1.0 + skill(w, "aide") / 40.0))
	for h in w.my_heroes():
		if h.wound > 0 or h.get("away", 0) > 0:
			continue
		var ld: Dictionary = DB.manage.loads[h.get("load", "normal")]
		h.fatigue = clampi(h.fatigue + int(se.load * ld.load if se.load > 0 else se.load), 0, 100)
		if s.week[d] == "bond":
			h.morale = mini(100, h.morale + 1)
		if se.grow > 0:
			var g: String = se.group
			if h.get("focus", "auto") != "auto" and g != "all":
				g = h.focus if (s.day + h.id) % 2 else g
			w.train(h, se.grow * ld.grow / 3.5, g)
		var p: float = se.risk * ld.load * 0.1 * (0.4 + h.fatigue / 55.0) * h.hid.inj / 10.0 * (1.0 - skill(w, "medic") * 0.018)
		if w.rng.randf() * 100 < p:
			h.wound = w.rng.randi_range(3, 9)
			s.party.erase(h.id)
			mail(w, "의무실", "%s 훈련 중에 다쳤습니다" % DB.j(h.name, "이/가"), "%s 중에 몸을 상했습니다. %d일 동안 쉬어야 합니다. 피로가 높은 단원에게 혹독한 훈련을 시키면 이런 일이 잦아집니다." % [se.name, h.wound], [], false, h.id)


# ---------- 주마다 ----------

static func weekly(w: World) -> void:
	var s := w.s
	_coach_report(w)
	_complaints(w)
	_bids(w)
	_hall(w)
	refresh_staff(w)
	# 좋은 분위기도 나쁜 분위기도 그대로 머물지 않는다
	s.cohesion = lerpf(s.cohesion, 42.0, 0.15)
	for k in s.fam:
		s.fam[k] = lerpf(s.fam[k], 20.0, 0.0 if k == s.plan else 0.06)
	for h in w.my_heroes():
		h.trust = roundi(lerpf(h.trust, 55.0, 0.07))
		h.morale = roundi(lerpf(h.morale, 60.0, 0.16))
	conf(w, "money", 1.0 if s.gold > 0 and s.last_net >= 0 else (-1.0 if s.gold > 0 else -7.0))
	for h in w.my_heroes():
		h.get_or_add("curve", []).append(snappedf(h.abil, 0.1))
		if h.curve.size() > 64:
			h.curve.pop_front()
	if s.day == 28:
		for h in w.my_heroes():
			h.attr0 = h.attr.duplicate()
		var end: Array = w.my_heroes().filter(func(h): return h.contract == 1)
		if not end.is_empty():
			mail(w, "부관", "올해로 서약이 끝나는 단원", "%s. 해가 바뀌기 전에 재계약하면 더 순조롭습니다. 다른 길드도 이 명단을 보고 있습니다." % ", ".join(end.map(func(h): return h.name)), [{"t": "선수단 보기", "f": "go", "a": "squad"}])
	if s.day % 28 == 0:
		_review(w)


static func _coach_report(w: World) -> void:
	var up := []
	for h in w.my_heroes():
		var c: Array = h.get("curve", [])
		if c.size():
			up.append([h.abil - c[-1], h])
	up.sort_custom(func(a, b): return a[0] > b[0])
	if up.is_empty() or up[0][0] < 0.35:
		return
	if w.s.day % 14:
		return
	var best: Dictionary = up[0][1]
	mail(w, "교관" if skill(w, "coach") else "부관", "훈련 보고", "이번 주에 가장 많이 자란 단원은 %s입니다. 능력이 %.1f 올랐습니다.\n지금 길드의 결속은 %d, %s 작전 숙련은 %d입니다." % [
		best.name, up[0][0], w.s.cohesion, DB.world.plans[w.s.plan].name, w.s.fam[w.s.plan]], [{"t": "훈련 계획 보기", "f": "go", "a": "training"}], false, best.id)


static func _complaints(w: World) -> void:
	for h in w.my_heroes():
		if w.s.promises.any(func(p): return p.id == h.id) or w.today() < h.get("quiet", 0) or h.wound > 0:
			continue
		if People.moods(w, h)[0][1] == -2:
			h.quiet = w.today() + 21
			var rk := People.rank_of(w, h)
			mail(w, h.name, "제 자리가 어디인지 묻고 싶습니다", "%s 자리를 약속받고 서약했습니다. 그런데 최근 출전은 %d%%입니다.%s" % [DB.manage.squad[h.squad].name, maxf(0, People.share(w, h)) * 100,
				" 이 길드에서 제 말을 듣는 사람이 적지 않다는 것도 아실 겁니다." if rk <= 1 else ""],
				[{"t": "21일 안에 두 번 내보내겠다고 약속한다", "f": "promise"}, {"t": "때가 온다고 달랜다", "f": "soothe"}, {"t": "실력으로 증명하라고 한다", "f": "refuse"}], true, h.id)
			return


static func _bids(w: World) -> void:
	var s := w.s
	if w.my_heroes().size() <= World.PARTY + 1:
		return
	for h in w.my_heroes():
		var listed: bool = h.get("listed", false)
		var chance := 60 if listed else (5 if h.abil >= w.strength(s.me) - 2 else 2)
		if w.today() < h.get("bid", 0) or w.rng.randi() % 100 >= chance:
			continue
		var pool: Array = s.guilds.filter(func(g): return not g.mine and absf(World.TIER_ABIL[g.div] - h.abil) < 14)
		if pool.is_empty():
			continue
		var g: Dictionary = pool[w.rng.randi() % pool.size()]
		var fee := int(w.price(h) * (w.rng.randf_range(0.55, 0.8) if listed else w.rng.randf_range(0.75, 1.15)))
		h.bid = w.today() + 28
		mail(w, g.name, "%s 데려가고 싶습니다" % DB.j(h.name, "을/를"), "%d부의 %s에서 이적료 %d골드를 제안했습니다. 부관은 %d골드쯤이 제값이라고 봅니다." % [g.div, g.name, fee, w.price(h) * 0.8],
			[{"t": "받아들인다 (+%d골드)" % fee, "f": "sell", "to": g.id, "fee": fee}, {"t": "4분의 1을 더 부른다", "f": "raise", "to": g.id, "fee": fee}, {"t": "거절한다", "f": "keep", "to": g.id}], true, h.id)
		return


static func _hall(w: World) -> void:
	if w.rng.randi() % 100 >= 42:
		return
	var hs := w.my_heroes().filter(func(h): return h.get("away", 0) == 0 and h.wound == 0)
	if hs.size() < 5:
		return
	var pool: Array = DB.manage.hall.filter(func(e): return not w.s.seen.has(e.id) and (e.get("need", "") != "grave" or w.s.graves.size() >= 2))
	if pool.is_empty():
		w.s.seen = []
		return
	var e: Dictionary = pool[w.rng.randi() % pool.size()]
	w.s.seen.append(e.id)
	var a: Dictionary = hs[w.rng.randi() % hs.size()]
	var b: Dictionary = hs[w.rng.randi() % hs.size()]
	while b.id == a.id:
		b = hs[w.rng.randi() % hs.size()]
	if e.id == "rookie" and b.abil > a.abil:
		var t := a
		a = b
		b = t
	var put := func(t: String) -> String:
		return t.format({"a": a.short, "b": b.short, "a_이": DB.j(a.short, "이/가"), "a_을": DB.j(a.short, "을/를"), "a_은": DB.j(a.short, "은/는"), "b_이": DB.j(b.short, "이/가"), "b_을": DB.j(b.short, "을/를")})
	mail(w, "길드 회관", e.title, put.call(e.text), e.choices.map(func(c): return {"t": put.call(c.t) + fx_text(c.fx), "f": "hall", "fx": c.fx}), true, a.id)
	w.s.inbox[0].a = a.id
	w.s.inbox[0].b = b.id


static func fx_text(fx: Dictionary) -> String:
	return " (%d골드)" % -fx.gold if fx.get("gold", 0) < 0 else ""


static func _hall_fx(w: World, fx: Dictionary, ia: int, ib: int) -> String:
	var out := []
	var who := {"a": w.hero(ia), "b": w.hero(ib)}
	for k in fx:
		var v: Variant = fx[k]
		if k in ["a_trust", "b_trust", "a_morale", "b_morale", "a_away", "a_fatigue", "a_grow", "b_grow"]:
			var h: Dictionary = who[k[0]]
			if h.is_empty():
				continue
			match k.substr(2):
				"trust":
					h.trust = clampi(h.trust + v, 0, 100)
					out.append("%s의 신뢰 %+d" % [h.short, v])
				"morale":
					h.morale = clampi(h.morale + v, 0, 100)
					out.append("%s의 사기 %+d" % [h.short, v])
				"away":
					h.away = v
					w.s.party.erase(h.id)
					out.append("%s %d일 자리를 비움" % [h.short, v])
				"fatigue":
					h.fatigue = clampi(h.fatigue + v, 0, 100)
				"grow":
					People.grow(h, minf(v, h.pot - h.abil), "")
					out.append("%s의 능력 %+.1f" % [h.short, v])
			continue
		match k:
			"all_morale", "all_fatigue":
				var f: String = k.substr(4)
				for h in w.my_heroes():
					h[f] = clampi(h[f] + v, 0, 100)
				out.append("모두의 %s %+d" % ["사기" if f == "morale" else "피로", v])
			"gold":
				w.s.gold += v
				out.append("골드 %+d" % v)
			"fame":
				w.s.fame = maxi(0, w.s.fame + v)
				out.append("명성 %+d" % v)
			"coh":
				w.s.cohesion = clampf(w.s.cohesion + v, 0, 100)
				out.append("결속 %+d" % v)
			"bond":
				for i in v:
					if not who.a.is_empty() and not who.b.is_empty():
						w.add_bond(ia, ib)
			"item":
				w.s.items.append(w.make_item(v))
				out.append("%s 얻음" % w.s.items[-1].name)
	return ", ".join(out) if out.size() else "아무 일도 없었습니다."


# ---------- 참모 ----------

static func make_staff(w: World, seat: String, lift := 0) -> Dictionary:
	var lv: int = 4 + (World.DIVISIONS - w.me().div) * 3
	var sk := clampi(lv + lift + w.rng.randi_range(-2, 4), 2, 20)
	w.s.next_id += 1
	return {"id": w.s.next_id, "name": w.new_name(), "seat": seat, "skill": sk, "wage": 4 + int(pow(sk, 1.45) * 0.55), "age": w.rng.randi_range(38, 66), "past": ""}


static func refresh_staff(w: World) -> void:
	var seats: Array = DB.manage.staff.keys()
	w.s.staff_pool = w.s.staff_pool.filter(func(x): return x.past != "" and w.s.year - x.get("year", 0) <= 1)
	for i in 4:
		w.s.staff_pool.append(make_staff(w, seats[(w.today() / 7 + i) % seats.size()]))


static func hire(w: World, x: Dictionary) -> String:
	var cost: int = x.wage * 4
	if w.s.gold < cost:
		return "골드가 모자랍니다."
	w.s.gold -= cost
	w.s.staff[x.seat] = x
	w.s.staff_pool.erase(x)
	w.chron("참모", "%s %s 자리에 앉았다." % [DB.j(x.name, "이/가"), DB.manage.staff[x.seat].name])
	return ""


static func staff_pay(w: World) -> int:
	var t := 0
	for k in w.s.staff:
		if w.s.staff[k] != null:
			t += w.s.staff[k].wage
	return t


# ---------- 후원자 ----------

static func new_patron(w: World, mult := 1.0) -> void:
	var pool: Array = DB.manage.patrons.filter(func(p): return p.house != w.s.patron.get("house", ""))
	var p: Dictionary = pool[w.rng.randi() % pool.size()]
	w.s.patron = {"house": p.house, "ideal": p.ideal, "word": p.word, "mult": mult, "since": w.s.year, "last": 0.0,
		"conf": {"rank": 58.0, "deeds": 58.0, "money": 58.0, "people": 62.0, "moves": 55.0}, "goals": []}
	set_goals(w)


## 올해의 과제: 꼭 이뤄야 할 순위 하나, 후원자의 뜻에 맞는 과제 하나, 바람 하나
static func set_goals(w: World) -> void:
	var g: Dictionary = w.me()
	var t := w.div_guilds(g.div)
	t.sort_custom(func(a, b): return w.strength(a.id) > w.strength(b.id))
	var want := clampi(t.find(g) + 1 + (0 if w.s.patron.ideal == "glory" else 1), 1, 6)
	var extra: Dictionary = {
		"glory": {"kind": "wins", "need": 4, "text": "리그에서 4승 이상"},
		"mercy": {"kind": "alive", "need": 1, "text": "목숨을 잃는 단원 1명 이하"},
		"coin": {"kind": "gold", "need": 400 + (World.DIVISIONS - g.div) * 500, "text": "해가 끝날 때 금고에 %d골드 이상" % (400 + (World.DIVISIONS - g.div) * 500)},
		"youth": {"kind": "young", "need": 2, "text": "23살 이하 단원 2명을 능력 +6 이상 키우기"},
		"hunt": {"kind": "boss", "need": 4, "text": "우두머리 4마리 토벌"}}[w.s.patron.ideal]
	w.s.patron.goals = [{"kind": "rank", "need": want, "text": "%d부 리그 %d위 이상" % [g.div, want], "grade": "필수"}, extra.merged({"grade": "기대"}), {"kind": "clear", "need": 5, "text": "원정 5번 성공", "grade": "바람"}]
	for h in w.my_heroes():
		h.year_abil = h.abil
	w.s.year_log = {"dead": 0, "boss": 0, "clear": 0}


## [지금 값, 이뤘는가]
static func goal_now(w: World, g: Dictionary) -> Array:
	match g.kind:
		"rank":
			var r := w.rank(w.me())
			return ["%d위" % r, r <= g.need]
		"wins":
			return ["%d승" % w.me().w, w.me().w >= g.need]
		"alive":
			return ["%d명" % w.s.year_log.dead, w.s.year_log.dead <= g.need]
		"gold":
			return ["%d골드" % w.s.gold, w.s.gold >= g.need]
		"young":
			var n := w.my_heroes().filter(func(h): return h.age <= 23 and h.abil - h.get("year_abil", h.abil) >= 6).size()
			return ["%d명" % n, n >= g.need]
		"boss":
			return ["%d마리" % w.s.year_log.boss, w.s.year_log.boss >= g.need]
	return ["%d번" % w.s.year_log.clear, w.s.year_log.clear >= g.need]


static func conf(w: World, part: String, d: float) -> void:
	w.s.patron.conf[part] = clampf(w.s.patron.conf[part] + d, 0, 100)


static func trust_total(w: World) -> float:
	var t := 0.0
	for k in CONF_W:
		t += w.s.patron.conf[k] * CONF_W[k]
	return t


static func letter(v: float) -> String:
	for x in [[90, "A+"], [82, "A"], [75, "A-"], [68, "B+"], [60, "B"], [53, "B-"], [45, "C+"], [37, "C"], [29, "D"]]:
		if v >= x[0]:
			return x[1]
	return "F"


static func safe_word(v: float) -> String:
	for x in [[82, "흔들림 없음"], [68, "매우 안정"], [56, "안정"], [44, "지켜보는 중"], [32, "불안"], [22, "매우 불안"]]:
		if v >= x[0]:
			return x[1]
	return "위태로움"


static func _review(w: World) -> void:
	var p: Dictionary = w.s.patron
	var t := trust_total(w)
	var lines := []
	for k in CONF:
		lines.append("%s %s" % [CONF[k], letter(p.conf[k])])
	var word := "우리의 선택이 틀리지 않았소." if t >= 68 else ("아직은 지켜보겠소." if t >= 44 else "인내에도 끝이 있소.")
	mail(w, p.house, "후원자의 평가: %s" % letter(t), "\"%s\"\n\n%s\n\n길드장의 자리: %s" % [word, " · ".join(lines), safe_word(t)], [{"t": "후원자 보기", "f": "go", "a": "guild"}])
	if t < 24 and w.s.year > 1:
		var old: String = p.house
		new_patron(w, maxf(0.7, p.mult - 0.15))
		w.chron("결별", "%s 후원을 거두었다. %s 그 자리를 이었다." % [DB.j(old, "이/가"), DB.j(w.s.patron.house, "이/가")])
		mail(w, w.s.patron.house, "새 후원자가 나섰습니다", "%s 등을 돌렸고, 우리가 그 자리를 이었소. 후원금은 전보다 적을 것이오. 값을 올리고 싶다면 결과로 말하시오." % DB.j(old, "이/가"), [{"t": "과제 보기", "f": "go", "a": "guild"}])


static func year_end(w: World) -> Array:
	var p: Dictionary = w.s.patron
	var out := []
	for g in p.goals:
		var n := goal_now(w, g)
		out.append([g.text, n[0], n[1], g.grade])
		var k: float = {"필수": 1.0, "기대": 0.7, "바람": 0.35}[g.grade]
		conf(w, "rank" if g.kind in ["rank", "wins"] else ("money" if g.kind == "gold" else ("people" if g.kind in ["alive", "young"] else "deeds")), (16.0 if n[1] else -20.0) * k)
	if out[0][2] and out[1][2] and trust_total(w) >= 62:
		p.mult = minf(1.8, p.mult + 0.12)
		w.chron("후원", "%s 후원금을 올렸다." % DB.j(p.house, "이/가"))
	for k in p.conf:
		p.conf[k] = lerpf(p.conf[k], 58.0, 0.25)
	return out


# ---------- 대화 ----------

## 한 사람과의 대화. [글자, 할 일] 목록
static func talks(w: World, h: Dictionary) -> Array:
	return [["최근 활약을 칭찬한다", "praise"], ["부진을 지적한다", "scold"], ["훈련 태도를 이야기한다", "work"], ["며칠 쉬라고 권한다", "rest"]]


static func talk(w: World, h: Dictionary, what: String) -> String:
	if w.today() < h.get("talked", 0):
		return "얼마 전에 이야기했습니다. %d일 뒤에 다시 부르세요." % (h.talked - w.today())
	h.talked = w.today() + 10
	var f := People.form(h, 3)
	var t := 0
	var m := 0
	var say := ""
	var who := DB.j(h.short, "은/는")
	match what:
		"praise":
			if f >= 7.0:
				t = 4
				m = 9
				say = "%s 짧게 웃었습니다. \"봐 주는 사람이 있다면 더 할 수 있습니다.\"" % who
			elif f > 0 and f < 6.4:
				t = -4
				say = "%s 고개를 갸웃했습니다. 빈말로 들린 모양입니다." % who
			else:
				t = 1
				m = 3
				say = "%s 감사하다고 말했습니다." % who
		"scold":
			if f > 0 and f < 6.5:
				if h.hid.prof >= 10 and h.hid.temp >= 7:
					t = 2
					m = 5
					say = "%s 입술을 깨물었습니다. \"다음에는 다를 겁니다.\"" % who
				else:
					t = -8
					m = -10
					say = "%s 의자를 밀치고 일어났습니다." % who
			else:
				t = -9
				m = -8
				say = "%s 억울해합니다. 지적받을 일을 한 적이 없다고 합니다." % who
		"work":
			if h.hid.prof >= 12:
				t = 3
				m = 4
				h.hid.prof = mini(20, h.hid.prof + 1)
				say = "%s 새벽 훈련을 스스로 늘리겠다고 합니다." % who
			elif w.rng.randi() % 100 < 45 + h.trust / 4:
				h.hid.prof = mini(20, h.hid.prof + 1)
				say = "%s 마지못해 고개를 끄덕였습니다. 조금은 달라질 듯합니다." % who
			else:
				t = -4
				m = -3
				say = "%s 듣는 둥 마는 둥 했습니다." % who
		"rest":
			if h.fatigue >= 45:
				h.fatigue = maxi(0, h.fatigue - 18)
				t = 4
				m = 3
				say = "%s 어깨에서 힘을 뺐습니다. \"사실, 힘들었습니다.\"" % who
			else:
				t = -1
				say = "%s 아직 멀쩡하다고 합니다." % who
	h.trust = clampi(h.trust + t, 0, 100)
	h.morale = clampi(h.morale + m, 0, 100)
	return say


## 길드 전체 모임. 한 달에 한 번.
static func meeting(w: World, tone: String) -> Array:
	w.s.met = w.today() + 28
	var last: Array = w.me().get("form", []).slice(-3)
	var bad: bool = last.filter(func(x): return not x).size() >= 2
	var out := []
	for h in w.my_heroes():
		var d := 0
		match tone:
			"calm":
				d = 5 if bad else 2
			"fire":
				d = 6 if h.hid.temp < 12 or h.hid.amb >= 13 else 1
			"demand":
				d = (6 if h.hid.prof >= 13 else -5) if bad else (-6 if h.trust < 50 else 1)
			"trust":
				d = 7 if h.trust >= 55 else 1
		d += w.rng.randi_range(-2, 2)
		h.morale = clampi(h.morale + d, 0, 100)
		h.trust = clampi(h.trust + signi(d) * 2, 0, 100)
		out.append([h, d])
	w.s.cohesion = clampf(w.s.cohesion + 4, 0, 100)
	return out
