class_name TagStrip
extends Control

## 정보 표시 아래의 시너지 요약: 윗줄에 주력 태그 3개, 아랫줄에 나머지(전투 중에는 웨이브 상황). 누르면 그 태그로 시너지 창을 연다.

signal tag_pressed(tag: StringName)

const GAP := 4.0
const MAIN_HEIGHT := 30.0
const REST_TOP := 32.0
const MAX_CHIPS := 8

var state: RunState
## 비어 있지 않으면 아랫줄에 태그 대신 이 글을 보인다: [큰 글, 작은 글...]
var wave_line: Array[String] = []


func _get_main_rect(i: int) -> Rect2:
	var slots := DataTables.config_int(&"MainTags")
	var width := (size.x + GAP) / slots
	return Rect2(i * width, 0, width - GAP, MAIN_HEIGHT)


## 아랫줄에 보일 나머지 태그 (하나라도 있는 것). 많으면 수가 큰 순서로
func _get_rest() -> Array:
	var rest := DataTables.get_all_tags().filter(func(t: StringName) -> bool: return not state.chosen.has(t) and state.counts[t] > 0)
	rest.sort_custom(func(a: StringName, b: StringName) -> bool: return state.counts[a] > state.counts[b])
	return rest


func _get_chip_width(tag: StringName) -> float:
	var font := UiStyle.get_font()
	return 16.0 + font.get_string_size("%s %d" % [tag, state.counts[tag]], HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x


func _get_rects() -> Dictionary[StringName, Rect2]:
	var rects: Dictionary[StringName, Rect2] = {}
	for i in state.chosen.size():
		rects[state.chosen[i]] = _get_main_rect(i)
	if not wave_line.is_empty():
		return rects
	var rest := _get_rest()
	var shown := rest.slice(0, MAX_CHIPS)
	var total := 0.0
	for tag: StringName in shown:
		total += _get_chip_width(tag) + 8.0
	var x := maxf((size.x - total) / 2.0, 0.0)
	for tag: StringName in shown:
		var width := _get_chip_width(tag)
		rects[tag] = Rect2(x, REST_TOP, width, size.y - REST_TOP)
		x += width + 8.0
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
	for i in range(state.chosen.size(), DataTables.config_int(&"MainTags")):
		var rect := _get_main_rect(i)
		draw_style_box(UiStyle.box(UiStyle.INNER, UiStyle.LINE), rect)
		draw_string(font, rect.position + Vector2(0, 20), "주력 빈칸", HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 12, UiStyle.TEXT_DIM)
	var rects := _get_rects()
	for tag in rects:
		if state.chosen.has(tag):
			_draw_main(font, tag, rects[tag])
		else:
			_draw_chip(font, tag, rects[tag])
	if not wave_line.is_empty():
		_draw_wave(font)
	elif _get_rest().size() > MAX_CHIPS:
		draw_string(font, Vector2(size.x - 24, REST_TOP + 14), "+%d" % (_get_rest().size() - MAX_CHIPS), HORIZONTAL_ALIGNMENT_RIGHT, 24, 12, UiStyle.TEXT_DIM)


func _draw_main(font: Font, tag: StringName, rect: Rect2) -> void:
	var tier := state.tiers[tag]
	var color := BoardView.get_tag_color(tag)
	draw_style_box(UiStyle.box(UiStyle.PANEL, color if tier >= 2 else UiStyle.LINE, 2 if tier >= 2 else 1), rect)
	var count := "%d/%d" % [state.counts[tag], SynergyPanel.get_next_count(state, tag)]
	var name_width := UiStyle.TITLE_FONT.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	var count_width := font.get_string_size(count, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	var tiers: Array = DataTables.synergies[tag]
	var x := rect.position.x + (rect.size.x - name_width - count_width - tiers.size() * 11.0 - 10.0) / 2.0
	draw_string(UiStyle.TITLE_FONT, Vector2(x, rect.position.y + 21), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, color)
	x += name_width + 5.0
	draw_string(font, Vector2(x, rect.position.y + 20), count, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, color)
	x += count_width + 5.0
	# 1 / 3 / 5 단계: 닿으면 채운 마름모
	for i in tiers.size():
		var c := Vector2(x + 5.0 + i * 11.0, rect.get_center().y)
		var diamond := PackedVector2Array([c + Vector2(0, -5), c + Vector2(5, 0), c + Vector2(0, 5), c + Vector2(-5, 0)])
		if tier > i:
			draw_colored_polygon(diamond, color)
		diamond.append(diamond[0])
		draw_polyline(diamond, Color(color, 1.0 if tier > i else 0.55), 1.2)


## 직업은 직업 모양, 오행은 원
func _draw_chip(font: Font, tag: StringName, rect: Rect2) -> void:
	var color := BoardView.get_tag_color(tag)
	var at := Vector2(rect.position.x + 6, rect.get_center().y)
	var points := PackedVector2Array()
	for p in UnitShape.get_points(tag):
		points.append(at + p * 5.0)
	draw_colored_polygon(points, color)
	draw_string(font, Vector2(rect.position.x + 15, rect.position.y + 14), "%s %d" % [tag, state.counts[tag]], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UiStyle.TEXT_DIM)
	# 3을 채웠지만 주력이 아니라 켜지지 않은 태그는 태그 색 테두리로 알린다
	if state.get_reached_tier(tag) >= 2:
		draw_rect(rect.grow(1), color, false, 1.0)


func _draw_wave(font: Font) -> void:
	var total := -14.0
	for i in wave_line.size():
		total += (UiStyle.TITLE_FONT if i == 0 else font).get_string_size(wave_line[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 14 if i == 0 else 12).x + 14.0
	var x := (size.x - total) / 2.0
	for i in wave_line.size():
		var use := UiStyle.TITLE_FONT if i == 0 else font
		var font_size := 14 if i == 0 else 12
		draw_string(use, Vector2(x, REST_TOP + 14), wave_line[i], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, UiStyle.TEXT)
		x += use.get_string_size(wave_line[i], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + 14.0
