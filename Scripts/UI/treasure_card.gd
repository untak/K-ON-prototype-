class_name TreasureCard
extends Control

## 보물 카드 한 장. 뒤집힌 채 나와 차례로 열린다. 전설은 열리기 전에 금빛이 새어 나온다.
## 아직 덮인 카드를 누르면 바로 열리고, 열린 카드를 누르면 고른다.

signal picked
signal skip_requested

const SIZE := Vector2(94, 176)
const FLIP := 0.28
const LEAK := 1.1
const COLORS: Dictionary[int, Color] = {1: Color("#aab4c8"), 2: Color("#3f8cff"), 3: Color("#ffd21f")}
const GRADES: Dictionary[int, String] = {1: "일반", 2: "희귀", 3: "전설"}

var offer: Dictionary
## 상점 구간에서만 0보다 크다
var cost: int = 0
var enabled: bool = true

var _info: Dictionary
var _wait: float
var _time := 0.0
var _opened := false
var _leaked := false


func _init(data: Dictionary, delay: float, price: int = 0, can_pay: bool = true) -> void:
	offer = data
	_info = DataTables.treasures[offer.id]
	cost = price
	enabled = can_pay
	custom_minimum_size = SIZE
	z_index = int(is_legendary())  # 새어 나온 빛이 옆 카드 위로 번진다
	_wait = delay + (LEAK if _info.grade == 3 else 0.0)


func is_legendary() -> bool:
	return _info.grade == 3


func is_open() -> bool:
	return _time >= _wait + FLIP


func open_now() -> void:
	_time = maxf(_time, _wait + FLIP)


func _process(delta: float) -> void:
	_time += delta / Engine.time_scale
	if is_legendary() and not _leaked and _time >= _wait - LEAK:
		_leaked = true
		GameSfx.legend()
	if not _opened and _time >= _wait:
		_opened = true
		GameSfx.star_up()
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if not is_open():
			skip_requested.emit()
		elif enabled:
			picked.emit()


func _draw() -> void:
	var turn := clampf((_time - _wait) / FLIP, 0.0, 1.0)
	var center := SIZE / 2
	var glow := clampf((_time - _wait + LEAK) / LEAK, 0.0, 1.0) if is_legendary() else 0.0
	if glow > 0.0:
		_draw_light(center, glow, turn)
	var width := maxf(absf(cos(turn * PI)), 0.02)
	draw_set_transform(Vector2(center.x * (1.0 - width), 0), 0.0, Vector2(width, 1.0))
	if turn < 0.5:
		_draw_back(glow)
	else:
		_draw_front()
	draw_set_transform(Vector2.ZERO)


## 카드 틈에서 새어 나오는 금빛: 뒤쪽 빛살과 번지는 테두리
func _draw_light(center: Vector2, glow: float, turn: float) -> void:
	var power := glow * (1.0 - turn * 0.55)
	for i in 14:
		var angle := TAU * i / 14.0 + _time * 0.5
		var length := (96.0 + 22.0 * sin(_time * 5.0 + i * 1.7)) * power
		var side := Vector2.from_angle(angle + PI / 2) * 5.0
		var tip := center + Vector2.from_angle(angle) * length
		draw_colored_polygon([center - side, center + side, tip], Color(1.0, 0.82, 0.25, 0.4 * power))
	for i in 4:
		draw_rect(Rect2(Vector2.ZERO, SIZE).grow(2.0 + i * 2.5), Color(1.0, 0.85, 0.35, 0.4 * power * (1.0 - i * 0.22)), false, 3.0)


func _draw_back(glow: float) -> void:
	draw_rect(Rect2(Vector2.ZERO, SIZE), Color("#2a2236"))
	draw_rect(Rect2(Vector2.ZERO, SIZE).grow(-1), Color("#6a5a8a").lerp(Color("#ffe27a"), glow), false, 2.0)
	draw_rect(Rect2(Vector2.ZERO, SIZE).grow(-7), Color("#4a3e62"), false, 1.0)
	draw_arc(SIZE / 2, 22.0, 0.0, TAU, 32, Color("#6a5a8a").lerp(Color("#ffe27a"), glow), 2.0)
	draw_string(UiStyle.get_font(), Vector2(0, SIZE.y / 2 + 7), "보", HORIZONTAL_ALIGNMENT_CENTER, SIZE.x, 20, Color("#8a78b0").lerp(Color("#fff0b0"), glow))


func _draw_front() -> void:
	var font := UiStyle.get_font()
	var color: Color = COLORS[_info.grade]
	var dim := 1.0 if enabled else 0.5
	draw_rect(Rect2(Vector2.ZERO, SIZE), color.darkened(0.78))
	draw_rect(Rect2(Vector2.ZERO, SIZE).grow(-1), Color(color, dim), false, 2.0)
	draw_string(font, Vector2(0, 18), GRADES[_info.grade], HORIZONTAL_ALIGNMENT_CENTER, SIZE.x, 11, Color(color, dim))
	if offer.id == &"token":  # 증표는 태그가 먼저 보여야 한다
		var tag_color := BoardView.get_tag_color(offer.tag)
		draw_rect(Rect2(12, 26, SIZE.x - 24, 26), tag_color.darkened(0.3))
		draw_string_outline(font, Vector2(0, 45), "%s +1" % offer.tag, HORIZONTAL_ALIGNMENT_CENTER, SIZE.x, 15, 4, UnitShape.INK)
		draw_string(font, Vector2(0, 45), "%s +1" % offer.tag, HORIZONTAL_ALIGNMENT_CENTER, SIZE.x, 15, Color.WHITE)
	draw_string(font, Vector2(0, 72 if offer.id == &"token" else 46), _info.name, HORIZONTAL_ALIGNMENT_CENTER, SIZE.x, 13, Color(UiStyle.TEXT, dim))
	draw_multiline_string(font, Vector2(6, 90 if offer.id == &"token" else 68), _info.desc, HORIZONTAL_ALIGNMENT_CENTER, SIZE.x - 12, 10, -1, Color(UiStyle.TEXT, 0.9 * dim))
	if cost > 0:
		draw_string(font, Vector2(0, SIZE.y - 9), "%d엽전" % cost, HORIZONTAL_ALIGNMENT_CENTER, SIZE.x, 13, Color(UiStyle.GOLD, dim))
