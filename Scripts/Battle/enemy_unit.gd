class_name EnemyUnit
extends Node2D

## 트랙을 도는 적 하나. 이동·CC·방어 감소를 스스로 관리하고, 언제 움직일지는 BattleManager가 정한다.

const PIXEL_SCALE := 2.0
const DEF_DOWN_SECONDS := 4.0

var row: EnemyRow
var hp: int
var max_hp: int
var distance: float
var stun_left: float
var is_dead: bool

var _layout: TrackLayout
var _lane: float
var _slow_pct: int
var _slow_left: float
var _def_down: int
var _def_down_left: float
var _flash: float
var _sprite := Sprite2D.new()


func _init() -> void:
	_sprite.scale = Vector2.ONE * PIXEL_SCALE
	add_child(_sprite)


func setup(enemy_row: EnemyRow, base_hp: int, layout: TrackLayout, lane: float) -> void:
	row = enemy_row
	max_hp = maxi(base_hp * row.hp_pct / 100, 1)
	hp = max_hp
	distance = 0.0
	stun_left = 0.0
	is_dead = false
	_layout = layout
	_lane = lane
	_slow_pct = 0
	_slow_left = 0.0
	_def_down = 0
	_def_down_left = 0.0
	_flash = 0.0
	_sprite.texture = row.texture
	_refresh()


func step(delta: float, global_slow: int) -> void:
	_flash = maxf(_flash - delta, 0.0)
	_def_down_left -= delta
	if _def_down_left <= 0.0:
		_def_down = 0
	_slow_left -= delta
	if _slow_left <= 0.0:
		_slow_pct = 0
	if stun_left > 0.0:
		stun_left -= delta
	else:
		distance += row.speed * (100 - mini(_slow_pct + global_slow, 80)) / 100.0 * delta
	_refresh()


## 피해 = 공격력 - 방어력 (최소 1). 암산할 수 있게 뺄셈으로 둔다.
func take_damage(atk: int, global_def_down: int) -> int:
	var damage := maxi(atk - maxi(row.defense - _def_down - global_def_down, 0), 1)
	hp -= damage
	_flash = 0.08
	is_dead = hp <= 0
	return damage


func apply_def_down(amount: int) -> void:
	_def_down = maxi(_def_down, amount)
	_def_down_left = DEF_DOWN_SECONDS


func apply_cc(kind: StringName, value: int, seconds: float) -> void:
	var keep := (100 - row.cc_resist) / 100.0
	match kind:
		&"SLOW":
			_slow_pct = maxi(_slow_pct, value)
			_slow_left = maxf(_slow_left, seconds * keep)
		&"STUN":
			stun_left = maxf(stun_left, seconds * keep)
		&"KNOCKBACK":
			distance = maxf(distance - value * TrackLayout.UNIT_PX * keep, 0.0)


func _refresh() -> void:
	position = _layout.sample(distance) + _layout.get_side(distance) * _lane
	_sprite.flip_h = _layout.sample(distance + 1.0).x < _layout.sample(distance).x
	_sprite.position.y = -absf(sin(distance * 0.07)) * 5.0
	var tint := Color.WHITE
	if _flash > 0.0:
		tint = Color(2.2, 2.2, 2.2)
	elif stun_left > 0.0:
		tint = Color("#7ec8ff")
	elif _slow_pct > 0:
		tint = Color("#b4d4ff")
	_sprite.modulate = tint
	queue_redraw()


func _draw() -> void:
	var top := -row.size - 4.0
	if hp < max_hp:
		var width := row.size * 1.4
		draw_rect(Rect2(-width / 2 - 1, top - 1, width + 2, 7), Color("#14101e"))
		draw_rect(Rect2(-width / 2, top, width * hp / max_hp, 5), Color("#ff5a4a") if row.cc_resist == 0 else Color("#ffb52e"))
	if _def_down > 0:  # 방어 감소: 깨진 방패 대신 노란 역삼각형
		draw_colored_polygon([Vector2(-6, top - 12), Vector2(6, top - 12), Vector2(0, top - 4)], Color("#ffd84a"))
