class_name CoinButton
extends Button

## 두 줄 단추: 윗줄은 Button의 글, 아랫줄은 "앞글 (엽전) 수 뒷글". 진행 단추는 안쪽에 흰 테두리를 두른다.

var prefix := ""
## 0보다 작으면 엽전을 그리지 않는다
var coins := -1
var suffix := ""
var line_size := 11
var framed := false


func show_line(new_prefix: String, new_coins: int = -1, new_suffix: String = "") -> void:
	prefix = new_prefix
	coins = new_coins
	suffix = new_suffix
	queue_redraw()


func has_line() -> bool:
	return coins >= 0 or not prefix.is_empty() or not suffix.is_empty()


func _draw() -> void:
	if framed:
		draw_rect(Rect2(Vector2.ONE * 5, size - Vector2.ONE * 10), Color(1, 1, 1, 0.55), false, 1.0)
	if not has_line():
		return
	var font := UiStyle.get_font()
	var ink := get_theme_color(&"font_disabled_color" if disabled else &"font_color")
	var amount := str(coins) if coins >= 0 else ""
	var width_of := func(t: String) -> float: return font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, line_size).x
	var total: float = width_of.call(prefix) + width_of.call(suffix) + (width_of.call(amount) + 14.0 if coins >= 0 else 0.0)
	var x := (size.x - total) / 2.0
	var y := size.y - 9.0
	draw_string(font, Vector2(x, y), prefix, HORIZONTAL_ALIGNMENT_LEFT, -1, line_size, ink)
	x += width_of.call(prefix)
	if coins >= 0:
		UiStyle.draw_coin(self, Vector2(x + 6, y - 4), 5.0)
		draw_string(font, Vector2(x + 13, y), amount, HORIZONTAL_ALIGNMENT_LEFT, -1, line_size, ink)
		x += width_of.call(amount) + 14.0
	draw_string(font, Vector2(x, y), suffix, HORIZONTAL_ALIGNMENT_LEFT, -1, line_size, ink)
