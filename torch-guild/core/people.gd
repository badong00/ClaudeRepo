class_name People
## 사람에 관한 규칙: 능력치 18종, 숨은 성향, 성격, 정찰 지식, 위계와 무리, 만족도.

const HIDDEN := ["cons", "big", "inj", "prof", "amb", "loy", "temp"]
const KNOW := [[0, "모름"], [25, "겉모습만"], [60, "대략 파악"], [100, "모두 파악"]]
static var level := {}   # 역할 → 능력치 → 보통 수준 (가중 평균이 1이 되게 맞춘 값)


static func boot() -> void:
	for role in DB.manage.weights:
		var ws: Dictionary = DB.manage.weights[role]
		var lv := {}
		var a := 0.0
		var b := 0.0
		for at in DB.manage.attrs:
			var k: float = ws.get(at.id, 0)
			lv[at.id] = 0.5 + 0.65 * pow(k / 5.0, 0.6)
			a += k * lv[at.id]
			b += k
		for k in lv:
			lv[k] *= b / a
		level[role] = lv


static func role(h: Dictionary) -> String:
	return DB.classes[h.cls].role


## 능력 = 역할에 중요한 능력치일수록 크게 치는 가중 평균 (0~100)
static func measure(h: Dictionary) -> float:
	var ws: Dictionary = DB.manage.weights[role(h)]
	var a := 0.0
	var b := 0.0
	for k in ws:
		a += h.attr[k] * ws[k]
		b += ws[k]
	return a / b * 5.0


static func fit(h: Dictionary, target: float) -> void:
	var ws: Dictionary = DB.manage.weights[role(h)]
	for i in 5:
		var gap := (target - measure(h)) / 5.0
		if absf(gap) < 0.02:
			break
		for k in h.attr:
			h.attr[k] = clampf(h.attr[k] + gap * (1.0 if ws.has(k) else 0.4), 1, 20)
	h.abil = clampf(measure(h), 5, 99)


static func roll(h: Dictionary, abil: float, rng: RandomNumberGenerator) -> void:
	h.attr = {}
	for at in DB.manage.attrs:
		h.attr[at.id] = clampf(abil / 5.0 * level[role(h)][at.id] + rng.randfn() * (0.7 + abil * 0.018), 1, 20)
	fit(h, abil)
	h.attr0 = h.attr.duplicate()
	h.hid = {}
	for k in HIDDEN:
		h.hid[k] = clampi(roundi(rng.randfn(11, 3.6)), 1, 20)
	if h.traits.has("diligent"):
		h.hid.prof = maxi(h.hid.prof, 15)
	if h.traits.has("lazy"):
		h.hid.prof = mini(h.hid.prof, 6)
	if h.traits.has("loyal"):
		h.hid.loy = maxi(h.hid.loy, 15)
	if h.traits.has("bigmatch"):
		h.hid.big = maxi(h.hid.big, 16)


## 능력을 d만큼 올린다. group에 든 능력치가 더 많이 오른다.
static func grow(h: Dictionary, d: float, group := "") -> void:
	var ws: Dictionary = DB.manage.weights[role(h)]
	var top := 0.0
	var sum := 0.0
	var m := {}
	for at in DB.manage.attrs:
		m[at.id] = 0.0 if h.attr[at.id] >= 20 else (3.0 if at.group == group else (0.6 if group in ["fight", "body", "mind"] else 1.0))
		top += ws.get(at.id, 0)
		sum += ws.get(at.id, 0) * m[at.id]
	if sum <= 0:
		return
	var c := d / 5.0 * top / sum
	for k in m:
		h.attr[k] = clampf(h.attr[k] + c * m[k] * (1.0 if ws.has(k) else 0.35), 1, 20)
	h.abil = clampf(measure(h), 5, 99)
	h.peak = maxf(h.peak, h.abil)


## 나이가 들면 몸이 먼저 무너지고 정신은 남는다.
static func decline(h: Dictionary, d: float) -> void:
	for at in DB.manage.attrs:
		var k: float = {"body": 1.0, "fight": 0.45, "mind": -0.12}[at.group]
		h.attr[at.id] = clampf(h.attr[at.id] - d * k, 1, 20)
	h.abil = clampf(measure(h), 5, 99)


## 여러 능력치를 섞어 '능력 몇짜리 몫을 하는가'로 바꾼다.
static func eff(h: Dictionary, parts: Dictionary) -> float:
	var v := 0.0
	for k in parts:
		v += parts[k] * h.attr[k] / level[role(h)][k]
	return v * 5.0


static func power_parts(h: Dictionary) -> Dictionary:
	var r := role(h)
	if r in ["melee", "tank"]:
		return {"skill": 0.65, "str": 0.35}
	return {"aim": 0.7, "agi": 0.3} if r == "ranged" else {"spell": 0.75, "dec": 0.25}


static func personality(h: Dictionary) -> String:
	var x: Dictionary = h.hid
	if x.prof >= 15 and x.temp >= 11:
		return "모범적"
	if x.temp <= 5:
		return "불같음"
	if x.amb >= 16:
		return "야심가"
	if x.loy >= 16:
		return "헌신적"
	if x.prof <= 6:
		return "느슨함"
	if x.big >= 16:
		return "대담함"
	if x.prof >= 13:
		return "성실함"
	if x.temp >= 15:
		return "냉철함"
	return "평범함"


# ---------- 정찰 ----------

static func know(w: World, h: Dictionary) -> int:
	return 100 if h.guild == w.s.me else int(h.get("know", 0))


static func know_word(k: int) -> String:
	var out := ""
	for x in KNOW:
		if k >= x[0]:
			out = x[1]
	return out


## 화면에 보일 능력치. [아래, 위]이고, 모르면 빈 배열. 진짜 값이 늘 가운데에 오지는 않는다.
static func seen(w: World, h: Dictionary, k: String) -> Array:
	var n := know(w, h)
	var v := int(h.attr[k])
	if n >= 100:
		return [v, v]
	if n < 25:
		return []
	var wide := 5 if n < 60 else 2
	var off := absi(hash([h.id, k])) % (wide + 1)
	return [clampi(v - off, 1, 20), clampi(v - off + wide, 1, 20)]


## 능력이나 잠재력을 읽은 값. 아는 만큼, 그리고 교관이나 정찰대장이 뛰어날수록 정확하다.
static func read(w: World, h: Dictionary, key: String) -> float:
	var v: float = h[key]
	var mine: bool = h.guild == w.s.me
	if mine and key == "abil":
		return v
	var eye: int = Club.skill(w, "coach" if mine else "scout")
	var off := (22 - eye) * (0.35 if mine else 0.3 + (100 - know(w, h)) * 0.006)
	var r := (absi(hash([h.id, key])) % 200 - 100) / 100.0
	return clampf(v + r * off, maxf(5.0, h.abil if mine else 5.0), 99)


## 우리 부의 수준과 견준 별 (0.5~5)
static func stars(w: World, v: float) -> float:
	return clampf(roundf((2.5 + (v - World.TIER_ABIL[w.me().div]) / 10.0) * 2) / 2, 0.5, 5)


static func grade(w: World, h: Dictionary) -> String:
	var a := read(w, h, "abil") - w.strength(w.s.me)
	var p := read(w, h, "pot") - w.strength(w.s.me) - 12
	var v := maxf(a, p * 0.8) - maxf(0, h.age - 29) * 1.5
	for x in [[14, "A+"], [9, "A"], [5, "A-"], [2, "B+"], [-1, "B"], [-4, "B-"], [-8, "C+"], [-12, "C"], [-18, "D"]]:
		if v >= x[0]:
			return x[1]
	return "E"


## 강점과 약점. [[문장, 좋은가], ...]
static func report(w: World, h: Dictionary) -> Array:
	var n := know(w, h)
	var out := []
	if n < 25:
		return [["아직 살펴본 적이 없습니다", false]]
	var ws: Dictionary = DB.manage.weights[role(h)]
	var keys: Array = ws.keys().filter(func(k): return ws[k] >= 2)
	keys.sort_custom(func(a, b): return h.attr[a] / level[role(h)][a] > h.attr[b] / level[role(h)][b])
	var names := func(a: Array) -> String: return " · ".join(a.map(func(k): return DB.attr(k).name))
	out.append(["강점 %s" % names.call(keys.slice(0, 2)), true])
	# 가까스로 낮은 것까지 약점이라 부르지 않는다
	var mean := 0.0
	for k in keys:
		mean += h.attr[k] / level[role(h)][k] / keys.size()
	var low: Array = keys.slice(-2).filter(func(k): return h.attr[k] / level[role(h)][k] < mean * 0.88)
	if low.size():
		out.append(["약점 %s" % names.call(low), false])
	if n >= 60:
		var x: Dictionary = h.hid
		if x.cons >= 15:
			out.append(["기복이 거의 없음", true])
		elif x.cons <= 6:
			out.append(["날마다 기복이 큼", false])
		if x.inj >= 16:
			out.append(["자주 다치는 몸", false])
		elif x.inj <= 5:
			out.append(["좀처럼 다치지 않음", true])
	if n >= 100:
		var x: Dictionary = h.hid
		if x.big >= 15:
			out.append(["큰 싸움에서 더 강함", true])
		elif x.big <= 6:
			out.append(["큰 싸움에서 움츠러듦", false])
		if x.prof >= 15:
			out.append(["스스로 훈련하는 성품", true])
		elif x.prof <= 6:
			out.append(["훈련을 게을리함", false])
		if x.temp <= 5:
			out.append(["동료와 자주 부딪힘", false])
	return out


# ---------- 위계, 무리, 만족 ----------

static func influence(w: World, h: Dictionary) -> float:
	return (w.s.year - h.joined) * 9.0 + h.attr.ldr * 2.2 + (h.age - 18) * 0.8 + (h.abil - w.strength(w.s.me)) * 0.5 + (12.0 if w.s.captain == h.id else 0.0)


## [[이름, 영웅들], ...] 위에서부터
static func hierarchy(w: World) -> Array:
	var a := w.my_heroes()
	a.sort_custom(func(x, y): return influence(w, x) > influence(w, y))
	var n := a.size()
	var c1 := mini(n, 1 + int(n >= 9))
	var c2 := mini(n, c1 + maxi(1, n / 5))
	var c3 := mini(n, c2 + maxi(1, n / 3))
	return [["지도자", a.slice(0, c1)], ["고참", a.slice(c1, c2)], ["중견", a.slice(c2, c3)], ["나머지", a.slice(c3)]]


static func rank_of(w: World, h: Dictionary) -> int:
	var t := hierarchy(w)
	for i in 4:
		if t[i][1].any(func(x): return x.id == h.id):
			return i
	return 3


## 무리: 전우끼리 먼저 뭉치고, 남은 사람은 고향이 같은 사람끼리 모인다.
static func groups(w: World) -> Array:
	var hs := w.my_heroes()
	var of := {}
	for h in hs:
		of[h.id] = h.id
	var join := func(a: int, b: int):
		var x: int = of[a]
		var y: int = of[b]
		for k in of:
			if of[k] == y:
				of[k] = x
	for i in hs.size():
		for j in range(i + 1, hs.size()):
			if w.bond(hs[i].id, hs[j].id) >= 5 or (hs[i].home == hs[j].home and absi(hs[i].joined - hs[j].joined) <= 1):
				join.call(hs[i].id, hs[j].id)
	var by := {}
	for h in hs:
		by.get_or_add(of[h.id], []).append(h)
	var out := []
	var alone := []
	for k in by:
		if by[k].size() >= 2:
			by[k].sort_custom(func(x, y): return influence(w, x) > influence(w, y))
			out.append(["%s의 무리" % by[k][0].short, by[k]])
		else:
			alone.append_array(by[k])
	out.sort_custom(func(x, y): return x[1].size() > y[1].size())
	if not alone.is_empty():
		out.append(["홀로 지내는 단원", alone])
	return out


static func weighted(w: World, key: String) -> float:
	var a := 0.0
	var b := 0.0
	for h in w.my_heroes():
		var k := maxf(4, influence(w, h))
		a += h[key] * k
		b += k
	return a / maxf(1, b)


static func atmosphere(w: World) -> float:
	return weighted(w, "morale")


static func support(w: World) -> float:
	return weighted(w, "trust")


## 최근 출전 비율 (지난 12번 가운데 길드에 있던 동안)
static func share(w: World, h: Dictionary) -> float:
	var log_: Array = w.s.outings.filter(func(o): return o.n > h.get("since", 0))
	if log_.is_empty():
		return -1.0
	return float(log_.filter(func(o): return o.ids.has(h.id)).size()) / log_.size()


static func form(h: Dictionary, n := 5) -> float:
	var a: Array = h.ratings.slice(-n)
	if a.is_empty():
		return 0.0
	var t := 0.0
	for x in a:
		t += x
	return t / a.size()


## 만족도 항목. [[이름, -2~2, 까닭], ...]
static func moods(w: World, h: Dictionary) -> Array:
	var out := []
	var sh := share(w, h)
	var want: float = DB.manage.squad[h.squad].share
	var played: int = w.s.outings.filter(func(o): return o.n > h.get("since", 0)).size()
	if sh < 0 or played < 4:
		out.append(["출전", 0, "아직 지켜보는 중"])
	else:
		var d := sh - want
		out.append(["출전", 2 if d > 0.2 else (1 if d >= -0.05 else (-1 if d > -0.3 else -2)), "약속 %d%%, 실제 %d%%" % [want * 100, sh * 100]])
	var pr: Array = w.s.promises.filter(func(p): return p.id == h.id)
	out.append(["약속", h.get("word", 0), "지켜지는지 지켜보는 약속이 있음" if pr.size() else ["크게 실망했음", "실망했음", "걸린 약속 없음", "믿을 만함", "늘 지켜짐"][h.get("word", 0) + 2]])
	var pay: float = h.wage / float(maxi(1, w.fair_wage(h)))
	out.append(["급여", 1 if pay >= 1.1 else (0 if pay >= 0.85 else (-1 if pay >= 0.65 else -2)), "제값의 %d%%" % (pay * 100)])
	var g: float = h.abil - h.get("curve", [h.abil])[maxi(-4, -h.get("curve", [h.abil]).size())]
	out.append(["성장", 1 if g > 0.8 else (0 if g > 0.1 or h.pot - h.abil < 3 else -1), "한 달 동안 능력 %+.1f" % g])
	var rk := w.rank(w.me())
	out.append(["길드", 1 if rk <= 3 else (0 if rk <= 6 else -1), "%d부 %d위" % [w.me().div, rk]])
	out.append(["길드장", 2 if h.trust >= 80 else (1 if h.trust >= 62 else (0 if h.trust >= 42 else (-1 if h.trust >= 25 else -2))), "신뢰 %d" % h.trust])
	return out


static func morale_word(m: int) -> String:
	for x in [[88, "최고조"], [74, "드높음"], [60, "좋음"], [46, "보통"], [32, "가라앉음"], [18, "나쁨"]]:
		if m >= x[0]:
			return x[1]
	return "바닥"
