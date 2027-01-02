class_name BattleFx
extends Node2D

## 전투 연출: 기본 공격 선, 스킬 이펙트, 피해 숫자, 효과음. 판정에는 관여하지 않는다.

## 생명력을 잃었다 (화면 가장자리 연출용)
signal hurt(amount: int)

const SHOT_LIFE := 0.13
## 주작의 불화살: 날아가는 시간과 불꽃이 남는 시간(초)
const ARROW_FLIGHT := 0.18
const EMBER_LIFE := 0.16
## 백호의 발톱 자국이 남는 시간(초)
const CLAW_LIFE := 0.26
## 발톱이 나타나는 빠르기(배). 팔 동작도 같은 빠르기로 내려친다
const CLAW_SPEED := 2.0
## 첫 타와 둘째 타 사이(초)
const CLAW_GAP := 0.1
## 발톱이 사라진 뒤 검은 잔상이 남는 시간(초)
const CLAW_SHADOW := 0.25
## 화살이 떠나는 자리 (64칸 그림의 점 좌표, 왼쪽을 볼 때): 주작의 석궁 끝, 화랑의 활 손잡이
const MUZZLES := {&"jujak": Vector2(17, 42), &"hwarang": Vector2(16, 41)}
## 화랑의 금빛 화살: 날아가는 시간(초), 두께와 길이
const GOLD_FLIGHT := 0.14
const GOLD_WIDTH := 5.0
const GOLD_LENGTH := 22.0

var damage_text: DamageText
## 칸 번호로 기물 표시를 찾는다
var get_view: Callable

var _shots: Array[Dictionary] = []
## 전투의 비 목록 (BattleManager.rains와 같은 배열)
var rains: Array[Dictionary] = []
var _rain_time: float = 0.0
var _was_raining: bool = false


func attack(cell: int, piece: UnitPiece, targets: Array[EnemyUnit]) -> void:
	if piece.row.id == &"baekho":
		_claw(TrackLayout.cells[cell], targets, 1.0)
	elif piece.row.attack_fx != &"":
		_swing(cell, piece, targets, 0.8, 0.5)
	elif piece.row.id == &"jujak":
		_shoot_fire(TrackLayout.cells[cell], piece.row, targets, 1.0)
	elif piece.row.id == &"hwarang":
		_shoot_gold(TrackLayout.cells[cell], piece.row, targets, 0.0)
	else:
		_shoot(TrackLayout.cells[cell], piece, targets)
	_lunge(cell, targets[0].position, 0.6)
	GameSfx.hit()


func _shoot(from: Vector2, piece: UnitPiece, targets: Array[EnemyUnit]) -> void:
	for i in targets.size():
		_shots.append({from = from, to = targets[i].position + Vector2(0, -4) + Vector2(randf_range(-5, 5), randf_range(-5, 5)), color = UnitShape.get_color(piece.row), time = 0.0, bend = randf_range(-9.0, 9.0)})
	queue_redraw()


## 불화살: 쇠뇌 끝에서 떠나 날개 같은 불꽃을 펼치며 날아간다.
func _shoot_fire(from: Vector2, row: UnitRow, targets: Array[EnemyUnit], size: float) -> void:
	for target in targets:
		var to := target.position + Vector2(0, -4)
		_shots.append({from = _muzzle(from, row, to), to = to, time = 0.0, fire = size})
	queue_redraw()


## 그림 속 무기의 자리를 화면 좌표로 옮긴다. 적이 오른쪽이면 그림이 뒤집힌다.
func _muzzle(from: Vector2, row: UnitRow, to: Vector2) -> Vector2:
	var local: Vector2 = MUZZLES[row.id] - Vector2(row.art_rect.get_center().x, row.art_rect.end.y)
	if to.x > from.x:
		local.x = -local.x
	return from + (Vector2(0, UnitView.FEET_Y) + local * UnitView.ART_SCALE) * UnitView.VIEW_SCALE


func _shoot_gold(from: Vector2, row: UnitRow, targets: Array[EnemyUnit], delay: float) -> void:
	for target in targets:
		var to := target.position + Vector2(0, -4)
		_shots.append({from = _muzzle(from, row, to), to = to, time = -delay, gold = true})
	queue_redraw()


## 발톱: 팔을 내려치는 순간에 맞춰 적 위를 대각선으로 긋는다.
func _claw(from: Vector2, targets: Array[EnemyUnit], size: float) -> void:
	for target in targets:
		var lean := -1.0 if target.position.x < from.x else 1.0
		for hit in 2:  # 둘째 타는 첫 타를 좌우로 뒤집는다
			_shots.append({at = target.position + Vector2(0, -4), time = -(UnitView.SWING_BACK + 0.02) / CLAW_SPEED - hit * CLAW_GAP, claw = size, lean = lean if hit == 0 else -lean})
	queue_redraw()


## 무기 휘두르기: 기물 앞에 궤적을 그리고, 무기가 닿는 순간 맞은 적마다 터뜨린다.
func _swing(cell: int, piece: UnitPiece, targets: Array[EnemyUnit], size: float, hit_size: float) -> void:
	var from := TrackLayout.cells[cell]
	var way := targets[0].position - from
	var at := from + way.normalized() * clampf(way.length() - 34.0, 4.0, 24.0)
	_spawn_later(UnitView.SWING_BACK, piece.row.attack_fx, at, size, way.angle(), way.x < 0.0)
	for i in mini(targets.size(), 5):
		_spawn_later((UnitView.SWING_BACK + UnitView.SWING_HIT) / 2.0 + i * 0.04, piece.row.fx, targets[i].position, hit_size)


func skill(cell: int, piece: UnitPiece, targets: Array[EnemyUnit]) -> void:
	var row := piece.row
	var from := TrackLayout.cells[cell]
	var size := row.fx_scale * (1.0 + 0.12 * (piece.star - 1))
	if targets.is_empty():
		PixelFxSprite.spawn(self, row.fx, from, size)
	if row.attack_fx != &"" and not targets.is_empty():
		_swing(cell, piece, targets, 1.15 * size / row.fx_scale, size)
	else:
		for i in mini(targets.size(), 5):
			PixelFxSprite.spawn(self, row.fx, targets[i].position, size)
	if piece.get_params().has(&"NearEnergy"):
		PixelFxSprite.spawn(self, &"ring_water", from)
	if row.grade >= 5:
		PixelFxSprite.spawn(self, &"ring_gold", from)
	if row.id == &"baekho":
		_claw(from, targets.slice(0, 5), 1.35)
	if row.id == &"jujak":
		_shoot_fire(from, row, targets.slice(0, 6), 1.5)
	if row.id == &"hwarang":
		for i in int(piece.get_params().get(&"Repeat", 1.0)):
			_shoot_gold(from, row, targets.slice(0, 1), i * 0.07)
	_lunge(cell, targets[0].position if not targets.is_empty() else from + Vector2.UP, 1.4)
	GameSfx.skill(row.fx)


func _lunge(cell: int, toward: Vector2, power: float) -> void:
	var view: UnitView = get_view.call(cell)
	if view != null:
		view.play_attack(toward, power)


func damage(enemy: EnemyUnit, amount: float, piece: UnitPiece, is_skill: bool, is_crit: bool) -> void:
	if is_skill or is_crit:
		var color: Color = DataTables.grades[piece.row.grade].color if is_skill else Color("#ffe27a")
		damage_text.add(enemy.position, str(roundi(amount)) + ("!" if is_crit else ""), color, 9 + mini(int(amount / 60.0), 6))


func burn(enemy: EnemyUnit, amount: float) -> void:
	damage_text.add(enemy.position + Vector2(0, 8), str(roundi(amount)), Color("#ff8a3c"), 8 + mini(int(amount / 25.0), 5))


func execute(enemy: EnemyUnit) -> void:
	damage_text.add(enemy.position, "처형", Color("#ff5a7a"), 13)
	PixelFxSprite.spawn(self, &"bite", enemy.position, 0.8)


func enemy_down(enemy: EnemyUnit) -> void:
	PixelFxSprite.spawn(self, &"ink_pop", enemy.position, 2.2 if enemy.is_boss else 0.8)
	GameSfx.enemy_down()


func leak(amount: int, is_boss: bool) -> void:
	var exit := TrackLayout.sample(TrackLayout.length)
	PixelFxSprite.spawn(self, &"ink_heavy", exit, 2.0 if is_boss else 1.0)
	damage_text.add(exit + Vector2(-6, -10), "-%d" % amount if amount > 0 else "막음", Color("#ff6a5a") if amount > 0 else Color("#8ad8ff"), 24 if is_boss else 18, 1.1)
	hurt.emit(amount)
	GameSfx.leak(is_boss)


func echo(cell: int) -> void:
	damage_text.add(TrackLayout.cells[cell], "한 번 더!", Color("#ffe27a"), 12, 0.9)


func yut(cell: int, result: String, energy: float) -> void:
	damage_text.add(TrackLayout.cells[cell], "%s! 기운 +%d" % [result, energy], Color("#ffe27a"), 12 if energy < 40.0 else 17, 1.0)


func charged(cell: int, kind: StringName) -> void:
	PixelFxSprite.spawn(self, &"ring_gold" if kind == &"양" else &"ring_water", TrackLayout.cells[cell], 0.45)
	GameSfx.charged()


func harmony(cell: int, count: int) -> void:
	PixelFxSprite.spawn(self, &"harmony", TrackLayout.cells[cell])
	damage_text.add(TrackLayout.cells[cell] + Vector2(0, -8), "조화 %d" % count, Color("#fff0b0"), 15, 1.0)
	GameSfx.harmony(count)


func swap_bonus(amount: int) -> void:
	damage_text.add(Vector2(TrackLayout.SIZE.x / 2, TrackLayout.CELL * 0.75), "맞바꾸기! 태극 +%d" % amount, Color("#ffcf4a"), 16, 1.2)


func taegeuk() -> void:
	PixelFxSprite.spawn(self, &"taegeuk", Vector2(TrackLayout.SIZE.x / 2, TrackLayout.CELL * 3.5), 1.4)
	damage_text.add(Vector2(TrackLayout.SIZE.x / 2, TrackLayout.CELL * 1.6), "태극!", Color("#fff0b0"), 34, 1.5)
	GameSfx.taegeuk()


## 길 전체를 설화의 이펙트로 덮고, 모인 기물마다 고리를 띄운다.
func story(id: StringName) -> void:
	var info: Dictionary = DataTables.stories[id]
	for i in 7:
		_spawn_later(i * 0.07, info.fx, TrackLayout.sample(TrackLayout.length * (1.0 - (i + 0.5) / 7.0)), info.fx_scale)


func _spawn_later(delay: float, fx_name: StringName, at: Vector2, size: float, angle: float = 0.0, mirrored: bool = false) -> void:
	get_tree().create_timer(delay, false).timeout.connect(func() -> void: PixelFxSprite.spawn(self, fx_name, at, size, angle, mirrored))


func wave_started(_wave: int) -> void:
	GameSfx.wave()


func gaze(from: Vector2, cells: Array[int]) -> void:
	for cell in cells:
		PixelFxSprite.spawn(self, &"ink_heavy", TrackLayout.cells[cell])
		_shots.append({from = from, to = TrackLayout.cells[cell], color = Color("#8a7aff"), time = -0.25, bend = 0.0})
	GameSfx.gaze()


func add_zone_view(parent: Node2D, zone: Dictionary) -> Node2D:
	var view := PixelFxSprite.new()
	parent.add_child(view)
	# 장판은 실제로 닿는 범위를 보여 주므로 줄이지 않는다
	view.setup(zone.fx, zone.radius / 22.0 / PixelFxSprite.PIXEL_SCALE)
	view.position = zone.pos
	return view


func _process(delta: float) -> void:
	if not rains.is_empty() or _was_raining:
		_was_raining = not rains.is_empty()
		_rain_time += delta
		queue_redraw()
	if _shots.is_empty():
		return
	for shot in _shots:
		shot.time += delta
	_shots = _shots.filter(func(s: Dictionary) -> bool: return s.time < (ARROW_FLIGHT + EMBER_LIFE if s.has(&"fire") else CLAW_LIFE + CLAW_SHADOW if s.has(&"claw") else GOLD_FLIGHT if s.has(&"gold") else SHOT_LIFE))
	queue_redraw()


## 비 내리는 칸: 옅은 안개와 빗줄기. 겹친 칸은 한 번만 그린다.
func _draw_rain() -> void:
	var drawn := {}
	for r in rains:
		for c: int in r.cells:
			if drawn.has(c):
				continue
			drawn[c] = true
			var corner := TrackLayout.cells[c] - Vector2.ONE * TrackLayout.CELL / 2.0
			draw_rect(Rect2(corner, Vector2.ONE * TrackLayout.CELL), Color(0.55, 0.72, 0.9, 0.1))
			for i in 5:
				var from := corner + Vector2(6 + i * 11, fposmod(_rain_time * 70.0 + i * 23 + c * 13, TrackLayout.CELL - 9))
				draw_line(from, from + Vector2(-2, 8), Color(0.7, 0.85, 1.0, 0.35), 1.0)


## 기본 공격: 기물에서 적까지 살짝 휜 획이 지나간다. 매번 휘는 정도가 다르다.
func _draw() -> void:
	_draw_rain()
	for shot in _shots:
		if shot.has(&"fire"):
			_draw_fire_arrow(shot)
			continue
		if shot.has(&"claw"):
			_draw_claw(shot)
			continue
		if shot.has(&"gold"):
			_draw_gold_arrow(shot)
			continue
		var u := clampf(shot.time / SHOT_LIFE, 0.0, 1.0)
		var side: Vector2 = (shot.to - shot.from).normalized().orthogonal() * shot.bend
		var points := PackedVector2Array()
		for i in 5:
			var t := lerpf(maxf(u * 1.4 - 0.5, 0.0), minf(u * 2.2 + 0.2, 1.0), i / 4.0)
			points.append(shot.from.lerp(shot.to, t) + side * sin(t * PI))
		draw_polyline(points, Color(shot.color, (1.0 - u * 0.6) * PixelFxSprite.opacity), 2.0)
		if u > 0.35:
			draw_rect(Rect2(shot.to - Vector2.ONE * 2, Vector2.ONE * 4), Color(1, 1, 1, (1.0 - u) * PixelFxSprite.opacity))


func _draw_fire_arrow(shot: Dictionary) -> void:
	var from: Vector2 = shot.from
	var to: Vector2 = shot.to
	var way := (to - from).normalized()
	var side := way.orthogonal()
	var size: float = shot.fire
	var alpha := PixelFxSprite.opacity
	# 지나온 길에 남는 불씨: 양옆으로 날개처럼 벌어지며 식는다
	for k in 22:
		var at := k / 22.0
		var age: float = shot.time - at * ARROW_FLIGHT
		if age < 0.0 or age > EMBER_LIFE:
			continue
		var old := age / EMBER_LIFE
		for wing: float in [-1.0, 1.0]:
			for n in 3:
				var spread := (3.0 + old * (8.0 + n * 6.0) + (k * 7 + n) % 4) * size
				var p := from.lerp(to, at) + side * wing * spread - way * old * (6.0 + n * 5.0) * size
				var color := Color("#ffe27a").lerp(Color("#ff5a1e"), minf(old * 1.8, 1.0)).lerp(Color("#a8161a"), maxf(old * 2.0 - 1.0, 0.0))
				var dot := (5.0 if old < 0.35 else 3.0) * (1.0 - n * 0.2) * size
				draw_rect(Rect2((p - Vector2.ONE * dot / 2.0).round(), Vector2.ONE * roundf(dot)), Color(color, (1.0 - old * 0.55) * alpha))
	var u: float = shot.time / ARROW_FLIGHT
	if u > 1.0:  # 꽂힌 자리의 섬광
		var burst: float = (shot.time - ARROW_FLIGHT) / EMBER_LIFE
		draw_circle(to, (3.0 + burst * 8.0) * size, Color(1.0, 0.55, 0.15, (1.0 - burst) * 0.6 * alpha))
		return
	var head := from.lerp(to, u)
	# 화살 머리에서 뒤로 젖혀진 날개
	var flap := sin(shot.time * 60.0) * 2.0
	for wing: float in [-1.0, 1.0]:
		var root := head - way * 5.0 * size
		var tip := root + (side * wing * (13.0 + flap) - way * 10.0) * size
		draw_colored_polygon(PackedVector2Array([head - way * 2.0 * size, tip, root - way * 4.0 * size]), Color(1.0, 0.42, 0.1, 0.85 * alpha))
		draw_line(root, root.lerp(tip, 0.7), Color(1.0, 0.85, 0.35, alpha), 1.5 * size)
	draw_line(head - way * 28.0 * size, head, Color(0.5, 0.05, 0.05, alpha), 4.0 * size)
	draw_line(head - way * 22.0 * size, head, Color(1.0, 0.7, 0.2, alpha), 2.0 * size)
	draw_rect(Rect2(head - Vector2.ONE * 2.0 * size, Vector2.ONE * 4.0 * size), Color(1.0, 0.97, 0.8, alpha))


## 검은 날에 흰 심, 어두운 바닥에서도 보이게 옅은 테두리를 두른 길고 뾰족한 발톱 자국 셋
func _draw_claw(shot: Dictionary) -> void:
	if shot.time < 0.0:
		return
	var size: float = shot.claw
	var way := Vector2(shot.lean * 0.7, 0.72).normalized()
	var side := way.orthogonal()
	var grow := clampf(shot.time / 0.07 * CLAW_SPEED, 0.0, 1.0)  # 위에서 아래로 빠르게 긋는다
	var alpha := (1.0 - clampf((shot.time - 0.12) / (CLAW_LIFE - 0.12), 0.0, 1.0)) * PixelFxSprite.opacity
	# 잔상: 발톱이 지나간 자리에 검게 남았다가 마지막에 옅어진다
	var shadow := 0.55 * clampf((CLAW_LIFE + CLAW_SHADOW - shot.time) / 0.12, 0.0, 1.0) * PixelFxSprite.opacity
	var layers: Array = [[5.5, Color(0, 0, 0, shadow), 2.0]]
	if alpha > 0.0:
		layers.append_array([[6.5, Color("#c9c4d8", alpha), 4.5], [5.0, Color(0.03, 0.02, 0.05, alpha), 3.0], [1.8, Color(1, 1, 1, alpha), 0.0]])
	for layer: Array in layers:
		for i in 3:
			var long := (78.0 if i == 1 else 63.0) * size
			var start: Vector2 = shot.at + side * (i - 1) * 10.0 * size - way * long * 0.5
			var end := start + way * long * grow
			var mid := start.lerp(end, 0.55)
			var wide: float = layer[0] * size
			var extra: Vector2 = way * float(layer[2]) * size
			if long * grow > 1.0:
				draw_colored_polygon(PackedVector2Array([start - extra, mid + side * wide, end + extra, mid - side * wide]), layer[1])


## 곧게 날아가는 금빛 화살
func _draw_gold_arrow(shot: Dictionary) -> void:
	if shot.time < 0.0:
		return
	var way: Vector2 = (shot.to - shot.from).normalized()
	var side := way.orthogonal() * GOLD_WIDTH / 2.0
	var head: Vector2 = shot.from.lerp(shot.to, minf(shot.time / GOLD_FLIGHT, 1.0))
	var neck := head - way * 7.0
	var tail := head - way * GOLD_LENGTH
	var alpha := PixelFxSprite.opacity
	draw_line(tail, neck, Color(0.45, 0.28, 0.02, alpha), GOLD_WIDTH)
	draw_line(tail, neck, Color(1.0, 0.8, 0.2, alpha), GOLD_WIDTH - 2.0)
	draw_colored_polygon(PackedVector2Array([head, neck + side * 1.4, neck - side * 1.4]), Color(1.0, 0.86, 0.3, alpha))
	draw_line(neck, head - way * 2.0, Color(1.0, 0.97, 0.75, alpha), 1.0)
