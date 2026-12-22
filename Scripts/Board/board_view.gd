class_name BoardView
extends Node2D

## 보드·트랙·명당을 그리고, 기물 선택과 드래그(이동·교환·판매)를 받는다. 원점은 TrackLayout의 왼쪽 위.

signal cell_selected(cell: int)
signal sell_requested(cell: int)
signal drag_changed(cell: int)

const GROUND_A := Color("#2a3140")
const GROUND_B := Color("#262c3a")
const TRACK_COLOR := Color("#4b4540")
const TRACK_EDGE := Color("#6b6156")
const DRAG_THRESHOLD := 12.0

var state: RunState
var views: Dictionary[int, UnitView] = {}
var selected: int = -1
## 지금 기물을 옮겨도 되는가 (정비 중이거나, 전투 중 이동 허용 스위치가 켜졌을 때)
var can_move: Callable = func() -> bool: return true
## 화면 좌표가 판매 구역 위인가
var is_sell_area: Callable = func(_point: Vector2) -> bool: return false

var _unit_layer := Node2D.new()
var _gold_layer := Node2D.new()
var _press_cell := -1
var _press_at := Vector2.ZERO
var _dragging := false
var _hover := -1


func _init() -> void:
	_unit_layer.y_sort_enabled = true
	add_child(_gold_layer)
	add_child(_unit_layer)


func setup(run_state: RunState) -> void:
	state = run_state
	_cancel_press()
	selected = -1
	state.changed.connect(refresh)
	refresh()


## 상태에 맞춰 기물 노드를 다시 맞춘다.
func refresh() -> void:
	for cell: int in views.keys():
		if not state.units.has(cell):
			views[cell].queue_free()
			views.erase(cell)
	for cell in state.units:
		if not views.has(cell):
			views[cell] = UnitView.new()
			_unit_layer.add_child(views[cell])
		views[cell].setup(state.units[cell], state.get_stats(cell))
		if not (_dragging and cell == _press_cell):
			views[cell].position = state.layout.cells[cell]
	if _press_cell >= 0 and not state.units.has(_press_cell):
		_cancel_press()  # 들고 있던 기물이 합성으로 사라졌다
	if selected >= 0 and not state.units.has(selected):
		select(-1)
	_refresh_gold()
	queue_redraw()


func _refresh_gold() -> void:
	for child in _gold_layer.get_children():
		child.queue_free()
	for cell in state.tiles:
		if state.tiles[cell].is_gold():
			var fx := PixelFxSprite.new()
			_gold_layer.add_child(fx)
			fx.setup(&"gold_tile")
			fx.position = state.layout.cells[cell]


func select(cell: int) -> void:
	selected = cell
	cell_selected.emit(cell)
	queue_redraw()


#region 입력

func _unhandled_input(event: InputEvent) -> void:
	var press := event as InputEventMouseButton
	if press == null or press.button_index != MOUSE_BUTTON_LEFT or not press.pressed:
		return
	var cell := state.layout.get_cell_at(get_local_mouse_position())
	if cell >= 0 and state.units.has(cell):
		_press_cell = cell
		_press_at = get_local_mouse_position()
	else:
		select(-1)


## 놓는 순간은 UI 위(판매 구역)일 수도 있어서 _input에서 먼저 받는다.
func _input(event: InputEvent) -> void:
	if _press_cell < 0:
		return
	if event is InputEventMouseMotion:
		var at := get_local_mouse_position()
		if not _dragging and at.distance_to(_press_at) > DRAG_THRESHOLD and can_move.call():
			_dragging = true
			views[_press_cell].z_index = 10
			select(-1)
			drag_changed.emit(_press_cell)
		if _dragging:
			_hover = state.layout.get_cell_at(at)
			views[_press_cell].position = at + Vector2(0, -24)
			queue_redraw()
	elif event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var from := _press_cell
		var was_dragging := _dragging
		_cancel_press()
		if not was_dragging:
			select(from if selected != from else -1)
			return
		get_viewport().set_input_as_handled()
		var to := state.layout.get_cell_at(get_local_mouse_position())
		if is_sell_area.call(get_global_mouse_position()):
			sell_requested.emit(from)
		elif to >= 0 and can_move.call():
			state.move(from, to)
		refresh()


func _cancel_press() -> void:
	if _dragging and views.has(_press_cell):
		views[_press_cell].z_index = 0
	var was_dragging := _dragging
	_press_cell = -1
	_hover = -1
	_dragging = false
	if was_dragging:
		drag_changed.emit(-1)
	queue_redraw()

#endregion


#region 그리기

func _draw() -> void:
	if state == null:
		return
	var layout := state.layout
	draw_rect(Rect2(Vector2.ZERO, layout.size).grow(6), Color("#14161e"))
	var closed := layout.path.duplicate()
	closed.append(closed[0])
	var width := TrackLayout.TRACK
	for i in layout.path.size():
		draw_rect(Rect2(closed[i], Vector2.ZERO).expand(closed[i + 1]).grow(width / 2), TRACK_COLOR)
	# 진행 방향 표시
	for d in range(60, int(layout.length), 130):
		var at := layout.sample(d)
		var dir := (layout.sample(d + 1.0) - at).normalized()
		draw_polyline([at - dir * 5 + dir.orthogonal() * 9, at + dir * 5, at - dir * 5 - dir.orthogonal() * 9], TRACK_EDGE, 3.0)
	for cell in layout.cells.size():
		_draw_cell(cell)
	_draw_range()


func _draw_cell(cell: int) -> void:
	var rect := Rect2(state.layout.cells[cell] - Vector2.ONE * TrackLayout.CELL / 2, Vector2.ONE * TrackLayout.CELL)
	draw_rect(rect, GROUND_A if cell % 2 == 0 else GROUND_B)
	if not state.tiles.has(cell):
		return
	var tile := state.tiles[cell]
	draw_rect(rect.grow(-3), Color(tile.color, 0.24))
	if not tile.is_gold():
		draw_rect(rect.grow(-4), tile.color, false, 3.0)
	draw_string(UiStyle.get_font(), rect.position + Vector2(0, 26), tile.short_name, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 18, tile.color)


func _draw_range() -> void:
	var cell := _press_cell if _dragging else selected
	if cell < 0 or not state.units.has(cell):
		return
	var center := state.layout.cells[_hover if _dragging and _hover >= 0 else cell]
	var row := state.units[cell].row
	if _dragging:  # 추천 칸
		for spot in state.get_recommended_cells(row):
			draw_rect(Rect2(state.layout.cells[spot] - Vector2.ONE * 48, Vector2.ONE * 96), Color("#7affb0"), false, 4.0)
	var reach := state.get_stats(cell).get_range_px()
	draw_circle(center, reach, Color(row.color, 0.10))
	draw_arc(center, reach, 0.0, TAU, 64, Color(row.color, 0.9), 3.0)

#endregion
