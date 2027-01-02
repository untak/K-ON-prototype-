class_name UnitView
extends Node2D

## 보드 위 기물 하나의 모습: 발밑의 등급 원, 도형, 별, 기운 막대, 강화 표시. 원점은 칸 중심.

const RADIUS := 18.0
## 발밑 원이 보이도록 도형을 칸 중심에서 조금 올린다
const BODY := Vector2(0, -4)
const RING_Y := 15.0
const BAR := Rect2(-20, 26, 40, 2)
## 아래 치수는 64픽셀 칸 기준이고, 실제 칸 크기에 맞춰 줄여 그린다
## 도트 그림: 한 점의 크기와 발이 닿는 높이
const ART_SCALE := 1.3
const FEET_Y := 20.0
## 그림이 왼쪽을 볼 때 무기를 쥔 손 (발끝 가운데 기준, 그림의 점 단위)
const HAND := Vector2(-7, -8)
## 무기 휘두르기(초): 뒤로 젖히고, 휘두르고, 멈췄다가 돌아온다
const SWING_BACK := 0.07
const SWING_HIT := 0.15
const SWING_HOLD := 0.23
const SWING_END := 0.4
## 뒷팔이 늦게 움직이므로 동작 시계는 이만큼 더 돈 뒤에 멈춘다
const SWING_REST := SWING_END + 0.2
## 쇠뇌 반동(초): 쏘는 순간 튀고, 천천히 돌아온다
const RECOIL_KICK := 0.04
const RECOIL_END := 0.3
const VIEW_SCALE := TrackLayout.CELL / 64.0

var piece: UnitPiece
## 5단계가 켜졌을 때 발밑에 도는 색 (없으면 투명)
var aura := Color.TRANSPARENT

## 합성할 짝이 보드에 있으면 초록 화살표를 띄운다
var has_twin := false
## 전투 중: 남은 이동 횟수를 점으로 보인다
var show_uses := false
var has_move_treasure := false
## 준비된 다른 기물이 먼저 보이도록 머금은 표시를 옅게
var is_dim_charge := false

var _lunge := 0.0
var _power := 1.0
var _lunge_dir := Vector2.ZERO
var _time := randf() * TAU
var _swing := SWING_REST
## 그림은 왼쪽을 본다. 오른쪽 적을 치면 뒤집는다
var _facing := 1.0


func setup(unit_piece: UnitPiece) -> void:
	piece = unit_piece
	queue_redraw()


func play_attack(toward: Vector2, power: float) -> void:
	_lunge = 1.0
	_power = power
	_lunge_dir = (toward - position).normalized()
	_swing = 0.0
	if absf(_lunge_dir.x) > 0.1:
		_facing = -signf(_lunge_dir.x)


func _process(delta: float) -> void:
	_time += delta
	_lunge = move_toward(_lunge, 0.0, delta * 6.0)
	var speed := BattleFx.CLAW_SPEED if piece != null and piece.row.id == &"baekho" else 1.0
	_swing = minf(_swing + delta * speed, SWING_REST)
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
	if piece.row.texture != null:
		_draw_art()
	else:
		UnitShape.draw(self, piece.row, BODY + _lunge_dir * hop * 4.0 * _power, RADIUS * (1.0 + hop * 0.1 * _power), piece.star, 12)
	var ratio := piece.energy / piece.row.max_energy
	draw_rect(BAR.grow(1), UnitShape.INK)
	var slots := int(piece.get_params().get(&"NameSlots", 0.0))
	if slots > 0:  # 저승사자: 이름 석 자가 차례로 채워진다
		var w := BAR.size.x / slots
		for i in slots:
			var box := Rect2(BAR.position.x + w * i + 1, BAR.position.y - 6, w - 2, BAR.size.y + 6)
			var on := ratio * slots >= i + 0.99
			draw_rect(box, Color("#b88aff") if on else Color("#2a2438"))
			draw_string(UiStyle.get_font(), Vector2(box.position.x, box.end.y - 1), "이", HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 8, Color.WHITE if on else Color("#6a6480"))
	else:
		draw_rect(Rect2(BAR.position, Vector2(BAR.size.x * ratio, BAR.size.y)), Color("#5ab4ff") if ratio < 1.0 else Color.WHITE)
	if has_twin:
		var tip := Vector2(23, -22 + sin(_time * 4.0) * 1.5)
		var arrow := PackedVector2Array([tip, tip + Vector2(6, 7), tip + Vector2(2, 7), tip + Vector2(2, 12), tip + Vector2(-2, 12), tip + Vector2(-2, 7), tip + Vector2(-6, 7), tip])
		draw_polyline(arrow, UnitShape.INK, 3.0)
		draw_colored_polygon(arrow.slice(0, 7), BoardView.MERGE)
	_draw_charge()
	_draw_uses()
	for i in piece.orbs:  # 청룡의 여의주
		draw_circle(Vector2(-13.5 + i * 9, 14), 3.0, Color("#aef4ff"))


## 옮기면 켜지는 것이 이번 웨이브에 남은 수: 금색 점은 바로 쓰는 스킬, 초록 점은 이동 보물
func _draw_uses() -> void:
	if not show_uses:
		return
	var colors: Array[Color] = []
	for i in piece.move_casts:
		colors.append(UiStyle.TEXT)
	if has_move_treasure and not piece.treasure_used:
		colors.append(Color("#7affd0"))
	for i in colors.size():
		var at := Vector2(-21, 12 - i * 7)
		draw_circle(at, 3.5, UnitShape.INK)
		draw_circle(at, 2.4, colors[i])


## 도트 그림: 한 장짜리 그림을 기울이고 늘여 움직인다. 무기는 손을 축으로 돈다.
func _draw_art() -> void:
	var row := piece.row
	var back := smoothstep(0.0, SWING_BACK, _swing) * (1.0 - smoothstep(SWING_BACK, SWING_HIT, _swing))
	var hit := smoothstep(SWING_BACK, SWING_HIT, _swing) * (1.0 - smoothstep(SWING_HOLD, SWING_END, _swing))
	var breath := sin(_time * 2.5) * 0.015
	var feet := Vector2(0, FEET_Y) + _lunge_dir * (hit * 9.0 - back * 4.0) * _power
	var lean := _facing * (back * 0.14 - hit * 0.2) * _power
	var size := Vector2(_facing * (1.0 + hit * 0.05 - breath), 1.0 - hit * 0.06 + back * 0.04 + breath) * ART_SCALE
	if _is_shooter():  # 쇠뇌: 앞으로 내지르지 않고 쏜 반대쪽으로 밀린다
		var kick := _recoil()
		feet = Vector2(0, FEET_Y) - _lunge_dir * kick * 4.0 * _power
		lean = _facing * kick * 0.1
		size = Vector2(_facing * (1.0 - breath), 1.0 + breath) * ART_SCALE
	var anchor := Vector2(row.art_rect.get_center().x, row.art_rect.end.y)
	if row.rig.is_empty():
		draw_set_transform(feet, lean, size)
		draw_texture(row.texture, -anchor)
	else:
		_draw_rig(Transform2D(lean, size, 0.0, feet), anchor)
	if row.weapon != null:
		var hand := feet + (HAND * size).rotated(lean) + _lunge_dir * hit * 5.0
		# 쉴 때는 앞쪽 아래로 늘어뜨린다. 휘두를 때는 적이 있는 쪽을 위에서 아래로 가른다
		var rest := PI / 2.0 + _facing * 0.75
		var angle := rest
		if _swing < SWING_END:
			var aim := _lunge_dir.angle()
			var from := aim + _facing * 2.0
			var to := aim - _facing * 0.75
			if _swing < SWING_BACK:
				angle = lerp_angle(rest, from, smoothstep(0.0, SWING_BACK, _swing))
			elif _swing < SWING_HOLD:
				angle = lerpf(from, to, ease(clampf((_swing - SWING_BACK) / (SWING_HIT - SWING_BACK), 0.0, 1.0), 0.5))
			else:
				angle = lerp_angle(to, rest, smoothstep(SWING_HOLD, SWING_END, _swing))
		draw_set_transform(hand, angle, Vector2.ONE * ART_SCALE * (1.0 + hit * 0.25 * _power))
		draw_texture(row.weapon, Vector2(-3, -row.weapon.get_height() / 2.0))
	draw_set_transform(Vector2.ZERO)
	UnitShape.draw_badge(self, row, Vector2(22 * _facing, 17), 5.0)  # 무기 반대쪽
	for i in piece.star:
		UnitShape.draw_star(self, Vector2((i - (piece.star - 1) / 2.0) * 9.0, -30.0), 4.5)


func _is_shooter() -> bool:
	return piece.row.rig.any(func(joint: Dictionary) -> bool: return joint.part == &"bow")


## 반동의 세기 0..1
func _recoil() -> float:
	if _swing >= RECOIL_END:
		return 0.0
	if _swing < RECOIL_KICK:
		return _swing / RECOIL_KICK
	return pow(1.0 - (_swing - RECOIL_KICK) / (RECOIL_END - RECOIL_KICK), 2.0)


## 마디 그림: 어깨를 축으로 팔을 들었다가 내려친다. 앞팔이 먼저, 뒷팔이 한 박자 늦게 따른다.
## 그림은 왼쪽을 본다. 그림 좌표의 -x가 적이 있는 쪽이다(뒤집기는 밖에서 한다).
func _draw_rig(base: Transform2D, anchor: Vector2) -> void:
	var sway := sin(_time * 2.5) * 0.05
	var shooter := _is_shooter()
	var kick := _recoil() if shooter else 0.0
	for joint in piece.row.rig:
		var angle := 0.0
		var offset := Vector2.ZERO
		match joint.part:
			&"arm_l":
				angle = -_arm_angle(_swing) + sway
				offset = Vector2(-1, 0) * smoothstep(SWING_BACK, SWING_HIT, _swing) * (1.0 - smoothstep(SWING_HOLD, SWING_END, _swing))
			&"arm_r":
				# 백호는 뒷팔이 둘째 타를 친다
				var twin := piece.row.id == &"baekho"
				var lag := BattleFx.CLAW_GAP * BattleFx.CLAW_SPEED if twin else 0.07
				angle = _arm_angle(_swing - lag) * (1.0 if twin else 0.6) - sway
			&"bow":  # 뒤로 밀리며 앞끝이 들린다
				angle = kick * 0.24 + sway * 0.3
				offset = Vector2(3.0, -0.5) * kick
			&"head":
				angle = sway * 0.4 + (kick * 0.08 if shooter else _arm_angle(_swing - 0.04) * 0.05)
				offset = Vector2(kick, sin(_time * 2.5 - 0.8) * 0.4)
			&"tail":
				angle = sin(_time * 3.0) * 0.22
		var pivot: Vector2 = joint.pivot
		draw_set_transform_matrix(base * Transform2D(angle, pivot - anchor + offset))
		draw_texture(joint.texture, -pivot)


## 휘두르는 팔의 각도: 뒤로 높이 들었다가(-1.7) 앞으로 내려치고(-0.5) 돌아온다
static func _arm_angle(t: float) -> float:
	if t <= 0.0 or t >= SWING_END:
		return 0.0
	if t < SWING_BACK:
		return -1.7 * smoothstep(0.0, SWING_BACK, t)
	if t < SWING_HOLD:
		return lerpf(-1.7, -0.5, ease(clampf((t - SWING_BACK) / (SWING_HIT - SWING_BACK), 0.0, 1.0), 0.5))
	return -0.5 * (1.0 - smoothstep(SWING_HOLD, SWING_END, t))


## 머금은 기운: 왼쪽 위의 해나 달. 머금는 동안에는 고리가 차오르고, 다 머금으면 통통 뛴다.
func _draw_charge() -> void:
	var kind := piece.charge if piece.charge != &"" else piece.absorb_kind
	if kind == &"":
		return
	var full := piece.charge != &""
	var at := Vector2(-21, -21 + (sin(_time * 5.0) * 1.5 if full else 0.0))
	var color := UiStyle.GOLD if kind == &"양" else UiStyle.YIN_LINE
	if full and is_dim_charge:
		draw_circle(at, 5.0, Color(color, 0.45))
		return
	draw_circle(at, 9.0, UnitShape.INK)
	if not full:
		draw_arc(at, 6.5, -PI / 2, -PI / 2 + TAU * minf(piece.absorb, 1.0), 20, color, 3.0)
		return
	draw_circle(at, 7.0, color)
	if kind == &"음":
		draw_circle(at + Vector2(3, -2), 5.5, UiStyle.YIN_FILL)
	else:
		draw_circle(at, 4.0, UiStyle.TEXT)


## 발밑 등급 원 (일반 하양, 희귀 초록, 영웅 파랑, 전설 보라, 신화 오색). 색은 Grade.csv에 있다.
func _draw_grade_ring() -> void:
	var color: Color = DataTables.grades[piece.row.grade].color
	draw_set_transform(Vector2(0, RING_Y), 0.0, Vector2(1.0, 0.38))
	draw_circle(Vector2.ZERO, 25.0, Color(color, 0.45))
	if piece.row.grade == UiStyle.MYTH_GRADE:
		UiStyle.draw_five_ring(self, Vector2.ZERO, 25.0, 4.5)
	else:
		draw_arc(Vector2.ZERO, 25.0, 0.0, TAU, 32, UnitShape.INK, 6.0)
		draw_arc(Vector2.ZERO, 25.0, 0.0, TAU, 32, color, 3.5)
	draw_set_transform(Vector2.ZERO)
