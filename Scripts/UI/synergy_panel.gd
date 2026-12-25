class_name SynergyPanel
extends PanelContainer

## 시너지 창: 태그마다 현재 수와 다음 단계, 누른 태그의 효과와 해당 기물. 최고 단계는 여기서 고른다.

var state: RunState
var selected: StringName = &"화"

var _title := UiStyle.label("", 11, UiStyle.GOLD)
var _rows: Dictionary[StringName, Button] = {}
var _detail := RichTextLabel.new()
var _toggle: Button
var _icons := Control.new()


## 아직 못 채운 다음 단계의 수 (다 채웠으면 최고 단계 수)
static func get_next_count(run: RunState, tag: StringName) -> int:
	for info: Dictionary in DataTables.synergies[tag]:
		if run.counts[tag] < info.count:
			return info.count
	return DataTables.synergies[tag].back().count


func _init() -> void:
	add_theme_stylebox_override(&"panel", UiStyle.box(Color("#141822"), UiStyle.GOLD, 1, 7))
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 4)
	add_child(box)
	var top := HBoxContainer.new()
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_title)
	var close := UiStyle.button("닫기", UiStyle.PANEL.lightened(0.1), 11, hide)
	close.custom_minimum_size = Vector2(52, 26)
	top.add_child(close)
	box.add_child(top)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override(&"h_separation", 4)
	grid.add_theme_constant_override(&"v_separation", 4)
	box.add_child(grid)
	for tag in DataTables.get_all_tags():
		var b := UiStyle.button("", UiStyle.PANEL, 11, func() -> void: open(tag))
		b.custom_minimum_size = Vector2(106, 32)
		grid.add_child(b)
		_rows[tag] = b
	_detail.bbcode_enabled = true
	_detail.fit_content = true
	_detail.scroll_active = false
	_detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_detail.add_theme_font_size_override(&"normal_font_size", 11)
	box.add_child(_detail)
	_icons.custom_minimum_size = Vector2(0, 62)
	_icons.draw.connect(_draw_icons)
	box.add_child(_icons)
	_toggle = UiStyle.button("", UiStyle.PURPLE, 12, func() -> void:
		state.toggle_top(selected)
		refresh())
	_toggle.custom_minimum_size.y = 34
	box.add_child(_toggle)


func open(tag: StringName) -> void:
	selected = tag
	show()
	refresh()


func refresh() -> void:
	if state == null or not visible:
		return
	_title.text = "시너지 · 최고 단계 %d/%d" % [state.chosen.size(), DataTables.config_int(&"TopTierLimit")]
	for tag in _rows:
		var top := state.chosen.has(tag)
		_rows[tag].text = "%s %d/%d%s" % [tag, state.counts[tag], get_next_count(state, tag), "  켜짐" if top else "  켤 수 있음" if state.is_top_reached(tag) else ""]
		var color := BoardView.get_tag_color(tag)
		UiStyle.paint_button(_rows[tag], color.darkened(0.3) if top else color.darkened(0.65) if state.tiers[tag] > 0 else UiStyle.PANEL)
		if tag == selected:
			_rows[tag].add_theme_stylebox_override(&"normal", UiStyle.box(color.darkened(0.5), UiStyle.TEXT, 2, 2))
	var text := ""
	var tiers: Array = DataTables.synergies[selected]
	for i in tiers.size():
		var on := state.tiers[selected] == i + 1
		var scope := "아군 전체: " if RunState.is_for_all(selected, i + 1) else ""
		text += "[color=#%s]%s%d  %s%s[/color]\n" % ["ffcf4a" if on else "9aa0b0", "▶ " if on else "", tiers[i].count, scope, tiers[i].desc]
	_detail.text = text.strip_edges()
	var reached := state.is_top_reached(selected)
	_toggle.disabled = not reached or state.in_battle or (not state.chosen.has(selected) and state.chosen.size() >= DataTables.config_int(&"TopTierLimit"))
	if not reached:
		_toggle.text = "%d을 채우면 최고 단계를 켤 수 있다" % tiers.back().count
	elif state.in_battle:
		_toggle.text = "전투 중에는 바꿀 수 없다"
	elif _toggle.disabled:
		_toggle.text = "다른 최고 단계를 먼저 끄세요"
	else:
		_toggle.text = "최고 단계 끄기" if state.chosen.has(selected) else "최고 단계 켜기"
	_icons.queue_redraw()


## 해당 기물: 가진 것은 별과 함께 밝게, 없는 것은 어둡게
func _draw_icons() -> void:
	if state == null:
		return
	var x := 24.0
	for row: UnitRow in DataTables.units.values():
		if not row.has_tag(selected):
			continue
		var stars := 0
		for piece: UnitPiece in state.units.values():
			if piece.row == row:
				stars = mini(stars + piece.star, UnitRow.MAX_STAR)
		UnitShape.draw(_icons, row, Vector2(x, 28), 14.0, stars)
		if stars == 0:
			_icons.draw_rect(Rect2(x - 20, 6, 40, 40), Color(Color("#141822"), 0.6))
		_icons.draw_string(UiStyle.get_font(), Vector2(x - 32, 58), row.name, HORIZONTAL_ALIGNMENT_CENTER, 64, 9, UiStyle.TEXT if stars > 0 else UiStyle.TEXT_DIM)
		x += 64.0
