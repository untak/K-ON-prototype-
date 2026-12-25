class_name TagStrip
extends Control

## 정보 표시 줄의 시너지 요약: 태그 11개의 현재 수. 누르면 그 태그로 시너지 창을 연다.

signal tag_pressed(tag: StringName)

var state: RunState


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var tags := DataTables.get_all_tags()
		tag_pressed.emit(tags[clampi(int(event.position.x / size.x * tags.size()), 0, tags.size() - 1)])
		accept_event()


func _draw() -> void:
	if state == null:
		return
	var font := UiStyle.get_font()
	var tags := DataTables.get_all_tags()
	var width := size.x / tags.size()
	for i in tags.size():
		var tag := tags[i]
		var tier := state.tiers[tag]
		var is_top := tier == DataTables.get_top_tier(tag)
		var rect := Rect2(i * width, 0, width - 1.5, size.y)
		var color := BoardView.get_tag_color(tag)
		draw_rect(rect, Color(color, 0.85) if is_top else color.darkened(0.55) if tier > 0 else Color("#171a24"))
		# 채웠는데 고르지 않은 최고 단계는 금색 테두리로 알린다
		var waiting := state.is_top_reached(tag) and not is_top
		draw_rect(rect.grow(-0.5), UiStyle.GOLD if is_top or waiting else UiStyle.LINE, false, 1.0)
		var dark := is_top and (tag == &"금" or tag == &"토")
		var ink := UnitShape.INK if dark else UiStyle.TEXT if tier > 0 else UiStyle.TEXT_DIM
		draw_string(font, rect.position + Vector2(0, 9), tag, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 9, ink)
		draw_string(font, rect.position + Vector2(0, 19), "%d/%d" % [state.counts[tag], SynergyPanel.get_next_count(state, tag)], HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 9, ink)
