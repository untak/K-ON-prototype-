class_name UiStyle
extends RefCounted

## 다크톤 UI 공용 스타일 (정적 함수만). 크기는 기준 해상도 360x720 기준.

const TEXT := Color("#f4ecd8")
const TEXT_DIM := Color("#9aa0b0")
const GOLD := Color("#ffcf4a")
const PANEL := Color("#1c202c")
const LINE := Color("#3c4458")
const GREEN := Color("#2c7a56")
const BLUE := Color("#2f5590")
const RED := Color("#a83a34")
const PURPLE := Color("#5e3f94")


static func get_font() -> Font:
	var theme := ThemeDB.get_project_theme()
	return theme.default_font if theme != null and theme.default_font != null else ThemeDB.fallback_font


static func box(bg: Color, border: Color, width: int = 1, margin: int = 4) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(3)
	style.set_content_margin_all(margin)
	return style


static func button(text: String, color: Color, font_size: int, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override(&"font_size", font_size)
	b.add_theme_color_override(&"font_color", TEXT)
	b.add_theme_color_override(&"font_disabled_color", TEXT_DIM.darkened(0.2))
	b.add_theme_constant_override(&"line_spacing", 0)
	paint_button(b, color)
	if on_press.is_valid():
		b.pressed.connect(on_press)
	return b


static func paint_button(b: Button, color: Color) -> void:
	b.add_theme_stylebox_override(&"normal", box(color, color.lightened(0.3), 1, 2))
	b.add_theme_stylebox_override(&"hover", box(color.lightened(0.08), color.lightened(0.45), 1, 2))
	b.add_theme_stylebox_override(&"pressed", box(color.darkened(0.25), color.lightened(0.3), 1, 2))
	b.add_theme_stylebox_override(&"disabled", box(color.darkened(0.55), color.darkened(0.3), 1, 2))


static func paint_slider(slider: HSlider) -> void:
	slider.add_theme_stylebox_override(&"slider", box(PANEL, LINE, 1, 4))
	for key: StringName in [&"grabber_area", &"grabber_area_highlight"]:
		slider.add_theme_stylebox_override(key, box(BLUE, BLUE.lightened(0.3), 1, 4))
	var image := Image.create_empty(14, 24, false, Image.FORMAT_RGBA8)
	image.fill(GOLD)
	var knob := ImageTexture.create_from_image(image)
	for key: StringName in [&"grabber", &"grabber_highlight", &"grabber_disabled"]:
		slider.add_theme_icon_override(key, knob)


static func label(text: String, font_size: int, color: Color = TEXT, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override(&"font_size", font_size)
	l.add_theme_color_override(&"font_color", color)
	l.add_theme_constant_override(&"line_spacing", 0)
	return l


static func panel(bg: Color = PANEL, border: Color = LINE, margin: int = 6) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override(&"panel", box(bg, border, 1, margin))
	return p


static func place(node: Control, rect: Rect2, parent: Node) -> void:
	parent.add_child(node)
	node.position = rect.position
	node.size = rect.size
