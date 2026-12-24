extends SceneTree
## 실제 화면을 눌러 가며 사진을 찍는다: xvfb-run godot --path . -s tests/tour.gd -- <저장 폴더>

var dir := ""
var main: Control


func shot(name_: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [dir, name_])
	print("SHOT ", name_)


## 글자가 들어간 버튼을 찾아 진짜 마우스 클릭을 보낸다.
func press(text: String) -> bool:
	for i in 2:
		await process_frame
	for b in main.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and not b.disabled and not b.is_queued_for_deletion() and b.text.begins_with(text):
			await click(b.get_global_rect().get_center())
			return true
	print("BUTTON? ", text)
	return false


func click(at: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		e.global_position = at
		root.push_input(e, true)
		await process_frame


func _initialize() -> void:
	dir = OS.get_cmdline_user_args()[0]
	seed(3)
	World.save_path = "user://test_tour.dat"
	if World.has_save():
		DirAccess.remove_absolute(World.save_path)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	_go()


func _go() -> void:
	await shot("01_title")
	await press("새로 시작")
	await shot("02_home")
	await press("영웅")
	await shot("03_heroes")
	await press("영입")
	await shot("04_market")
	await press("탐험")
	await shot("05_delve")
	await press("출발")
	await create_timer(2.6).timeout
	await shot("06_battle")
	await create_timer(1.5).timeout
	await shot("07_battle")
	var n := 0
	var seen := {}
	while n < 20:
		n += 1
		var v: Control = main.body
		if not (v is DelveScreen):
			break
		await press("결과 보기")
		await create_timer(1.2).timeout
		if v.card == null:
			continue
		if v.d.ended:
			await shot("10_report")
			await press("길드로")
			break
		if v.d.room().type == "event" and v.card.find_children("*", "Button", true, false).size() >= 2 and not seen.has(v.d.idx):
			seen[v.d.idx] = true
			await shot("08_event")
			var c: Button = v.card.find_children("*", "Button", true, false)[-1]
			await click(c.get_global_rect().get_center())
		if not seen.has("b"):
			seen["b"] = true
			await shot("09_between")
		await press("전진")
		if v.d.room().type == "boss":
			await create_timer(2.8).timeout
			await shot("09_boss")
	for i in 9:
		if main.w.is_match_day():
			break
		await press("하루 넘기기")
	await press("탐험")
	await press("자동 편성")
	await shot("11_match")
	await press("길드")
	await shot("12_guild")
	await press("연대기")
	await shot("13_chronicle")
	print("TOUR DONE day ", main.w.s.day)
	quit()
