class_name UnitView
extends Node2D

## 보드 위 기물 하나의 모습: 발밑의 등급 원, 도형, 별, 기운 막대, 강화 표시. 원점은 칸 중심.

const RADIUS := 14.0
## 발밑 원이 보이도록 도형을 칸 중심에서 조금 올린다
const BODY := Vector2(0, -3)
const RING_Y := 12.0
const BAR := Rect2(-16, 20, 32, 2)

var piece: UnitPiece
## 9단계가 켜졌을 때 발밑에 도는 색 (없으면 투명)
var aura := Color.TRANSPARENT

## 합성할 짝이 보드에 있으면 초록 화살표를 띄운다
var has_twin := false

var _lunge := 0.0
var _power := 1.0
var _lunge_dir := Vector2.ZERO
var _time := randf() * TAU


func setup(unit_piece: UnitPiece) -> void:
	piece = unit_piece
	queue_redraw()


func play_attack(toward: Vector2, power: float) -> void:
	_lunge = 1.0
	_power = power
	_lunge_dir = (toward - position).normalized()


func _process(delta: float) -> void:
	_time += delta
	_lunge = move_toward(_lunge, 0.0, delta * 6.0)
	queue_redraw()


func _draw() -> void:
	if piece == null:
		return
	if aura.a > 0.0:
		draw_circle(Vector2.ZERO, 21.0 + sin(_time * 3.0) * 1.5, Color(aura, 0.28))
	_draw_grade_ring()
	var hop := sin(_lunge * PI)
	var hasted := not piece.hastes.is_empty()
	if hasted:  # 공격 속도 강화 중: 양옆에 빠르게 오르는 획
		for side: float in [-1.0, 1.0]:
			var y := 12.0 - fposmod(_time * 40.0 + side * 9.0, 26.0)
			draw_line(Vector2(side * 20, y), Vector2(side * 20, y - 6), Color("#7affd0"), 2.0)
	UnitShape.draw(self, piece.row, BODY + _lunge_dir * hop * 4.0 * _power, RADIUS * (1.0 + hop * 0.1 * _power), piece.star)
	var ratio := piece.energy / piece.row.max_energy
	draw_rect(BAR.grow(1), UnitShape.INK)
	draw_rect(Rect2(BAR.position, Vector2(BAR.size.x * ratio, BAR.size.y)), Color("#5ab4ff") if ratio < 1.0 else Color.WHITE)
	if has_twin:
		var tip := Vector2(17, -17 + sin(_time * 4.0) * 1.5)
		var arrow := PackedVector2Array([tip, tip + Vector2(6, 7), tip + Vector2(2, 7), tip + Vector2(2, 12), tip + Vector2(-2, 12), tip + Vector2(-2, 7), tip + Vector2(-6, 7), tip])
		draw_polyline(arrow, UnitShape.INK, 3.0)
		draw_colored_polygon(arrow.slice(0, 7), BoardView.MERGE)
	for i in piece.orbs:  # 청룡의 여의주
		draw_circle(Vector2(-12 + i * 8, 11), 2.5, Color("#aef4ff"))


## 발밑 등급 원 (일반 하양, 희귀 파랑, 영웅 보라, 전설 노랑). 색은 Grade.csv에 있다.
func _draw_grade_ring() -> void:
	var color: Color = DataTables.grades[piece.row.grade].color
	draw_set_transform(Vector2(0, RING_Y), 0.0, Vector2(1.0, 0.38))
	draw_circle(Vector2.ZERO, 20.0, Color(color, 0.45))
	draw_arc(Vector2.ZERO, 20.0, 0.0, TAU, 32, UnitShape.INK, 6.0)
	draw_arc(Vector2.ZERO, 20.0, 0.0, TAU, 32, color, 3.5)
	draw_set_transform(Vector2.ZERO)
