class_name PopupBox
extends Control

## 가운데 뜨는 대화 상자 하나로 결과·이벤트·보물·메뉴·기록을 모두 보여 준다. 뒤쪽 입력은 막는다.

var _panel := UiStyle.panel(Color("#161a24"), UiStyle.GOLD, 12)
var _box := VBoxContainer.new()


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0.03, 0.02, 0.05, 0.6)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_panel.custom_minimum_size.x = 300
	center.add_child(_panel)
	_box.add_theme_constant_override(&"separation", 8)
	_panel.add_child(_box)
	hide()


func open(title: String, title_color: Color = UiStyle.GOLD) -> void:
	for child in _box.get_children():
		_box.remove_child(child)
		child.queue_free()
	add(UiStyle.label(title, 20, title_color, HORIZONTAL_ALIGNMENT_CENTER))
	show()


func add(node: Control) -> Control:
	_box.add_child(node)
	return node


func add_text(text: String, font_size: int = 12, color: Color = UiStyle.TEXT) -> void:
	var l := UiStyle.label(text, font_size, color, HORIZONTAL_ALIGNMENT_CENTER)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 270
	add(l)


func add_button(text: String, color: Color, on_press: Callable, enabled: bool = true) -> Button:
	var b := UiStyle.button(text, color, 12, on_press)
	b.custom_minimum_size.y = 36
	b.disabled = not enabled
	add(b)
	return b
