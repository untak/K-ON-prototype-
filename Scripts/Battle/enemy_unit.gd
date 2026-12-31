class_name EnemyUnit
extends Node2D

## 길을 따라 출구로 가는 적 하나. 이동·행동 방해·화상·약화를 스스로 관리하고, 언제 움직일지는 BattleManager가 정한다.

## 화상 피해를 모아서 주는 간격(초)
const BURN_TICK := 0.5

var row: EnemyRow
var hp: float
var max_hp: float
var is_boss: bool
var distance: float
var is_dead: bool
## 멈춘 이유: 기절 STUN / 속박 ROOT / 빙결 FREEZE
var hold: StringName
var hold_left: float
var burn_left: float
## 지금 타는 화상을 건 기물의 id. 피해량을 셀 때 쓴다.
var burn_by: StringName

## 연속으로 멈춘 횟수와, 멈추지 않고 지난 시간
var _hold_count: int
var _free_time: float
## 각설이: 받는 피해 증가(%)와 남은 시간
var _vuln_pct: float
var _vuln_left: float
## 척준경: 때린 기물 -> 이 안에 쓰러지면 그 기물이 강해지는 남은 시간
var marks: Dictionary = {}
## 홍길동에게 훔쳐진 적
var stolen: bool
var _knock_immune: float
var _slow_pct: float
var _slow_left: float
## 태양의 화상이 남은 시간. 이 안에 화상으로 죽으면 터진다
var sunlit: float
var _weaken_left: float
## 초당 최대 체력의 %
var _burn_rate: float
var _burn_tick: float
var _lane: float
var _flash: float
var _bob: float
var _sprite := Sprite2D.new()
var _burn_fx: PixelFxSprite


func _init() -> void:
	add_child(_sprite)


func setup(enemy_row: EnemyRow, health: float, boss: bool, lane: float) -> void:
	row = enemy_row
	max_hp = health
	hp = health
	is_boss = boss
	distance = 0.0
	is_dead = false
	hold = &""
	hold_left = 0.0
	burn_left = 0.0
	burn_by = &""
	_hold_count = 0
	_free_time = 0.0
	_vuln_pct = 0.0
	_vuln_left = 0.0
	marks = {}
	stolen = false
	_knock_immune = 0.0
	_slow_pct = 0.0
	_slow_left = 0.0
	sunlit = 0.0
	_weaken_left = 0.0
	_burn_rate = 0.0
	_burn_tick = BURN_TICK
	_lane = 0.0 if boss else lane
	_flash = 0.0
	_bob = randf() * TAU
	if _burn_fx != null:
		_burn_fx.hide()
	_refresh()


## 움직이고, 이번에 들어온 화상 피해를 돌려준다 (0이면 없음).
func step(delta: float, speed_mult: float) -> float:
	_flash -= delta
	sunlit -= delta
	_bob += delta * 7.0
	_vuln_left -= delta
	for piece in marks:
		marks[piece] -= delta
	_knock_immune -= delta
	_weaken_left -= delta
	_slow_left -= delta
	if _slow_left <= 0.0:
		_slow_pct = 0.0
	if hold_left > 0.0:
		hold_left -= delta
		_free_time = 0.0
	else:
		hold = &""
		_free_time += delta
		if _free_time >= DataTables.config(&"HoldReset"):
			_hold_count = 0
		distance += row.speed * TrackLayout.CELL * speed_mult * (1.0 - _slow_pct / 100.0) * delta
	var burned := 0.0
	if burn_left > 0.0:
		burn_left -= delta
		_burn_tick -= delta
		if _burn_tick <= 0.0:
			_burn_tick += BURN_TICK
			burned = minf(max_hp * _burn_rate / 100.0 * BURN_TICK, hp)
			hp -= burned
			is_dead = hp <= 0.0
	_refresh()
	return burned


## 출구에 닿았는가
func has_escaped() -> bool:
	return not is_dead and distance >= TrackLayout.length


## 실제로 잃은 체력을 돌려준다.
func take_damage(amount: float) -> float:
	var dealt := minf(amount, hp)
	hp -= amount
	_flash = 0.07
	if hp <= 0.0:
		is_dead = true
	return dealt


func is_weakened() -> bool:
	return _weaken_left > 0.0


func apply_weaken(seconds: float = DataTables.config(&"WeakenSeconds")) -> void:
	_weaken_left = maxf(_weaken_left, seconds)


## seconds 동안 최대 체력의 pct%를 태운다. 겹치지 않고, 더 센 쪽으로 시간만 새로 시작한다.
func apply_burn(pct: float, seconds: float, by: StringName = &"") -> void:
	var rate := pct / seconds
	if is_boss:
		rate *= DataTables.config(&"BossBurnPct") / 100.0
	if burn_left <= 0.0 or rate >= _burn_rate:
		burn_by = by
	_burn_rate = maxf(_burn_rate, rate) if burn_left > 0.0 else rate
	burn_left = maxf(burn_left, seconds)


## 가장 큰 느려짐 하나만 적용한다.
func get_slow() -> float:
	return _slow_pct


func apply_slow(pct: float, seconds: float) -> void:
	if is_boss:
		pct *= DataTables.config(&"BossSlowPct") / 100.0
	if pct >= _slow_pct:
		_slow_pct = pct
		_slow_left = seconds


## 보스는 멈추지 않는다. 연속으로 멈출수록 짧아진다(100 → 50 → 25%). fixed면 감소를 받지도 세지도 않는다.
func apply_hold(kind: StringName, seconds: float, fixed: bool = false) -> bool:
	if is_boss:
		return false
	if not fixed:
		if _hold_count > 0:
			seconds *= DataTables.config(&"HoldSecond" if _hold_count == 1 else &"HoldThird") / 100.0
	if seconds <= hold_left:  # 남은 시간을 늘리지 못하면 횟수에 넣지 않는다
		return false
	if not fixed:
		_hold_count += 1
	hold = kind
	hold_left = seconds
	return true


func apply_vuln(pct: float, seconds: float) -> void:
	_vuln_pct = maxf(pct, _vuln_pct if _vuln_left > 0.0 else 0.0)
	_vuln_left = seconds


func get_vuln() -> float:
	return _vuln_pct if _vuln_left > 0.0 else 0.0


## 한 적은 잠깐에 한 번만 밀린다. 이 규칙이 없으면 출구 앞에 영원히 묶어 둘 수 있다.
func knock_back(cells: float) -> void:
	if not is_boss and _knock_immune <= 0.0:
		_knock_immune = DataTables.config(&"KnockImmune")
		distance = maxf(distance - cells * TrackLayout.CELL, 0.0)


## 설화의 밀침: 보스와 밀침 대기 시간도 가리지 않는다.
func push(cells: float) -> void:
	distance = maxf(distance - cells * TrackLayout.CELL, 0.0)


func _refresh() -> void:
	var dir := TrackLayout.get_direction(distance)
	position = TrackLayout.sample(distance) + dir.orthogonal() * _lane
	_sprite.texture = row.textures[dir]
	_sprite.scale = Vector2.ONE * row.scale
	_sprite.flip_h = false
	_sprite.rotation = 0.0
	match row.view:
		&"TURN":
			_sprite.rotation = dir.angle() + PI / 2
		&"WHALE":
			_sprite.flip_h = dir == Vector2.RIGHT
			_sprite.rotation = dir.y * -PI / 2
	_sprite.position.y = -absf(sin(_bob)) * 3.0 if hold.is_empty() else 0.0
	var tint := Color.WHITE
	if _flash > 0.0:
		tint = Color(1.9, 1.9, 1.9)
	elif not hold.is_empty():
		tint = {&"STUN": Color("#ffe27a"), &"ROOT": Color("#7ade7a"), &"FREEZE": Color("#7ec8ff")}[hold]
	elif burn_left > 0.0:
		tint = Color("#ffb090")
	elif _slow_pct > 0.0:
		tint = Color("#a8ccff")
	_sprite.modulate = tint
	_refresh_burn()
	queue_redraw()


func _refresh_burn() -> void:
	if burn_left > 0.0 and _burn_fx == null:
		_burn_fx = PixelFxSprite.new()
		add_child(_burn_fx)
		_burn_fx.setup(&"burn")
		_burn_fx.modulate.a = 0.8  # 적의 모습이 비쳐 보이게
		_burn_fx.set_glow(0.15)
	if _burn_fx != null:
		_burn_fx.visible = burn_left > 0.0
		# 화 5단계처럼 센 화상일수록 불길이 크다
		_burn_fx.scale = Vector2.ONE * PixelFxSprite.PIXEL_SCALE * clampf(0.45 + _burn_rate * 0.13, 0.5, 0.9) * (1.5 if is_boss else 1.0)
		_burn_fx.position.y = 18.0


func _draw() -> void:
	var width := 60.0 if is_boss else 26.0
	var top := -_sprite.texture.get_height() / 2.0 * row.scale - 1.0
	if row.view == &"WHALE":
		top = -23.0 if is_zero_approx(_sprite.rotation) else -53.0  # 세로 길에서는 몸이 길게 선다
	top = maxf(top, 2.0 - position.y)  # 맨 윗길에서 화면 위 정보 줄에 가리지 않게
	if hp < max_hp or is_boss:
		draw_rect(Rect2(-width / 2 - 1, top - 1, width + 2, 5), Color("#14101e"))
		draw_rect(Rect2(-width / 2, top, width * maxf(hp / max_hp, 0.0), 3), Color("#ffb52e") if is_boss else Color("#ff5a4a"))
	if is_weakened():
		draw_colored_polygon([Vector2(-4, top - 8), Vector2(4, top - 8), Vector2(0, top - 3)], Color("#ff7ad0"))
