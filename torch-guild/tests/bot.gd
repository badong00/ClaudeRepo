extends SceneTree
## 자동 플레이로 균형을 잰다: godot --headless --path . -s tests/bot.gd -- <시드> <년수>

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var sd := int(a[0]) if a.size() > 0 else 1
	var years := int(a[1]) if a.size() > 1 else 6
	var w := World.new()
	w.new_game("봇", sd)
	var st := {"seed": sd, "delves": 0, "clear": 0, "wipe": 0, "match": 0, "win": 0, "dead": 0, "errors": 0, "years": []}
	var guard := 0
	while w.s.year <= years and not w.s.game_over and guard < 5000:
		guard += 1
		var y: int = w.s.year
		var div: int = w.me().div
		manage(w)
		if w.is_match_day():
			var ids := w.auto_party()
			if ids.is_empty():
				w.finish_round(false)
				continue
			var won := go(w, ids, w.league_contract(), w.rival(), st)
			st.match += 1
			st.win += int(won)
			continue
		var fresh := w.my_heroes().filter(func(h): return w.can_go(h) and h.fatigue < 40)
		var to_match: int = World.WEEK - w.s.day % World.WEEK
		if fresh.size() >= World.PARTY and (to_match >= 4 or w.season_done()):
			var best := {}
			for c in w.s.contracts:
				if c.done:
					continue
				var p := w.auto_party(c.cond)
				var avg := 0.0
				for id in p:
					avg += w.hero(id).abil / p.size()
				if World.suggested(c.danger) <= avg + 4 and (best.is_empty() or c.danger > best.danger):
					best = c
			if not best.is_empty():
				st.delves += 1
				go(w, w.auto_party(best.cond), best, -1, st)
		if not w.next_day():
			st.errors += 1
		if w.s.year != y:
			var h: Dictionary = w.s.history[-1]
			st.years.append("%d부%d위 금%d 능%d 명%d 묘%d 신임%d 결속%d 사기%d 신뢰%d" % [h.div, h.rank, w.s.gold, w.strength(w.s.me), w.my_heroes().size(), w.s.graves.size(), Club.trust_total(w), w.s.cohesion, People.atmosphere(w), People.support(w)])
	st.dead = w.s.graves.size()
	st.over = w.s.game_over
	st.conf = Club.trust_total(w)
	st.coh = w.s.cohesion
	print("BOT " + JSON.stringify(st))
	quit()


func manage(w: World) -> void:
	for r in w.s.renewals.duplicate():
		var h := w.hero(r.id)
		if h.abil < w.strength(w.s.me) - 18 or not Deal.quick(w, h, "renew"):
			w.s.renewals.erase(r)
			w.release(h)
	for m in Club.waiting(w):
		Club.respond(w, m, m.acts.size() - 1 if m.acts[0].f == "sell" else 0)
	for seat in w.s.staff:
		for x in w.s.staff_pool.duplicate():
			if x.seat == seat and x.skill > Club.skill(w, seat) + 2 and w.s.gold > x.wage * 4 + 350 and w.net() > x.wage:
				Club.hire(w, x)
	var hs := w.my_heroes()
	var weekly := w.net()
	var m: Array = w.s.market.duplicate()
	m.sort_custom(func(x, y): return x.abil + x.pot * 0.4 > y.abil + y.pot * 0.4)
	for h in m:
		var roles := hs.map(func(x): return DB.classes[x.cls].role)
		var need: bool = hs.size() < 7 or (not roles.has("tank") and DB.classes[h.cls].role == "tank")
		if hs.size() >= w.capacity() and hs[-1].abil + 6 < h.abil and w.s.gold > w.fee(h) + 200:
			w.release(hs[-1])
			need = true
		if need and w.s.gold > w.fee(h) + 60 and h.wage < weekly + 120:
			Deal.quick(w, h, "sign")
			hs = w.my_heroes()
			weekly -= h.wage
	for k in ["yard", "clinic", "lodge", "forge", "scout"]:
		if w.s.gold > w.fac_cost(k) + 500 and w.s.fac[k] < 4 and weekly > 0:
			w.upgrade(k)
	w.auto_equip()
	for h in w.my_heroes():
		if h.fatigue > 40:
			Club.talk(w, h, "rest")


func go(w: World, ids: Array, c: Dictionary, rival: int, st: Dictionary) -> bool:
	var d := Delve.new(w, ids, c, "steady", rival)
	while not d.ended:
		var low := 0
		for id in d.alive():
			low += d.hp[id] * 100 / d.max_hp[id]
		low /= maxi(1, d.alive().size())
		if rival < 0 and d.idx > 0:
			if low < 60 and d.can_camp():
				d.camp()
			elif low < 45 or d.alive().size() < 3:
				d.retreat()
				break
		var i := d.idx
		if d.room().type == "event":
			d.choose(0)
		else:
			var b := d.start_battle()
			b.run()
			d.finish_battle(b)
		if not d.ended and d.idx == i:
			d.advance()
	d.conclude()
	if rival < 0:
		st.clear += int(d.result == "clear")
		st.wipe += int(d.result == "wipe")
	return d.result == "clear"
