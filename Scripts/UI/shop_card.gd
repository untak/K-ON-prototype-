class_name ShopCard
extends Button

## 상점 기물 카드 한 장. 짧게 누르면 무작위 빈칸에, 끌면 놓은 칸에 산다. 길게 누르면 설명을 본다.
## 합성할 1성이 보드에 있으면 테두리가 빛난다.

signal buy_pressed
signal drag_started
signal info_requested(row: UnitRow)

const HOLD_SECONDS := 0.35
const DRAG_THRESHOLD := 8.0

var _row: UnitRow
var _affordable: bool
var _mergeable: bool
var _held := -1.0
var _info_shown := false
var _dragged := false
var _press_at: Vector2


func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button_down.connect(func() -> void:
		_held = 0.0
		_dragged = false
		_press_at = get_local_mouse_position()
		_info_shown = false)
	button_up.connect(func() -> void: _held = -1.0)
	pressed.connect(func() -> void:
		if not _info_shown and not _dragged:
			buy_pressed.emit())


## 누른 카드는 손가락이 밖으로 나가도 움직임을 계속 받는다.
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and _held >= 0.0 and not _dragged and event.position.distance_to(_press_at) > DRAG_THRESHOLD:
		_dragged = true
		drag_started.emit()


func show_unit(row: UnitRow, affordable: bool, mergeable: bool) -> void:
	_row = row
	_affordable = affordable
	_mergeable = mergeable
	disabled = row == null
	var color: Color = UiStyle.LINE if row == null else DataTables.grades[row.grade].color
	var bg := color.darkened(0.8)
	add_theme_stylebox_override(&"normal", UiStyle.box(bg, color))
	add_theme_stylebox_override(&"hover", UiStyle.box(bg.lightened(0.06), color.lightened(0.3)))
	add_theme_stylebox_override(&"pressed", UiStyle.box(bg.darkened(0.3), color))
	add_theme_stylebox_override(&"disabled", UiStyle.box(Color("#12141c"), UiStyle.LINE.darkened(0.4)))
	modulate.a = 1.0 if affordable or row == null else 0.5
	queue_redraw()


func _process(delta: float) -> void:
	if _held >= 0.0 and not _info_shown and not _dragged:
		_held += delta / Engine.time_scale
		if _held >= HOLD_SECONDS:
			_info_shown = true
			info_requested.emit(_row)


func _draw() -> void:
	if _row == null:
		return
	var font := UiStyle.get_font()
	UnitShape.draw(self, _row, Vector2(size.x / 2, 30), 17.0, 0, 11)
	draw_string(font, Vector2(0, 64), _row.name, HORIZONTAL_ALIGNMENT_CENTER, size.x, 11, UiStyle.TEXT)
	draw_string(font, Vector2(0, 78), "%s · %s" % [_row.element, _row.job], HORIZONTAL_ALIGNMENT_CENTER, size.x, 10, UiStyle.TEXT_DIM)
	draw_string(font, Vector2(0, 93), "%d엽전" % _row.get_cost(), HORIZONTAL_ALIGNMENT_CENTER, size.x, 11, UiStyle.GOLD)
	if _mergeable:
		draw_rect(Rect2(Vector2.ONE, size - Vector2.ONE * 2), Color("#7affb0"), false, 2.0)
		draw_string_outline(font, Vector2(3, 11), "합성", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, 3, UnitShape.INK)
		draw_string(font, Vector2(3, 11), "합성", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("#7affb0"))
