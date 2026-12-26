class_name UnitView
extends Node2D

## 보드 위 기물 하나의 모습: 발밑의 등급 원, 도형, 별, 기운 막대, 강화 표시. 원점은 칸 중심.

const RADIUS := 18.0
## 발밑 원이 보이도록 도형을 칸 중심에서 조금 올린다
const BODY := Vector2(0, -4)
const RING_Y := 15.0
const BAR := Rect2(-20, 26, 40, 2)
## 아래 치수는 64픽셀 칸 기준이고, 실제 칸 크기에 맞춰 줄여 그린다
const VIEW_SCALE := TrackLayout.CELL / 64.0

var piece: UnitPiece
## 5단계가 켜졌을 때 발밑에 도는 색 (없으면 투명)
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
		draw_circle(Vector2.ZERO, 28.0 + sin(_time * 3.0) * 2.0, Color(aura, 0.28))
	_draw_grade_ring()
	var hop := sin(_lunge * PI)
	if not piece.atk_buffs.is_empty():  # 공격력 강화 중: 머리 위 붉은 획
		draw_polyline([Vector2(-7, -28), Vector2(0, -33), Vector2(7, -28)], Color("#ff8a5a"), 2.0)
	var hasted := not piece.hastes.is_empty()
	if hasted:  # 공격 속도 강화 중: 양옆에 빠르게 오르는 획
		for side: float in [-1.0, 1.0]:
			var y := 16.0 - fposmod(_time * 40.0 + side * 9.0, 34.0)
			draw_line(Vector2(side * 26, y), Vector2(side * 26, y - 7), Color("#7affd0"), 2.0)
	UnitShape.draw(self, piece.row, BODY + _lunge_dir * hop * 4.0 * _power, RADIUS * (1.0 + hop * 0.1 * _power), piece.star, 12)
	var ratio := piece.energy / piece.row.max_energy
	draw_rect(BAR.grow(1), UnitShape.INK)
	draw_rect(Rect2(BAR.position, Vector2(BAR.size.x * ratio, BAR.size.y)), Color("#5ab4ff") if ratio < 1.0 else Color.WHITE)
	if has_twin:
		var tip := Vector2(23, -22 + sin(_time * 4.0) * 1.5)
		var arrow := PackedVector2Array([tip, tip + Vector2(6, 7), tip + Vector2(2, 7), tip + Vector2(2, 12), tip + Vector2(-2, 12), tip + Vector2(-2, 7), tip + Vector2(-6, 7), tip])
		draw_polyline(arrow, UnitShape.INK, 3.0)
		draw_colored_polygon(arrow.slice(0, 7), BoardView.MERGE)
	_draw_charge()
	for i in piece.orbs:  # 청룡의 여의주
		draw_circle(Vector2(-13.5 + i * 9, 14), 3.0, Color("#aef4ff"))


## 머금은 기운: 왼쪽 위의 해나 달. 머금는 동안에는 고리가 차오르고, 다 머금으면 통통 뛴다.
func _draw_charge() -> void:
	var kind := piece.charge if piece.charge != &"" else piece.absorb_kind
	if kind == &"":
		return
	var full := piece.charge != &""
	var at := Vector2(-21, -21 + (sin(_time * 5.0) * 1.5 if full else 0.0))
	var color := Color("#ffd24a") if kind == &"양" else Color("#9aa8ff")
	draw_circle(at, 9.0, UnitShape.INK)
	if not full:
		draw_arc(at, 6.5, -PI / 2, -PI / 2 + TAU * clampf(piece.absorb / DataTables.config(&"ChargeSeconds"), 0.0, 1.0), 20, color, 3.0)
		return
	draw_circle(at, 7.0, color)
	if kind == &"음":
		draw_circle(at + Vector2(3, -2), 5.5, Color("#1c2260"))
	else:
		draw_circle(at, 4.0, Color("#fff6cc"))


## 발밑 등급 원 (일반 하양, 희귀 파랑, 영웅 보라, 전설 노랑). 색은 Grade.csv에 있다.
func _draw_grade_ring() -> void:
	var color: Color = DataTables.grades[piece.row.grade].color
	draw_set_transform(Vector2(0, RING_Y), 0.0, Vector2(1.0, 0.38))
	draw_circle(Vector2.ZERO, 25.0, Color(color, 0.45))
	draw_arc(Vector2.ZERO, 25.0, 0.0, TAU, 32, UnitShape.INK, 6.0)
	draw_arc(Vector2.ZERO, 25.0, 0.0, TAU, 32, color, 3.5)
	draw_set_transform(Vector2.ZERO)
