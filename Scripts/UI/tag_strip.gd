class_name TagStrip
extends Control

## 정보 표시 아래의 시너지 요약: 윗줄 오행 5개, 아랫줄 직업 6개의 현재 수. 누르면 그 태그로 시너지 창을 연다.

signal tag_pressed(tag: StringName)

const GAP := 3.0

var state: RunState


func _get_rects() -> Dictionary[StringName, Rect2]:
	var rects: Dictionary[StringName, Rect2] = {}
	var tags := DataTables.get_all_tags()
	var split := DataTables.ELEMENTS.size()
	var height := (size.y - GAP) / 2.0
	for i in tags.size():
		var row := 0 if i < split else 1
		var width := (size.x + GAP) / (split if row == 0 else tags.size() - split)
		rects[tags[i]] = Rect2((i - row * split) * width, row * (height + GAP), width - GAP, height)
	return rects


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var rects := _get_rects()
		for tag in rects:
			if rects[tag].grow(GAP / 2.0).has_point(event.position):
				tag_pressed.emit(tag)
				break
		accept_event()


func _draw() -> void:
	if state == null:
		return
	var font := UiStyle.get_font()
	var rects := _get_rects()
	for tag in rects:
		var rect := rects[tag]
		var tier := state.tiers[tag]
		var is_top := tier == DataTables.get_top_tier(tag)
		var color := BoardView.get_tag_color(tag)
		draw_rect(rect, Color(color, 0.85) if is_top else color.darkened(0.55) if tier > 0 else Color("#171a24"))
		# 채웠는데 고르지 않은 최고 단계는 금색 테두리로 알린다
		var waiting := state.is_top_reached(tag) and not is_top
		draw_rect(rect.grow(-0.5), UiStyle.GOLD if is_top or waiting else UiStyle.LINE, false, 2.0 if is_top or waiting else 1.0)
		var dark := is_top and (tag == &"금" or tag == &"토")
		var ink := UnitShape.INK if dark else UiStyle.TEXT if tier > 0 else UiStyle.TEXT_DIM
		draw_string(font, rect.position + Vector2(0, 15), tag, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 13, ink)
		draw_string(font, rect.position + Vector2(0, 30), "%d/%d" % [state.counts[tag], SynergyPanel.get_next_count(state, tag)], HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 13, ink)
