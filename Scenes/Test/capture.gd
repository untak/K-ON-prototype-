extends Node

## 실제 화면으로 하는 확인. 인자: <저장 폴더> <모드> [값]
##   input mouse|touch  상점 구매, 끌어서 이동·교환·판매, 전투 중 느려지기, 메뉴를 진짜 입력으로 시험
##   bosses            보스 모습
##   act1 / trial       화면마다 스크린샷
##   story              설화와 음양 조화를 진짜 입력으로 시험하며 스크린샷
##   movie              후반 체험: 화 5단계를 켜는 순간과 전투

var main: Main
var hud: Hud
var _dir: String
var _touch := false
var _failed := 0


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	_dir = args[0]
	main = preload("res://Scenes/Main/main.tscn").instantiate()
	GameSettings._get_file().set_value("seen", "tutorial_asked", args[1] != "tutorial")
	GameSettings._get_file().set_value("seen", "first_run", true)
	add_child(main)
	hud = main.hud
	GameSettings.set_fx_transparency(int(OS.get_environment("FXT")))  # 스크린샷 비교용. 비우면 0%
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
		"story":
			await _shoot_story()
		"tutorial":
			_touch = args[2] == "touch"
			await _test_tutorial()
			print("입력 시험(튜토리얼 %s): %s" % [args[2], "전부 통과" if _failed == 0 else "%d개 실패" % _failed])
		"bosses":
			await _shoot_bosses()
		"swing":  # 포졸이 왼쪽·위·오른쪽 적을 치는 모습과 스킬
			main.start_run(&"RUN", 4)
			await _shoot_swing()
		"treasures":  # 새 보물 카드의 글이 넘치지 않는지 본다
			main.start_run(&"RUN", 4)
			for page in range(3, 7):
				var ids: Array = DataTables.treasures.keys().slice(16 + page * 3, 19 + page * 3)
				main.state.offers.assign(ids.map(func(id: StringName) -> Dictionary: return {id = id, tag = &""}))
				hud.show_reward("보물", "", func() -> void: pass)
				await _wait(4.5)
				await _shot("c_%d" % page)
			main.state.offers.assign([&"whetstone", &"brush", &"flute"].map(func(id: StringName) -> Dictionary: return {id = id, tag = &""}))
			main.state.treasures.assign([&"purse", &"cheonbuin", &"yut", &"flute", &"sandals", &"irwol", &"mirror", &"cheomseongdae"])
			main.state.tokens.assign([&"화"])
			main.state._update()
			main.state.coins = 6
			hud.show_treasure_shop(func() -> void: pass, false)
			await _wait(1.0)
			await _shot("c_shop")
			await _press("가진 보물")
			_check(hud.treasures.visible, "상점에서 가진 보물 보기")
			await _shot("c_owned")
			hud.treasures.hide()
			hud.popup.hide()
			await _press("보물\n9")
			_check(hud.treasures.visible, "전장 옆 단추로 가진 보물 보기")
			main.state.treasures.clear()
			main.state.tokens.clear()
			main.state._update()
			await _wait(0.2)
			await _shot("c_empty")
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
		if b.is_visible_in_tree() and (b.text.contains(text) or str(b.get_meta(&"label", "")).contains(text)):
			return b
	return null


func _press(text: String) -> void:
	await _wait(0.1)  # 새로 연 창의 배치가 끝난 뒤에 누른다
	var b := _find_button(text)
	_check(b != null, "단추가 없다: " + text)
	if b != null:
		await _tap(b.get_global_rect().get_center())

#endregion


## 메뉴를 열어 그 안의 단추를 누른다.
func _press_menu(text: String) -> void:
	await _press("메뉴")
	await _press(text)


## 튜토리얼 안의 단추까지 찾아 누른다.
func _press_any(text: String) -> void:
	await _wait(0.2)
	for b: Button in main.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and b.text.contains(text):
			await _tap(b.get_global_rect().get_center())
			return
	_check(false, "단추가 없다: " + text)


func _wait_step(step: StringName) -> void:
	for i in 100:
		if main.tutorial != null and main.tutorial.step == step:
			await _wait(0.3)
			await _shot("t_" + step)
			return
		await _wait(0.2)
	_check(false, "튜토리얼 단계에 못 갔다: %s (지금 %s)" % [step, "" if main.tutorial == null else main.tutorial.step])


func _test_tutorial() -> void:
	await _press("새로 시작")
	await _wait(0.2)
	await _shot("t_ask")
	await _press("배우기")
	var s := main.state
	_check(s.practice and main.tutorial != null, "연습판 시작")
	await _wait_step(&"yang")
	_check(get_tree().paused and s.units[7].charge == &"음", "음을 머금고 멈춘다")
	await _drag(_cell(7), _cell(0))
	_check(s.units.has(7) and not s.units.has(0), "다른 칸으로는 못 옮긴다")
	await _drag(_cell(7), Vector2(180, 640))
	_check(s.units.has(7), "팔 수도 없다")
	await _drag(_cell(7), _cell(6))
	_check(s.units.has(6) and not get_tree().paused, "양으로 옮기면 전투가 이어진다")
	await _wait_step(&"alone")
	_check(main.battle.harmony.count == 1, "첫 조화")
	await _wait(5.2)
	await _shot("t_hint")
	await _drag(_cell(5), _cell(main.tutorial._free_yin()[0]))
	await _wait_step(&"taegeuk")
	_check(main.battle.harmony.count == 2, "둘째 조화")
	await _drag(_cell(main.tutorial._find(&"pojol")), _cell(main.tutorial._free_yin()[0]))
	await _wait_step(&"buy")
	_check(main.battle.harmony.taegeuks == 1, "태극")
	await _tap(_card(0))
	await _wait_step(&"story")
	_check(s.is_story_done(&"village"), "마을굿 완성")
	await _tap(hud.get_story_rect(&"village").get_center())
	await _wait_step(&"end")
	_check(s.hp == DataTables.config_int(&"MaxHp") and s.log.battles.is_empty(), "잃은 것도 남는 기록도 없다")
	GameSettings._get_file().set_value("seen", "first_run", false)
	await _press_any("본편 시작")
	await _wait(0.5)
	s = main.state
	_check(main.tutorial == null and not s.practice and s.mode == &"RUN" and s.units.is_empty() and not get_tree().paused, "본편 시작")
	await _shot("t_run")
	var kinds: Array[StringName] = [&"pojol", &"hwarang", &"geotaji", &"gamtu", &"jumong"]
	for i in kinds.size():
		s.units[i] = UnitPiece.new(DataTables.units[kinds[i]], 1)
	s._update()
	await _wait(0.4)
	await _shot("t_tip")
	var tips := hud._toasts.get_children().map(func(l: Label) -> String: return l.text)
	_check(tips.any(func(t: String) -> bool: return t.contains("레벨업")), "첫 판 안내: 출전 수 %s" % [tips])
	# 다시 보기와 건너뛰기
	await _press("메뉴")
	await _press("튜토리얼 보기")
	await _wait_step(&"yin")
	_check(main.state.practice and not get_tree().paused, "메뉴에서 다시 보기")
	await _press_any("건너뛰기")
	await _wait(0.5)
	_check(main.tutorial == null and not main.state.practice and not main.board.move_filter.is_valid(), "건너뛰면 본편")
	await _wait_step_none()
	# 멈춘 단계에서 건너뛰기
	await _press("메뉴")
	await _press("튜토리얼 보기")
	await _wait_step(&"yang")
	await _press_any("건너뛰기")
	await _wait(0.5)
	_check(main.tutorial == null and not get_tree().paused and not main.battle.is_running, "멈춘 중에도 건너뛴다")


func _wait_step_none() -> void:
	await _wait(0.5)


## 주력이 아닌 태그를 열어 첫 번째 주력과 바꾼다. confirm이 거짓이면 창만 연다.
func _swap_main(confirm: bool = false) -> void:
	var s := main.state
	var tag: StringName = DataTables.get_all_tags().filter(func(t: StringName) -> bool: return not s.chosen.has(t))[0]
	hud.synergy.open(tag)
	await _wait(0.2)
	if confirm:
		await _press("→ %s" % tag)
		_check(s.chosen[0] == tag and s.chosen.size() == 3, "주력 교체")


## 음·양의 자리의 효과가 기물 설명에 보이고, 가장 긴 설명도 창에 들어가는지 본다.
func _test_tile_detail() -> void:
	var s := main.state
	var units := s.units.duplicate()
	var keep := [s.yin.duplicate(), s.yang.duplicate()]
	s.treasures.append(&"taegeuk")
	s.yang.assign([7])
	s.yin.assign([])
	var tallest := 0.0
	var worst := &""
	for row: UnitRow in DataTables.units.values():
		s.units[7] = UnitPiece.new(row)
		s.units[7].charge = &"양"
		s._update()
		hud.show_detail(7)
		await get_tree().process_frame
		var height: float = hud._detail_text.get_content_height()
		if height > tallest:
			tallest = height
			worst = row.id
	s.units[7] = UnitPiece.new(DataTables.units[worst])
	s.units[7].charge = &"양"
	s._update()
	hud.show_detail(7)
	await _wait(0.2)
	_check(hud._detail_text.text.contains("양의 자리") and hud._detail_text.text.contains("음의 자리"), "음·양 효과 설명")
	_check(hud._detail.get_global_rect().end.y <= 721.0 and tallest <= hud._detail_text.size.y + 0.5, "기물 설명이 창에 들어간다 (%s %.0f / %.0f)" % [worst, tallest, hud._detail_text.size.y])
	await _shot("i_detail_tile")
	hud.synergy.hide()
	hud.tip._open(HarmonyTip.GAUGE)
	await _wait(0.3)
	await _shot("i_tip_gauge")
	hud.tip.close()
	hud._detail.hide()
	s.treasures.erase(&"taegeuk")
	s.units.assign(units)
	s.yin.assign(keep[0])
	s.yang.assign(keep[1])
	s._update()


func _card(slot: int) -> Vector2:
	return hud._cards[slot].get_global_rect().get_center()


## 열린 보물 카드 하나를 누른다.
func _pick_treasure(index: int) -> void:
	await _wait(0.1)
	var cards := hud.popup.find_children("*", "TreasureCard", true, false)
	_check(cards.size() == 3, "보물 카드 석 장")
	if cards.size() <= index:
		return
	var at: Vector2 = cards[index].get_global_rect().get_center()
	await _tap(at)  # 덮인 카드를 누르면 모두 열린다
	_check(cards.all(func(c: TreasureCard) -> bool: return c.is_open()), "덮인 카드를 누르면 바로 열린다")
	await _tap(at)


func _test_input() -> void:
	_check(RunState.auto_merge, "기본은 자동 합성")
	await _press("합성 방식: 자동")
	_check(not RunState.auto_merge, "처음 화면에서 직접 합성으로")
	await _press("새로 시작")
	var s := main.state
	_check(s != null and s.mode == &"RUN", "새로 시작")
	_check(_find_button("칸에 놓으세요").disabled, "배치한 기물이 없으면 시작할 수 없다")
	s.coins = 60
	s.yang.assign([4])
	s.yin.assign([7])
	var pool := func(ids: Array) -> void:
		s.shop.assign(ids.map(func(id: Variant) -> UnitRow: return DataTables.units[id] if id != null else null))
		s.changed.emit()
	pool.call([&"pojol", &"dokkaebibul", &"hwarang", &"bari", null])
	await _tap(_card(0), 0.5)
	_check(hud._detail.visible and s.units.is_empty(), "길게 누르면 설명만")
	await _press("닫기")
	_check(not hud._detail.visible, "설명 닫기")
	for i in 3:
		await _tap(_card(i))
	_check(s.units.size() == 3 and s.units.keys().all(func(c: int) -> bool: return not TrackLayout.is_bench(c)), "눌러서 사면 배치 칸에")
	# 아래 시험은 대기석에서 시작한다
	var bought: Array = s.units.values()
	s.units.clear()
	for i in bought.size():
		s.units[15 + i] = bought[i]
	s._update()
	await _tap(_card(3))
	_check(s.units.size() == 4 and s.units.keys().back() < 15, "자리가 남으면 배치 칸에")
	# 끌어서 원하는 칸에 사기, 같은 1성 위에 놓아 합성, 밖에 놓으면 취소
	pool.call([&"dokkaebibul", &"pojol", &"hwarang", null, null])
	var bari: int = s.units.keys().back()
	if bari != 14:
		await _drag(_cell(bari), _cell(14))
	await _drag(_card(0), _cell(3))
	_check(s.units.has(3) and s.units[3].row.id == &"dokkaebibul" and s.shop[0] == null, "카드를 끌어 원하는 칸에 구매")
	await _drag(_card(1), _cell(15))
	_check(s.units.size() == 5 and s.units[15].star == 2, "대기석의 같은 1성 위에 놓아 합성")
	var before_coins := s.coins
	await _drag(_card(2), Vector2(200, 700))
	await _drag(_card(2), _cell(3))
	_check(s.units.size() == 5 and s.coins == before_coins and s.shop[2] != null and not main.board.is_dragging, "상점이나 다른 기물 위에 놓으면 취소")
	await _drag(_cell(16), _cell(3))
	_check(s.units.size() == 4 and s.units[3].star == 2 and s.counts[&"화"] == 1, "대기석에서 끌어 겹쳐 합성")
	await _tap(_cell(3))
	_check(main.board.selected == 3 and hud._detail.visible, "눌러서 선택")
	await _tap(_cell(3))
	_check(main.board.selected == -1, "다시 눌러 해제")
	await _drag(_cell(15), _cell(0))
	_check(s.units.has(0) and s.units[0].row.id == &"pojol" and s.counts[&"목"] == 1, "대기석에서 배치")
	await _drag(_cell(0), _cell(3))
	_check(s.units[3].row.id == &"pojol" and s.units[0].row.id == &"dokkaebibul", "끌어서 교환")
	var coins := s.coins
	await _drag(_cell(17), Vector2(180, 620))
	_check(s.units.size() == 3 and s.coins == coins + 1, "아래로 끌어 판매")
	coins = s.coins
	await _press("새로고침")
	_check(s.coins == coins - 2, "새로고침")
	await _press("레벨업")
	_check(s.level == 2, "레벨업")
	# 출전 수가 차면 대기석에서 빈칸으로 못 나가고, 자리 교환은 된다
	s.level = 1
	var extra: Array[int] = []
	for c in [6, 7, 8, 9, 10]:
		if not s.is_field_full() and not s.units.has(c):
			s.units[c] = UnitPiece.new(DataTables.units[&"geotaji"])
			extra.append(c)
	s.units[15] = UnitPiece.new(DataTables.units[&"jeonwoochi"])
	s._update()
	await _drag(_cell(15), _cell(12))
	_check(s.units.has(15) and not s.units.has(12), "꽉 차면 배치할 수 없다")
	await _shot("i_full")
	await _drag(_cell(15), _cell(extra[0]))
	_check(s.units[extra[0]].row.id == &"jeonwoochi", "꽉 차도 교환은 된다")
	for c in extra + [15]:
		s.units.erase(c)
	s.level = 2
	s._update()
	# 주력 고르기
	await _tap(Vector2(60, 64))
	_check(hud.synergy.visible, "시너지 줄을 눌러 창 열기")
	var tag := hud.synergy.selected
	await _press("주력에서 빼기")
	_check(not s.chosen.has(tag) and not s.is_auto_main, "주력에서 빼기")
	await _shot("i_synergy")
	await _press("자동으로")
	_check(s.is_auto_main and s.chosen.size() == 3, "자동 선택으로 되돌리기")
	await _swap_main()
	await _shot("i_swap")
	await _swap_main(true)
	await _press("자동으로")
	await _press("닫기")
	await _test_tip()
	# 전투: 웨이브 부르기, 끄는 동안 느려지기
	await _press("시작")
	_check(main.battle.is_running and main.battle.wave == 1, "전투 시작")
	await _test_fold()
	await _wait(0.5)
	coins = s.coins
	await _press("다음 웨이브")
	_check(main.battle.wave == 2 and s.coins == coins + 1, "일찍 부르면 1엽전")
	await _press("배속")
	_check(Engine.time_scale == 2.0, "2배속")
	await _swap_main()
	await _shot("i_swap_battle")
	await _swap_main(true)
	await _test_tile_detail()
	_check(s.main_swaps == 1, "전투 중 주력 교체는 한 번")
	hud.synergy.hide()
	await _press_menu("가진 보물")
	_check(hud.treasures.visible and main.battle.is_running, "전투 중 가진 보물 보기")
	await _tap(hud.treasures.get_global_rect().position + Vector2(315, 20))
	_check(not hud.treasures.visible, "가진 보물 닫기")
	await _press("계속하기")
	await _drag(_cell(0), _cell(1), false)
	var before := main.battle.elapsed
	var ticks := Time.get_ticks_msec()
	await _wait(1.5)
	var real := (Time.get_ticks_msec() - ticks) / 1000.0
	var game := main.battle.elapsed - before
	_check(game < 0.45 and game > 0.15, "끄는 동안 느려진다 (실제 %.1f초에 %.2f초)" % [real, game])
	_check(main.slow_left < 29.0, "느려지기 시간이 준다")
	await _shot("i_drag")
	await _send("up", _cell(1))
	await _wait(0.1)
	_check(Engine.time_scale == 2.0 and s.units.has(1) and s.log.battles.back().moves == 1, "놓으면 원래 속도로, 이동 기록")
	await _press_menu("피해 통계")
	_check(hud.damage.visible, "전투 중 피해량 열기")
	await _press("이번 판 전체")
	await _press("전투 하나만")
	await _tap(_cell(1))
	_check(not hud.damage.visible and hud._detail.visible, "기물을 누르면 설명으로 바뀐다")
	await _press_menu("피해 통계")
	_check(hud.damage.visible and not hud._detail.visible, "다시 열면 설명이 닫힌다")
	await _tap(hud.damage.get_global_rect().position + Vector2(320, 20))
	_check(not hud.damage.visible, "피해량 닫기")
	await _test_fx_slider()
	await _test_pause()
	await _press("메뉴")
	before = main.battle.elapsed
	await _wait(0.5)
	_check(main.battle.elapsed == before and get_tree().paused, "메뉴를 열면 멈춘다")
	await _press("합성 방식: 직접")
	_check(RunState.auto_merge and s.log.to_text().contains("합성 직접 → 자동"), "판 도중 자동 합성으로")
	await _press("합성 방식: 자동")
	await _press("계속하기")
	await _wait(0.2)
	_check(main.battle.elapsed > before, "이어서 진행")
	await _press("메뉴")
	await _press("그만두고")
	await _press("5")
	_check(s.log.answers[0] == 5, "질문 답하기")
	await _press("기록 복사")
	await _press("처음 화면으로")
	_check(_find_button("새로 시작") != null, "처음 화면으로")


## 전투 중 상점: 접힌 채 시작하고, 조화 패널은 태극 설명을 띄우고, 접혀 있어도 끌어서 판다. 펼치면 카드를 끌어 산다.
func _test_fold() -> void:
	var s := main.state
	await _wait(0.2)
	_check(not hud.shop_open and hud.harmony_panel.is_visible_in_tree() and not hud._shop.is_visible_in_tree(), "전투가 시작되면 상점을 접는다")
	await _shot("i_folded")
	var at := hud.harmony_panel.get_global_rect().get_center()
	if _touch:
		await _tap(at)
	else:
		await _send("move", at)
	await _wait(0.5)
	_check(hud.tip.visible and hud.tip._text.get_parsed_text().begins_with("태극"), "태극 게이지 도움말")
	_check(Rect2(0, 0, 360, 720).encloses(hud.tip.get_global_rect()), "도움말이 화면 안에")
	await _shot("i_tip_gauge")
	if _touch:
		await _tap(at)
	else:
		await _send("move", Vector2(180, 470))
	await _wait(0.3)
	var units := s.units.duplicate()
	var coins := s.coins
	s.units[17] = UnitPiece.new(DataTables.units[&"geotaji"])
	s._update()
	await _drag(_cell(17), Vector2(180, 640))
	_check(not s.units.has(17) and s.coins > coins, "접힌 상점 자리로 끌어 판매 (%s %d→%d)" % [s.units.has(17), coins, s.coins])
	await _press("상점 열기")
	_check(hud.shop_open and hud._shop.is_visible_in_tree() and not hud.harmony_panel.visible, "상점 열기")
	await _shot("i_opened")
	var free: int = range(15).filter(func(c: int) -> bool: return not s.units.has(c))[0]
	var shop := s.shop.duplicate()
	s.shop[1] = DataTables.units[&"geotaji"]
	s.changed.emit()
	s.has_field_limit = false
	await _drag(_card(1), _cell(free))
	_check(s.units.has(free) and s.units[free].row.id == &"geotaji", "전투 중 카드를 끌어 사기")
	s.has_field_limit = true
	s.units.assign(units)
	s.shop.assign(shop)
	s.coins = coins
	s._update()
	await _press("접기")
	_check(not hud.shop_open and hud.harmony_panel.visible, "상점 접기")


## 이펙트 투명도: 막대를 끝까지 밀어도 70%까지만 옅어지고, 저장된다.
func _test_fx_slider() -> void:
	await _press("메뉴")
	var slider := hud.popup.find_children("*", "HSlider", true, false)[0] as HSlider
	var rect := slider.get_global_rect()
	await _drag(Vector2(rect.position.x + 7, rect.get_center().y), Vector2(rect.end.x + 30, rect.get_center().y))
	_check(GameSettings.get_fx_transparency() == 70 and is_equal_approx(PixelFxSprite.opacity, 0.3), "투명도는 70%까지")
	var saved := ConfigFile.new()
	saved.load(GameSettings.PATH)
	_check(saved.get_value("display", "fx_transparency", 0) == 70, "투명도 저장")
	await _shot("i_menu")
	await _drag(Vector2(rect.end.x - 7, rect.get_center().y), Vector2(rect.position.x - 30, rect.get_center().y))
	_check(GameSettings.get_fx_transparency() == 0 and PixelFxSprite.opacity == 1.0, "투명도 0%")
	await _press("계속하기")


## 일시 정지: 전투가 멈추고, 정보는 보이지만 판은 바뀌지 않는다.
func _test_pause() -> void:
	var s := main.state
	s.shop.assign([&"dokkaebibul", &"pojol", &"hwarang", &"bari", &"geotaji"].map(func(id: StringName) -> UnitRow: return DataTables.units[id]))
	s.coins = 30
	s.changed.emit()
	await _press("멈춤")
	_check(hud.is_paused and get_tree().paused, "일시 정지")
	await _press("상점 열기")
	var elapsed := main.battle.elapsed
	var wave := main.battle.wave
	var cells := s.units.keys()
	var here: int = cells.filter(func(c: int) -> bool: return c < 15)[0]
	var free: int = range(15).filter(func(c: int) -> bool: return not s.units.has(c))[0]
	await _tap(_cell(here))
	_check(hud._detail.visible and hud._detail_sell.disabled, "멈춘 동안 기물 설명은 보이고 판매는 막힌다")
	await _shot("i_pause")
	await _press("닫기")
	await _tap(_card(0), 0.5)
	_check(hud._detail.visible, "멈춘 동안 카드 설명")
	await _press("닫기")
	await _drag(_cell(here), _cell(free))
	if hud._detail.visible:  # 잠긴 기물을 끌면 설명이 상점을 덮는다
		await _press("닫기")
	await _drag(_card(1), _cell(free))
	await _tap(_card(0))
	await _press("새로고침")
	await _press("레벨업")
	_check(s.units.size() > cells.size() and s.coins < 30 and s.units.has(free) and s.units.has(here) and not main.board.is_dragging and get_tree().paused, "멈춘 동안 구매·새로고침·레벨업은 되고 옮기기는 막힌다")
	await _press_menu("피해 통계")
	_check(hud.damage.visible, "멈춘 동안 피해 통계")
	await _press_menu("피해 통계")
	await _press_menu("설화 책")
	_check(hud.stories.visible, "멈춘 동안 설화 책")
	await _press("닫기")
	await _press("메뉴")
	_check(_find_button("합성 방식") == null, "멈춘 동안 합성 방식을 바꿀 수 없다")
	await _press("계속하기")
	_check(hud.is_paused and get_tree().paused, "메뉴를 닫아도 멈춘 채로")
	await _wait(0.4)
	_check(main.battle.elapsed == elapsed and main.battle.wave == wave, "멈춘 동안 시간이 흐르지 않는다")
	await _press("전투 계속")
	await _wait(0.3)
	_check(not hud.is_paused and main.battle.elapsed > elapsed and main.battle.wave == wave and s.log.battles.back().pauses == 1, "계속하면 이어서 진행")
	var other: int = range(15).filter(func(c: int) -> bool: return not s.units.has(c))[0]
	await _drag(_cell(here), _cell(other))
	_check(s.units.has(other), "계속하면 다시 옮길 수 있다")
	await _drag(_cell(other), _cell(here))


## 음양 도움말: 마우스는 올려 두면, 터치는 누르면 뜬다.
func _test_tip() -> void:
	var s := main.state
	s.yang.assign([10])
	s.yin.assign([12])
	s._update()
	var tip := hud.tip
	var point := func(at: Vector2) -> void:
		if _touch:
			await _tap(at)
		else:
			await _send("move", at)
		await _wait(0.5)
	_check(not s.units.has(10) and not s.units.has(12), "도움말 시험 칸이 비어 있다")
	await point.call(_cell(10))
	_check(tip.visible and tip._text.get_parsed_text().begins_with("양의 자리"), "양의 자리 도움말")
	await _shot("i_tip_yang")
	await point.call(_cell(12))
	_check(tip.visible and tip._text.get_parsed_text().begins_with("음의 자리"), "음의 자리 도움말")
	await _shot("i_tip_yin")
	# 음의 자리에 끌어다 놓아도 도움말이 끼어들지 않는다
	var from: int = s.units.keys().filter(func(c: int) -> bool: return c < 15)[0]
	await _drag(_cell(from), _cell(12))
	await _wait(0.5)
	_check(s.units.has(12) and not tip.visible, "끌어다 놓은 뒤에는 뜨지 않는다")
	await _drag(_cell(12), _cell(from))
	await _press_menu("설화 책")
	await point.call(_cell(10))
	_check(not tip.visible, "다른 창에 가려지면 뜨지 않는다")
	await _press("닫기")


## 단추와 카드만 눌러 한 판을 끝까지 간다. 전투는 계산만 빨리 돌리고, 끝까지 가도록 센 기물을 준다.
func _test_flow(mode: String) -> void:
	await _press("새로 시작" if mode == "RUN" else "후반 체험")
	var s := main.state
	var visited: Array[StringName] = []
	for i in s.segments.size():
		s.hp = maxi(s.hp, 60)
		visited.append(s.get_segment().kind)
		match s.get_segment().kind:
			&"BATTLE":
				if s.log.battles.is_empty():
					for id: StringName in [&"cheongryong", &"jujak", &"baekho", &"hyeonmu", &"cheok"]:
						s.receive(DataTables.units[id], 3, s.get_best_cell(DataTables.units[id]))
				if s.log.battles.size() == 4:
					await _shot("f_act2")
				for k in 2:
					await _tap(_card(k))
				await _press("시작")
				_check(main.battle.is_running, "전투 시작")
				await _skip_battle()
				if not s.is_last_segment():
					await _press("내 기물과 시너지 보기")
					_check(not hud.popup.visible and s.offers.size() == 3, "고르기 전에 보드 보기")
					await _press("고르러 돌아가기")
					var had := s.get_owned().size()
					await _pick_treasure(1)
					_check(s.get_owned().size() == had + 1, "보물 고르기")
			&"EVENT":
				await _press("내 기물 보기")
				await _press("고르러 돌아가기")
				await _press("그냥 지나간다")
			&"TREASURE":
				s.coins = DataTables.config_coins(&"TreasureCost3SC")
				var had := s.get_owned().size()
				hud.resume_pending()
				await _pick_treasure(0)
				_check(s.get_owned().size() == had + 1, "상점에서 보물 구매 (다음 전투 지급 뒤 %d)" % s.coins)
			&"REWARD":
				await _pick_treasure(0)
				_check(s.get_owned().size() == 1, "시작 보물")
		if _find_button("기록 복사") != null:
			break
	_check(_find_button("기록 복사") != null, "기록 화면까지")
	_check(visited.size() == s.segments.size(), "구간을 모두 지난다 %s" % [visited])
	print(s.log.to_text())
	await _shot("f_" + mode)


func _give(ids: Array, star: int = 1) -> void:
	for id: StringName in ids:
		var row := DataTables.units[id]
		main.state.receive(row, star, main.state.get_best_cell(row))


## 보스마다 네 방향의 모습을 찍는다. 이펙트에 가리지 않게 기물 하나만 둔다.
func _shoot_bosses() -> void:
	for segment: int in [5, 11, 17]:
		main.start_run(&"RUN", 4)
		main.state.segment = segment
		main._enter_segment()
		_give([&"hwarang"])
		main.go()
		main.battle.wave = BattleManager.WAVES - 1
		main.battle._spawns.clear()
		main.battle._start_wave()
		while main.battle.get_boss() == null:
			main.battle.step(1.0 / 30.0)
		for part: float in [0.18, 0.5, 0.8]:
			var boss := main.battle.get_boss()
			boss.distance = TrackLayout.length * part
			await _wait(0.25)
			await _shot("b_%s_%d" % [boss.row.id, part * 100])
		main.battle.clear()


func _shoot_swing() -> void:
	main.state.shop.assign([&"pojol", &"dokkaebibul", &"hwarang", &"bari", &"geotaji"].map(func(id: StringName) -> UnitRow: return DataTables.units[id]))
	for cell: int in [0, 1, 2, 9]:
		main.state.units[cell] = UnitPiece.new(DataTables.units[&"pojol"], 1 + cell % 3)
	main.state._update()
	await _wait(0.3)
	await _shot("p_idle")
	main.go()
	var battle := main.battle
	battle._spawns.clear()
	battle.set_process(false)
	for part: float in [0.3, 0.5, 0.7]:
		battle._spawn({row = DataTables.enemies[&"fire_fox"], hp = 100000.0, boss = false})
		battle.enemies.back().distance = TrackLayout.length * part
		battle.enemies.back().step(0.0, 1.0)
	for skill in 2:
		for cell: int in [0, 1, 2, 9]:
			if skill == 0:
				battle._attack(cell, main.state.units[cell])
			else:
				battle.use_skill(cell, main.state.units[cell])
		for i in 16:
			await get_tree().process_frame
			await _shot("p_%d%d" % [skill, i])
		await _wait(0.8)


## 남은 전투를 빨리 넘긴다.
func _skip_battle() -> void:
	while main.battle.is_running:
		main.battle.step(1.0 / 30.0)
	await _wait(0.1)


func _shoot_act1() -> void:
	await _shot("a_title")
	main.start_run(&"RUN", 4)
	_give([&"pojol", &"hwarang", &"saja", &"dokkaebibul", &"yeonggam"])
	main.state.receive(DataTables.units[&"dokkaebibul"], 1)
	main.state.receive(DataTables.units[&"jeonwoochi"], 1)
	await _wait(0.5)
	await _shot("a_prep")
	await _drag(_cell(15), _cell(4), false)
	await _shot("a_drag")
	await _send("up", _cell(15))
	main.board.select(16)
	await _wait(0.1)
	await _shot("a_detail")
	main.board.select(-1)
	main.go()
	await _wait(8.0)
	await _shot("a_battle")
	await _skip_battle()
	main.state.offers.assign([{id = &"token", tag = &"화"}, {id = &"taegeuk", tag = &""}, {id = &"tiger", tag = &""}])
	hud.show_reward("전투 1 끝", "71초 · 하나도 놓치지 않았다", main._next_segment)
	await _wait(1.35)
	await _shot("a_reward_glow")
	await _wait(1.5)
	await _shot("a_reward")
	hud.show_event(&"shrine", func() -> void: pass)
	await _wait(0.1)
	await _shot("a_event")
	while main.state.get_segment().kind != &"TREASURE":
		main.state.advance()
	main.state.coins = 9
	main._enter_segment()
	await _wait(3.0)
	await _shot("a_shop")
	while not main.state.is_last_segment():
		main.state.advance()
	hud.popup.hide()
	hud.clear_pending()
	main._enter_segment()
	main.go()
	main.battle.call_wave()
	main.battle.call_wave()
	await _wait(13.5)
	await _shot("a_boss")
	await _skip_battle()
	await _shot("a_record")


func _shoot_trial() -> void:
	main.start_run(&"TRIAL", 5)
	await _wait(2.5)
	await _shot("t_reward")
	main.state.take_treasure(0)
	hud._finish_choice(main._next_segment)
	hud.popup.hide()
	await _wait(2.5)
	hud.synergy.open(&"화")
	await _wait(0.2)
	await _shot("t_synergy")
	hud.synergy.hide()
	await _wait(2.0)
	await _shot("t_prep")
	_give([&"cheok"])
	for t: float in [0.05, 0.12, 0.2, 0.4]:
		await _wait(t)
		await _shot("t_awaken_%d" % (t * 100))
	await _wait(2.0)
	main.go()
	await _wait(9.0)
	await _shot("t_battle")
	hud.toggle_damage()
	await _wait(6.0)
	await _shot("t_damage")
	await _skip_battle()
	await _wait(2.0)
	await _shot("t_damage_reward")
	hud.damage.hide()
	await _wait(0.1)
	await _shot("t_reward2")
	main.state.hp = 100
	hud.popup.hide()
	hud.clear_pending()
	if main.state.segment < 2:
		main.state.advance()
	main._enter_segment()
	main.go()
	main.battle.call_wave()
	main.battle.call_wave()
	await _wait(12.0)
	await _shot("t_boss")
	await _wait(9.0)
	await _shot("t_boss2")
	var boss := main.battle.get_boss()
	if boss != null:
		boss.distance = TrackLayout.length - 70.0
		main.state.hp = 100
		await _wait(0.6)
		await _shot("t_boss3")
	hud.show_hurt(5)
	await _wait(0.05)
	await _shot("t_hurt")


## 자리를 정해 놓고 설화와 조화를 차례로 터뜨린다.
func _shoot_story() -> void:
	main.start_run(&"RUN", 4)
	var s := main.state
	var put := func(cell: int, id: StringName) -> void: s.units[cell] = UnitPiece.new(DataTables.units[id], 2)
	s.level = 3
	for pair: Array in [[0, &"bihyeong"], [1, &"geotaji"], [2, &"hwarang"], [4, &"gangrim"], [5, &"saja"], [3, &"yeonggam"]]:
		put.call(pair[0], pair[1])
	s.yang.assign([1, 7])
	s.yin.assign([4, 9])
	s.coins = 30
	s._update()
	await _wait(0.5)
	await _press_menu("설화 책")
	_check(hud.stories.visible, "설화 책 열기")
	await _wait(1.6)
	await _shot("s_book")
	await _press("닫기")
	_check(hud.story_bar.get_shown().slice(0, 2) == [&"silla", &"hwangcheon"], "완성한 설화가 위에")
	main.go()
	await _wait(4.4)
	_check(s.units[1].charge == &"양" and s.units[4].charge == &"음", "기운을 머금는다")
	await _wait(0.4)
	await _shot("s_charge")
	await _drag(_cell(1), _cell(4), false)
	await _shot("s_drag")
	await _send("up", _cell(4))
	await _wait(0.25)
	await _shot("s_harmony")
	_check(main.battle.harmony.count == 1 and s.units[1].charge == &"" and s.units[4].charge == &"", "맞바꿔 함께 터진다")
	_check(main.battle.harmony.gauge == 1 and main.battle.harmony.chances == 0, "기회는 한 번만 쓴다")
	await _wait(3.0)
	main.battle.harmony.gauge = DataTables.config_int(&"TaegeukCount") - 1
	main.battle.harmony.chances = 1
	s.units[0].charge = &"양"
	s.yin.append(0)
	await _wait(0.6)
	await _shot("s_taegeuk")
	while main.battle.harmony.taegeuks == 0:  # 조화의 스킬에 적이 다 죽었으면 다음 적을 기다린다
		await _wait(0.1)
	_check(main.battle.harmony.taegeuks == 1, "태극")
	await _wait(3.0)
	var bar := hud.story_bar.get_global_rect().position
	while main.battle.enemies.is_empty():
		await _wait(0.1)
	await _tap(bar + Vector2(19, 25))
	_check(main.battle.used_stories == [&"silla"], "단추를 눌러 신라의 밤")
	await _wait(0.45)
	await _shot("s_silla")
	while main.battle.enemies.is_empty():
		await _wait(0.1)
	await _tap(bar + Vector2(19, 80))
	_check(main.battle.used_stories.size() == 2, "단추를 눌러 황천길")
	await _wait(0.45)
	await _shot("s_hwangcheon")
	await _wait(3.0)
	await _shot("s_after")


func _movie() -> void:
	main.start_run(&"TRIAL", 5)
	main.state.take_treasure(1)
	main._next_segment()
	await _wait(1.0)
	main.go()
	await _wait(8.0)
	# 5단계 전과 후를 한 전투에서 비교한다
	_give([&"cheok"])
	await _wait(8.0)
	_give([&"hyeonmu"])
	await _wait(8.0)
