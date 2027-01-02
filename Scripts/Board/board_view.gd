class_name BoardView
extends Node2D

## 전장과 대기석을 그리고, 기물 선택과 드래그(이동·교환·합성·판매, 상점 카드의 구매 배치)를 받는다. 마우스와 터치가 같은 길로 들어온다
## (Godot이 첫 손가락 터치를 마우스 이벤트로 바꿔 준다). 원점은 전장의 왼쪽 위.

signal cell_selected(cell: int)
signal sell_requested(cell: int)
signal drag_changed(cell: int)
signal drag_moved
## 상점 카드를 끄는 동안 true
signal buy_drag_changed(active: bool)

## 배치 칸 바닥: 길이 많이 닿는 칸일수록 진하다
const GROUND_LOW := Color("#232936")
const GROUND_HIGH := Color("#3d5470")
const TRACK_COLOR := Color("#4a443f")
const TRACK_EDGE := Color("#6b6156")
const YANG := Color("#ffd24a")
const MERGE := Color("#7affb0")
const YIN := Color("#4452b8")
const DRAG_THRESHOLD := 6.0
## 끄는 기물을 손가락 위로 올려 가려지지 않게 한다
const DRAG_LIFT := Vector2(0, -20)

var state: RunState
var views: Dictionary[int, UnitView] = {}
var selected: int = -1
var is_locked := false
var is_dragging: bool = false
## 화면 좌표가 판매 구역 위인가
var is_sell_area: Callable = func(_point: Vector2) -> bool: return false

## 비어 있지 않으면 (from, to)가 true인 옮기기만 받는다 (튜토리얼). 팔 수도 없다
var move_filter: Callable
var _unit_layer: Node2D
var _overlay: Node2D
var _press_cell := -1
var _press_at := Vector2.ZERO
var _hover := -1
## 상점에서 끌고 있는 카드와 그 모습
var _buy_slot := -1
var _ghost: UnitView


func _ready() -> void:
	_unit_layer = $Units
	_overlay = $Overlay
	_overlay.draw.connect(_draw_overlay)


func setup(run_state: RunState) -> void:
	state = run_state
	cancel_drag()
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
		if state.tiers[tag] == DataTables.TOP_TIER:
			aura = get_tag_color(tag)
	for cell in state.units:
		if not views.has(cell):
			views[cell] = UnitView.new()
			_unit_layer.add_child(views[cell])
		views[cell].setup(state.units[cell])
		views[cell].aura = Color.TRANSPARENT if TrackLayout.is_bench(cell) else aura
		views[cell].scale = Vector2.ONE * UnitView.VIEW_SCALE
		views[cell].has_twin = state.has_twin(state.units[cell])
		if not (is_dragging and cell == _press_cell):
			views[cell].position = TrackLayout.cells[cell]
	if _press_cell >= 0 and not state.units.has(_press_cell):
		cancel_drag()  # 들고 있던 기물이 사라졌다
	if _buy_slot >= 0 and state.shop[_buy_slot] != _ghost.piece.row:
		cancel_drag()  # 끄는 사이에 상점이 바뀌었다
	if selected >= 0 and not state.units.has(selected):
		select(-1)
	queue_redraw()
	_overlay.queue_redraw()


static func get_tag_color(tag: StringName) -> Color:
	return UnitShape.COLORS.get(tag, Color("#c49aff"))


func get_view(cell: int) -> UnitView:
	return views.get(cell)


## 일시 정지: 누르면 설명만 보이고 끌 수 없다.
func set_locked(locked: bool) -> void:
	cancel_drag()
	is_locked = locked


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


## 상점 카드를 끌기 시작했다. 놓을 때까지 1성 기물을 손끝에 띄운다.
func begin_buy_drag(slot: int) -> void:
	cancel_drag()
	select(-1)
	_buy_slot = slot
	_ghost = UnitView.new()
	_ghost.setup(UnitPiece.new(state.shop[slot], 1))
	_ghost.z_index = 5
	_ghost.hide()  # 첫 움직임에서 제자리에 나타난다
	_unit_layer.add_child(_ghost)
	is_dragging = true
	buy_drag_changed.emit(true)
	_overlay.queue_redraw()


## 놓는 순간은 UI 위(판매 구역)일 수도 있어서 _input에서 먼저 받는다.
func _input(event: InputEvent) -> void:
	if _press_cell < 0 and _buy_slot < 0:
		return
	if event is InputEventMouseMotion:
		var at := _to_board(event)
		if is_locked:
			return
		if not is_dragging and at.distance_to(_press_at) > DRAG_THRESHOLD:
			is_dragging = true
			views[_press_cell].z_index = 5
			select(-1)
			drag_changed.emit(_press_cell)
		if is_dragging:
			_hover = TrackLayout.get_cell_at(at)
			var view := _ghost if _buy_slot >= 0 else views[_press_cell]
			view.position = at + DRAG_LIFT
			view.show()
			_overlay.queue_redraw()
	elif event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var to := TrackLayout.get_cell_at(_to_board(event))
		if _buy_slot >= 0:
			_drop_card(to)  # 카드 단추도 떼는 순간을 받아야 하므로 이벤트를 막지 않는다
		else:
			_drop_unit(to, is_sell_area.call(event.position))


func _drop_card(to: int) -> void:
	var slot := _buy_slot
	cancel_drag()
	if to >= 0 and not state.buy(slot, to):
		var is_full := not state.units.has(to) and state.is_field_full()
		state.notice.emit("출전 수가 꽉 찼다 (%d명)" % state.get_field_limit() if is_full else "빈칸이나 같은 1성 위에 놓아야 한다")


func _drop_unit(to: int, is_sell: bool) -> void:
	var from := _press_cell
	var was_dragging := is_dragging
	cancel_drag()
	if not was_dragging:
		select(from if selected != from else -1)
		return
	get_viewport().set_input_as_handled()
	if move_filter.is_valid() and (is_sell or to < 0 or not move_filter.call(from, to)):
		pass
	elif is_sell:
		sell_requested.emit(from)
	elif to >= 0 and to != from:
		drag_moved.emit()
		state.move(from, to)
	refresh()


func cancel_drag() -> void:
	if is_dragging and views.has(_press_cell):
		views[_press_cell].z_index = 0
	var was_unit := is_dragging and _buy_slot < 0
	var was_card := _buy_slot >= 0
	_press_cell = -1
	_buy_slot = -1
	_hover = -1
	is_dragging = false
	if was_card:
		_ghost.queue_free()
		_ghost = null
		buy_drag_changed.emit(false)
	if was_unit:
		drag_changed.emit(-1)
	_overlay.queue_redraw()

#endregion


#region 그리기

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, TrackLayout.SIZE), TRACK_COLOR)
	for d in range(int(TrackLayout.CELL * 1.5), int(TrackLayout.length - TrackLayout.CELL), int(TrackLayout.CELL * 1.5)):
		var at := TrackLayout.sample(d)
		var dir := TrackLayout.get_direction(d)
		draw_polyline([at - dir * 4 + dir.orthogonal() * 7, at + dir * 4, at - dir * 4 - dir.orthogonal() * 7], TRACK_EDGE, 2.0)
	# 입구와 출구 사이는 놓을 수 없는 빈자리
	draw_rect(Rect2(Vector2(1, 6) * TrackLayout.CELL, Vector2(3, 1) * TrackLayout.CELL), Color("#13161d"))
	if state != null:
		_draw_field_count(Rect2(Vector2(1, 6) * TrackLayout.CELL, Vector2(3, 1) * TrackLayout.CELL))
	for cell in TrackLayout.SLOT_COUNT:
		var rect := TrackLayout.get_rect(cell)
		if TrackLayout.is_bench(cell):
			draw_rect(rect, Color("#191d28"))
			draw_rect(rect.grow(-0.5), UiStyle.LINE, false, 1.0)
			draw_string(UiStyle.get_font(), rect.position + Vector2(0, 31), "대기", HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 11, UiStyle.LINE.lightened(0.15))
			continue
		draw_rect(rect, GROUND_LOW.lerp(GROUND_HIGH, (TrackLayout.get_coverage(cell, 2) - 2) / 7.0))
		draw_rect(rect.grow(-0.5), Color("#181c26"), false, 1.0)
		if state == null:
			continue
		# 전투 중에는 옅게 두고 갈 자리 하나만 _draw_harmony_hints가 밝힌다
		var strength := 0.5 if state.in_battle else 1.0
		if state.is_yin_cell(cell):
			_draw_yin(self, rect, 0.55, strength)
		elif state.is_yang_cell(cell):
			_draw_yang(self, rect, 0.4, strength)
		if state.in_battle:
			_draw_next(cell, rect)
	if state != null and state.has_yinyang():
		_draw_taegeuk_ward()
	_draw_gate(0.0, "입구", Color("#6f8a5a"))
	_draw_gate(TrackLayout.length, "출구", Color("#c0483a"))


## 음양의 조화가 켜진 동안 진 한가운데에 옅게 뜨는 태극 결계
func _draw_taegeuk_ward() -> void:
	var at := (TrackLayout.get_rect(0).position + TrackLayout.get_rect(TrackLayout.CELL_COUNT - 1).end) / 2.0
	var r := TrackLayout.CELL * 1.35
	var warm := Color(Color("#ff8a2a"), 0.22)
	var cool := Color(Color("#cfd6ff"), 0.22)
	draw_arc(at, r / 2.0, -PI / 2.0, PI / 2.0, 24, warm, r, true)
	draw_arc(at, r / 2.0, PI / 2.0, PI * 1.5, 24, cool, r, true)
	draw_circle(at + Vector2(0, -r / 2.0), r / 2.0, warm)
	draw_circle(at + Vector2(0, r / 2.0), r / 2.0, cool)
	draw_arc(at, r, 0.0, TAU, 48, Color(UiStyle.GOLD, 0.5), 2.0, true)
	draw_string(UiStyle.get_font(), at + Vector2(-r, 4), "음양의 조화", HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, 12, Color(1, 1, 1, 0.7))


## 출전 수. 더 세울 수 있으면 금색으로 알린다.
func _draw_field_count(rect: Rect2) -> void:
	var limit := state.get_field_limit()
	var hint := "더 세울 수 있다"
	if state.is_field_full():
		hint = "전장이 꽉 찼다" if limit >= TrackLayout.CELL_COUNT else "레벨업하면 +%d" % mini(DataTables.config_int(&"FieldPerLevel"), TrackLayout.CELL_COUNT - limit)
	var color := UiStyle.TEXT if state.is_field_full() else UiStyle.GOLD
	draw_string(UiStyle.get_font(), rect.position + Vector2(0, 25), "출전 %d/%d" % [state.get_field_count(), limit], HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 17, color)
	draw_string(UiStyle.get_font(), rect.position + Vector2(0, 42), hint, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 11, UiStyle.TEXT_DIM)


func _draw_gate(distance: float, text: String, color: Color) -> void:
	var rect := Rect2(TrackLayout.sample(distance) - Vector2.ONE * TrackLayout.CELL / 2, Vector2.ONE * TrackLayout.CELL)
	draw_rect(rect, Color(color, 0.28))
	draw_rect(rect.grow(-1), color, false, 2.0)
	draw_string_outline(UiStyle.get_font(), rect.position + Vector2(0, TrackLayout.CELL - 6), text, HORIZONTAL_ALIGNMENT_CENTER, TrackLayout.CELL, 12, 4, UnitShape.INK)
	draw_string(UiStyle.get_font(), rect.position + Vector2(0, TrackLayout.CELL - 6), text, HORIZONTAL_ALIGNMENT_CENTER, TrackLayout.CELL, 12, color.lightened(0.5))


## 양: 금색 테두리와 네 귀퉁이의 햇살. 기물이 놓여도 귀퉁이가 보인다.
func _draw_yang(ci: CanvasItem, rect: Rect2, fill: float, strength: float) -> void:
	ci.draw_rect(rect.grow(-1), Color(YANG, fill * strength))
	ci.draw_rect(rect.grow(-2), Color(YANG, strength), false, 2.0)
	var light := Color(Color("#fff6cc"), strength)
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var at := rect.get_center() + corner * 20.0
		ci.draw_circle(at, 2.5, light)
		for i in 8:
			var dir := Vector2.from_angle(TAU * i / 8.0)
			ci.draw_line(at + dir * 3.5, at + dir * 5.5, light, 1.0)


## 음: 남색 바탕에 네 귀퉁이의 초승달
func _draw_yin(ci: CanvasItem, rect: Rect2, fill: float, strength: float) -> void:
	ci.draw_rect(rect.grow(-1), Color(Color("#141a52"), (fill + 0.35) * strength))
	ci.draw_rect(rect.grow(-2), Color(Color("#7c8cff"), strength), false, 2.0)
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var at := rect.get_center() + corner * 20.0
		ci.draw_circle(at, 4.0, Color(Color("#c4ccff"), strength))
		ci.draw_circle(at + Vector2(2.0, -1.0), 3.4, Color(Color("#1c2260"), strength))


## 다음 웨이브의 자리: 흐린 점선 테두리만
func _draw_next(cell: int, rect: Rect2) -> void:
	var color := Color(YANG, 0.35) if state.next_yang.has(cell) else Color(Color("#9aa8ff"), 0.45)
	if not state.next_yang.has(cell) and not state.next_yin.has(cell):
		return
	var inner := rect.grow(-8)
	var corners := [inner.position, Vector2(inner.end.x, inner.position.y), inner.end, Vector2(inner.position.x, inner.end.y)]
	for i in 4:
		draw_dashed_line(corners[i], corners[(i + 1) % 4], color, 1.5, 5.0)


## 사거리와, 끄는 동안의 음/양의 자리·합성 짝 강조. 적과 기물 위에 그린다.
func _draw_overlay() -> void:
	if state == null:
		return
	if not is_dragging:
		_draw_harmony_hints()
	var piece: UnitPiece = _ghost.piece if _buy_slot >= 0 else state.units.get(_press_cell if is_dragging else selected)
	if piece == null:
		return
	var spot := -1 if _buy_slot >= 0 else _press_cell if is_dragging else selected
	var from: int = -1 if _buy_slot >= 0 else state.units.find_key(piece)
	# 그 칸에 놓았을 때의 사거리 (양의 자리면 늘어난다)
	var range_at := func(c: int) -> int:
		if from >= 0:
			return state.get_range_at(from, c)
		return piece.row.range_cells + (DataTables.config_int(&"YangRange") if state.is_yang_cell(c) else 0)
	if is_dragging:
		for c in TrackLayout.SLOT_COUNT:
			if state.units.has(c) and RunState.can_merge(state.units[c], piece):
				_mark_cell(c, MERGE, "합성")
			elif TrackLayout.is_bench(c):
				continue
			elif not TrackLayout.can_reach_track(c, range_at.call(c)):
				_overlay.draw_rect(TrackLayout.get_rect(c).grow(-1), Color(0.05, 0.03, 0.06, 0.55))
				_mark_cell(c, Color("#d0584a"), "닿지 않음", 1.0)
			elif state.in_battle and piece.charge != &"" and state.get_tile(c) != Harmony.get_opposite(piece.charge):
				continue  # 머금은 기물을 끌 때는 갈 자리만 밝힌다
			elif state.is_yang_cell(c):
				_mark_cell(c, YANG, "조화!" if piece.charge == &"음" and state.harmony_chances > 0 else "양 공격")
			elif state.is_yin_cell(c):
				_mark_cell(c, Color("#9aa8ff"), "조화!" if piece.charge == &"양" and state.harmony_chances > 0 else "음 기운")
		if _hover >= 0:
			spot = _hover
			_overlay.draw_rect(TrackLayout.get_rect(_hover).grow(-1), Color.WHITE, false, 2.0)
	if spot < 0 or TrackLayout.is_bench(spot):
		return
	var reach := TrackLayout.get_reach(range_at.call(spot))
	_overlay.draw_circle(TrackLayout.cells[spot], reach, Color(1, 1, 1, 0.07))
	_overlay.draw_arc(TrackLayout.cells[spot], reach, 0.0, TAU, 64, Color(1, 1, 1, 0.75), 1.5)


## 지금 조화를 낼 수 있는 기물 하나와 갈 자리 하나. 없으면 빈 배열. 먼저 놓인 기물, 빈칸, 길이 많이 닿는 칸 순으로 고른다.
func get_ready_pair() -> Array[int]:
	if not state.in_battle or state.harmony_chances <= 0:
		return []
	var ready: Array = state.units.keys().filter(func(c: int) -> bool: return state.units[c].charge != &"" and not TrackLayout.is_bench(c))
	ready.sort_custom(func(a: int, b: int) -> bool: return state.units[a].order < state.units[b].order)
	for from: int in ready:
		var piece := state.units[from]
		var best := -1
		var best_score := -1
		for to in TrackLayout.CELL_COUNT:
			var reach := state.get_range_at(from, to)
			if to == from or state.get_tile(to) != Harmony.get_opposite(piece.charge) or not TrackLayout.can_reach_track(to, reach):
				continue
			var score := TrackLayout.get_coverage(to, reach) + (0 if state.units.has(to) else 100)
			if score > best_score:
				best = to
				best_score = score
		if best >= 0:
			return [from, best]
	return []


## 준비된 기물에서 갈 자리까지 점선을 잇고 그 자리를 빛낸다. 나머지 기물의 머금은 표시는 옅게 한다.
func _draw_harmony_hints() -> void:
	var pair := get_ready_pair()
	for cell: int in views:
		views[cell].is_dim_charge = not pair.is_empty() and cell != pair[0]
	if pair.is_empty():
		return
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.008)
	var start := TrackLayout.cells[pair[0]]
	var goal := TrackLayout.cells[pair[1]]
	var dir := start.direction_to(goal)
	var color := YANG if state.units[pair[0]].charge == &"양" else Color("#9aa8ff")
	var d := 22.0 + fposmod(Time.get_ticks_msec() * 0.03, 12.0)
	while d < start.distance_to(goal) - 16.0:
		_overlay.draw_line(start + dir * d, start + dir * (d + 6.0), Color(color, 0.85), 2.5)
		d += 12.0
	_overlay.draw_rect(TrackLayout.get_rect(pair[1]).grow(-1.0 + 2.0 * pulse), Color("#fff0b0"), false, 2.0 + pulse)


func _process(_delta: float) -> void:
	if state == null:
		return
	var owns := BattleManager.MOVE_TREASURES.any(func(id: StringName) -> bool: return state.treasures.has(id))
	for cell: int in views:
		var shown := state.in_battle and not TrackLayout.is_bench(cell)
		views[cell].show_uses = shown
		views[cell].has_move_treasure = shown and owns
	if state.in_battle:
		_overlay.queue_redraw()


func _mark_cell(cell: int, color: Color, text: String, width: float = 3.0) -> void:
	var rect := TrackLayout.get_rect(cell)
	var at := rect.position + Vector2(0, rect.size.y - 5)
	_overlay.draw_rect(rect.grow(-1), color, false, width)
	_overlay.draw_string_outline(UiStyle.get_font(), at, text, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 11, 4, UnitShape.INK)
	_overlay.draw_string(UiStyle.get_font(), at, text, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 11, color.lightened(0.2))

#endregion
