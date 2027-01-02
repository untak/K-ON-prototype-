class_name PopupBox
extends Control

## 가운데 뜨는 대화 상자 하나로 결과·이벤트·보물·메뉴·기록을 모두 보여 준다. 뒤쪽 입력은 막는다.

var _panel := UiStyle.panel(UiStyle.INNER, UiStyle.LINE, 12)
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


func open(title: String, title_color: Color = UiStyle.TEXT) -> void:
	for child in _box.get_children():
		_box.remove_child(child)
		child.queue_free()
	add(UiStyle.titled(UiStyle.label(title, 20, title_color, HORIZONTAL_ALIGNMENT_CENTER)))
	show()


func add(node: Control) -> Control:
	_box.add_child(node)
	return node


func add_text(text: String, font_size: int = 12, color: Color = UiStyle.TEXT) -> void:
	var l := UiStyle.label(text, font_size, color, HORIZONTAL_ALIGNMENT_CENTER)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 270
	add(l)


## 값을 끌어서 고르는 막대. on_change는 끄는 동안, on_done은 손을 뗄 때 부른다.
func add_slider(text: String, value: int, max_value: int, on_change: Callable, on_done: Callable) -> void:
	var title := UiStyle.label(text % value, 12, UiStyle.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	add(title)
	var slider := HSlider.new()
	slider.custom_minimum_size = Vector2(270, 28)
	slider.focus_mode = Control.FOCUS_NONE
	slider.max_value = max_value
	slider.step = 5
	slider.value = value
	UiStyle.paint_slider(slider)
	slider.value_changed.connect(func(v: float) -> void:
		title.text = text % int(v)
		on_change.call(int(v)))
	slider.drag_ended.connect(func(_changed: bool) -> void: on_done.call())
	add(slider)


func add_button(text: String, color: Color, on_press: Callable, enabled: bool = true) -> Button:
	var b := UiStyle.button(text, color, 12, on_press)
	b.custom_minimum_size.y = 36
	b.disabled = not enabled
	add(b)
	return b
