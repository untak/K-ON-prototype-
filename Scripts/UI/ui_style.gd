class_name UiStyle
extends RefCounted

## 다크톤 UI 공용 스타일 (정적 함수만). 크기는 기준 해상도 360x720 기준.

## 동양풍 색: 먹색 바탕, 한지색 글자, 붉은 낙관색 진행 단추. 금색은 양의 자리·태극의 양·엽전에만 쓴다.
const BG := Color("#171514")
const INNER := Color("#211f1e")
const PANEL := Color("#2c2927")
const LINE := Color("#55504a")
const TEXT := Color("#f1ebd8")
const TEXT_DIM := Color("#b3ad9e")
const GOLD := Color("#c9a24b")
const ACTION := Color("#c14a50")
## 붉은 낙관색이 아닌 모든 단추
const BUTTON := Color("#3a3633")
## 상점 카드: 한지 바탕에 먹 글씨
const CARD := Color("#e9e1cb")
const CARD_INK := Color("#211f1e")
const YANG_FILL := Color("#5a4820")
const YIN_FILL := Color("#232c47")
const YIN_LINE := Color("#8fa3d9")
## 신화의 오색 (청·적·황·백·녹)
const FIVE: Array[Color] = [Color("#4c8fd6"), Color("#e0594a"), Color("#f0dc8c"), Color("#f1ebd8"), Color("#5fb074")]
const MYTH_GRADE := 5
## 제목·태그 이름·진행 단추의 글꼴
const TITLE_FONT: Font = preload("res://asset/fonts/GowunBatang-Bold-Subset.ttf")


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


## 팔기·그만두기: 붉게 채우지 않고 붉은 테두리만
static func paint_danger(b: Button) -> void:
	paint_button(b, BUTTON)
	for key: StringName in [&"normal", &"hover", &"pressed"]:
		var style := b.get_theme_stylebox(key) as StyleBoxFlat
		style.border_color = ACTION
		style.set_border_width_all(2)


static func paint_slider(slider: HSlider) -> void:
	slider.add_theme_stylebox_override(&"slider", box(PANEL, LINE, 1, 4))
	for key: StringName in [&"grabber_area", &"grabber_area_highlight"]:
		slider.add_theme_stylebox_override(key, box(TEXT_DIM, TEXT, 1, 4))
	var image := Image.create_empty(14, 24, false, Image.FORMAT_RGBA8)
	image.fill(TEXT)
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


## 제목 글꼴을 입힌다
static func titled(node: Control) -> Control:
	node.add_theme_font_override(&"font", TITLE_FONT)
	return node


## 신화의 오색 원: 먹 테두리 위에 다섯 토막
static func draw_five_ring(ci: CanvasItem, center: Vector2, radius: float, width: float) -> void:
	ci.draw_arc(center, radius, 0.0, TAU, 32, UnitShape.INK, width + 2.5)
	for i in FIVE.size():
		ci.draw_arc(center, radius, -PI / 2 + TAU * i / FIVE.size(), -PI / 2 + TAU * (i + 1) / FIVE.size(), 8, FIVE[i], width)


## 닫힌 도형의 둘레를 다섯 토막으로 칠한다 (points의 끝은 처음과 같다)
static func draw_five_loop(ci: CanvasItem, points: PackedVector2Array, width: float) -> void:
	var total := 0.0
	for i in points.size() - 1:
		total += points[i].distance_to(points[i + 1])
	var part := total / FIVE.size()
	var walked := 0.0
	for i in points.size() - 1:
		var length := points[i].distance_to(points[i + 1])
		var done := 0.0
		while done < length - 0.01:
			var index := mini(int((walked + 0.01) / part), FIVE.size() - 1)
			var step := minf(length - done, maxf((index + 1) * part - walked, 0.01))
			ci.draw_line(points[i].lerp(points[i + 1], done / length), points[i].lerp(points[i + 1], (done + step) / length), FIVE[index], width)
			done += step
			walked += step


static func draw_five_band(ci: CanvasItem, rect: Rect2) -> void:
	var w := rect.size.x / FIVE.size()
	for i in FIVE.size():
		ci.draw_rect(Rect2(rect.position.x + i * w, rect.position.y, w, rect.size.y), FIVE[i])


## 엽전: 네모 구멍이 뚫린 금색 동전
static func draw_coin(ci: CanvasItem, center: Vector2, radius: float) -> void:
	ci.draw_circle(center, radius, GOLD)
	ci.draw_arc(center, radius, 0.0, TAU, 20, CARD_INK, 1.0)
	ci.draw_rect(Rect2(center - Vector2.ONE * radius * 0.35, Vector2.ONE * radius * 0.7), CARD_INK)
