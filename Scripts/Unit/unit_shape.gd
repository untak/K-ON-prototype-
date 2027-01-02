class_name UnitShape
extends RefCounted

## 기물 그리기 (정적 함수만). 도트 그림이 있으면 그림과 작은 표식, 없으면 도형. 색 = 오행, 모양 = 직업, 테두리 = 등급.
## 보드·상점·시너지 창이 같이 쓴다.

## 기물 도형의 칠 (글자보다 짙다)
const COLORS: Dictionary[StringName, Color] = {&"목": Color("#4f9a62"), &"화": Color("#d9523f"), &"토": Color("#a9743a"), &"금": Color("#d9dce0"), &"수": Color("#4c86c9")}
## 먹 바탕 위의 태그 글자와 표식
const TAG_COLORS: Dictionary[StringName, Color] = {&"목": Color("#6dbe7e"), &"화": Color("#f07a62"), &"토": Color("#c98a66"), &"금": Color("#c6d0da"), &"수": Color("#6aa5ec"),
	&"장수": Color("#f5b8a6"), &"신궁": Color("#58c7b8"), &"저승": Color("#ae93f0"), &"도깨비": Color("#b9cf5e"), &"무당": Color("#f08fbe"), &"도사": Color("#6fd3f2")}
## 오행이 없는 전설의 색
const UNIQUE_COLORS: Dictionary[StringName, Color] = {&"태양": Color("#ff8a2a"), &"달": Color("#cfd6ff")}
const INK := Color("#14101e")
## 모양마다 이름을 적을 높이 (반지름 기준)
const TEXT_Y: Dictionary[StringName, float] = {&"신궁": 0.28, &"저승": -0.2}

static var _points: Dictionary[StringName, PackedVector2Array] = {}


## 기물의 색: 오행, 오행이 없으면 고유 태그
static func get_color(row: UnitRow) -> Color:
	if row.element != &"":
		return COLORS[row.element]
	return UNIQUE_COLORS.get(row.unique, Color("#8a8f9c"))


## 반지름 1짜리 모양
static func get_points(job: StringName) -> PackedVector2Array:
	if not _points.has(job):
		match job:
			&"장수":
				_points[job] = [Vector2(-0.88, -0.88), Vector2(0.88, -0.88), Vector2(0.88, 0.88), Vector2(-0.88, 0.88)]
			&"신궁":
				_points[job] = [Vector2(0, -1.12), Vector2(1.18, 0.88), Vector2(-1.18, 0.88)]
			&"저승":
				_points[job] = [Vector2(0, 1.12), Vector2(-1.18, -0.88), Vector2(1.18, -0.88)]
			&"무당":
				_points[job] = [Vector2(0, -1.18), Vector2(1.18, 0), Vector2(0, 1.18), Vector2(-1.18, 0)]
			_:
				var sides := 6 if job == &"도깨비" else 28
				var list := PackedVector2Array()
				for i in sides:
					list.append(Vector2.from_angle(TAU * i / sides) * 1.03)
				_points[job] = list
	return _points[job]


static func draw(ci: CanvasItem, row: UnitRow, center: Vector2, radius: float, star: int, font_size: int = 10) -> void:
	if row.texture != null:
		var size := row.art_rect.size * (radius * 2.5 / row.art_rect.size.y)
		ci.draw_texture_rect_region(row.texture, Rect2(center - size / 2.0, size), row.art_rect)
		if radius >= 14.0:
			draw_badge(ci, row, center + Vector2(-radius * 1.05, radius * 0.85), 5.0)
		_draw_stars(ci, center, radius, star)
		return
	var points := PackedVector2Array()
	for p in get_points(row.job):
		points.append(center + p * radius)
	var color := get_color(row)
	ci.draw_colored_polygon(points, color)
	points.append(points[0])
	ci.draw_polyline(points, INK, 5.0)
	if row.grade == UiStyle.MYTH_GRADE:
		UiStyle.draw_five_loop(ci, points, 2.5)
	else:
		ci.draw_polyline(points, DataTables.grades[row.grade].color, 2.5)
	var font := UiStyle.get_font()
	var at := center + Vector2(-radius * 1.5, font_size * 0.38 + TEXT_Y.get(row.job, 0.0) * radius)
	var dark := color.get_luminance() > 0.5
	ci.draw_string_outline(font, at, row.short_name, HORIZONTAL_ALIGNMENT_CENTER, radius * 3.0, font_size, 3, Color(color.lightened(0.5) if dark else INK, 0.9))
	ci.draw_string(font, at, row.short_name, HORIZONTAL_ALIGNMENT_CENTER, radius * 3.0, font_size, INK if dark else Color.WHITE)
	_draw_stars(ci, center, radius, star)


## 그림만으로는 알 수 없는 오행(색)과 직업(모양)을 작은 도형으로 알려 준다
static func draw_badge(ci: CanvasItem, row: UnitRow, center: Vector2, radius: float) -> void:
	var points := PackedVector2Array()
	for p in get_points(row.job):
		points.append(center + p * radius)
	ci.draw_colored_polygon(points, get_color(row))
	points.append(points[0])
	ci.draw_polyline(points, INK, 2.0)


static func _draw_stars(ci: CanvasItem, center: Vector2, radius: float, star: int) -> void:
	for i in star:
		draw_star(ci, center + Vector2((i - (star - 1) / 2.0) * 9.0, -radius - 4.0), 4.5)


static func draw_star(ci: CanvasItem, at: Vector2, radius: float) -> void:
	var points := PackedVector2Array()
	for i in 10:
		points.append(at + Vector2.UP.rotated(i * TAU / 10.0) * (radius if i % 2 == 0 else radius * 0.45))
	points.append(points[0])
	ci.draw_polyline(points, INK, 3.0)
	points.remove_at(10)
	ci.draw_colored_polygon(points, UiStyle.TEXT)
