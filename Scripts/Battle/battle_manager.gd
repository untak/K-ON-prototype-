class_name BattleManager
extends Node2D

## 전투 하나의 진행: 스폰, 적 이동, 기본 공격과 기운, 장판, 승패 판정. 스킬의 내용은 SkillCaster에 있다.
## 연출(fx)이 없어도 돌아가므로 테스트에서는 step()만 부른다.

signal finished(result: Dictionary)

const FLOOR_TICK := 0.5

var state: RunState
var enemies: Array[EnemyUnit] = []
var is_running: bool = false
var time_left: float = 0.0
var elapsed: float = 0.0
var total: int = 0
var kills: int = 0
var peak: int = 0
var stats: Dictionary[int, UnitStats] = {}
var fx: BattleFx
var floor_layer := Node2D.new()

var _info: Dictionary
## 나올 적: [{time, row, hp, boss}] 시간순
var _spawns: Array[Dictionary] = []
var _zones: Array[Dictionary] = []
var _king_coins: int = 0
var _gaze_next: float
var _gaze_off: float


func _init() -> void:
	add_child(floor_layer)


func setup(run_state: RunState) -> void:
	clear()
	if state == run_state:
		_refresh_stats()
		return
	state = run_state
	state.changed.connect(_refresh_stats)
	state.unit_moved.connect(_on_unit_moved)
	state.unit_merged.connect(_on_unit_merged)
	_refresh_stats()


func clear() -> void:
	is_running = false
	for enemy in enemies:
		Pools.release(enemy)
	enemies.clear()
	_spawns.clear()
	while not _zones.is_empty():
		_remove_zone(0)


func start() -> void:
	_info = state.get_battle()
	time_left = DataTables.config(&"BattleSeconds")
	elapsed = 0.0
	kills = 0
	peak = 0
	_king_coins = 0
	_gaze_next = DataTables.config(&"GazeEvery")
	_gaze_off = INF
	_make_spawns()
	total = _spawns.size()
	is_running = true


## 일반 적은 정해진 시간 동안 고른 간격으로, 섞인 순서로 나온다.
func _make_spawns() -> void:
	var ids: Array[StringName] = []
	for id in DataTables.ENEMY_IDS:
		for i: int in _info.counts[id]:
			ids.append(id)
	state._shuffle(ids)
	_spawns.clear()
	for i in ids.size():
		var row := DataTables.enemies[ids[i]]
		_spawns.append({time = DataTables.config(&"SpawnSeconds") * i / ids.size(), row = row, hp = _info.hp * row.hp_mult, boss = false})
	if not _info.boss.is_empty():
		_spawns.append({time = DataTables.config(&"BossSpawnAt"), row = DataTables.enemies[_info.boss], hp = _info.boss_hp, boss = true})
	_spawns.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.time < b.time)


func _process(delta: float) -> void:
	# 배속이나 순간 끊김으로 한 프레임이 길어져도 판정이 건너뛰지 않게 잘게 나눈다
	while delta > 0.0 and is_running:
		var dt := minf(delta, 1.0 / 30.0)
		step(dt)
		delta -= dt


func step(delta: float) -> void:
	elapsed += delta
	time_left -= delta
	while not _spawns.is_empty() and _spawns[0].time <= elapsed:
		_spawn(_spawns.pop_front())
	peak = maxi(peak, enemies.size())
	if enemies.size() >= DataTables.config_int(&"EnemyLimit"):
		_finish(false, true)
		return
	var speed := 1.0
	if state.treasures.has(&"map"):
		speed -= DataTables.treasures[&"map"].value / 100.0
	for enemy in enemies:
		var burned := enemy.step(delta, speed)
		if burned > 0.0 and fx != null:
			fx.burn(enemy, burned)
	_step_zones(delta)
	_step_units(delta)
	_remove_dead()
	_step_gaze()
	if _spawns.is_empty() and enemies.is_empty():
		_finish(true, false)
	elif time_left <= 0.0:
		_finish(false, false)


func _spawn(data: Dictionary) -> void:
	var enemy := Pools.acquire(&"enemy", EnemyUnit.new, self) as EnemyUnit
	enemy.setup(data.row, data.hp, data.boss, randf_range(-6.0, 6.0))
	enemies.append(enemy)


func get_boss() -> EnemyUnit:
	for enemy in enemies:
		if enemy.is_boss and not enemy.is_dead:
			return enemy
	return null


func _finish(won: bool, overrun: bool) -> void:
	is_running = false
	var result := {won = won, overrun = overrun, left = enemies.size() + _spawns.size(), total = total, boss_alive = get_boss() != null, time = elapsed, peak = peak}
	clear()
	finished.emit(result)


func _remove_dead() -> void:
	for i in range(enemies.size() - 1, -1, -1):
		var enemy := enemies[i]
		if not enemy.is_dead:
			continue
		enemies.remove_at(i)
		kills += 1
		if fx != null:
			fx.enemy_down(enemy)
		Pools.release(enemy)
		# 처치 보상: 전체의 1/n을 잡을 때마다 SC만큼
		var rewards: int = DataTables.acts[_info.act].kill_rewards
		@warning_ignore("integer_division")
		if kills * rewards / total > (kills - 1) * rewards / total:
			state.add_coins(DataTables.coins(1))


## 목야유광의 눈빛: 주기마다 무작위 칸을 잠깐 음 칸으로 바꾼다.
func _step_gaze() -> void:
	if elapsed >= _gaze_off:
		_gaze_off = INF
		state.set_gaze([])
	if not _info.is_final or elapsed < _gaze_next:
		return
	_gaze_next += DataTables.config(&"GazeEvery")
	var boss := get_boss()
	if boss == null:
		return
	var cells: Array[int] = []
	while cells.size() < DataTables.config_int(&"GazeCells"):
		var cell := state.rng.randi_range(0, TrackLayout.CELL_COUNT - 1)
		if not cells.has(cell):
			cells.append(cell)
	_gaze_off = elapsed + DataTables.config(&"GazeSeconds")
	state.set_gaze(cells)
	if fx != null:
		fx.gaze(boss.position, cells)


#region 기물

func _refresh_stats() -> void:
	stats.clear()
	for cell in state.units:
		stats[cell] = state.get_stats(cell)


func _step_units(delta: float) -> void:
	var tiger: Dictionary = DataTables.treasures[&"tiger"]
	var rush: float = tiger.value if state.treasures.has(&"tiger") and elapsed <= 10.0 else 0.0
	for cell: int in stats.keys():
		if not state.units.has(cell):
			continue
		var piece := state.units[cell]
		_step_timers(cell, piece, delta)
		piece.cooldown -= delta
		if piece.cooldown <= 0.0:
			if _attack(cell, piece):
				piece.cooldown = maxf(piece.cooldown, -delta) + stats[cell].get_interval(piece.get_haste() + rush)
			else:
				piece.cooldown = 0.0
		if piece.energy >= piece.row.max_energy and SkillCaster.cast(self, cell, piece):
			piece.energy = 0.0
			piece.energy_lock = DataTables.config(&"EnergyLock")


func _step_timers(cell: int, piece: UnitPiece, delta: float) -> void:
	var s := stats[cell]
	piece.energy_lock -= delta
	var per_sec := DataTables.config(&"EnergyPerSecCaster") if piece.row.is_caster() else 0.0
	if s.effects.has(&"수"):
		per_sec += s.effects[&"수"].b
	piece.add_energy(per_sec * s.energy_mult * delta)
	for source: StringName in piece.hastes.keys():
		piece.hastes[source].left -= delta
		if piece.hastes[source].left <= 0.0:
			piece.hastes.erase(source)
	piece.aura_burn_left -= delta
	piece.move_cooldown -= delta
	var p := piece.get_params()
	if p.has(&"OrbEvery") and piece.orbs < int(p[&"OrbMax"]):
		piece.orb_left -= delta
		if piece.orb_left <= 0.0:
			piece.orb_left += p[&"OrbEvery"]
			piece.orbs += 1
	if piece.end_energy_left > 0.0:
		piece.end_energy_left -= delta
		if piece.end_energy_left <= 0.0:
			var near := get_near(cell)
			if not near.is_empty():
				near[state.rng.randi_range(0, near.size() - 1)].add_energy(p.get(&"EndEnergy", 0.0))


## 인접 8칸의 아군
func get_near(cell: int) -> Array[UnitPiece]:
	var near: Array[UnitPiece] = []
	for c in TrackLayout.get_neighbors(cell):
		if state.units.has(c):
			near.append(state.units[c])
	return near


func _attack(cell: int, piece: UnitPiece) -> bool:
	var s := stats[cell]
	var targets := get_targets(TrackLayout.cells[cell], s.get_reach(), s.targets)
	if targets.is_empty():
		return false
	if s.effects.has(&"신궁") and _roll(s.effects[&"신궁"].chance):
		targets.append(targets[0])
	if fx != null:
		fx.attack(cell, piece, targets)
	for target in targets:
		if piece.stun_next > 0.0:
			target.apply_hold(&"STUN", piece.stun_next)
			piece.stun_next = 0.0
		hit(cell, piece, target, 1.0, false)
	var gain := DataTables.config(&"EnergyPerAttackCaster") if piece.row.is_caster() else DataTables.config(&"EnergyPerAttack")
	piece.add_energy(gain * s.energy_mult)
	return true


## 범위 안에서 가장 멀리 나아간 적부터 amount마리
func get_targets(at: Vector2, reach: float, amount: int) -> Array[EnemyUnit]:
	var reach_sq := reach * reach
	var found: Array[EnemyUnit] = []
	for enemy in enemies:
		if not enemy.is_dead and enemy.position.distance_squared_to(at) <= reach_sq:
			found.append(enemy)
	found.sort_custom(func(a: EnemyUnit, b: EnemyUnit) -> bool: return a.distance > b.distance)
	return found.slice(0, amount)


func _roll(chance: float) -> bool:
	return state.rng.randf() * 100.0 < chance


## 한 대 때리고 시너지 효과까지 적용한다. 기본 공격과 스킬이 같이 쓴다.
func hit(cell: int, piece: UnitPiece, enemy: EnemyUnit, mult: float, is_skill: bool) -> void:
	if enemy.is_dead:
		return
	var s := stats[cell]
	var p := piece.get_params()
	var damage := s.get_atk(piece.atk_bonus) * mult
	var is_crit := false
	if s.effects.has(&"금") and _roll(s.effects[&"금"].chance):
		is_crit = true
		damage *= s.effects[&"금"].a
	if enemy.is_weakened():
		damage *= 1.0 + DataTables.config(&"WeakenPct") / 100.0
	if enemy.hold == &"STUN" and s.effects.has(&"토"):
		damage *= 1.0 + s.effects[&"토"].b / 100.0
	if enemy.is_boss and s.effects.has(&"저승"):
		damage *= 1.0 + s.effects[&"저승"].b / 100.0 * (1.0 - enemy.hp / enemy.max_hp)
	damage *= 1.0 + piece.merges_seen * p.get(&"MergeDamage", 0.0) / 100.0
	enemy.take_damage(damage)
	if fx != null:
		fx.damage(enemy, damage, piece, is_skill, is_crit)
	if enemy.is_dead:
		return
	_apply_tags(s, piece, enemy)
	var execute: float = p.get(&"ExecPlus", 0.0) + (s.effects[&"저승"].a if s.effects.has(&"저승") else 0.0)
	if not enemy.is_boss and enemy.hp / enemy.max_hp * 100.0 <= execute:
		enemy.take_damage(enemy.hp)
		if fx != null:
			fx.execute(enemy)
		if p.has(&"ExecAtk") and piece.exec_count < int(p[&"ExecAtkMax"]):
			piece.exec_count += 1
			piece.atk_bonus += p[&"ExecAtk"]


func _apply_tags(s: UnitStats, piece: UnitPiece, enemy: EnemyUnit) -> void:
	if s.effects.has(&"화"):
		enemy.apply_burn(s.effects[&"화"].a, s.effects[&"화"].b)
	if piece.aura_burn_left > 0.0:
		enemy.apply_burn(piece.aura_burn_pct, 3.0)
	if s.effects.has(&"수"):
		enemy.apply_slow(s.effects[&"수"].a, s.effects[&"수"].c)
	if s.effects.has(&"목") and _roll(s.effects[&"목"].chance):
		enemy.apply_hold(&"ROOT", s.effects[&"목"].a)
	if s.effects.has(&"토") and _roll(s.effects[&"토"].chance):
		enemy.apply_hold(&"STUN", s.effects[&"토"].a)
	if s.effects.has(&"장수") and _roll(s.effects[&"장수"].chance):
		enemy.knock_back(s.effects[&"장수"].a)


func _on_unit_moved(piece: UnitPiece) -> void:
	if not is_running:
		return
	var p := piece.get_params()
	piece.moves += 1
	if piece.moves <= int(p.get(&"MoveCoins", 0.0)):
		state.add_coins(DataTables.coins(1))
		if fx != null:
			state.notice.emit("%s 이동 +%d엽전" % [piece.row.name, DataTables.coins(1)])
	if p.has(&"MoveEnergy") and piece.move_cooldown <= 0.0:
		piece.move_cooldown = p[&"MoveCooldown"]
		piece.add_energy(p[&"MoveEnergy"])
	piece.stun_next = p.get(&"MoveStun", 0.0)


func _on_unit_merged(_cell: int) -> void:
	if not is_running:
		return
	for piece: UnitPiece in state.units.values():
		var p := piece.get_params()
		if p.has(&"MergeDamage"):
			piece.merges_seen = mini(piece.merges_seen + 1, int(p[&"MergeDamageMax"]))
		if p.has(&"MergeFill") and _king_coins < int(p[&"MergeCoinsMax"]):
			_king_coins += 1
			piece.energy = piece.row.max_energy
			state.coins += DataTables.coins(1)

#endregion


#region 장판

## data: pos, radius, left, mult, cell, piece, fx + (웅덩이) max_hits, slow, slow_sec / (불장판) tick
func add_zone(data: Dictionary) -> void:
	data.hit = []
	if fx != null:
		data.view = fx.add_zone_view(floor_layer, data)
	_zones.append(data)


func _remove_zone(index: int) -> void:
	var zone := _zones[index]
	if zone.has("view"):
		zone.view.queue_free()
	_zones.remove_at(index)


func _step_zones(delta: float) -> void:
	for i in range(_zones.size() - 1, -1, -1):
		var zone := _zones[i]
		zone.left -= delta
		var cell: Variant = state.units.find_key(zone.piece)
		if zone.left <= 0.0 or cell == null:
			_remove_zone(i)
			continue
		if zone.has("tick"):
			zone.tick -= delta
			if zone.tick > 0.0:
				continue
			zone.tick += FLOOR_TICK
			for enemy in get_targets(zone.pos, zone.radius, 99):
				hit(cell, zone.piece, enemy, zone.mult * FLOOR_TICK, true)
		elif zone.hit.size() < zone.max_hits:
			for enemy in get_targets(zone.pos, zone.radius, 99):
				if zone.hit.size() >= zone.max_hits:
					break
				if not zone.hit.has(enemy):
					zone.hit.append(enemy)
					hit(cell, zone.piece, enemy, zone.mult, true)
					enemy.apply_slow(zone.slow, zone.slow_sec)

#endregion
