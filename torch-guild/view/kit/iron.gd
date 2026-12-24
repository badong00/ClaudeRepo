class_name Iron
extends StyleBox
## 쇠와 낡은 금으로 두른 판. 선으로 그려서 어떤 해상도에서도 또렷하다.

const LOOK := {
	# 이름: [위 색, 아래 색, 바깥 선, 안쪽 선, 모서리 깎기, 장식]
	"panel": ["211e22f2", "161417f2", "4a4238", "c9a25a2e", 9, true],
	"plain": ["1d1b1ef0", "171518f0", "3a342f", "00000000", 6, false],
	"inset": ["0b0a0cd8", "100e11d8", "2c2826", "00000000", 5, false],
	"hot": ["3a2a1cf5", "241a14f5", "c9a25a", "e0762f40", 9, true],
	"letter": ["cdbf9ff8", "b5a583f8", "6a5638", "7a624033", 4, false],
	"btn": ["322d2f", "221f21", "5a5046", "ffffff10", 6, false],
	"btn_hover": ["453b36", "2c2623", "c9a25a", "ffffff18", 6, false],
	"btn_down": ["1a1719", "242022", "e0762f", "00000000", 6, false],
	"btn_off": ["1c1a1c", "181618", "2e2a28", "00000000", 6, false],
	"main": ["8a4a22", "56280f", "e2b866", "ffd89a3a", 7, false],
	"main_hover": ["ab5d28", "6e3413", "ffdf9a", "ffe0a855", 7, false],
	"main_down": ["4a220e", "6a3214", "ffb060", "00000000", 7, false],
	"on": ["4a3420", "2c2016", "c9a25a", "e2b8662a", 6, false],
	"row": ["ffffff09", "ffffff04", "00000000", "00000000", 3, false],
	"row_hover": ["c9a25a26", "c9a25a0e", "c9a25a66", "00000000", 3, false],
	"row_on": ["c9a25a33", "8a4a2226", "c9a25a", "00000000", 3, false],
	"tab": ["00000000", "00000000", "00000000", "00000000", 3, false],
	"tab_on": ["c9a25a26", "c9a25a08", "00000000", "00000000", 3, false],
	"bad": ["4a1f1c", "2c1412", "c2503f", "ff9a8a22", 6, false],
	"tip": ["2a2320fa", "1a1614fa", "c9a25a", "00000000", 7, false]}

static var grain: Texture2D
var top: Color
var low: Color
var edge: Color
var line: Color
var cut := 8.0
var orn := false


static func of(id: String, px := 14, py := 10) -> Iron:
	var b := Iron.new()
	var l: Array = LOOK[id]
	b.top = Color(l[0])
	b.low = Color(l[1])
	b.edge = Color(l[2])
	b.line = Color(l[3])
	b.cut = l[4]
	b.orn = l[5]
	b.content_margin_left = px
	b.content_margin_right = px
	b.content_margin_top = py
	b.content_margin_bottom = py
	return b


static func shape(r: Rect2, c: float) -> PackedVector2Array:
	var a := r.position
	var b := r.end
	return PackedVector2Array([Vector2(a.x + c, a.y), Vector2(b.x - c, a.y), Vector2(b.x, a.y + c), Vector2(b.x, b.y - c),
		Vector2(b.x - c, b.y), Vector2(a.x + c, b.y), Vector2(a.x, b.y - c), Vector2(a.x, a.y + c)])


func _draw(ci: RID, r: Rect2) -> void:
	if r.size.x < 4 or r.size.y < 4:
		return
	var c := minf(cut, minf(r.size.x, r.size.y) / 3)
	var p := shape(r, c)
	var rs := RenderingServer
	if top.a > 0.5:
		rs.canvas_item_add_polygon(ci, shape(Rect2(r.position + Vector2(0, 3), r.size + Vector2(0, 1)), c), PackedColorArray([Color(0, 0, 0, 0.4)]))
	if top.a > 0 or low.a > 0:
		var cols := PackedColorArray()
		for v in p:
			cols.append(top.lerp(low, clampf((v.y - r.position.y) / r.size.y, 0, 1)))
		rs.canvas_item_add_polygon(ci, p, cols)
	if grain == null:
		grain = load("res://assets/ui/grain.png")
	if top.a > 0.5 and r.size.y > 30:
		rs.canvas_item_add_texture_rect(ci, r.grow(-c * 0.5), grain.get_rid(), true, Color(1, 0.94, 0.85, 0.045))
	if edge.a > 0:
		var q := p.duplicate()
		q.append(p[0])
		rs.canvas_item_add_polyline(ci, q, PackedColorArray([edge]), 1.6, true)
		rs.canvas_item_add_line(ci, p[0] + Vector2(0, 1.6), p[1] + Vector2(0, 1.6), Color(1, 1, 1, 0.07), 1.2)
	if line.a > 0:
		var i := shape(r.grow(-4), c * 0.8)
		i.append(i[0])
		rs.canvas_item_add_polyline(ci, i, PackedColorArray([line]), 1.0, true)
	if orn:
		for k in [[p[0], p[7]], [p[1], p[2]], [p[3], p[4]], [p[5], p[6]]]:
			var m: Vector2 = (k[0] + k[1]) / 2
			rs.canvas_item_add_polygon(ci, PackedVector2Array([m + Vector2(0, -3.4), m + Vector2(3.4, 0), m + Vector2(0, 3.4), m + Vector2(-3.4, 0)]), PackedColorArray([edge.lightened(0.25)]))
