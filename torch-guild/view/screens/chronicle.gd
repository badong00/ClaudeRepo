class_name ChronicleScreen
## 연대기: 길드가 지나온 길과 돌아오지 못한 이름


static func page(m: Control) -> Control:
	var w: World = m.w
	var tone := {"죽음": UI.BAD, "승격": UI.GOOD, "우승": UI.GOLD, "강등": UI.BAD, "소원": UI.BLUE, "전우": UI.BLUE, "이적": UI.TORCH, "결별": UI.BAD}
	var log_ := UI.col([], 7)
	for i in range(w.s.log.size() - 1, maxi(-1, w.s.log.size() - 81), -1):
		var e: Dictionary = w.s.log[i]
		log_.add_child(UI.row([UI.fixed(UI.small("%d년 %d일" % [e.year, e.day]), 88), UI.fixed(UI.label(e.kind, tone.get(e.kind, UI.TEXT), 19), 70), UI.label(e.text, UI.TEXT, 19, true)], 8))
	var gr := UI.col([], 6)
	for g in w.s.graves:
		var b := UI.card(UI.row([UI.face(g.cls, 48, Color("4a3a3a")), UI.grow(UI.col([UI.label(g.name, UI.TEXT, 19), UI.small("%s · %d살" % [g.where, g.age])], 0))], 10), func(): _stone(m, g), false, 58, "row")
		b.get_child(0).modulate = Color(0.8, 0.76, 0.78)
		gr.add_child(b)
		gr.move_child(b, 0)
	if w.s.graves.is_empty():
		gr.add_child(UI.small("아직 아무도 잃지 않았습니다."))
	var hs := UI.col([], 6)
	for h in w.s.history:
		var r := UI.col([UI.row([UI.fixed(UI.small("%d년" % h.year), 40), UI.grow(UI.label("%d부 %d위" % [h.div, h.rank], UI.GOLD if h.rank == 1 else UI.TEXT, 19)), UI.small("%d승 %d패" % [h.get("w", 0), h.get("l", 0)])], 8)], 0)
		if not h.get("best", {}).is_empty():
			r.add_child(UI.small("올해의 단원 %s (%.2f)" % [h.best.name, h.best.rate]))
		hs.add_child(r)
		hs.move_child(r, 0)
	if w.s.history.is_empty():
		hs.add_child(UI.small("첫 시즌을 치르는 중입니다."))
	return UI.row([UI.fill(UI.grow(UI.titled("길드의 이야기", [UI.scroll(log_, "log")], 8, [], "chronicle"), 1.6)),
		UI.grow(UI.col([UI.fill(UI.titled("돌아오지 못한 이들", [UI.scroll(gr, "graves")], 8, [UI.small("%d명" % w.s.graves.size())], "skull")), UI.fill(UI.titled("지난 시즌", [UI.scroll(hs, "hist")], 8, [], "league"))], 12))], 12)


static func _stone(m: Control, g: Dictionary) -> void:
	m.play("toll")
	var a := Actor.make(g.cls, Vector2(300, 150), "idle", 1.0)
	a.modulate = Color(0.5, 0.52, 0.62)
	m.popup("", [a, UI.center(UI.head(g.name, 32, UI.TEXT)), UI.center(UI.label("%s · %d살" % [DB.classes[g.cls].name, g.age], UI.GOLD, 20)), UI.rule(),
		UI.center(UI.label("%d년%s, %s에서 잠들다" % [g.year, " %d일" % g.day if g.has("day") else "", g.where], UI.TEXT, 21)), UI.center(UI.small("원정 %d번 · 쓰러뜨린 적 %d · 능력 %d" % [g.stats.delves, g.stats.kills, g.abil]))], [["불을 밝힌다", func(): pass]], 520)
