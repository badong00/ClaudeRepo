class_name Deal
extends RefCounted
## 계약 협상. 새로 들이기(sign), 다른 길드에서 데려오기(buy), 재계약(renew)이 같은 규칙을 쓴다.

const RANK := ["young", "turn", "first", "core"]
var w: World
var h: Dictionary
var kind := "sign"
var stage := "hero"      # guild: 상대 길드와 이적료 협상, hero: 본인과 협상
var patience := 3
var want := {}           # 본인이 바라는 조건 {wage, years, squad, bonus}
var price := 0           # 상대 길드가 부르는 이적료
var fee := 0             # 정해진 이적료나 영입비
var said := ""
var closed := ""         # yes / no


func _init(world: World, hero: Dictionary, p_kind: String) -> void:
	w = world
	h = hero
	kind = p_kind
	var sq := natural()
	var years := 3 if h.age < 24 else (2 if h.age < 31 else 1)
	want = {"wage": maxi(5, int(w.ask_wage(h) * DB.manage.squad[sq].wage)), "years": years, "squad": sq, "bonus": 0}
	if kind == "buy":
		stage = "guild"
		price = w.price(h)
		said = "%s: 팔 생각은 없었지만, 값이 맞다면 듣겠소." % w.s.guilds[h.guild].name
	else:
		fee = w.fee(h) if kind == "sign" else 0
		said = "%s: 조건을 들어 보겠습니다." % h.short if kind == "sign" else "%s: 이 길드에서 보낸 시간을 생각하면 제 몫은 이 정도입니다." % h.short


## 실력으로 볼 때 스스로 기대하는 자리
func natural() -> String:
	var d: float = h.abil - w.strength(w.s.me)
	if h.age <= 21 and d < -4:
		return "young"
	return "core" if d >= 5 else ("first" if d >= -5 else ("turn" if h.age > 21 or d >= -10 else "young"))


## 0~100. 60부터 받아들인다.
func score(o: Dictionary) -> int:
	if stage == "guild":
		return clampi(roundi(61 + (o.fee / float(maxi(1, price)) - 1.0) * 190), 0, 100)
	var v: float = 61.0 + (o.wage / float(want.wage) - 1.0) * 130.0 + (RANK.find(o.squad) - RANK.find(want.squad)) * 13.0
	v += o.bonus / float(want.wage) * 1.6 - absi(o.years - want.years) * 5.0
	if kind == "renew":
		v += (h.trust - 55) * 0.35 + (h.hid.loy - 11) * 0.8
	else:
		v += minf(8, w.s.fame / 60.0)
	return clampi(roundi(v), 0, 100)


func total(o: Dictionary) -> int:
	return o.fee if stage == "guild" else fee + o.bonus


func offer(o: Dictionary) -> bool:
	if closed != "":
		return false
	if w.s.gold < total(o):
		said = "금고에 그만한 골드가 없습니다."
		return false
	var v := score(o)
	if v >= 60:
		if stage == "guild":
			fee = o.fee
			stage = "hero"
			patience = 3
			said = "이적료에 합의했습니다. 이제 %s 본인과 이야기할 차례입니다." % h.short
		else:
			closed = "yes"
			_seal(o)
		return true
	patience -= 2 if v < 30 else 1
	if patience <= 0:
		closed = "no"
		_walk_away()
	elif stage == "guild":
		said = "그 값이면 이야기할 것도 없소." if v < 30 else ("조금만 더 얹으시오." if v >= 50 else "%d골드에서 크게 벗어나지 마시오." % price)
	elif v < 30:
		said = "%s: 저를 어떻게 보시는 겁니까." % h.short
	elif RANK.find(o.squad) < RANK.find(want.squad):
		said = "%s: 벤치를 지키러 온 것이 아닙니다." % h.short
	elif o.wage < want.wage * 0.95:
		said = "%s: 급여가 제 값에 못 미칩니다." % h.short
	else:
		said = "%s: 거의 다 왔습니다. 조금만 더 생각해 주십시오." % h.short
	return false


func _walk_away() -> void:
	said = "자리에서 일어났습니다. 협상은 끝났습니다."
	match kind:
		"sign":
			w.s.market.erase(h)
		"buy":
			h.closed = w.today() + 28
		"renew":
			if w.s.renewals.any(func(r): return r.id == h.id):
				w.s.renewals = w.s.renewals.filter(func(r): return r.id != h.id)
				w.release(h)
			else:
				# 서약이 아직 남아 있으면 떠나지는 않는다
				h.closed = w.today() + 21
				h.trust = maxi(0, h.trust - 8)


func _seal(o: Dictionary) -> void:
	w.s.gold -= fee + o.bonus
	h.wage = o.wage
	h.contract = o.years
	h.squad = o.squad
	if kind == "renew":
		w.s.renewals = w.s.renewals.filter(func(r): return r.id != h.id)
		h.morale = mini(100, h.morale + 8)
		h.trust = mini(100, h.trust + 6)
		w.chron("재계약", "%s %d년을 더 약속했다." % [DB.j(h.name, "이/가"), o.years])
		return
	var from: int = h.guild
	w.s.market.erase(h)
	w.s.heroes[h.id] = h
	h.guild = w.s.me
	h.joined = w.s.year
	h.since = w.s.outing_no
	h.trust = 55
	h.morale = 72
	h.word = 0
	w.s.cohesion = maxf(0, w.s.cohesion - 4)
	w.s.scouting.erase(h.id)
	w.s.watch.erase(h.id)
	if from >= 0:
		w.refill(from, h)
		w.chron("이적", "%s %s에서 데려왔다. 이적료 %d골드." % [DB.j(h.name, "을/를"), w.s.guilds[from].name, fee])
	else:
		w.chron("입단", "%s 서약서에 이름을 적었다. %s, %d살.%s" % [DB.j(h.name, "이/가"), DB.classes[h.cls].name, h.age, " " + h.origin + "." if h.origin != "" else ""])
	Club.conf(w, "moves", 2 if h.abil >= w.strength(w.s.me) - 3 or h.pot >= h.abil + 18 else -1)


## 바라는 조건을 그대로 받아들인다.
static func quick(world: World, hero: Dictionary, p_kind: String) -> bool:
	var d := Deal.new(world, hero, p_kind)
	if d.stage == "guild" and not d.offer({"fee": d.price}):
		return false
	return d.offer(d.want)
