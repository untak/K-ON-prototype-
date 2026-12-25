extends Node

## 실제 화면으로 하는 확인. 인자: <저장 폴더> <모드> [값]
##   input mouse|touch  상점 구매, 끌어서 이동·교환·판매, 전투 중 느려지기, 메뉴를 진짜 입력으로 시험
##   act1 / trial       화면마다 스크린샷
##   movie              후반 체험: 화 9를 켜는 순간과 전투

var main: Main
var hud: Hud
var _dir: String
var _touch := false
var _failed := 0


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	_dir = args[0]
	main = preload("res://Scenes/Main/main.tscn").instantiate()
	add_child(main)
	hud = main.hud
	await _wait(0.2)
	match args[1]:
		"input":
			_touch = args[2] == "touch"
			await _test_input()
			print("입력 시험(%s): %s" % [args[2], "전부 통과" if _failed == 0 else "%d개 실패" % _failed])
		"flow":
			await _test_flow(args[2])
			print("입력 시험(%s 끝까지): %s" % [args[2], "전부 통과" if _failed == 0 else "%d개 실패" % _failed])
		"act1":
			await _shoot_act1()
		"trial":
			await _shoot_trial()
		"movie":
			await _movie()
	get_tree().quit(_failed)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_dir, shot_name])


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
		print("입력 실패: ", what)


#region 입력 흉내

func _send(kind: String, at: Vector2) -> void:
	var event: InputEvent
	var point := get_viewport().get_screen_transform() * at
	if _touch:
		if kind == "move":
			event = InputEventScreenDrag.new()
		else:
			event = InputEventScreenTouch.new()
			event.pressed = kind == "down"
		event.position = point
	else:
		if kind == "move":
			event = InputEventMouseMotion.new()
			event.button_mask = MOUSE_BUTTON_MASK_LEFT
		else:
			event = InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = kind == "down"
		event.position = point
		event.global_position = point
	Input.parse_input_event(event)
	await get_tree().process_frame
	await get_tree().process_frame


func _tap(at: Vector2, hold: float = 0.0) -> void:
	await _send("down", at)
	if hold > 0.0:
		await _wait(hold)
	await _send("up", at)


func _drag(from: Vector2, to: Vector2, release: bool = true) -> void:
	await _send("down", from)
	for i in 6:
		await _send("move", from.lerp(to, (i + 1) / 6.0))
	if release:
		await _send("up", to)


func _cell(cell: int) -> Vector2:
	return main.board.position + TrackLayout.cells[cell]


func _find_button(text: String) -> Button:
	for b: Button in hud.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and b.text.contains(text):
			return b
	return null


func _press(text: String) -> void:
	await _wait(0.1)  # 새로 연 창의 배치가 끝난 뒤에 누른다
	var b := _find_button(text)
	_check(b != null, "단추가 없다: " + text)
	if b != null:
		await _tap(b.get_global_rect().get_center())

#endregion


func _test_input() -> void:
	_check(not RunState.auto_merge, "기본은 직접 합성")
	await _press("합성 방식: 직접")
	_check(RunState.auto_merge, "처음 화면에서 자동 합성으로")
	await _press("합성 방식: 자동")
	_check(not RunState.auto_merge, "다시 직접 합성으로")
	await _press("새로 시작")
	var s := main.state
	_check(s != null and s.mode == &"ACT1", "새로 시작")
	s.coins = 60
	s.shop.assign([DataTables.units[&"jangseung"], DataTables.units[&"bulgae"], DataTables.units[&"hwarang"], null, null])
	s.changed.emit()
	var card := hud._cards[0].get_global_rect().get_center()
	await _tap(card, 0.5)
	_check(hud._detail.visible and s.units.is_empty(), "길게 누르면 설명만")
	await _press("닫기")
	_check(not hud._detail.visible, "설명 닫기")
	for i in 3:
		await _tap(hud._cards[i].get_global_rect().get_center())
	_check(s.units.size() == 3, "카드를 눌러 구매")
	# 끌어서 원하는 칸에 사기, 같은 1성 위에 놓아 합성, 밖에 놓으면 취소
	s.shop.assign([DataTables.units[&"bulgae"], DataTables.units[&"jangseung"], DataTables.units[&"hwarang"], null, null])
	s.changed.emit()
	var spot := range(30).filter(func(c: int) -> bool: return not s.units.has(c))[9] as int
	await _drag(hud._cards[0].get_global_rect().get_center(), _cell(spot))
	_check(s.units.size() == 4 and s.units.has(spot) and s.units[spot].row.id == &"bulgae" and s.shop[0] == null, "카드를 끌어 원하는 칸에 구매")
	var first: int = s.units.keys()[0]
	await _drag(hud._cards[1].get_global_rect().get_center(), _cell(first))
	_check(s.units.size() == 4 and s.units[first].star == 2, "카드를 같은 1성 위에 놓아 합성")
	var before_coins := s.coins
	await _drag(hud._cards[2].get_global_rect().get_center(), Vector2(200, 700))
	await _drag(hud._cards[2].get_global_rect().get_center(), _cell(first))
	_check(s.units.size() == 4 and s.coins == before_coins and s.shop[2] != null and not main.board.is_dragging, "상점이나 다른 기물 위에 놓으면 취소")
	var twin: int = s.units.keys()[1]
	await _drag(_cell(twin), _cell(spot))
	_check(s.units.size() == 3 and s.units[spot].star == 2, "보드에서 겹쳐 합성")
	var cells: Array = s.units.keys()
	var row: UnitRow = s.units[cells[0]].row
	await _tap(_cell(cells[0]))
	_check(main.board.selected == cells[0] and hud._detail.visible, "눌러서 선택")
	await _tap(_cell(cells[0]))
	_check(main.board.selected == -1, "다시 눌러 해제")
	var free := range(30).filter(func(c: int) -> bool: return not s.units.has(c))[5] as int
	await _drag(_cell(cells[0]), _cell(free))
	_check(s.units.has(free) and s.units[free].row == row, "끌어서 빈칸으로")
	var other: UnitRow = s.units[cells[1]].row
	await _drag(_cell(free), _cell(cells[1]))
	_check(s.units[cells[1]].row == row and s.units[free].row == other, "끌어서 교환")
	var coins := s.coins
	await _drag(_cell(free), Vector2(180, 620))
	_check(s.units.size() == 2 and s.coins > coins, "아래로 끌어 판매")
	coins = s.coins
	await _press("새로고침")
	_check(s.coins == coins - 1, "새로고침")
	await _press("레벨업")
	_check(s.level == 2, "레벨업")
	await _tap(Vector2(180, 46))
	_check(hud.synergy.visible, "시너지 줄을 눌러 창 열기")
	await _press("닫기")
	# 전투 중 끌기: 전투 시간이 함께 느려진다
	await _press("시작")
	_check(main.battle.is_running, "전투 시작")
	await _wait(1.0)
	await _press("배속")
	_check(Engine.time_scale == 2.0, "2배속")
	var from: int = s.units.keys()[0]
	await _drag(_cell(from), _cell(27), false)
	var before := main.battle.time_left
	var ticks := Time.get_ticks_msec()
	await _wait(1.5)
	var real := (Time.get_ticks_msec() - ticks) / 1000.0
	var game := before - main.battle.time_left
	_check(game < 0.45 and game > 0.15, "끄는 동안 느려진다 (실제 %.1f초에 %.2f초)" % [real, game])
	_check(main.slow_left < 19.0, "느려지기 시간이 준다")
	await _send("up", _cell(27))
	await _wait(0.1)
	_check(Engine.time_scale == 2.0 and s.units.has(27) and s.log.battles.back().moves == 1, "놓으면 원래 속도로, 이동 기록")
	await _press("메뉴")
	before = main.battle.time_left
	await _wait(0.5)
	_check(main.battle.time_left == before and get_tree().paused, "메뉴를 열면 멈춘다")
	await _press("합성 방식: 직접")
	_check(RunState.auto_merge and s.log.to_text().contains("합성 직접 → 자동"), "판 도중 자동 합성으로")
	await _shot("i_menu")
	await _press("합성 방식: 자동")
	await _press("계속하기")
	await _wait(0.2)
	_check(main.battle.time_left < before, "이어서 진행")
	await _press("메뉴")
	await _press("그만두고")
	await _press("5")
	_check(s.log.answers[0] == 5, "질문 답하기")
	await _press("기록 복사")
	await _press("처음 화면으로")
	_check(_find_button("새로 시작") != null, "처음 화면으로")


## 단추만 눌러 한 판을 끝까지 간다. 전투는 계산만 빨리 돌린다.
func _test_flow(mode: String) -> void:
	await _press("새로 시작" if mode == "ACT1" else "후반 체험")
	var s := main.state
	var visited: Array[StringName] = []
	for i in 12:
		visited.append(s.get_segment().kind)
		match s.get_segment().kind:
			&"BATTLE":
				for k in 5:
					await _tap(hud._cards[k].get_global_rect().get_center())
				if mode == "TRIAL":
					_give([&"dokkaebibul", &"amhaeng", &"gangrim"] if s.segment == 0 else [])
				await _press("시작")
				_check(main.battle.is_running, "전투 시작")
				await _skip_battle()
				await _press("다음")
			&"EVENT":
				await _press("그냥 지나간다")
			&"TREASURE":
				s.coins = maxi(s.coins, 4)
				hud.show_treasures()
				var bought := DataTables.treasures[s.treasure_offers[0]].name as String
				await _press(bought)
				if bought == "오방색 띠":
					await _press("화 ")
				_check(s.treasures.size() == 1, "보물 구매")
				await _press("다음 구간으로")
		if _find_button("기록 복사") != null:
			break
	_check(_find_button("기록 복사") != null, "기록 화면까지")
	_check(visited.size() == s.segments.size(), "구간을 모두 지난다 %s" % [visited])
	print(s.log.to_text())
	await _shot("f_" + mode)


func _give(ids: Array) -> void:
	for id: StringName in ids:
		main.state.receive(DataTables.units[id], 1)


## 남은 전투를 빨리 넘긴다.
func _skip_battle() -> void:
	while main.battle.is_running:
		main.battle.step(1.0 / 30.0)
	await _wait(0.1)


func _shoot_act1() -> void:
	await _shot("a_title")
	main.start_run(&"ACT1", 4)
	_give([&"jangseung", &"hwarang", &"mulgwisin", &"bulgae", &"hwarang"])
	await _wait(0.5)
	await _shot("a_prep")
	var twins := main.state.units.keys().filter(func(c: int) -> bool: return main.state.units[c].row.id == &"hwarang")
	await _drag(_cell(twins[0]), _cell(twins[1]) + Vector2(10, 10), false)
	await _shot("a_merge")
	await _send("up", _cell(twins[1]))
	main.board.select(main.state.units.keys()[0])
	await _wait(0.1)
	await _shot("a_detail")
	main.go()
	await _wait(9.0)
	await _shot("a_battle")
	await _skip_battle()
	await _shot("a_result")
	hud.show_event(&"shrine", func() -> void: pass)
	await _wait(0.1)
	await _shot("a_event")
	while main.state.get_segment().kind != &"TREASURE":
		main.state.advance()
	main.state.coins = 9
	main._enter_segment()
	await _wait(0.1)
	await _shot("a_treasure")
	hud.popup.hide()
	main.state.changed.emit()
	await _wait(0.1)
	await _shot("a_treasure_shop")
	while not main.state.is_last_segment():
		main.state.advance()
	main._enter_segment()
	main.state.receive(DataTables.units[&"baekho"], 2)
	main.go()
	await _wait(12.0)
	await _shot("a_boss")
	await _skip_battle()
	main.finish_run("1막 돌파")
	await _wait(0.1)
	await _shot("a_record")


func _shoot_trial() -> void:
	main.start_run(&"TRIAL", 5)
	await _wait(0.6)
	await _shot("t_prep")
	hud.synergy.open(&"화")
	await _wait(0.1)
	await _shot("t_synergy")
	hud.synergy.hide()
	hud.board.begin_buy_drag(3)
	await _send("move", _cell(6))
	await _shot("t_buydrag")
	main.board.cancel_drag()
	main.state.move(main.state.units.keys()[0], main.state.yang[0])
	await _drag(_cell(main.state.units.keys()[2]), _cell(main.state.yin[0]), false)
	await _shot("t_drag")
	await _send("up", _cell(main.state.yin[0]))
	_give([&"dokkaebibul"])
	for t: float in [0.05, 0.12, 0.2, 0.4]:
		await _wait(t)
		await _shot("t_awaken_%d" % (t * 100))
	_give([&"amhaeng", &"gangrim"])
	await _wait(3.0)
	main.go()
	await _wait(14.0)
	await _shot("t_battle")
	await _skip_battle()
	main.state.advance()
	main._enter_segment()
	main.go()
	await _wait(13.0)
	await _shot("t_boss")
	await _wait(9.0)
	await _shot("t_gaze")


func _movie() -> void:
	main.start_run(&"TRIAL", 5)
	await _wait(1.0)
	main.go()
	await _wait(9.0)
	# 화 9 전과 후를 한 전투에서 비교한다
	_give([&"dokkaebibul"])
	await _wait(9.0)
	_give([&"amhaeng", &"gangrim"])
	await _wait(7.0)
