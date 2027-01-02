class_name DamagePanel
extends PanelContainer

## 기물별 피해량 창. 전장을 가리지 않게 상점 자리에 뜨고, 전투 중에도 계속 갱신된다.

const ROW_HEIGHT := 19.0
const REFRESH_SECONDS := 0.25
## 기본 공격 / 스킬 / 화상·처형
const COLORS: Array[Color] = [Color("#d8dce8"), Color("#5ab4ff"), Color("#ff8a3c")]
const KIND_NAMES: Array[String] = ["기본 공격", "스킬", "화상·처형"]

var state: RunState

var _is_whole_run := false
var _left := 0.0
var _title := UiStyle.label("", 12, UiStyle.TEXT)
var _toggle: Button
var _list := Control.new()
var _legend := Control.new()
var _rows: Array[Dictionary] = []
var _total := 0.0


func _init() -> void:
	UiStyle.titled(_title)
	add_theme_stylebox_override(&"panel", UiStyle.box(UiStyle.INNER, UiStyle.LINE, 1, 6))
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 3)
	add_child(box)
	var top := HBoxContainer.new()
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_title)
	_toggle = UiStyle.button("", UiStyle.BUTTON, 11, func() -> void:
		_is_whole_run = not _is_whole_run
		refresh())
	_toggle.custom_minimum_size = Vector2(84, 28)
	top.add_child(_toggle)
	var close := UiStyle.button("닫기", UiStyle.PANEL.lightened(0.1), 11, hide)
	close.custom_minimum_size = Vector2(52, 28)
	top.add_child(close)
	box.add_child(top)
	_legend.custom_minimum_size.y = 12
	_legend.draw.connect(_draw_legend)
	box.add_child(_legend)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.mouse_filter = Control.MOUSE_FILTER_PASS
	_list.draw.connect(_draw_list)
	scroll.add_child(_list)
	hide()


func open() -> void:
	show()
	refresh()


func _process(delta: float) -> void:
	if not visible:
		return
	_left -= delta / Engine.time_scale
	if _left <= 0.0:
		refresh()


func refresh() -> void:
	_left = REFRESH_SECONDS
	if state == null:
		return
	var meter := state.log.get_run_meter() if _is_whole_run else state.log.get_last_meter()
	_title.text = "피해량 · " + ("이번 판 전체" if _is_whole_run else state.log.battles.back().name if not state.log.battles.is_empty() else "전투 전")
	_toggle.text = "전투 하나만" if _is_whole_run else "이번 판 전체"
	_rows = meter.get_sorted()
	_total = meter.get_total()
	_list.custom_minimum_size.y = maxf(_rows.size(), 1.0) * ROW_HEIGHT
	_list.queue_redraw()


func _draw_legend() -> void:
	var x := 2.0
	for i in KIND_NAMES.size():
		_legend.draw_rect(Rect2(x, 2, 8, 8), COLORS[i])
		_legend.draw_string(UiStyle.get_font(), Vector2(x + 11, 10), KIND_NAMES[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 10, UiStyle.TEXT_DIM)
		x += 66


func _draw_list() -> void:
	var font := UiStyle.get_font()
	if _rows.is_empty():
		_list.draw_string(font, Vector2(0, 14), "전투를 시작하면 여기에 쌓인다", HORIZONTAL_ALIGNMENT_CENTER, _list.size.x, 11, UiStyle.TEXT_DIM)
		return
	# 막대는 1등을 기준으로 채운다
	var best := maxf(DamageMeter.get_sum(_rows[0]), 1.0)
	var right := _list.size.x - 10.0  # 스크롤 막대 자리
	var bar := Rect2(104, 4, right - 104 - 82, 11)
	for i in _rows.size():
		var entry := _rows[i]
		var row: UnitRow = entry.row
		var y := i * ROW_HEIGHT
		var sum := DamageMeter.get_sum(entry)
		var points := PackedVector2Array()
		for p in UnitShape.get_points(row.job):
			points.append(Vector2(8, y + 9.5) + p * 5.5)
		_list.draw_colored_polygon(points, UnitShape.get_color(row))
		var grade: Color = DataTables.grades[row.grade].color
		_list.draw_string(font, Vector2(18, y + 13), row.name, HORIZONTAL_ALIGNMENT_LEFT, 62, 10, grade.lightened(0.2))
		for k: int in entry.star:
			UnitShape.draw_star(_list, Vector2(84 + k * 7, y + 9.5), 3.2)
		var x := bar.position.x
		_list.draw_rect(Rect2(x, y + bar.position.y, bar.size.x, bar.size.y), Color("#0c0e14"))
		for kind in COLORS.size():
			var width: float = bar.size.x * entry.amounts[kind] / best
			_list.draw_rect(Rect2(x, y + bar.position.y, width, bar.size.y), COLORS[kind])
			x += width
		_list.draw_string(font, Vector2(right - 80, y + 13), format(sum), HORIZONTAL_ALIGNMENT_RIGHT, 48, 10, UiStyle.TEXT)
		_list.draw_string(font, Vector2(right - 32, y + 13), "%d%%" % roundi(sum / maxf(_total, 1.0) * 100.0), HORIZONTAL_ALIGNMENT_RIGHT, 32, 10, UiStyle.TEXT)


## 12345 -> "12,345"
static func format(amount: float) -> String:
	var text := str(roundi(amount))
	for at in range(text.length() - 3, 0, -3):
		text = text.insert(at, ",")
	return text
