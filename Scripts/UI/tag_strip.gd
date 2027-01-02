class_name TagStrip
extends Control

## 정보 표시 아래의 시너지 요약: 윗줄에 주력 태그 3개를 크게, 아랫줄에 나머지를 작게. 누르면 그 태그로 시너지 창을 연다.

signal tag_pressed(tag: StringName)

const GAP := 3.0
const MAIN_HEIGHT := 40.0

var state: RunState


func _get_rects() -> Dictionary[StringName, Rect2]:
	var rects: Dictionary[StringName, Rect2] = {}
	var slots := DataTables.config_int(&"MainTags")
	var width := (size.x + GAP) / slots
	for i in state.chosen.size():
		rects[state.chosen[i]] = Rect2(i * width, 0, width - GAP, MAIN_HEIGHT)
	var rest := DataTables.get_all_tags().filter(func(t: StringName) -> bool: return not state.chosen.has(t))
	width = (size.x + GAP) / rest.size()
	for i in rest.size():
		rects[rest[i]] = Rect2(i * width, MAIN_HEIGHT + GAP, width - GAP, size.y - MAIN_HEIGHT - GAP)
	return rects


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var rects := _get_rects()
		var picked: StringName = state.chosen[0] if not state.chosen.is_empty() else &"화"
		for tag in rects:
			if rects[tag].grow(GAP / 2.0).has_point(event.position):
				picked = tag
		tag_pressed.emit(picked)
		accept_event()


func _draw() -> void:
	if state == null:
		return
	var font := UiStyle.get_font()
	var slots := DataTables.config_int(&"MainTags")
	for i in range(state.chosen.size(), slots):
		var width := (size.x + GAP) / slots
		var rect := Rect2(i * width, 0, width - GAP, MAIN_HEIGHT)
		draw_rect(rect.grow(-0.5), UiStyle.LINE, false, 1.0)
		draw_string(font, rect.position + Vector2(0, 25), "주력 빈칸", HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 12, UiStyle.TEXT_DIM)
	var rects := _get_rects()
	for tag in rects:
		if state.chosen.has(tag):
			_draw_main(font, tag, rects[tag])
		else:
			_draw_small(font, tag, rects[tag])


func _draw_main(font: Font, tag: StringName, rect: Rect2) -> void:
	var tier := state.tiers[tag]
	var is_top := tier == DataTables.TOP_TIER
	var color := BoardView.get_tag_color(tag)
	draw_rect(rect, Color(color, 0.9) if is_top else color.darkened(0.5) if tier >= 2 else color.darkened(0.72))
	draw_rect(rect.grow(-1), UiStyle.TEXT if tier >= 2 else color.darkened(0.2), false, 2.0)
	var ink := UnitShape.INK if is_top and color.get_luminance() > 0.45 else UiStyle.TEXT
	draw_string(UiStyle.TITLE_FONT, rect.position + Vector2(0, 19), "%s  %d/%d" % [tag, state.counts[tag], SynergyPanel.get_next_count(state, tag)], HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 15, ink)
	# 1 / 3 / 5 단계 표시
	var tiers: Array = DataTables.synergies[tag]
	for i in tiers.size():
		var pip := Rect2(rect.position + Vector2(rect.size.x / 2 - 38 + i * 26, 25), Vector2(24, 11))
		draw_rect(pip, UiStyle.TEXT if tier > i else Color(UnitShape.INK, 0.6))
		draw_string(font, pip.position + Vector2(0, 9), str(tiers[i].count), HORIZONTAL_ALIGNMENT_CENTER, pip.size.x, 9, UnitShape.INK if tier > i else UiStyle.TEXT_DIM)


func _draw_small(font: Font, tag: StringName, rect: Rect2) -> void:
	var on := state.tiers[tag] > 0
	draw_rect(rect, BoardView.get_tag_color(tag).darkened(0.65) if on else UiStyle.INNER)
	# 3을 채웠지만 주력이 아니라 켜지지 않은 태그는 금색 테두리로 알린다
	var waiting := state.get_reached_tier(tag) >= 2
	draw_rect(rect.grow(-0.5), BoardView.get_tag_color(tag) if waiting else UiStyle.LINE, false, 1.0)
	var ink := UiStyle.TEXT if on else UiStyle.TEXT_DIM
	draw_string(font, rect.position + Vector2(0, 13), tag, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 11 if rect.size.x > 34 else 9, ink)
	draw_string(font, rect.position + Vector2(0, 26), str(state.counts[tag]), HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 12, ink)
