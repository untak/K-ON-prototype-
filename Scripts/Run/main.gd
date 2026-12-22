class_name Main
extends Node2D

## 게임 흐름: 정비 -> 전투(3웨이브) -> 정비 ... -> 보스. 상태(RunState)·전투(BattleManager)·화면을 잇는다.
## 단축키: 스페이스 전투 시작 / 1·2·3 배속 / R 전투 재시작

@onready var board: BoardView = $Board
@onready var battle: BattleManager = $Board/Battle
@onready var fx_layer: Node2D = $Board/Fx
@onready var damage_text: DamageText = $Board/DamageText
@onready var hud: Hud = $Hud

var config := RunConfig.new()
var state: RunState
var bgm := Bgm.new()

var _snapshot: Dictionary = {}
## 이전 전투에서 못 잡고 넘어온 적 (재시작할 때 되살린다)
var _leftover: Array[Dictionary] = []
var _kills_before := 0


func _ready() -> void:
	add_child(bgm)
	battle.fx_parent = fx_layer
	battle.damage_text = damage_text
	battle.on_attack = func(cell: int, at: Vector2) -> void: board.views[cell].play_attack(at)
	battle.finished.connect(_on_battle_finished)
	battle.wave_started.connect(func(i: int) -> void: hud.toast("웨이브 %d" % (i + 1)))
	board.can_move = func() -> bool: return not battle.is_running or config.move_in_battle
	board.is_sell_area = hud.is_sell_area
	board.cell_selected.connect(hud.show_detail)
	board.drag_changed.connect(hud.show_sell_zone)
	board.sell_requested.connect(func(cell: int) -> void: state.sell(cell))
	hud.battle = battle
	hud.board = board
	hud.start_pressed.connect(start_battle)
	hud.restart_battle_pressed.connect(restart_battle)
	hud.new_run_pressed.connect(start_run)
	hud.speed_changed.connect(func(speed: float) -> void: Engine.time_scale = speed)
	hud.config_changed.connect(func(needs_new_run: bool) -> void:
		if needs_new_run:
			start_run()
		else:
			hud.refresh())
	hud.bind_config(config)
	start_run()


func start_run(seed_value: int = 0) -> void:
	state = RunState.new(config, seed_value)
	_snapshot = {}
	_leftover = []
	battle.kills = 0
	battle.setup(state)
	board.setup(state)
	# 1개 보드는 상단 정보와 상점 사이 가운데에 놓는다
	board.position = Vector2((720.0 - state.layout.size.x) / 2.0, 146.0 if state.layout.is_double else 330.0)
	state.unit_placed.connect(func(cell: int) -> void:
		PixelFxSprite.spawn(fx_layer, &"summon", state.layout.cells[cell] + Vector2(0, 38))
		GameSfx.place())
	state.unit_merged.connect(func(cell: int) -> void:
		PixelFxSprite.spawn(fx_layer, &"star_up", state.layout.cells[cell] + Vector2(0, 38))
		GameSfx.star_up())
	state.unit_sold.connect(GameSfx.coin)
	state.leveled_up.connect(GameSfx.level_up)
	hud.setup(state)
	bgm.play_for_battle(state.battle)


func start_battle() -> void:
	if battle.is_running or hud.is_result_open() or state.units.is_empty() or state.battle > DataTables.get_battle_count():
		return
	_snapshot = state.make_snapshot()
	_leftover = battle.save_enemies()
	_kills_before = battle.kills
	battle.start()
	GameSfx.battle_start()
	hud.refresh()


## 이번 전투를 시작하기 직전(정비 화면)으로 되돌린다.
func restart_battle() -> void:
	if _snapshot.is_empty():
		return
	battle.clear()
	battle.kills = _kills_before
	battle.restore_enemies(_leftover)
	state.restore_snapshot(_snapshot)
	hud.hide_result()
	hud.refresh()


func _on_battle_finished(won: bool) -> void:
	if not won:
		hud.show_result(false, battle.kills)
	elif state.battle >= DataTables.get_battle_count():
		_snapshot = {}
		state.battle += 1
		hud.show_result(true, battle.kills)
	else:
		_snapshot = {}
		state.finish_battle()
		bgm.play_for_battle(state.battle)
		var got_gold := state.tiles.values().any(func(t: TileRow) -> bool: return t.is_gold())
		if got_gold:
			GameSfx.gold_tile()
		hud.toast("황금 명당 출현!" if got_gold else "전투 승리", UiStyle.GOLD)
	hud.refresh()


func _process(_delta: float) -> void:
	if battle.is_running:
		hud.refresh_enemies()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	match (event as InputEventKey).physical_keycode:
		KEY_SPACE:
			start_battle()
		KEY_1, KEY_2, KEY_3:
			hud.set_speed((event as InputEventKey).physical_keycode - KEY_0)
		KEY_R:
			restart_battle()
