class_name Main
extends Node2D

## 게임 흐름: 처음 화면 -> 구간(전투와 보상·이벤트·상점) -> 기록. 상태(RunState)·전투(BattleManager)·화면을 잇는다.
## PC 단축키: 스페이스 전투 시작·다음 웨이브 / 1·2 배속 / P 일시 정지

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
var tutorial: Tutorial
## 본편 첫 판의 한 줄 안내 가운데 아직 띄우지 않은 것
var _tips: Array[StringName] = []


func _ready() -> void:
	_fit_window()
	if OS.has_feature("web"):  # 주소창이 접히거나 화면을 돌리면 크기가 바뀐다
		get_window().size_changed.connect(_fit_window)
	add_child(bgm)
	process_mode = Node.PROCESS_MODE_PAUSABLE
	hud.process_mode = Node.PROCESS_MODE_ALWAYS
	bgm.process_mode = Node.PROCESS_MODE_ALWAYS
	# 일시 정지 중에도 기물을 눌러 설명을 볼 수 있게 전장의 입력만 살려 둔다
	board.process_mode = Node.PROCESS_MODE_ALWAYS
	for child in board.get_children():
		child.process_mode = Node.PROCESS_MODE_PAUSABLE
	fx.damage_text = $Board/DamageText
	fx.get_view = board.get_view
	battle.fx = fx
	battle.finished.connect(_on_battle_finished)
	battle.story_cast.connect(hud.show_story_cast)
	fx.hurt.connect(hud.show_hurt)
	board.is_sell_area = hud.is_sell_area
	board.cell_selected.connect(hud.show_detail)
	board.drag_changed.connect(hud.show_sell_zone)
	board.buy_drag_changed.connect(hud.show_cancel_zone)
	board.drag_moved.connect(func() -> void:
		if battle.is_running and not state.practice:
			state.log.battles.back().moves += 1)
	board.sell_requested.connect(func(cell: int) -> void: state.sell(cell))
	hud.battle = battle
	hud.board = board
	hud.start_pressed.connect(go)
	hud.speed_changed.connect(func(speed: int) -> void: _speed = speed)
	hud.menu_pressed.connect(open_menu)
	hud.myth_pressed.connect(_show_myth)
	hud.tutorial_pressed.connect(start_tutorial)
	hud.pause_pressed.connect(func() -> void: set_paused(not hud.is_paused))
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
	hud.show_title(func(mode: StringName) -> void:
		if mode != &"RUN" or GameSettings.get_flag("tutorial_asked"):
			start_run(mode)
			return
		GameSettings.set_flag("tutorial_asked")
		hud.ask_tutorial(start_tutorial, start_run.bind(&"RUN")))


func start_run(mode: StringName, seed_value: int = 0) -> void:
	_setup_state(RunState.new(mode, seed_value))
	_tips.clear()
	if mode == &"RUN" and not GameSettings.get_flag("first_run"):
		GameSettings.set_flag("first_run")
		_tips = [&"tag", &"field"]
		state.changed.connect(_check_tips, CONNECT_DEFERRED)
	_enter_segment()


## 연습 전투를 시작한다. 하던 판이 있으면 버린다.
func start_tutorial() -> void:
	GameSettings.set_flag("tutorial_asked")
	get_tree().paused = false
	battle.clear()
	set_paused(false)
	hud.clear_pending()
	_setup_state(Tutorial.make_state())
	tutorial = Tutorial.new(self)
	tutorial.done.connect(func() -> void:
		tutorial = null
		battle.clear()
		start_run(&"RUN"))
	add_child(tutorial)
	bgm.play_track(1)


func _check_tips() -> void:
	if state.practice:
		return
	if _tips.has(&"tag") and state.counts.keys().any(func(t: StringName) -> bool: return state.counts[t] >= DataTables.synergies[t][1].count):
		_tips.erase(&"tag")
		hud.toast("3·5단계는 주력 태그만 켜져요. 위의 태그를 눌러 바꿀 수 있어요.", UiStyle.TEXT, 5.0)
	if _tips.has(&"field") and state.is_field_full() and state.get_exp_needed() > 0:
		_tips.erase(&"field")
		hud.toast("출전 수가 찼어요. 왼쪽 아래 레벨업으로 두 명 더 세워요.", UiStyle.TEXT, 5.0)


func _setup_state(run_state: RunState) -> void:
	state = run_state
	battle.setup(state)
	board.setup(state)
	state.unit_placed.connect(func(cell: int) -> void:
		PixelFxSprite.spawn(fx, &"summon", TrackLayout.cells[cell] + Vector2(0, 14), 0.7)
		GameSfx.place())
	state.unit_merged.connect(func(cell: int) -> void:
		PixelFxSprite.spawn(fx, &"star_up", TrackLayout.cells[cell] + Vector2(0, 16), 0.8)
		GameSfx.star_up())
	state.unit_sold.connect(GameSfx.coin)
	state.shop_refreshed.connect(func() -> void:
		board.cancel_buy()
		hud.on_shop_refreshed())
	state.leveled_up.connect(GameSfx.level_up)
	state.leveled_up.connect(_on_leveled_up, CONNECT_DEFERRED)
	hud.setup(state)
	hud.set_speed(1)


func _enter_segment() -> void:
	hud.popup.hide()
	match state.get_segment().kind:
		&"BATTLE":
			state.begin_prep()
			bgm.play_track(state.get_battle().bgm)
		&"EVENT":
			hud.show_event(state.roll_event(), _next_segment)
		&"TREASURE":
			state.roll_offers(&"SHOP")
			hud.show_treasure_shop(_next_segment)
		&"REWARD":
			state.roll_offers(&"FIXED")
			hud.show_reward("시작 보물", "하나를 골라 후반을 준비한다", _next_segment)


func _next_segment() -> void:
	state.advance()
	_enter_segment()


## 아래쪽 큰 버튼: 준비 중이면 전투 시작, 전투 중이면 다음 웨이브, 고르던 것이 있으면 돌아가기
func go() -> void:
	if state == null or state.practice or hud.popup.visible:
		return
	if hud.is_paused:
		set_paused(false)
	elif state.in_battle:
		battle.call_wave()
		hud.refresh_info(slow_left)
	elif hud.has_pending():
		hud.resume_pending()
	elif state.get_segment().kind == &"BATTLE" and not state.get_field_pieces().is_empty():
		_start_battle()


func _start_battle() -> void:
	hud.synergy.hide()
	hud.stories.hide()
	board.select(-1)
	slow_left = DataTables.config(&"DragSlowSeconds")
	_slow_used = 0.0
	state.begin_battle()
	state.log.begin_battle()
	battle.start()
	state.log.battles.back().meter = battle.meter
	GameSfx.battle_start()
	hud.refresh()


func _on_battle_finished(result: Dictionary) -> void:
	Engine.time_scale = 1.0
	board.cancel_drag()
	if state.practice:
		return
	var info := state.get_battle()
	state.end_battle()
	state.log.end_battle(result, _slow_used)
	board.refresh()
	hud.refresh()
	if info.is_final and result.boss_leaked:
		finish_run("목야유광이 빠져나갔다")
	elif state.hp <= 0:
		finish_run("%d막 %s에서 생명력이 다했다" % [info.act, info.name] if info.boss.is_empty() else "%s에게 생명력이 다했다" % info.name)
	elif state.is_last_segment():
		finish_run("목야유광을 막았다")
	else:
		state.roll_offers(&"BATTLE" if info.boss.is_empty() or result.boss_leaked else &"BOSS")
		var summary := "%d초 · %s" % [roundi(result.time), "하나도 놓치지 않았다" if result.leaked == 0 else "%d마리를 놓쳐 생명력 -%d" % [result.leaked, result.lost]]
		if state.setback_coins > 0:
			summary += "\n밀린 만큼 위로 엽전 +%d" % state.setback_coins
		var title := "%d막 돌파" % info.act if not info.boss.is_empty() and not result.boss_leaked else "%s 끝" % info.name
		var reward := hud.show_reward.bind(title, summary, _next_segment)
		if state.myth_pending:
			hud.show_myth(reward)
		else:
			reward.call()


## 레벨업 단추로 신화 보상 레벨이 되면 바로 고른다. 전투가 끝나며 오른 경우는 _on_battle_finished가 먼저 연다.
func _on_leveled_up() -> void:
	if state.myth_pending and not hud.popup.visible:
		_show_myth()


## 고르는 동안에는 전투를 멈춘다.
func _show_myth() -> void:
	if hud.popup.visible:
		return
	get_tree().paused = true
	hud.show_myth(func() -> void:
		get_tree().paused = hud.is_paused
		hud.refresh())


func finish_run(ending: String) -> void:
	set_paused(false)
	if battle.is_running:
		battle.clear()
	state.in_battle = false
	hud.clear_pending()
	state.log.ending = ending
	hud.show_record(show_title)


func open_menu() -> void:
	if state.practice or hud.popup.visible:
		return
	get_tree().paused = true
	hud.show_menu(func() -> void: finish_run("중간에 그만둠"), func() -> void:
		get_tree().paused = hud.is_paused
		hud.popup.hide())


## 전투 중 일시 정지. 멈춘 동안에도 구매·새로고침·레벨업은 되고, 옮기기·판매·설화·웨이브 부르기는 막는다.
func set_paused(paused: bool) -> void:
	if paused and (not battle.is_running or hud.popup.visible):
		return
	if paused:
		state.log.battles.back().pauses += 1
	get_tree().paused = paused
	board.set_locked(paused)
	hud.set_paused(paused, slow_left)

#endregion


## 기물을 끄는 동안 전투가 느려진다. 남은 양은 실제 시간으로 줄어든다.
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
	if not event.is_pressed() or event.is_echo() or (state != null and state.practice):
		return
	match (event as InputEventKey).physical_keycode:
		KEY_SPACE:
			go()
		KEY_1, KEY_2:
			hud.set_speed((event as InputEventKey).physical_keycode - KEY_0)
