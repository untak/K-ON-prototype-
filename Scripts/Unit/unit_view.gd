class_name UnitView
extends Node2D

## 보드 위 기물 하나의 모습: 등급 오라, 스프라이트, 별, 버프 배지. 원점은 칸 중심.

const PIXEL_SCALE := 2.0
const FOOT_Y := 40.0

var piece: UnitPiece
var stats: UnitStats

var _sprite := Sprite2D.new()
## 스프라이트 위에 그리는 버프 배지
var _badges := Node2D.new()
var _time := randf() * TAU
var _lunge := 0.0
var _lunge_dir := Vector2.ZERO


func _init() -> void:
	_sprite.centered = false
	add_child(_sprite)
	add_child(_badges)
	_badges.draw.connect(_draw_badges)


func setup(unit_piece: UnitPiece, unit_stats: UnitStats) -> void:
	piece = unit_piece
	stats = unit_stats
	_sprite.texture = piece.row.texture
	_sprite.offset = Vector2(-_sprite.texture.get_width() / 2.0, -_sprite.texture.get_height() + 2)
	queue_redraw()
	_badges.queue_redraw()


func play_attack(toward: Vector2) -> void:
	_lunge = 1.0
	_lunge_dir = (toward - position).normalized()
	_sprite.flip_h = _lunge_dir.x < 0.0


## 저해상도 도트는 회전하면 계단이 생기므로, 숨쉬기와 공격을 늘리고 누르는 변형만으로 표현한다.
func _process(delta: float) -> void:
	_time += delta * 3.0
	_lunge = move_toward(_lunge, 0.0, delta * 6.0)
	var breathe := sin(_time) * 0.02
	var hit := sin(_lunge * PI) * 0.12
	_sprite.scale = Vector2(PIXEL_SCALE * (1.0 + hit - breathe), PIXEL_SCALE * (1.0 - hit + breathe))
	_sprite.position = Vector2(0, FOOT_Y) + _lunge_dir * sin(_lunge * PI) * 9.0


func _draw() -> void:
	if piece == null:
		return
	var color := UnitRow.GRADE_COLORS[piece.row.grade]
	# 발밑 등급 오라
	draw_set_transform(Vector2(0, FOOT_Y - 2), 0.0, Vector2(1.0, 0.36))
	draw_circle(Vector2.ZERO, 38.0, Color(color, 0.32))
	draw_arc(Vector2.ZERO, 38.0, 0.0, TAU, 32, color, 5.0)
	draw_set_transform(Vector2.ZERO)
	for i in piece.star:
		_draw_star(Vector2((i - (piece.star - 1) / 2.0) * 17.0, FOOT_Y + 5.0), 8.0)


func _draw_badges() -> void:
	if stats.bonus_atk != 0:
		_draw_badge(Vector2(-49, -50), "공%+d" % stats.bonus_atk, Color("#ff8a5a") if stats.bonus_atk > 0 else Color("#8a90a0"))
	if stats.bonus_aps != 0:
		_draw_badge(Vector2(3, -50), "속%+d" % stats.bonus_aps, Color("#5ad0c0"))


func _draw_star(at: Vector2, radius: float) -> void:
	var points := PackedVector2Array()
	for i in 10:
		points.append(at + Vector2.UP.rotated(i * TAU / 10.0) * (radius if i % 2 == 0 else radius * 0.45))
	draw_colored_polygon(points, Color("#ffe066"))
	points.append(points[0])
	draw_polyline(points, Color("#5a3404"), 2.0)


func _draw_badge(at: Vector2, text: String, color: Color) -> void:
	_badges.draw_rect(Rect2(at, Vector2(46, 16)), Color(0.07, 0.06, 0.1, 0.85))
	_badges.draw_string(UiStyle.get_font(), at + Vector2(0, 13), text, HORIZONTAL_ALIGNMENT_CENTER, 46, 13, color)
