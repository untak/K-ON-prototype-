class_name AwakenFx
extends Control

## 5단계가 켜지거나 설화가 터지는 순간의 전체 화면 연출. 빌드가 완성되는 쾌감을 보여 주는 장면이라 다른 이펙트보다 크게 만든다.
## 화면이 태그 색으로 번쩍이고, 붓 고리와 빛살이 퍼지고, 큰 글자가 내리꽂힌다. 입력은 막지 않는다.

const SECONDS := 1.9
## 뒤에 기다리는 연출이 있으면 이만큼만 보여 주고 넘긴다
const SECONDS_WHEN_QUEUED := 0.6

var _queue: Array[Dictionary] = []
var _time := SECONDS
var _title: String
var _desc: String
var _color: Color
var _fx := PixelFxSprite.new()


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx.show_behind_parent = true
	add_child(_fx)
	_fx.hide()
	hide()


func play(tag: StringName, tier: int) -> void:
	var info: Dictionary = DataTables.synergies[tag][tier - 1]
	play_text("%s %d" % [tag, info.count], ("아군 전체 · " if RunState.is_for_all(tier) else "") + info.desc, BoardView.get_tag_color(tag))


## 제목이 길면 글자를 줄여 화면에 맞춘다.
func play_text(title: String, desc: String, color: Color) -> void:
	_queue.append({title = title, desc = desc, color = color})
	if _time >= SECONDS:
		_next()


func _next() -> void:
	var item: Dictionary = _queue.pop_front()
	_title = item.title
	_desc = item.desc
	_color = item.color
	_time = 0.0
	show()
	_fx.show()
	_fx.position = Vector2(180, 318)
	_fx.setup(&"awaken", 2.0)
	_fx.modulate = _color.lerp(Color.WHITE, 0.25)
	GameSfx.awaken()


func _process(delta: float) -> void:
	if _time >= SECONDS:
		return
	_time += delta / Engine.time_scale
	if not _queue.is_empty() and _time >= SECONDS_WHEN_QUEUED:
		_next()
	elif _time >= SECONDS:
		hide()
	queue_redraw()


func _draw() -> void:
	var fade := clampf((SECONDS - _time) / 0.4, 0.0, 1.0)
	draw_rect(Rect2(Vector2.ZERO, size), Color(_color, 0.75 * PixelFxSprite.opacity * maxf(1.0 - _time / 0.22, 0.0)))
	draw_rect(Rect2(0, 252, 360, 132), Color(0.03, 0.02, 0.05, 0.5 * fade))
	# 글자: 크게 나타나 0.16초에 제 크기로 내리꽂히고 살짝 흔들린다
	var punch := clampf(_time / 0.16, 0.0, 1.0)
	var full := minf(74.0, 74.0 * 330.0 / UiStyle.get_font().get_string_size(_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 74).x)
	var font_size := int(lerpf(full * 2.0, full, 1.0 - (1.0 - punch) ** 3))
	var shake := Vector2(sin(_time * 90.0), cos(_time * 77.0)) * 5.0 * maxf(1.0 - _time / 0.45, 0.0)
	var font := UiStyle.get_font()
	var at := Vector2(0, 312 + font_size * 0.36) + shake
	draw_string_outline(font, at, _title, HORIZONTAL_ALIGNMENT_CENTER, 360, font_size, 14, Color(UnitShape.INK, punch * fade))
	draw_string(font, at, _title, HORIZONTAL_ALIGNMENT_CENTER, 360, font_size, Color(_color.lerp(Color.WHITE, 0.55), punch * fade))
	if _time > 0.3:
		draw_multiline_string_outline(font, Vector2(14, 362), _desc, HORIZONTAL_ALIGNMENT_CENTER, 332, 12, 2, 5, Color(UnitShape.INK, fade))
		draw_multiline_string(font, Vector2(14, 362), _desc, HORIZONTAL_ALIGNMENT_CENTER, 332, 12, 2, Color(UiStyle.TEXT, fade))
