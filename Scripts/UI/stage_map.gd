class_name StageMap
extends Control

## 지금 막의 구간 지도. 지나온 길은 굵은 먹붓(한지색) 선, 지금 구간은 큰 고리, 보스는 마름모.

const MARKS: Dictionary[StringName, String] = {&"BATTLE": "전", &"EVENT": "연", &"TREASURE": "상", &"REWARD": "보"}

var state: RunState
var gap: float = 15.0
var radius: float = 5.0


func _get_first() -> int:
	var act: int = state.get_segment().act
	return state.segments.find_custom(func(s: Dictionary) -> bool: return s.act == act)


func _get_count() -> int:
	var act: int = state.get_segment().act
	return state.segments.filter(func(s: Dictionary) -> bool: return s.act == act).size()


func _get_label_width() -> float:
	return 30.0 if radius < 8.0 else 34.0


func get_needed_size() -> Vector2:
	return Vector2(_get_label_width() + radius * 2 + 4 + (_get_count() - 1) * gap, 30)


func _draw() -> void:
	if state == null:
		return
	var y := size.y / 2
	var act: int = state.get_segment().act
	var first := _get_first()
	var count := _get_count()
	var big := radius >= 8.0
	var start := _get_label_width() + radius + (2.0 if big else 8.0)
	var step := gap if big else (size.x - start - 12.0) / maxf(count - 1, 1.0)
	var at_of := func(i: int) -> Vector2: return Vector2(start + (i - first) * step, y)
	var font_size := 14 if big else 15
	draw_string(UiStyle.TITLE_FONT, Vector2(0, y + font_size * 0.38), "%d막" % act, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, UiStyle.TEXT)
	draw_line(at_of.call(first), at_of.call(first + count - 1), UiStyle.LINE, 2.0)
	if state.segment > first:  # 지나온 길: 굵기가 조금씩 흔들리는 붓 선
		var points := PackedVector2Array()
		var end: Vector2 = at_of.call(state.segment)
		var from: Vector2 = at_of.call(first) - Vector2(4, 0)
		for k in 13:
			points.append(from.lerp(end, k / 12.0) + Vector2(0, sin(k * 1.7) * 1.2))
		draw_polyline(points, UiStyle.TEXT, 6.0 if not big else 8.0)
		draw_circle(from, 3.0, UiStyle.TEXT)
	for i in range(first, first + count):
		var at: Vector2 = at_of.call(i)
		var seg: Dictionary = state.segments[i]
		var is_boss: bool = seg.kind == &"BATTLE" and not DataTables.battles[seg.battle].boss.is_empty()
		var current := i == state.segment
		var ring := UiStyle.TEXT if current or i < state.segment else UiStyle.TEXT_DIM
		if is_boss:
			var r := radius + (4.0 if big else 5.0)
			var diamond := PackedVector2Array([at + Vector2(0, -r), at + Vector2(r, 0), at + Vector2(0, r), at + Vector2(-r, 0)])
			draw_colored_polygon(diamond, UiStyle.INNER)
			diamond.append(diamond[0])
			draw_polyline(diamond, UiStyle.TEXT, 2.5 if current else 1.5)
			draw_string(UiStyle.get_font(), at + Vector2(-r, 4), "왕", HORIZONTAL_ALIGNMENT_CENTER, r * 2, 11, UiStyle.TEXT)
			continue
		var r := radius + 2.0 if current else radius - 1.0
		draw_circle(at, r, UiStyle.INNER)
		draw_arc(at, r, 0.0, TAU, 20, ring, 2.5 if current else 1.4)
		if big:
			draw_string(UiStyle.get_font(), at + Vector2(-radius, 4), MARKS[seg.kind], HORIZONTAL_ALIGNMENT_CENTER, radius * 2, 11, ring)
