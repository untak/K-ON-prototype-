class_name ShopCard
extends Button

## 상점 기물 카드 한 장. 이미 가진 기물이면 합성까지 몇 개인지 점으로 보여 준다.

var _icon := TextureRect.new()
var _name := UiStyle.label("", 18, UiStyle.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
var _tag := UiStyle.label("", 15, UiStyle.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER)
var _cost := UiStyle.label("", 19, UiStyle.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
var _owned := UiStyle.label("", 15, Color("#7affb0"), HORIZONTAL_ALIGNMENT_LEFT)


func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	custom_minimum_size = Vector2(0, 154)
	_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for node: Control in [_icon, _name, _tag, _cost, _owned]:
		add_child(node)
	_put(_icon, 4, 86)
	_put(_name, 88, 112)
	_put(_tag, 111, 131)
	_put(_cost, 131, 156)
	_put(_owned, 4, 24, 8)


func _put(node: Control, top: float, bottom: float, left: float = 0) -> void:
	node.set_anchors_preset(Control.PRESET_TOP_WIDE)
	node.offset_left = left
	node.offset_top = top
	node.offset_bottom = bottom


func show_unit(row: UnitRow, affordable: bool, owned: int) -> void:
	disabled = row == null or not affordable
	for node: Control in [_icon, _name, _tag, _cost, _owned]:
		node.visible = row != null
	var color := UiStyle.LINE if row == null else UnitRow.GRADE_COLORS[row.grade]
	var bg := color.darkened(0.78)
	add_theme_stylebox_override(&"normal", UiStyle.box(bg, color, 3))
	add_theme_stylebox_override(&"hover", UiStyle.box(bg.lightened(0.08), color.lightened(0.3), 3))
	add_theme_stylebox_override(&"pressed", UiStyle.box(bg.darkened(0.3), color, 3))
	add_theme_stylebox_override(&"disabled", UiStyle.box(bg.darkened(0.35), color.darkened(0.5), 2))
	if row == null:
		return
	_icon.texture = row.texture
	_name.text = row.name
	_name.add_theme_color_override(&"font_color", color.lightened(0.25))
	_tag.text = "%s · %s" % [row.lineage, row.keyword]
	_cost.text = "%d골드" % row.get_cost()
	_owned.text = "●".repeat(owned)
	modulate.a = 1.0 if affordable else 0.6
