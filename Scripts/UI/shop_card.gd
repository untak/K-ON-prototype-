class_name ShopCard
extends Button

## 상점 기물 카드 한 장. 짧게 누르면 대기석(없으면 빈칸)에, 끌면 놓은 칸에 산다. 길게 누르면 설명을 본다.
## 합성할 1성이 있으면 테두리가 분홍으로 바뀌고 합성 뒤의 별이 깜빡인다. 사면 수가 오르는 주력 태그는 오른쪽 위에 표시한다.

signal buy_pressed
signal drag_started
signal info_requested(row: UnitRow)

const HOLD_SECONDS := 0.35
const DRAG_THRESHOLD := 8.0
## 등급 색 어느 것과도 겹치지 않는 색
const MERGE_COLOR := Color("#ff4f8b")

var _row: UnitRow
var _affordable: bool
## 사면 합성되어 되는 별 (합성이 없으면 0)
var _merge_star: int
var _gains: Array[StringName] = []
var _stories: Array[StringName] = []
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


func show_unit(row: UnitRow, affordable: bool, merge_star: int, gains: Array[StringName], stories: Array[StringName]) -> void:
	_gains = gains
	_stories = stories
	_row = row
	_affordable = affordable
	_merge_star = merge_star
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
	if _merge_star > 0:
		queue_redraw()
	if _held >= 0.0 and not _info_shown and not _dragged:
		_held += delta / Engine.time_scale
		if _held >= HOLD_SECONDS:
			_info_shown = true
			info_requested.emit(_row)


func _draw() -> void:
	if _row == null:
		return
	var font := UiStyle.get_font()
	UnitShape.draw(self, _row, Vector2(size.x / 2, 36), 17.0, 0, 11)
	draw_string(font, Vector2(0, 70), _row.name, HORIZONTAL_ALIGNMENT_CENTER, size.x, 11 if _row.name.length() < 6 else 10, UiStyle.TEXT)
	draw_string(font, Vector2(0, 85), _row.get_tag_text(), HORIZONTAL_ALIGNMENT_CENTER, size.x, 10, UiStyle.TEXT_DIM)
	draw_string(font, Vector2(0, 101), "%d엽전" % _row.get_cost(), HORIZONTAL_ALIGNMENT_CENTER, size.x, 11, UiStyle.GOLD)
	for i in _gains.size():
		var color := BoardView.get_tag_color(_gains[i])
		var top := 2 + i * 15 + (13 if _merge_star > 0 else 0)  # 합성 별 아래로
		var box := Rect2(size.x - 2 - 9.0 * _gains[i].length() - 13, top, 9.0 * _gains[i].length() + 13, 14)
		draw_rect(box, color.darkened(0.25))
		draw_rect(box, UiStyle.GOLD, false, 1.0)
		draw_string_outline(font, box.position + Vector2(0, 11), "%s+1" % _gains[i], HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 9, 3, UnitShape.INK)
		draw_string(font, box.position + Vector2(0, 11), "%s+1" % _gains[i], HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 9, Color.WHITE)
	if not _stories.is_empty() and _merge_star == 0:  # 사면 진행되는 설화 하나
		var info: Dictionary = DataTables.stories[_stories[0]]
		draw_string_outline(font, Vector2(3, 12), "◆" + info.short, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, 4, UnitShape.INK)
		draw_string(font, Vector2(3, 12), "◆" + info.short, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, info.color.lightened(0.2))
	if _merge_star > 0:
		draw_rect(Rect2(Vector2(1.5, 1.5), size - Vector2(3, 3)), MERGE_COLOR, false, 3.0)
		draw_string_outline(font, Vector2(4, 13), "합성", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, 3, UnitShape.INK)
		draw_string(font, Vector2(4, 13), "합성", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, MERGE_COLOR.lightened(0.3))
		var alpha := 0.35 + 0.65 * absf(sin(Time.get_ticks_msec() / 250.0))
		var stars := "★".repeat(_merge_star)
		draw_string_outline(font, Vector2(0, 13), stars, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 4, 11, 4, Color(UnitShape.INK, alpha))
		draw_string(font, Vector2(0, 13), stars, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 4, 11, Color(UiStyle.GOLD, alpha))
