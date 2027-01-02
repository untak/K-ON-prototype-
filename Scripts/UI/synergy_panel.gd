class_name SynergyPanel
extends PanelContainer

## 시너지 창: 태그마다 현재 수와 다음 단계, 누른 태그의 효과와 해당 기물. 주력 태그는 여기서 고르고 바꾼다.

## 지금 주력으로 바꿀 수 있는 태그의 테두리
const CHANGEABLE := Color("#4aa8ff")

var state: RunState
var selected: StringName = &"화"
## 일시 정지 중에는 볼 수만 있다
var is_locked := false

var _title := UiStyle.label("", 11, UiStyle.TEXT)
var _rows: Dictionary[StringName, Button] = {}
var _detail := RichTextLabel.new()
var _toggle: Button
var _auto: Button
var _icons := Control.new()
## 주력이 꽉 찼을 때 누구와 바꿀지 고르는 단추. 주력 칸마다 하나
var _swap_box := HBoxContainer.new()
var _swaps: Array[Button] = []


## 아직 못 채운 다음 단계의 수 (다 채웠으면 5)
static func get_next_count(run: RunState, tag: StringName) -> int:
	for info: Dictionary in DataTables.synergies[tag]:
		if run.counts[tag] < info.count:
			return info.count
	return DataTables.synergies[tag].back().count


func _init() -> void:
	UiStyle.titled(_title)
	add_theme_stylebox_override(&"panel", UiStyle.box(UiStyle.INNER, UiStyle.LINE, 1, 7))
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 4)
	add_child(box)
	var top := HBoxContainer.new()
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_title)
	var close := UiStyle.button("닫기", UiStyle.PANEL.lightened(0.1), 11, hide)
	close.custom_minimum_size = Vector2(52, 28)
	top.add_child(close)
	box.add_child(top)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override(&"h_separation", 4)
	grid.add_theme_constant_override(&"v_separation", 4)
	box.add_child(grid)
	for tag in DataTables.get_all_tags():
		var b := UiStyle.button("", UiStyle.PANEL, 11, func() -> void: open(tag))
		b.custom_minimum_size = Vector2(79, 32)
		grid.add_child(b)
		_rows[tag] = b
	_auto = UiStyle.button("", UiStyle.BUTTON, 11, func() -> void:
		state.set_auto_main()
		refresh())
	_auto.custom_minimum_size = Vector2(79, 32)
	grid.add_child(_auto)
	_detail.bbcode_enabled = true
	_detail.custom_minimum_size.x = 326  # 폭이 정해져야 높이를 바르게 잰다
	_detail.fit_content = true
	_detail.scroll_active = false
	_detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_detail.add_theme_font_size_override(&"normal_font_size", 11)
	box.add_child(_detail)
	_icons.custom_minimum_size = Vector2(0, 62)
	_icons.draw.connect(_draw_icons)
	box.add_child(_icons)
	_toggle = UiStyle.button("", UiStyle.BUTTON, 12, func() -> void:
		state.toggle_main(selected)
		refresh())
	_toggle.custom_minimum_size.y = 36
	box.add_child(_toggle)
	_swap_box.add_theme_constant_override(&"separation", 4)
	box.add_child(_swap_box)
	for i in DataTables.config_int(&"MainTags"):
		var b := UiStyle.button("", UiStyle.BUTTON, 12, func() -> void:
			if state.swap_main(state.chosen[i], selected):
				GameSfx.star_up()
			refresh())
		b.custom_minimum_size = Vector2(106, 40)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_swap_box.add_child(b)
		_swaps.append(b)


func open(tag: StringName) -> void:
	selected = tag
	show()
	refresh()
	reset_size.call_deferred()


func refresh() -> void:
	if state == null or not visible:
		return
	var limit := DataTables.config_int(&"MainTags")
	_title.text = "주력 태그 %d/%d · 3단계와 5단계는 주력만" % [state.chosen.size(), limit]
	var can_change := not is_locked and (not state.in_battle or state.get_main_swaps_left() > 0)
	for tag in _rows:
		var is_main := state.chosen.has(tag)
		_rows[tag].text = "%s%s %d/%d" % ["★ " if is_main else "", tag, state.counts[tag], get_next_count(state, tag)]
		var color := BoardView.get_tag_color(tag)
		UiStyle.paint_button(_rows[tag], color.darkened(0.4) if is_main else color.darkened(0.7) if state.tiers[tag] > 0 else UiStyle.PANEL)
		if can_change and not is_main and state.counts[tag] > 0:
			var face := color.darkened(0.7) if state.tiers[tag] > 0 else UiStyle.PANEL
			_rows[tag].add_theme_stylebox_override(&"normal", UiStyle.box(face, CHANGEABLE, 3, 2))
		if tag == selected:
			_rows[tag].add_theme_stylebox_override(&"normal", UiStyle.box(color.darkened(0.5), CHANGEABLE if can_change and not is_main and state.counts[tag] > 0 else UiStyle.TEXT, 3 if can_change and not is_main and state.counts[tag] > 0 else 2, 2))
	_auto.text = "자동 선택 중" if state.is_auto_main else "자동으로"
	_auto.disabled = state.is_auto_main or state.in_battle or is_locked
	var text := ""
	var tiers: Array = DataTables.synergies[selected]
	for i in tiers.size():
		var on := state.tiers[selected] == i + 1
		var scope := "아군 전체: " if RunState.is_for_all(i + 1) else ""
		text += "[color=#%s]%s%d  %s%s[/color]\n" % ["f1ebd8" if on else "b3ad9e", "→ " if on else "", tiers[i].count, scope, tiers[i].desc]
	_detail.text = text.strip_edges()
	var chosen := state.chosen.has(selected)
	var can_swap := not chosen and state.chosen.size() >= limit
	var left := state.get_main_swaps_left()
	_toggle.disabled = state.in_battle or is_locked
	_toggle.visible = not can_swap or is_locked or (state.in_battle and left <= 0)
	if is_locked:
		_toggle.text = "멈춘 동안에는 바꿀 수 없다"
	elif state.in_battle:
		_toggle.text = "이번 전투에서는 이미 바꿨다" if left <= 0 else "전투 중에는 다른 태그를 눌러 바꾼다"
	else:
		_toggle.text = "%s 주력에서 빼기" % selected if chosen else "%s 주력으로 삼기" % selected
	_swap_box.visible = not _toggle.visible
	if _swap_box.visible:
		_detail.text += "\n[color=#f1ebd8]%s[/color]" % ("어느 주력과 바꿀까? 전투 중 %d번 남음" % left if state.in_battle else "어느 주력과 바꿀까?")
		for i in _swaps.size():
			var out := state.chosen[i]
			_swaps[i].text = "%s %d → %s %d" % [out, state.counts[out], selected, state.counts[selected]]
	if visible:
		reset_size.call_deferred()
	_icons.queue_redraw()


## 해당 기물: 배치한 것은 별과 함께 밝게, 대기석에 있는 것은 '대기', 없는 것은 어둡게
func _draw_icons() -> void:
	if state == null:
		return
	var list := DataTables.units.values().filter(func(r: UnitRow) -> bool: return r.has_tag(selected))
	var gap := _icons.size.x / list.size()
	for i in list.size():
		var row: UnitRow = list[i]
		var x := gap * (i + 0.5)
		var stars := 0
		var on_bench := false
		for cell in state.units:
			if state.units[cell].row == row:
				if TrackLayout.is_bench(cell):
					on_bench = true
				else:
					stars = maxi(stars, state.units[cell].star)
		UnitShape.draw(_icons, row, Vector2(x, 28), 14.0, stars)
		if stars == 0:
			_icons.draw_rect(Rect2(x - 20, 6, 40, 40), Color(UiStyle.INNER, 0.6))
		if stars == 0 and on_bench:
			_icons.draw_string(UiStyle.get_font(), Vector2(x - 20, 12), "대기", HORIZONTAL_ALIGNMENT_CENTER, 40, 10, UiStyle.TEXT)
		_icons.draw_string(UiStyle.get_font(), Vector2(x - gap / 2, 58), row.name, HORIZONTAL_ALIGNMENT_CENTER, gap, 9, UiStyle.TEXT if stars > 0 else UiStyle.TEXT_DIM)
