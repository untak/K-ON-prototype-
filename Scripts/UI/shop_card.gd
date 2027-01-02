class_name ShopCard
extends Button

## 상점 기물 카드 한 장. 짧게 누르면 대기석(없으면 빈칸)에, 끌면 놓은 칸에 산다. 길게 누르면 설명을 본다.
## 한지 카드. 맨 위 먹 띠에 합성(과 합성 뒤의 별)이나 사면 오르는 주력 태그·설화를 적고, 맨 아래 띠가 등급 색이다(신화는 위아래 오색).

signal buy_pressed
signal drag_started
signal info_requested(row: UnitRow)

const HOLD_SECONDS := 0.35
const DRAG_THRESHOLD := 8.0
const HEAD := 16.0
const BAND := 5.0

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


## 누르고 있는 동안 상점이 바뀌면, 떼어도 새 기물을 사지 않는다.
func cancel_press() -> void:
	_held = -1.0
	_info_shown = true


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
	add_theme_stylebox_override(&"normal", UiStyle.box(UiStyle.CARD, UiStyle.LINE))
	add_theme_stylebox_override(&"hover", UiStyle.box(UiStyle.CARD.lightened(0.15), UiStyle.TEXT))
	add_theme_stylebox_override(&"pressed", UiStyle.box(UiStyle.CARD.darkened(0.15), UiStyle.TEXT))
	add_theme_stylebox_override(&"disabled", UiStyle.box(UiStyle.INNER, UiStyle.LINE))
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
	UnitShape.draw(self, _row, Vector2(size.x / 2, 38), 17.0, 0, 11)
	draw_string(font, Vector2(0, 72), _row.name, HORIZONTAL_ALIGNMENT_CENTER, size.x, 12, UiStyle.CARD_INK)
	draw_string(font, Vector2(0, 87), _row.get_tag_text(), HORIZONTAL_ALIGNMENT_CENTER, size.x, 11, Color(UiStyle.CARD_INK, 0.75))
	var price := str(_row.get_cost())
	var width := font.get_string_size(price, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	var left := (size.x - width - 14.0) / 2.0
	UiStyle.draw_coin(self, Vector2(left + 5.0, 97), 5.0)
	draw_string(font, Vector2(left + 14.0, 101), price, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UiStyle.CARD_INK)
	var band := Rect2(1, size.y - BAND - 1, size.x - 2, BAND)
	if _row.grade == UiStyle.MYTH_GRADE:
		UiStyle.draw_five_band(self, band)
		UiStyle.draw_five_band(self, Rect2(1, 1, size.x - 2, BAND))
	else:
		var grade: Color = DataTables.grades[_row.grade].color
		draw_rect(band, Color("#8d8574") if _row.grade == 1 else grade)
	_draw_head(font)


## 맨 위 먹 띠: 합성이 먼저, 아니면 오르는 주력 태그, 아니면 진행되는 설화
func _draw_head(font: Font) -> void:
	var text := ""
	var color := UiStyle.TEXT
	if _merge_star > 0:
		text = "합성 " + "★".repeat(_merge_star)
	elif not _gains.is_empty():
		text = " ".join(_gains.map(func(t: StringName) -> String: return "%s+1" % t))
		color = BoardView.get_tag_color(_gains[0])
	elif not _stories.is_empty():
		var info: Dictionary = DataTables.stories[_stories[0]]
		text = "◆" + info.short
		color = info.color.lightened(0.3)
	if text.is_empty():
		return
	var top := BAND + 1.0 if _row.grade == UiStyle.MYTH_GRADE else 1.0
	draw_rect(Rect2(1, top, size.x - 2, HEAD), UiStyle.CARD_INK)
	draw_string(font, Vector2(0, top + 12), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 11, color)
