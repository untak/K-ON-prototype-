class_name StoryBar
extends Control

## 전장 왼쪽 여백의 설화 단추들. 준비 중에는 둘 이상 모인 설화가, 전투 중에는 완성한 설화만 보인다. 전투 중에 누르면 터지고 쓴 것은 흐려진다.

signal story_pressed(id: StringName)

const HEIGHT := 54.0
const GAP := 5.0
const MAX_SHOWN := 6

var state: RunState
var battle: BattleManager

var _time := 0.0


## 완성한 것부터, 많이 모인 순서로
func get_shown() -> Array[StringName]:
	var ids := DataTables.stories.keys().filter(func(id: StringName) -> bool: return state.is_story_done(id) if battle.is_running else state.story_counts.get(id, 0) >= 2)
	var score := func(id: StringName) -> int: return (100 if state.is_story_done(id) else 0) + state.story_counts[id] * 10 - DataTables.stories.keys().find(id)
	ids.sort_custom(func(a: StringName, b: StringName) -> bool: return score.call(a) > score.call(b))
	var shown: Array[StringName] = []
	shown.assign(ids.slice(0, MAX_SHOWN))
	return shown


func get_rect_of(index: int) -> Rect2:
	return Rect2(0, index * (HEIGHT + GAP), size.x, HEIGHT)


func _process(delta: float) -> void:
	_time += delta / Engine.time_scale
	if is_visible_in_tree():
		queue_redraw()


## 비어 있는 자리는 입력을 막지 않는다.
func _has_point(point: Vector2) -> bool:
	return state != null and range(get_shown().size()).any(func(i: int) -> bool: return get_rect_of(i).has_point(point))


func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var shown := get_shown()
	for i in shown.size():
		if get_rect_of(i).has_point(event.position):
			story_pressed.emit(shown[i])
			accept_event()
			return


func _draw() -> void:
	if state == null:
		return
	var font := UiStyle.get_font()
	var shown := get_shown()
	for i in shown.size():
		var info: Dictionary = DataTables.stories[shown[i]]
		var rect := get_rect_of(i)
		var done := state.is_story_done(shown[i])
		var used := battle.is_running and battle.used_stories.has(shown[i])
		var ready := battle.can_cast_story(shown[i])
		var fill := UiStyle.TEXT if ready else UiStyle.PANEL if done and not used else UiStyle.INNER
		draw_style_box(UiStyle.box(fill, UiStyle.TEXT if done and not used else UiStyle.LINE, 2 if ready else 1), rect)
		var ink := UiStyle.CARD_INK if ready else UiStyle.TEXT_DIM if used or not done else UiStyle.TEXT
		var state_text := "다 씀" if used else "발동" if ready else "완성" if done else "%d/%d" % [state.story_counts[shown[i]], state.get_story_need(shown[i])]
		for line: Array in [[info.short, 24.0, 14, UiStyle.TITLE_FONT], [state_text, 42.0, 12, font]]:
			draw_string(line[3], rect.position + Vector2(0, line[1]), line[0], HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, line[2], ink)
