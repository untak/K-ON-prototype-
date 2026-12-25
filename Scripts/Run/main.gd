class_name Main
extends Node2D

## 게임 흐름: 처음 화면 -> 구간(전투·이벤트·보물) -> 기록. 상태(RunState)·전투(BattleManager)·화면을 잇는다.
## PC 단축키: 스페이스 전투 시작 / 1·2 배속

@onready var board: BoardView = $Board
@onready var battle: BattleManager = $Board/Battle
@onready var fx: BattleFx = $Board/Fx
@onready var hud: Hud = $Hud

var state: RunState
var bgm := Bgm.new()
## 이번 전투에서 더 느려질 수 있는 실제 시간(초)
var slow_left: float = 0.0

var _speed: int = 1
var _slow_used: float = 0.0


func _ready() -> void:
	_fit_window()
	if OS.has_feature("web"):  # 주소창이 접히거나 화면을 돌리면 크기가 바뀐다
		get_window().size_changed.connect(_fit_window)
	add_child(bgm)
	process_mode = Node.PROCESS_MODE_PAUSABLE
	hud.process_mode = Node.PROCESS_MODE_ALWAYS
	bgm.process_mode = Node.PROCESS_MODE_ALWAYS
	fx.damage_text = $Board/DamageText
	fx.get_view = board.get_view
	battle.fx = fx
	battle.finished.connect(_on_battle_finished)
	board.is_sell_area = hud.is_sell_area
	board.cell_selected.connect(hud.show_detail)
	board.drag_changed.connect(hud.show_sell_zone)
	board.buy_drag_changed.connect(hud.show_cancel_zone)
	board.drag_moved.connect(func() -> void:
		if battle.is_running:
			state.log.battles.back().moves += 1)
	board.sell_requested.connect(func(cell: int) -> void: state.sell(cell))
	hud.battle = battle
	hud.board = board
	hud.start_pressed.connect(go)
	hud.speed_changed.connect(func(speed: int) -> void: _speed = speed)
	hud.menu_pressed.connect(open_menu)
	show_title()


## 정수배로 확대한다. 정수배로는 화면이 많이 남는 폰(16:9 등)과 창이 다 안 들어가는 PC에서만 화면에 맞춘다.
func _fit_window() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var window := get_window()
	if OS.has_feature("mobile") or OS.has_feature("web"):
		var fit := minf(window.size.x / 360.0, window.size.y / 720.0)
		window.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_FRACTIONAL if floorf(fit) / fit < 0.85 else Window.CONTENT_SCALE_STRETCH_INTEGER
		return
	var room := DisplayServer.screen_get_usable_rect(window.current_screen).size.y - 60
	if window.size.y > room:
		window.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_FRACTIONAL
		@warning_ignore("integer_division")
		window.size = Vector2i(room / 2, room)
		window.move_to_center()


#region 구간 흐름

func show_title() -> void:
	battle.clear()
	bgm.play_track(0)
	hud.show_title(func(mode: StringName) -> void: start_run(mode))


func start_run(mode: StringName, seed_value: int = 0) -> void:
	state = RunState.new(mode, seed_value)
	battle.setup(state)
	board.setup(state)
	state.unit_placed.connect(func(cell: int) -> void:
		PixelFxSprite.spawn(fx, &"summon", TrackLayout.cells[cell] + Vector2(0, 14), 0.7)
		GameSfx.place())
	state.unit_merged.connect(func(cell: int) -> void:
		PixelFxSprite.spawn(fx, &"star_up", TrackLayout.cells[cell] + Vector2(0, 16), 0.8)
		GameSfx.star_up())
	state.unit_sold.connect(GameSfx.coin)
	state.leveled_up.connect(GameSfx.level_up)
	hud.setup(state)
	hud.set_speed(1)
	_enter_segment()


func _enter_segment() -> void:
	hud.popup.hide()
	match state.get_segment().kind:
		&"BATTLE":
			state.begin_prep()
			bgm.play_track(state.get_battle().bgm)
		&"EVENT":
			hud.show_event(state.roll_event(), _next_segment)
		&"TREASURE":
			state.roll_treasures()
			hud.show_treasures()


func _next_segment() -> void:
	state.advance()
	_enter_segment()


## 아래쪽 큰 버튼: 전투 구간이면 전투 시작, 아니면 다음 구간
func go() -> void:
	if state == null or state.in_battle or hud.popup.visible:
		return
	if state.get_segment().kind != &"BATTLE":
		_next_segment()
	elif not state.units.is_empty():
		_start_battle()


func _start_battle() -> void:
	hud.synergy.hide()
	board.select(-1)
	slow_left = DataTables.config(&"DragSlowSeconds")
	_slow_used = 0.0
	state.begin_battle()
	state.log.begin_battle()
	battle.start()
	GameSfx.battle_start()
	hud.refresh()


func _on_battle_finished(result: Dictionary) -> void:
	Engine.time_scale = 1.0
	board.cancel_drag()
	var is_final: bool = state.get_battle().is_final
	var is_boss: bool = not state.get_battle().boss.is_empty()
	var lost := state.end_battle(result)
	state.log.end_battle(result, lost, _slow_used)
	board.refresh()
	hud.show_result(result, lost, func() -> void:
		if state.hp <= 0:
			finish_run("생명력이 다했다")
		elif state.is_last_segment():
			if result.won:
				finish_run("목야유광을 잡았다" if is_final else "1막 돌파")
			else:
				finish_run("목야유광에게 졌다" if is_final else "보스를 놓치고 1막을 마쳤다" if is_boss else "마침")
		else:
			_next_segment())


func finish_run(ending: String) -> void:
	get_tree().paused = false
	if battle.is_running:
		battle.clear()
	state.in_battle = false
	state.log.ending = ending
	hud.show_record(show_title)


func open_menu() -> void:
	if hud.popup.visible:
		return
	get_tree().paused = true
	hud.show_menu(func() -> void: finish_run("중간에 그만둠"), func() -> void:
		get_tree().paused = false
		hud.popup.hide())

#endregion


## 기물을 끄는 동안 전투와 제한 시간이 함께 느려진다. 남은 양은 실제 시간으로 줄어든다.
func _process(delta: float) -> void:
	if not battle.is_running:
		Engine.time_scale = 1.0
		return
	if Engine.time_scale < 1.0:
		var real := delta / Engine.time_scale
		slow_left = maxf(slow_left - real, 0.0)
		_slow_used += real
	Engine.time_scale = DataTables.config(&"DragTimeScale") if board.is_dragging and slow_left > 0.0 else float(_speed)
	hud.refresh_info(slow_left)


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	match (event as InputEventKey).physical_keycode:
		KEY_SPACE:
			go()
		KEY_1, KEY_2:
			hud.set_speed((event as InputEventKey).physical_keycode - KEY_0)
