class_name StageMap
extends Control

## 지금 막의 구간 지도. 지나온 구간은 묵으로 칠하고, 지금 구간은 금색으로 두른다.

const MARKS: Dictionary[StringName, String] = {&"BATTLE": "전", &"EVENT": "연", &"TREASURE": "상", &"REWARD": "보"}
const INK := Color("#08070c")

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
	return 22.0 if radius < 8.0 else 34.0


func get_needed_size() -> Vector2:
	return Vector2(_get_label_width() + radius * 2 + 4 + (_get_count() - 1) * gap, 30)


func _draw() -> void:
	if state == null:
		return
	var y := size.y / 2
	var act: int = state.get_segment().act
	var first := _get_first()
	var font_size := 11 if radius < 8.0 else 14
	draw_string(UiStyle.get_font(), Vector2(0, y + font_size * 0.38), "%d막" % act, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, UiStyle.GOLD)
	for i in range(first, first + _get_count()):
		var at := Vector2(_get_label_width() + radius + 2 + (i - first) * gap, y)
		var done := i < state.segment
		if i > first:
			draw_line(at - Vector2(gap - radius, 0), at - Vector2(radius, 0), INK if i <= state.segment else UiStyle.LINE, 3.0 if i <= state.segment else 1.0)
		if done:  # 묵이 번진 자국: 크기가 다른 얼룩을 겹친다
			for k in 5:
				draw_circle(at + Vector2.from_angle(k * 2.4 + i) * radius * 0.45, radius * (0.75 + 0.12 * ((k * 7 + i) % 3)), INK)
			draw_arc(at, radius + 1.0, 0.0, TAU, 20, UiStyle.TEXT_DIM.darkened(0.3), 1.0)
			continue
		var seg: Dictionary = state.segments[i]
		var is_boss: bool = seg.kind == &"BATTLE" and not DataTables.battles[seg.battle].boss.is_empty()
		draw_circle(at, radius, Color("#7a2a2a") if is_boss else Color("#39415a"))
		if i == state.segment:
			draw_arc(at, radius + 1.5, 0.0, TAU, 20, UiStyle.GOLD, 2.0)
		if radius >= 8.0:
			draw_string(UiStyle.get_font(), at + Vector2(-radius, 4), "주" if is_boss else MARKS[seg.kind], HORIZONTAL_ALIGNMENT_CENTER, radius * 2, 10, UiStyle.TEXT)
