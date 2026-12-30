class_name BattleFx
extends Node2D

## 전투 연출: 기본 공격 선, 스킬 이펙트, 피해 숫자, 효과음. 판정에는 관여하지 않는다.

## 생명력을 잃었다 (화면 가장자리 연출용)
signal hurt(amount: int)

const SHOT_LIFE := 0.13

var damage_text: DamageText
## 칸 번호로 기물 표시를 찾는다
var get_view: Callable

var _shots: Array[Dictionary] = []


func attack(cell: int, piece: UnitPiece, targets: Array[EnemyUnit]) -> void:
	if piece.row.attack_fx != &"":
		_swing(cell, piece, targets, 0.8, 0.5)
	else:
		_shoot(TrackLayout.cells[cell], piece, targets)
	_lunge(cell, targets[0].position, 0.6)
	GameSfx.hit()


func _shoot(from: Vector2, piece: UnitPiece, targets: Array[EnemyUnit]) -> void:
	for i in targets.size():
		_shots.append({from = from, to = targets[i].position + Vector2(0, -4) + Vector2(randf_range(-5, 5), randf_range(-5, 5)), color = UnitShape.COLORS[piece.row.element], time = 0.0, bend = randf_range(-9.0, 9.0)})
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
	if row.grade >= 4:
		PixelFxSprite.spawn(self, &"ring_gold", from)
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
	if _shots.is_empty():
		return
	for shot in _shots:
		shot.time += delta
	_shots = _shots.filter(func(s: Dictionary) -> bool: return s.time < SHOT_LIFE)
	queue_redraw()


## 기본 공격: 기물에서 적까지 살짝 휜 획이 지나간다. 매번 휘는 정도가 다르다.
func _draw() -> void:
	for shot in _shots:
		var u := clampf(shot.time / SHOT_LIFE, 0.0, 1.0)
		var side: Vector2 = (shot.to - shot.from).normalized().orthogonal() * shot.bend
		var points := PackedVector2Array()
		for i in 5:
			var t := lerpf(maxf(u * 1.4 - 0.5, 0.0), minf(u * 2.2 + 0.2, 1.0), i / 4.0)
			points.append(shot.from.lerp(shot.to, t) + side * sin(t * PI))
		draw_polyline(points, Color(shot.color, (1.0 - u * 0.6) * PixelFxSprite.opacity), 2.0)
		if u > 0.35:
			draw_rect(Rect2(shot.to - Vector2.ONE * 2, Vector2.ONE * 4), Color(1, 1, 1, (1.0 - u) * PixelFxSprite.opacity))
