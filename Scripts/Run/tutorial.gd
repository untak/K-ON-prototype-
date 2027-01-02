class_name Tutorial
extends CanvasLayer

## 음양과 설화를 배우는 연습 전투. 본편과 따로 만든 RunState를 써서 기록과 엽전에 남지 않고, 질 수 없다.
## 안내는 한 번에 한 문장이고, 눌러야 할 것만 밝게 남긴다. 플레이어 차례에는 전투를 멈춘다.

## 끝까지 했거나 건너뛰었다
signal done

const POJOL := 7
const PUNGMUL := 3
const HWARANG := 5
const YANG: Array[int] = [6, 5]
const YIN: Array[int] = [7, 4]
## 혼자 해 보기에서 갈 자리를 밝히기까지(초)
const HINT_AFTER := 5.0

var step: StringName = &""

var _main: Main
var _time: float = 0.0
var _finished := false
var _mask := Mask.new()
var _text_panel := UiStyle.panel(UiStyle.INNER, UiStyle.TEXT, 8)
var _text := UiStyle.label("", 14, UiStyle.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
var _end := PopupBox.new()


## 구멍 밖의 입력을 막고 어둡게 덮는다.
class Mask extends Control:
	var holes: Array[Rect2] = []

	func _has_point(point: Vector2) -> bool:
		return not holes.any(func(r: Rect2) -> bool: return r.has_point(point))

	func _draw() -> void:
		if holes.is_empty():
			return
		var edges: Array[float] = [0.0, size.y]
		for r in holes:
			edges.append(r.position.y)
			edges.append(r.end.y)
		edges.sort()
		var dim := Color(0, 0, 0, 0.62)
		for i in edges.size() - 1:
			var top := edges[i]
			var height := edges[i + 1] - top
			if height <= 0.0:
				continue
			var inside := holes.filter(func(r: Rect2) -> bool: return r.position.y <= top and r.end.y > top)
			inside.sort_custom(func(a: Rect2, b: Rect2) -> bool: return a.position.x < b.position.x)
			var x := 0.0
			for r: Rect2 in inside:
				if r.position.x > x:
					draw_rect(Rect2(x, top, r.position.x - x, height), dim)
				x = maxf(x, r.end.x)
			if x < size.x:
				draw_rect(Rect2(x, top, size.x - x, height), dim)
		for r in holes:
			draw_rect(r, UiStyle.TEXT, false, 2.0)


func _init(main: Main) -> void:
	_main = main
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_mask.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_mask)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size.x = 300
	_text_panel.add_child(_text)
	_text_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text_panel.position = Vector2(18, 56)
	add_child(_text_panel)
	var skip := UiStyle.button("건너뛰기", UiStyle.PANEL.lightened(0.15), 12, finish)
	UiStyle.place(skip, Rect2(261, 6, 93, 36), self)
	add_child(_end)
	_end.hide()
	_main.battle.finished.connect(_on_battle_finished)
	_begin.call_deferred()


## 연습판을 만든다: 정해진 편성과 자리, 쓰러지지 않는 적.
static func make_state() -> RunState:
	var state := RunState.new(&"RUN", 1)
	state.practice = true
	state.has_field_limit = false
	state.fixed_tiles = [YANG, YIN]
	state.yang.assign(YANG)
	state.yin.assign(YIN)
	state.units[POJOL] = UnitPiece.new(DataTables.units[&"pojol"], 1)
	state.units[PUNGMUL] = UnitPiece.new(DataTables.units[&"pungmul"], 1)
	state.units[HWARANG] = UnitPiece.new(DataTables.units[&"hwarang"], 1)
	state.coins = 0
	state.shop.fill(null)
	state.shop[0] = DataTables.units[&"baekjeong"]
	state._update()
	return state


func _begin() -> void:
	var state := _main.state
	_main.board.move_filter = func(_from: int, _to: int) -> bool: return false
	state.unit_moved.connect(_on_moved)
	state.begin_battle()
	_main.battle.start()
	_main.hud.refresh()
	_go(&"yin")


func _say(text: String) -> void:
	_text.text = text
	_text_panel.reset_size()


func _go(next: StringName) -> void:
	step = next
	_time = 0.0
	var state := _main.state
	var battle := _main.battle
	match next:
		&"yin":
			_say("음의 자리는 기운을 모으는 곳이에요.")
			_light([_cell_rect(POJOL)])
		&"yang":
			_pause(true)
			_say("빛나는 양의 자리로 끌어 보세요.")
			_light([_cell_rect(POJOL), _cell_rect(YANG[0])])
			_allow(POJOL, [YANG[0]])
		&"yang_done":
			_say("음에서 양으로, 양에서 음으로. 옮기면 스킬이 바로 터져요.")
		&"alone_wait", &"taegeuk_wait":
			_light([])
			battle.call_wave()
		&"alone":
			var piece := state.units[HWARANG]
			piece.charge = &"양"
			piece.absorb_kind = &""
			_pause(true)
			_say("이번엔 직접 찾아 옮겨 보세요.")
			_light([_cell_rect(HWARANG)])
			_allow(HWARANG, _free_yin())
		&"alone_done":
			_say("조화는 웨이브마다 한 번. 아끼면 두 번까지 모여요.")
		&"taegeuk":
			var from := _find(&"pojol")
			state.units[from].charge = &"양"
			state.units[from].absorb_kind = &""
			battle.harmony.gauge = battle.harmony.get_need() - 1
			_pause(true)
			_say("한 번 더 옮기면 태극!")
			var targets := _free_yin()
			_light([_cell_rect(from), _cell_rect(targets[0])])
			_allow(from, targets)
		&"taegeuk_done":
			_say("조화 세 번이면 태극! 모두가 함께 스킬을 써요.")
		&"buy":
			_pause(true)
			state.coins = state.shop[0].get_cost()
			state.changed.emit()
			_say("백정을 사면 이야기 속 인물이 모여 설화가 깨어나요.")
			_main.hud.set_shop_open(true)
			_light([_main.hud.get_card_rect(0)])
		&"story":
			# 설화 한 번에 남은 적이 모두 쓰러지게 한다
			battle._spawns.clear()
			for enemy in battle.enemies:
				enemy.hp = 1.0
			_say("설화 단추를 눌러 남은 적을 정리하세요.")
			_light([_main.hud.get_story_rect(&"village")])
		&"story_done":
			_say("전투마다 한 번, 위급할 때 쓰세요.")
			_light([])
			_pause(false)
		&"end":
			_light([])
			_mask.holes = [Rect2(-10, -10, 1, 1)]  # 화면 전체를 덮는다
			_mask.queue_redraw()
			_text_panel.hide()
			_end.open("연습 끝")
			_end.add_text("다른 설화는 설화 책에서 볼 수 있어요.", 13)
			_end.add_button("본편 시작", UiStyle.ACTION, finish)


func _process(delta: float) -> void:
	if step == &"":
		return
	_time += delta
	var state := _main.state
	match step:
		&"yin":
			if state.units[POJOL].charge == &"음" and _time > 3.0:
				_go(&"yang")
		&"yang_done":
			if _time > 3.5:
				_go(&"alone_wait")
		&"alone_wait":
			if _time > 2.0:
				_go(&"alone")
		&"alone":
			if _time > HINT_AFTER and _mask.holes.size() == 1:
				_light([_cell_rect(HWARANG), _cell_rect(_free_yin()[0])])
		&"alone_done":
			if _time > 3.5:
				_go(&"taegeuk_wait")
		&"taegeuk_wait":
			if _time > 2.0:
				_go(&"taegeuk")
		&"taegeuk_done":
			if _time > 4.5:
				_go(&"buy")
		&"buy":
			var cell := _find(&"baekjeong")
			if cell >= 0:
				if TrackLayout.is_bench(cell):  # 대기석에 놓으면 설화에 들지 않는다
					_main.board.move_filter = Callable()
					state.move(cell, range(TrackLayout.CELL_COUNT).filter(func(c: int) -> bool: return not state.units.has(c))[0])
					_main.board.move_filter = func(_from: int, _to: int) -> bool: return false
					_main.board.refresh()
				_go(&"story")
		&"story":
			if _main.battle.used_stories.has(&"village"):
				_go(&"story_done")
		&"story_done":  # 마지막 안내를 읽을 틈을 준다
			if _finished and _time > 3.5:
				_go(&"end")


func _on_battle_finished(_result: Dictionary) -> void:
	_finished = true


func _on_moved(_piece: UnitPiece) -> void:
	var next: StringName = {&"yang": &"yang_done", &"alone": &"alone_done", &"taegeuk": &"taegeuk_done"}.get(step, &"")
	if next == &"":
		return
	_main.board.move_filter = func(_f: int, _t: int) -> bool: return false
	_light([])
	_pause(false)
	_go(next)


func finish() -> void:
	step = &""
	get_tree().paused = false
	_main.board.move_filter = Callable()
	done.emit()
	queue_free()


func _pause(paused: bool) -> void:
	get_tree().paused = paused
	_main.hud.refresh()


func _allow(from: int, targets: Array[int]) -> void:
	_main.board.move_filter = func(f: int, t: int) -> bool: return f == from and targets.has(t)


## 밝힐 곳을 바꾼다. 비우면 덮지 않고 입력도 모두 막는다.
func _light(holes: Array) -> void:
	_mask.holes.assign(holes)
	_mask.queue_redraw()
	if holes.is_empty():
		_mask.holes.clear()


func _cell_rect(cell: int) -> Rect2:
	var half := Vector2.ONE * TrackLayout.CELL / 2.0
	return _main.board.get_global_transform() * Rect2(TrackLayout.cells[cell] - half, half * 2.0)


func _free_yin() -> Array[int]:
	var free: Array[int] = []
	free.assign(YIN.filter(func(c: int) -> bool: return not _main.state.units.has(c)))
	return free


func _find(id: StringName) -> int:
	for cell: int in _main.state.units:
		if _main.state.units[cell].row.id == id:
			return cell
	return -1
