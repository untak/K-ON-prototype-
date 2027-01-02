class_name TreasurePanel
extends PanelContainer

## 가진 보물 창. 등급이 높은 것부터 이름과 효과를 보이고, 조건이 있는 보물은 지금 켜졌는지도 알린다. 보기만 해서 전투 중이나 멈춘 동안에도 열 수 있다.

const MAX_HEIGHT := 372.0

var state: RunState

var _title := UiStyle.label("", 12, UiStyle.TEXT)
var _scroll := ScrollContainer.new()
var _text := RichTextLabel.new()


func _init() -> void:
	UiStyle.titled(_title)
	add_theme_stylebox_override(&"panel", UiStyle.box(UiStyle.INNER, UiStyle.LINE, 1, 7))
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 5)
	add_child(box)
	var top := HBoxContainer.new()
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_title)
	var close := UiStyle.button("닫기", UiStyle.PANEL.lightened(0.1), 11, hide)
	close.custom_minimum_size = Vector2(52, 28)
	top.add_child(close)
	box.add_child(top)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(_scroll)
	_text.bbcode_enabled = true
	_text.fit_content = true
	_text.scroll_active = false
	_text.mouse_filter = Control.MOUSE_FILTER_PASS
	_text.custom_minimum_size.x = 318
	_text.add_theme_font_size_override(&"normal_font_size", 12)
	_scroll.add_child(_text)
	hide()


func open() -> void:
	show()
	refresh()


func refresh() -> void:
	if state == null or not visible:
		return
	var owned := state.get_owned()
	owned.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return DataTables.treasures[a.id].grade > DataTables.treasures[b.id].grade)
	_title.text = "가진 보물 %d개" % owned.size()
	var lines: Array[String] = []
	for offer in owned:
		var info: Dictionary = DataTables.treasures[offer.id]
		var line := "[color=#%s]%s · %s[/color]" % [TreasureCard.COLORS[info.grade].to_html(false), TreasureCard.GRADES[info.grade], RunState.get_treasure_name(offer)]
		var status := state.get_treasure_status(offer.id)
		if not status.is_empty():
			line += "  [color=#%s]%s[/color]" % ["9aa0b0" if status.begins_with("꺼짐") else "7dffb0", status]
		lines.append("%s\n%s" % [line, "%s 태그 +1" % offer.tag if offer.id == &"token" else info.desc])
	_text.text = "\n\n".join(lines) if not lines.is_empty() else "아직 없다. 전투가 끝날 때마다 하나를 고른다."
	_fit.call_deferred()


func _fit() -> void:
	_scroll.custom_minimum_size.y = minf(_text.get_content_height() + 4.0, MAX_HEIGHT)
	reset_size.call_deferred()
