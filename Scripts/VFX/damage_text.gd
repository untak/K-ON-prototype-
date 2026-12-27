class_name DamageText
extends Node2D

## 피해 숫자를 노드 하나에서 몰아 그린다 (적이 많아도 노드가 늘지 않게).

const LIFE := 0.55
const MAX_COUNT := 50

var _items: Array[Dictionary] = []


func add(at: Vector2, text: String, color: Color, font_size: int, life: float = LIFE) -> void:
	if _items.size() >= MAX_COUNT:
		_items.pop_front()
	_items.append({pos = at + Vector2(randf_range(-9, 9), randf_range(-16, -8)), text = text, color = color, time = 0.0, size = font_size, life = life})


func _process(delta: float) -> void:
	if _items.is_empty():
		return
	for item in _items:
		item.time += delta
	_items = _items.filter(func(item: Dictionary) -> bool: return item.time < item.life)
	queue_redraw()


func _draw() -> void:
	var font := UiStyle.get_font()
	for item in _items:
		var t: float = item.time / item.life
		var at: Vector2 = item.pos + Vector2(-100, -14.0 * (1.0 - (1.0 - t) ** 3))
		var alpha := minf(1.0, (1.0 - t) * 2.5)
		draw_string_outline(font, at, item.text, HORIZONTAL_ALIGNMENT_CENTER, 200, item.size, 3, Color(0.06, 0.05, 0.1, alpha))
		draw_string(font, at, item.text, HORIZONTAL_ALIGNMENT_CENTER, 200, item.size, Color(item.color, alpha))
