class_name BoardView
extends Node2D

## 전장을 그리고, 기물 선택과 드래그(이동·교환·판매)를 받는다. 마우스와 터치가 같은 길로 들어온다
## (Godot이 첫 손가락 터치를 마우스 이벤트로 바꿔 준다). 원점은 전장의 왼쪽 위.

signal cell_selected(cell: int)
signal sell_requested(cell: int)
signal drag_changed(cell: int)
signal drag_moved

const GROUND_A := Color("#2b3342")
const GROUND_B := Color("#262d3b")
const TRACK_COLOR := Color("#4a443f")
const TRACK_EDGE := Color("#6b6156")
const YANG := Color("#ffd24a")
const YIN := Color("#4452b8")
const DRAG_THRESHOLD := 6.0
## 끄는 기물을 손가락 위로 올려 가려지지 않게 한다
const DRAG_LIFT := Vector2(0, -20)

var state: RunState
var views: Dictionary[int, UnitView] = {}
var selected: int = -1
var is_dragging: bool = false
## 화면 좌표가 판매 구역 위인가
var is_sell_area: Callable = func(_point: Vector2) -> bool: return false

var _unit_layer: Node2D
var _overlay: Node2D
var _press_cell := -1
var _press_at := Vector2.ZERO
var _hover := -1


func _ready() -> void:
	_unit_layer = $Units
	_overlay = $Overlay
	_overlay.draw.connect(_draw_overlay)


func setup(run_state: RunState) -> void:
	state = run_state
	_cancel_press()
	selected = -1
	for view: UnitView in views.values():
		view.queue_free()
	views.clear()
	state.changed.connect(refresh)
	refresh()


## 상태에 맞춰 기물 노드를 다시 맞춘다.
func refresh() -> void:
	for cell: int in views.keys():
		if not state.units.has(cell):
			views[cell].queue_free()
			views.erase(cell)
	var aura := Color.TRANSPARENT
	for tag in state.chosen:
		if state.tiers[tag] == DataTables.get_top_tier(tag):
			aura = get_tag_color(tag)
	for cell in state.units:
		if not views.has(cell):
			views[cell] = UnitView.new()
			_unit_layer.add_child(views[cell])
		views[cell].setup(state.units[cell])
		views[cell].aura = aura
		if not (is_dragging and cell == _press_cell):
			views[cell].position = TrackLayout.cells[cell]
	if _press_cell >= 0 and not state.units.has(_press_cell):
		_cancel_press()  # 들고 있던 기물이 합성으로 사라졌다
	if selected >= 0 and not state.units.has(selected):
		select(-1)
	queue_redraw()
	_overlay.queue_redraw()


static func get_tag_color(tag: StringName) -> Color:
	return UnitShape.COLORS.get(tag, Color("#c49aff"))


func get_view(cell: int) -> UnitView:
	return views.get(cell)


func select(cell: int) -> void:
	selected = cell
	cell_selected.emit(cell)
	_overlay.queue_redraw()


#region 입력

func _to_board(event: InputEventMouse) -> Vector2:
	return (make_input_local(event) as InputEventMouse).position


func _unhandled_input(event: InputEvent) -> void:
	var press := event as InputEventMouseButton
	if state == null or press == null or press.button_index != MOUSE_BUTTON_LEFT or not press.pressed:
		return
	var cell := TrackLayout.get_cell_at(_to_board(press))
	if cell >= 0 and state.units.has(cell):
		_press_cell = cell
		_press_at = _to_board(press)
	else:
		select(-1)


## 놓는 순간은 UI 위(판매 구역)일 수도 있어서 _input에서 먼저 받는다.
func _input(event: InputEvent) -> void:
	if _press_cell < 0:
		return
	if event is InputEventMouseMotion:
		var at := _to_board(event)
		if not is_dragging and at.distance_to(_press_at) > DRAG_THRESHOLD:
			is_dragging = true
			views[_press_cell].z_index = 5
			select(-1)
			drag_changed.emit(_press_cell)
		if is_dragging:
			_hover = TrackLayout.get_cell_at(at)
			views[_press_cell].position = at + DRAG_LIFT
			_overlay.queue_redraw()
	elif event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var from := _press_cell
		var was_dragging := is_dragging
		_cancel_press()
		if not was_dragging:
			select(from if selected != from else -1)
			return
		get_viewport().set_input_as_handled()
		var to := TrackLayout.get_cell_at(_to_board(event))
		if is_sell_area.call(event.position):
			sell_requested.emit(from)
		elif to >= 0 and to != from:
			drag_moved.emit()
			state.move(from, to)
		refresh()


func _cancel_press() -> void:
	if is_dragging and views.has(_press_cell):
		views[_press_cell].z_index = 0
	var was_dragging := is_dragging
	_press_cell = -1
	_hover = -1
	is_dragging = false
	if was_dragging:
		drag_changed.emit(-1)
	_overlay.queue_redraw()

#endregion


#region 그리기

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, TrackLayout.SIZE), TRACK_COLOR)
	for d in range(36, int(TrackLayout.length), 72):
		var at := TrackLayout.sample(d)
		var dir := TrackLayout.get_direction(d)
		draw_polyline([at - dir * 3 + dir.orthogonal() * 5, at + dir * 3, at - dir * 3 - dir.orthogonal() * 5], TRACK_EDGE, 2.0)
	for cell in TrackLayout.CELL_COUNT:
		var rect := _get_rect(cell)
		draw_rect(rect, GROUND_A if cell % 2 == 0 else GROUND_B)
		if state == null:
			continue
		if state.is_yin_cell(cell):
			_draw_yin(self, rect, 0.55)
		elif state.is_yang_cell(cell):
			_draw_yang(self, rect, 0.4)
	draw_string(UiStyle.get_font(), Vector2(4, 13), "입구", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#c8bda8"))


func _get_rect(cell: int) -> Rect2:
	return Rect2(TrackLayout.cells[cell] - Vector2.ONE * 24, Vector2.ONE * 48)


## 양: 금색 테두리와 네 귀퉁이의 햇살. 기물이 놓여도 귀퉁이가 보인다.
func _draw_yang(ci: CanvasItem, rect: Rect2, fill: float) -> void:
	ci.draw_rect(rect.grow(-1), Color(YANG, fill))
	ci.draw_rect(rect.grow(-2), YANG, false, 2.0)
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var at := rect.get_center() + corner * 17.0
		ci.draw_circle(at, 2.5, Color("#fff6cc"))
		for i in 8:
			var dir := Vector2.from_angle(TAU * i / 8.0)
			ci.draw_line(at + dir * 3.5, at + dir * 5.5, Color("#fff6cc"), 1.0)


## 음: 남색 바탕에 네 귀퉁이의 초승달
func _draw_yin(ci: CanvasItem, rect: Rect2, fill: float) -> void:
	ci.draw_rect(rect.grow(-1), Color(Color("#141a52"), fill + 0.35))
	ci.draw_rect(rect.grow(-2), Color("#7c8cff"), false, 2.0)
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var at := rect.get_center() + corner * 17.0
		ci.draw_circle(at, 4.0, Color("#c4ccff"))
		ci.draw_circle(at + Vector2(2.0, -1.0), 3.4, Color("#1c2260"))


## 사거리와, 끄는 동안의 음/양 칸 강조. 적과 기물 위에 그린다.
func _draw_overlay() -> void:
	if state == null:
		return
	var cell := _press_cell if is_dragging else selected
	if cell < 0 or not state.units.has(cell):
		return
	var spot := cell
	if is_dragging:
		for c in TrackLayout.CELL_COUNT:
			if state.is_yin_cell(c) or state.is_yang_cell(c):
				_overlay.draw_rect(_get_rect(c).grow(1), YANG if state.is_yang_cell(c) else Color("#9aa8ff"), false, 3.0)
				_overlay.draw_string_outline(UiStyle.get_font(), _get_rect(c).position + Vector2(0, 44), "양 공격" if state.is_yang_cell(c) else "음 기운", HORIZONTAL_ALIGNMENT_CENTER, 48, 10, 4, UnitShape.INK)
				_overlay.draw_string(UiStyle.get_font(), _get_rect(c).position + Vector2(0, 44), "양 공격" if state.is_yang_cell(c) else "음 기운", HORIZONTAL_ALIGNMENT_CENTER, 48, 10, YANG if state.is_yang_cell(c) else Color("#c4ccff"))
		if _hover >= 0:
			spot = _hover
			_overlay.draw_rect(_get_rect(_hover).grow(-1), Color.WHITE, false, 2.0)
	var reach := state.get_stats(cell).get_reach()
	_overlay.draw_circle(TrackLayout.cells[spot], reach, Color(1, 1, 1, 0.07))
	_overlay.draw_arc(TrackLayout.cells[spot], reach, 0.0, TAU, 64, Color(1, 1, 1, 0.75), 1.5)

#endregion
