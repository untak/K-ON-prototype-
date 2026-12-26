class_name StoryPanel
extends PanelContainer

## 설화 책: 음양 조화 하는 법과, 설화마다 필요한 기물·효과. 가진 기물은 밝게 보인다.

const ROW := 62.0

var state: RunState

var _list := Control.new()


func _init() -> void:
	add_theme_stylebox_override(&"panel", UiStyle.box(Color("#141822"), UiStyle.GOLD, 1, 7))
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 3)
	add_child(box)
	var top := HBoxContainer.new()
	var title := UiStyle.label("설화 책 · 전투마다 한 번씩, 왼쪽 단추로 발동", 12, UiStyle.GOLD)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	var close := UiStyle.button("닫기", UiStyle.PANEL.lightened(0.1), 11, hide)
	close.custom_minimum_size = Vector2(52, 28)
	top.add_child(close)
	box.add_child(top)
	_list.custom_minimum_size = Vector2(330, DataTables.stories.size() * ROW)
	_list.draw.connect(_draw_list)
	box.add_child(_list)
	var help := UiStyle.label("음양 조화: 음·양 칸에 %d초 서면 기운을 머금는다. 반대 칸으로 옮기면 %s배 스킬이 바로 나가고, 이번 전투 동안 모두 공격력 +%d%%. %d번마다 태극, 모두가 함께 %s배로 쓴다." % [DataTables.config_int(&"ChargeSeconds"), String.num(DataTables.config(&"HarmonyPower"), 1).trim_suffix(".0"), DataTables.config_int(&"HarmonyAtk"), DataTables.config_int(&"TaegeukCount"), String.num(DataTables.config(&"TaegeukPower"), 1).trim_suffix(".0")], 11)
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.custom_minimum_size.x = 326
	box.add_child(help)


func open() -> void:
	show()
	refresh()


func refresh() -> void:
	if visible:
		_list.queue_redraw()


func _draw_list() -> void:
	if state == null:
		return
	var font := UiStyle.get_font()
	var field: Dictionary[UnitRow, int] = {}
	for piece in state.get_field_pieces():
		field[piece.row] = maxi(field.get(piece.row, 0), piece.star)
	var y := 0.0
	for id in DataTables.stories:
		var info: Dictionary = DataTables.stories[id]
		var done := state.is_story_done(id)
		var color: Color = info.color
		_list.draw_rect(Rect2(0, y, _list.size.x, ROW - 3), color.darkened(0.65 if done else 0.84))
		if done:
			_list.draw_rect(Rect2(1, y + 1, _list.size.x - 2, ROW - 5), UiStyle.GOLD, false, 1.0)
		_list.draw_string(font, Vector2(6, y + 15), "%s %d/%d" % [info.name, state.story_counts.get(id, 0), info.need], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, color.lightened(0.3))
		for i: int in info.units.size():
			var row: UnitRow = info.units[i]
			var at := Vector2(17 + i * 30, y + 39)
			UnitShape.draw(_list, row, at, 11.0, 0, 9)
			if not field.has(row):
				_list.draw_circle(at, 14.5, Color(color.darkened(0.84), 0.6))
		_list.draw_multiline_string(font, Vector2(162, y + 14), info.desc, HORIZONTAL_ALIGNMENT_LEFT, _list.size.x - 166, 10, 4, UiStyle.TEXT if done else UiStyle.TEXT.darkened(0.2))
		y += ROW
