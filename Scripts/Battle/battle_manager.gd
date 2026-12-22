class_name BattleManager
extends Node2D

## 전투 1번(3웨이브)의 진행: 스폰, 적 이동, 기물 공격, 승패 판정.
##
## 규칙
##  - 적은 출구로 나가지 않고 계속 돈다. 살아 있는 적이 RunState.ENEMY_LIMIT에 닿으면 패배.
##  - 마지막 웨이브의 시간이 끝나면 전투 승리로 치고, 못 잡은 적은 트랙에 남아 다음 전투로 넘어간다.
##  - 마지막 전투(보스)는 전부 잡아야 하고, 시간이 끝나면 패배.

signal wave_started(index: int)
signal finished(won: bool)
signal enemies_changed

const SPAWN_GAP := 0.35
const PROJECTILE_SPEED := 1100.0
const GROW_SECONDS := 10.0
## 손에서 날아가는 이펙트. 나머지는 맞는 자리에서 바로 터진다.
const FLYING_FX: Array[StringName] = [&"fox_fire", &"crow_fire", &"gumiho_fire", &"water_splash", &"haetae_fire", &"ink_splash", &"sun_burst"]

var state: RunState
var enemies: Array[EnemyUnit] = []
var is_running: bool = false
var wave_index: int = 0
var wave_time_left: float = 0.0
var kills: int = 0

var _waves: Array[WaveRow] = []
var _queue: Array[StringName] = []
var _spawn_left: float = 0.0
var _grow_left: float = 0.0
var _cooldowns: Dictionary[UnitPiece, float] = {}
var _stats: Dictionary[int, UnitStats] = {}
var _enemy_slow: int = 0
var _def_down: int = 0
var _shots: Array[Dictionary] = []

## 연출용 (없어도 전투는 돌아간다)
var fx_parent: Node2D
var damage_text: DamageText
var on_attack: Callable


func setup(run_state: RunState) -> void:
	clear()
	state = run_state
	state.changed.connect(_refresh_stats)
	_refresh_stats()


func clear() -> void:
	is_running = false
	for enemy in enemies:
		Pools.release(enemy)
	enemies.clear()
	_queue.clear()
	_clear_shots()
	_cooldowns.clear()
	enemies_changed.emit()


## 전투 재시작용: 트랙에 남은 적의 상태를 저장하고 되살린다.
func save_enemies() -> Array[Dictionary]:
	var saved: Array[Dictionary] = []
	for e in enemies:
		saved.append({row = e.row, hp = e.hp, max_hp = e.max_hp, distance = e.distance})
	return saved


func restore_enemies(saved: Array[Dictionary]) -> void:
	for data in saved:
		var enemy := _add_enemy(data.row, 1)
		enemy.max_hp = data.max_hp
		enemy.hp = data.hp
		enemy.distance = data.distance
		enemy.step(0.0, 0)
	enemies_changed.emit()


func start() -> void:
	_waves = DataTables.get_battle_waves(state.battle)
	_grow_left = GROW_SECONDS
	is_running = true
	_start_wave(0)


func _process(delta: float) -> void:
	# 배속이나 순간 끊김으로 한 프레임이 길어져도 판정이 건너뛰지 않게 잘게 나눈다
	while delta > 0.0 and is_running:
		var dt := minf(delta, 1.0 / 30.0)
		step(dt)
		delta -= dt


func step(delta: float) -> void:
	_step_wave(delta)
	if not is_running:
		return
	for enemy in enemies:
		enemy.step(delta, _enemy_slow)
	_step_shots(delta)
	_step_units(delta)
	_remove_dead()
	_grow_left -= delta
	if _grow_left <= 0.0:
		_grow_left += GROW_SECONDS
		_pay_grow_tiles()


#region 웨이브

func _start_wave(index: int) -> void:
	wave_index = index
	wave_time_left = _waves[index].time
	_queue = _waves[index].spawns.duplicate()
	_spawn_left = 0.0
	wave_started.emit(index)


func _step_wave(delta: float) -> void:
	_spawn_left -= delta
	if not _queue.is_empty() and _spawn_left <= 0.0:
		_spawn_left += SPAWN_GAP
		_spawn(_queue.pop_front())
		if enemies.size() >= RunState.ENEMY_LIMIT:
			_finish(false)
			return
	wave_time_left -= delta
	if not _queue.is_empty() or (wave_time_left > 0.0 and not enemies.is_empty()):
		return
	# 웨이브 끝: 전멸시켰거나 시간이 다 됐다
	var is_last := wave_index == _waves.size() - 1
	if is_last and state.battle == DataTables.get_battle_count() and not enemies.is_empty():
		_finish(false)
		return
	state.add_gold(_waves[wave_index].gold + state.get_synergy(&"WAVE_GOLD"))
	if is_last:
		_finish(true)
	else:
		_start_wave(wave_index + 1)


func _spawn(id: StringName) -> void:
	_add_enemy(DataTables.enemies[id], _waves[wave_index].hp)
	enemies_changed.emit()


func _add_enemy(row: EnemyRow, base_hp: int) -> EnemyUnit:
	var enemy := Pools.acquire(&"enemy", EnemyUnit.new, self) as EnemyUnit
	enemy.setup(row, base_hp, state.layout, randf_range(-14.0, 14.0))
	enemies.append(enemy)
	return enemy


func _finish(won: bool) -> void:
	is_running = false
	_clear_shots()
	finished.emit(won)

#endregion


#region 공격

func _refresh_stats() -> void:
	_stats.clear()
	for cell in state.units:
		_stats[cell] = state.get_stats(cell)
	_enemy_slow = state.get_synergy(&"ENEMY_SLOW")
	_def_down = state.get_synergy(&"DEF_DOWN")


func _step_units(delta: float) -> void:
	for cell in _stats:
		var piece := state.units[cell]
		var left: float = _cooldowns.get(piece, 0.0) - delta
		if left <= 0.0:
			var target := _find_target(cell, piece.row)
			if target != null:
				left += _stats[cell].get_interval()
				_attack(cell, piece, target)
			else:
				left = 0.0
		_cooldowns[piece] = left


## 사거리 안에서 가장 앞선 적. CC 기물은 아직 멈추지 않은 적을 먼저 고른다.
func _find_target(cell: int, row: UnitRow) -> EnemyUnit:
	var origin := state.layout.cells[cell]
	var reach_sq := _stats[cell].get_range_px() ** 2
	var best: EnemyUnit = null
	var best_score := -INF
	for enemy in enemies:
		if enemy.is_dead or enemy.position.distance_squared_to(origin) > reach_sq:
			continue
		var score := enemy.distance
		if row.cc == &"STUN" and row.role == &"CC" and enemy.stun_left > 0.0:
			score -= 1000000.0
		if score > best_score:
			best_score = score
			best = enemy
	return best


func _attack(cell: int, piece: UnitPiece, target: EnemyUnit) -> void:
	if on_attack.is_valid():
		on_attack.call(cell, target.position)
	var shot := {piece = piece, atk = _stats[cell].atk, target = target, goal = target.position, pos = state.layout.cells[cell] + Vector2(0, -20), view = null}
	if not FLYING_FX.has(piece.row.fx):
		_hit(shot)
		return
	if fx_parent != null:
		var view := Pools.acquire(&"wisp", PixelFxSprite.new, fx_parent) as PixelFxSprite
		view.setup(&"wisp")
		view.modulate = piece.row.color
		view.position = shot.pos
		shot.view = view
	_shots.append(shot)


func _step_shots(delta: float) -> void:
	for i in range(_shots.size() - 1, -1, -1):
		var shot := _shots[i]
		# 날아가는 동안 대상이 죽었으면(풀로 돌아감) 마지막 위치에서 터진다
		if shot.target != null and shot.target.is_dead:
			shot.target = null
		if shot.target != null:
			shot.goal = shot.target.position
		var next: Vector2 = shot.pos.move_toward(shot.goal, PROJECTILE_SPEED * delta)
		if shot.view != null:
			shot.view.position = next
			shot.view.rotation = (shot.goal - shot.pos).angle()
		shot.pos = next
		if next.is_equal_approx(shot.goal):
			if shot.view != null:
				Pools.release(shot.view)
			_shots.remove_at(i)
			_hit(shot)


func _clear_shots() -> void:
	for shot in _shots:
		if shot.view != null:
			Pools.release(shot.view)
	_shots.clear()


func _hit(shot: Dictionary) -> void:
	var row: UnitRow = shot.piece.row
	var at: Vector2 = shot.target.position if shot.target != null else shot.pos
	match row.attack:
		&"SPLASH":
			_show_fx(row, at)
			for enemy in _get_in_radius(at, row.radius):
				_damage(enemy, shot)
		&"CHAIN":
			var hit: Array[EnemyUnit] = []
			for i in row.count:
				var next := _get_nearest(at, row.radius, hit)
				if next == null:
					break
				hit.append(next)
				at = next.position
				_show_fx(row, at)
				_damage(next, shot)
		_:
			_show_fx(row, at)
			if shot.target != null:
				_damage(shot.target, shot)


func _get_in_radius(at: Vector2, radius: int) -> Array[EnemyUnit]:
	var reach_sq := (radius * TrackLayout.UNIT_PX) ** 2
	return enemies.filter(func(e: EnemyUnit) -> bool: return not e.is_dead and e.position.distance_squared_to(at) <= reach_sq)


func _get_nearest(at: Vector2, radius: int, skip: Array[EnemyUnit]) -> EnemyUnit:
	var best: EnemyUnit = null
	for enemy in _get_in_radius(at, radius):
		if not skip.has(enemy) and (best == null or enemy.position.distance_squared_to(at) < best.position.distance_squared_to(at)):
			best = enemy
	return best


func _damage(enemy: EnemyUnit, shot: Dictionary) -> void:
	var piece: UnitPiece = shot.piece
	if piece.row.def_down > 0:
		enemy.apply_def_down(piece.get_def_down())
	var damage := enemy.take_damage(shot.atk, _def_down)
	if damage_text != null:
		damage_text.add(enemy.position, damage, UnitRow.GRADE_COLORS[piece.row.grade])
	if piece.row.cc != &"NONE":
		enemy.apply_cc(piece.row.cc, piece.row.cc_value, piece.get_cc_seconds())


func _show_fx(row: UnitRow, at: Vector2) -> void:
	if fx_parent != null:
		PixelFxSprite.spawn(fx_parent, row.fx, at)
		GameSfx.attack(row.fx)


func _remove_dead() -> void:
	var before := enemies.size()
	for i in range(enemies.size() - 1, -1, -1):
		var enemy := enemies[i]
		if enemy.is_dead:
			enemies.remove_at(i)
			for shot in _shots:
				if shot.target == enemy:
					shot.goal = enemy.position
					shot.target = null
			if fx_parent != null:
				PixelFxSprite.spawn(fx_parent, &"ink_pop", enemy.position, enemy.row.size / 32.0)
				GameSfx.enemy_down()
			Pools.release(enemy)
	if enemies.size() != before:
		kills += before - enemies.size()
		enemies_changed.emit()

#endregion


func _pay_grow_tiles() -> void:
	var total := 0
	for cell in state.tiles:
		if state.units.has(cell):
			total += state.tiles[cell].gold
	if total > 0:
		state.add_gold(total)
