extends Node

## 실제 게임 화면을 띄워 확인하는 씬. 스크린샷을 <저장 폴더>에 남긴다.
##   godot --path . res://Scenes/Test/capture.tscn -- <저장 폴더> input        마우스로 드래그·교환·판매·재시작이 되는지 시험
##   godot --path . res://Scenes/Test/capture.tscn -- <저장 폴더> boss [1|2]   보스전 (보드 수). --write-movie와 쓰면 영상이 된다

const MAIN := preload("res://Scenes/Main/main.tscn")
const BOT := preload("res://Scenes/Test/run_tests.gd")

var _dir: String
var _main: Main
var _failed := 0


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	_dir = args[0]
	_main = MAIN.instantiate()
	add_child(_main)
	seed(5)
	if args[1] == "input":
		await _test_input()
		print("입력 테스트: %s" % ("전부 통과" if _failed == 0 else "%d개 실패" % _failed))
	else:
		await _play_boss(args.size() > 2 and args[2] == "2")
	get_tree().quit(1 if _failed > 0 else 0)


func _play_boss(double: bool) -> void:
	_main.config.board = RunConfig.Board.DOUBLE if double else RunConfig.Board.SINGLE
	_main.config.force_gold_tile = true
	_main.start_run(11)
	var state := _main.state
	state.battle = 5
	state.level = 6
	state.gold = 0
	var team: Array[Array] = [[&"cheongryong", 2], [&"jujak", 1], [&"gumiho", 1], [&"hyeonmu", 1], [&"baekho", 2], [&"duoksini", 1],
		[&"eoduksini", 1], [&"bulgasari", 1], [&"haetae", 2], [&"samjogo", 2], [&"white_fox", 2]]
	for member in team:
		var row := DataTables.units[member[0]]
		state.units[state.find_free_cell(row)] = UnitPiece.new(row, member[1])
	state.changed.emit()
	await _wait(1.0)
	_main.start_battle()
	var time := 0
	while _main.battle.is_running and time < 45:
		await _wait(5.0)
		time += 5
		await _shot("boss%d_%02d" % [2 if double else 1, time])
	await _wait(1.0)
	await _shot("boss%d_result" % (2 if double else 1))


func _test_input() -> void:
	_main.start_run(5)
	var state := _main.state
	state.units = {0: UnitPiece.new(DataTables.units[&"dokkaebi"]), 7: UnitPiece.new(DataTables.units[&"gumiho"])}
	state.changed.emit()
	await _drag(0, _cell(12))
	_check(state.units.has(12) and not state.units.has(0), "빈칸으로 이동")
	await _drag(12, _cell(7))
	_check(state.units[7].row.id == &"dokkaebi" and state.units[12].row.id == &"gumiho", "자리 교환")
	await _mouse(_cell(12), true)
	await _mouse(_cell(12), false)
	_check(_main.board.selected == 12, "눌러서 선택")
	await _shot("select")
	await _drag(12, _cell(2), "drag")
	_check(state.units.has(2), "선택 후 이동")
	var gold := state.gold
	await _drag(7, Vector2(360, 1100))
	_check(not state.units.has(7) and state.gold == gold + 1, "상점으로 끌어 판매")
	# 상점 구매 버튼
	state.gold = 20
	state.changed.emit()
	var count := state.units.size()
	await _mouse(Vector2(88, 1080), true)
	await _mouse(Vector2(88, 1080), false)
	_check(state.units.size() == count + 1 and state.shop[0] == null, "상점 카드 눌러 구매")
	gold = state.gold
	await _mouse(Vector2(570, 1234), true)
	await _mouse(Vector2(570, 1234), false)
	_check(state.gold == gold - 1, "맨 오른쪽 새로고침")
	await _mouse(Vector2(120, 1234), true)
	await _mouse(Vector2(120, 1234), false)
	_check(state.gold == gold - 5 and state.experience + state.level > 1, "맨 왼쪽 레벨업")
	gold = state.gold
	await _mouse(Vector2(120, 1010), true)
	await _mouse(Vector2(120, 1010), false)
	_check(state.gold == gold and state.tile_rerolls_left == 2, "명당 재배치 무료")
	await _shot("prep")
	# 전투 중 이동 금지, 전투 재시작
	_main.start_battle()
	gold = state.gold
	await _wait(2.0)
	await _drag(2, _cell(14))
	_check(state.units.has(2), "전투 중 이동 금지")
	_check(not _main.hud._start_button.visible and not _main.hud._tile_button.visible, "전투 중 정비 버튼 숨김")
	await _shot("battle")
	_main.config.move_in_battle = true
	await _drag(2, _cell(14))
	_check(state.units.has(14), "허용 스위치를 켜면 전투 중 이동")
	_main.restart_battle()
	_check(state.units.has(2) and not _main.battle.is_running and _main.battle.enemies.is_empty() and state.gold == gold, "전투 재시작")
	await _test_bgm()
	_main.hud._lab.show()
	await _shot("lab")
	_main.hud._lab.hide()
	_main.config.board = RunConfig.Board.DOUBLE
	_main.start_run(5)
	_check(_main.state.layout.cells.size() == 30 and _main.board.views.is_empty(), "보드 2개로 새 판")


func _test_bgm() -> void:
	var bgm := _main.bgm
	_check(bgm.track == 0, "첫 곡")
	bgm.play_for_battle(3)
	await _wait(Bgm.FADE + 0.5)
	_check(bgm.track == 1 and bgm._players.filter(func(p: AudioStreamPlayer) -> bool: return p.playing).size() == 1, "3번째 전투에서 곡 전환")
	bgm._players[bgm._active].seek(Bgm.TRACKS[1].loop_end - Bgm.FADE - 0.3)
	await _wait(Bgm.FADE + 1.5)
	var now := bgm._players[bgm._active]
	_check(now.playing and now.get_playback_position() < 10.0 and is_equal_approx(now.volume_linear, Bgm.VOLUME), "곡 반복")


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
		printerr("실패: ", what)


func _cell(cell: int) -> Vector2:
	return _main.board.to_global(_main.state.layout.cells[cell])


func _drag(from: int, to: Vector2, shot_name: String = "") -> void:
	await _mouse(_cell(from), true)
	for i in range(1, 6):
		await _move(_cell(from).lerp(to, i / 5.0))
	if shot_name != "":
		await _shot(shot_name)
	await _mouse(to, false)


func _move(at: Vector2) -> void:
	get_window().warp_mouse(at)
	var event := InputEventMouseMotion.new()
	event.position = at
	event.global_position = at
	Input.parse_input_event(event)
	await _wait(0.05)


func _mouse(at: Vector2, pressed: bool) -> void:
	await _move(at)
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = at
	event.global_position = at
	event.pressed = pressed
	Input.parse_input_event(event)
	await _wait(0.05)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_dir, shot_name])
