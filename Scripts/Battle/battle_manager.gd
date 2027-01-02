class_name BattleManager
extends Node2D

## 전투 하나의 진행: 3웨이브 스폰과 조기 호출, 적 이동과 빠져나감, 기본 공격과 기운, 장판. 스킬의 내용은 SkillCaster에 있다.
## 제한 시간은 없다. 모든 적이 죽거나 빠져나가면 끝난다. 연출(fx)이 없어도 돌아가므로 테스트에서는 step()만 부른다.

signal finished(result: Dictionary)
signal story_cast(id: StringName)

const MOVE_TREASURES: Array[StringName] = [&"sandals", &"chukji", &"sotdae", &"yut"]
const YUT: Array[String] = ["도", "개", "걸", "윷", "모"]
const FLOOR_TICK := 0.5
## 척준경: 때린 뒤 이 안에 쓰러지면 센다
const MARK_SECONDS := 3.0
## 강림도령의 귀신: 정지 횟수·시간, 피해(공격력의 배), 닿는 거리(칸)
const GHOST_CHARGES := 3
const GHOST_STUN := 1.0
const GHOST_MULT := 2.0
const GHOST_BOSS_MULT := 5.0
const GHOST_REACH := 0.5
const WAVES := 3

var state: RunState
var enemies: Array[EnemyUnit] = []
var is_running: bool = false
var elapsed: float = 0.0
## 지금 웨이브 (1부터)
var wave: int = 0
## 지금 웨이브가 시작되고 지난 시간
var wave_time: float = 0.0
var total: int = 0
var kills: int = 0
var leaked: int = 0
var lost: int = 0
var calls: int = 0
var stats: Dictionary[int, UnitStats] = {}
var fx: BattleFx
## 이무기의 비: {cells: 칸 번호들, left: 남은 초, pct: 기운 회복(%)}. 기물이 아니라 칸에 남는다
var rains: Array[Dictionary] = []
## 이번(또는 방금 끝난) 전투의 기물별 피해량
var meter := DamageMeter.new()
var floor_layer := Node2D.new()
var harmony := Harmony.new(self)
## 이번 전투에서 이미 쓴 설화
## 옮겨서 얻은 효과의 횟수 {이름: 수}. 이동이 줄어든 뒤에도 쓸모가 있는지 본다
var move_effects: Dictionary[String, int]
var used_stories: Array[StringName] = []

var _info: Dictionary
## 웨이브마다 나올 적 id 목록
var _waves: Array[Array] = []
## 지금까지 시작한 웨이브에서 나올 적: [{time, row, hp, boss}] 시간순
var _spawns: Array[Dictionary] = []
## 웨이브를 다 잡은 뒤 다음 웨이브까지 남은 시간 (음수면 아직 적이 남았다)
var _clear_left: float = -1.0
var _bonus_count: int = 0
var _zones: Array[Dictionary] = []
## 귀신: {piece, pos, charges, hit, view}
var ghosts: Array[Dictionary] = []
## 이번 전투에서 훔쳐 회복한 생명력
var _stolen := 0
var _king_coins: int = 0
var _boss_leaked: bool = false
## 보스가 빠져나갈 때 남은 체력 비율
var _boss_hp: float = 0.0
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
	rains.clear()
	while not _zones.is_empty():
		_remove_zone(0)
	while not ghosts.is_empty():
		_remove_ghost(0)


func start() -> void:
	_info = state.get_battle().duplicate()
	rains.clear()
	if fx != null:
		fx.rains = rains
	if not state.has_field_limit:  # 비교 시험: 15칸을 모두 쓰는 판은 적도 그만큼 단단하다
		_info.hp = _info.hp_free
		_info.boss_hp = _info.boss_hp_free
	if state.practice:  # 쓰러지지 않는 여우 몇 마리. 출구에 닿으면 처음부터 다시 돈다
		_info.counts = {}
		for id in DataTables.ENEMY_IDS:
			_info.counts[id] = 9 if id == &"fire_fox" else 0
		_info.hp = 1.0e7
		_info.boss = &""
	elapsed = 0.0
	wave = 0
	kills = 0
	leaked = 0
	lost = 0
	calls = 0
	_bonus_count = 0
	_king_coins = 0
	_boss_leaked = false
	_boss_hp = 0.0
	_gaze_next = DataTables.config(&"GazeEvery")
	_gaze_off = INF
	_split_waves()
	is_running = true
	meter = DamageMeter.new()
	harmony.reset()
	move_effects.clear()
	used_stories.clear()
	_stolen = 0
	state.earth_echoes.clear()
	for piece: UnitPiece in state.units.values():
		piece.earth_cell = -1
		piece.growth = 0.0
		piece.kill_growth = 0.0
		piece.stay_time = 0.0
		piece.stay_cell = -1
	_refresh_stats()
	_start_wave()


## 종류마다 세 웨이브에 똑같이 나누고 나머지는 앞 웨이브부터 하나씩 넣은 뒤 순서를 섞는다.
func _split_waves() -> void:
	total = 0 if _info.boss.is_empty() else 1
	_waves.clear()
	for w in WAVES:
		var ids: Array[StringName] = []
		for id in DataTables.ENEMY_IDS:
			var count: int = _info.counts[id]
			@warning_ignore("integer_division")
			for i in count / WAVES + int(w < count % WAVES):
				ids.append(id)
		state._shuffle(ids)
		total += ids.size()
		_waves.append(ids)


#region 웨이브

func _start_wave() -> void:
	var ids := _waves[wave]
	wave += 1
	wave_time = 0.0
	_clear_left = -1.0
	state.start_wave_tiles(wave == 1, wave < WAVES)
	if wave > 1 and not state.practice:
		state.refresh_shop_for_wave()
	harmony.start_wave()
	_refill_moves()
	var hp: float = _info.hp * DataTables.config(StringName("Wave%dHp" % wave))
	for i in ids.size():
		var row := DataTables.enemies[ids[i]]
		_spawns.append({time = elapsed + DataTables.config(&"WaveSpawnSeconds") * i / ids.size(), row = row, hp = hp * row.hp_mult, boss = false})
	if wave == WAVES and not _info.boss.is_empty():
		_spawns.append({time = elapsed + DataTables.config(&"BossDelay"), row = DataTables.enemies[_info.boss], hp = _info.boss_hp, boss = true})
	_spawns.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.time < b.time)
	for piece in state.get_field_pieces():
		var p := piece.get_params()
		if p.has(&"OrbPerWave"):
			piece.orbs = mini(piece.orbs + int(p[&"OrbPerWave"]), int(p[&"OrbMax"]))
	if state.treasures.has(&"halmang"):
		var mud: Dictionary = DataTables.treasures[&"halmang"]
		for d: float in [2.0, 4.0]:
			add_zone({pos = TrackLayout.sample(d * TrackLayout.CELL), radius = 0.6 * TrackLayout.CELL, left = mud.value2, slow = mud.value, fx = &"mud"})
	if fx != null:
		fx.wave_started(wave)


## 다음 웨이브가 저절로 시작되기까지 남은 시간
func get_wave_left() -> float:
	var left := DataTables.config(&"WaveInterval") - wave_time
	return maxf(minf(left, _clear_left) if _clear_left >= 0.0 else left, 0.0)


func can_call_wave() -> bool:
	return is_running and wave < WAVES


## 지금 부르면 엽전을 받는가. 앞 웨이브를 다 잡고 기다리는 동안에는 없다.
func has_call_bonus() -> bool:
	return can_call_wave() and _clear_left < 0.0 and get_wave_left() >= DataTables.config(&"CallBonusLeft") and _bonus_count < DataTables.config_int(&"CallBonusMax")


func call_wave() -> void:
	if not can_call_wave():
		return
	var is_early := _clear_left < 0.0
	var reward := 0
	if has_call_bonus():
		_bonus_count += 1
		reward = DataTables.config_coins(&"CallBonusSC")
	if is_early:
		calls += 1
		for piece in state.get_field_pieces():
			var p := piece.get_params()
			piece.add_energy(p.get(&"CallEnergy", 0.0))
			if calls == 1:
				reward += DataTables.coins(p.get(&"CallCoins", 0.0))
	_start_wave()
	if reward > 0:
		state.add_coins(reward)
		state.notice.emit("조기 호출 +%d엽전" % reward)


func _step_wave(delta: float) -> void:
	wave_time += delta
	if wave >= WAVES or state.practice:
		return
	if _spawns.is_empty() and enemies.is_empty():
		_clear_left = DataTables.config(&"WaveClearDelay") if _clear_left < 0.0 else _clear_left - delta
	if get_wave_left() <= 0.0:
		_start_wave()

#endregion


func _process(delta: float) -> void:
	# 배속이나 순간 끊김으로 한 프레임이 길어져도 판정이 건너뛰지 않게 잘게 나눈다
	while delta > 0.0 and is_running:
		var dt := minf(delta, 1.0 / 30.0)
		step(dt)
		delta -= dt


func step(delta: float) -> void:
	elapsed += delta
	_step_wave(delta)
	while not _spawns.is_empty() and _spawns[0].time <= elapsed:
		_spawn(_spawns.pop_front())
	var speed := 1.0
	if state.treasures.has(&"map"):
		speed -= DataTables.treasures[&"map"].value / 100.0
	var moon := state.get_moon_slow()
	for enemy in enemies:
		if moon > 0.0:
			enemy.apply_slow(moon, 0.2)
		var burned := enemy.step(delta, speed)
		if burned > 0.0:
			meter.add(enemy.burn_by, DamageMeter.Kind.EFFECT, burned)
			if state.treasures.has(&"irwol") and not enemy.is_dead:  # 일월오봉도
				meter.add(enemy.burn_by, DamageMeter.Kind.EFFECT, enemy.take_damage(burned * DataTables.treasures[&"irwol"].value / 100.0))
			if fx != null:
				fx.burn(enemy, burned)
	_step_zones(delta)
	_step_ghosts()
	_step_echoes(delta)
	_step_units(delta)
	harmony.step(delta)
	if not state.practice:
		_step_stories()
	_remove_gone()
	_step_gaze()
	if state.hp <= 0 or (_boss_leaked and _info.is_final) or (wave == WAVES and _spawns.is_empty() and enemies.is_empty()):
		_finish()


func _spawn(data: Dictionary) -> void:
	var enemy := Pools.acquire(&"enemy", EnemyUnit.new, self) as EnemyUnit
	enemy.setup(data.row, data.hp, data.boss, randf_range(-9.0, 9.0))
	enemies.append(enemy)


func get_boss() -> EnemyUnit:
	for enemy in enemies:
		if enemy.is_boss and not enemy.is_dead:
			return enemy
	return null


func _finish() -> void:
	state.earth_echoes.clear()
	is_running = false
	for piece: UnitPiece in state.units.values():
		piece.stay_time = 0.0
	var result := {total = total, kills = kills, leaked = leaked, lost = lost, calls = calls, boss_leaked = _boss_leaked, boss_hp = _boss_hp, time = elapsed, wave = wave, meter = meter,
		harmonies = harmony.count, taegeuks = harmony.taegeuks, stories = used_stories.duplicate(), move_effects = move_effects.duplicate()}
	clear()
	finished.emit(result)


## 죽은 적과 출구에 닿은 적을 치운다.
func _remove_gone() -> void:
	for i in range(enemies.size() - 1, -1, -1):
		var enemy := enemies[i]
		if enemy.has_escaped():
			if state.practice:
				enemy.distance = 0.0
				continue
			_leak(enemy)
		elif enemy.is_dead:
			_kill(enemy)
		else:
			continue
		enemies.remove_at(i)
		Pools.release(enemy)


func _leak(enemy: EnemyUnit) -> void:
	leaked += 1
	if enemy.is_boss:
		_boss_leaked = true
		_boss_hp = enemy.hp / enemy.max_hp
	var amount := state.lose_hp(DataTables.acts[_info.act].boss_damage if enemy.is_boss else enemy.row.leak, enemy.is_boss)
	lost += amount
	if fx != null:
		fx.leak(amount, enemy.is_boss)


func _sun_burn(enemy: EnemyUnit, pct: float, by: StringName) -> void:
	enemy.apply_burn(pct, DataTables.config(&"SunSeconds"), by)
	enemy.sunlit = DataTables.config(&"SunSeconds")


## 태양의 화상 중에 죽은 적은 터져서 주변에 피해와 화상을 옮긴다.
func _sun_blast(dead: EnemyUnit) -> void:
	var amount := dead.max_hp * DataTables.config(&"SunBlast") / 100.0
	for enemy in get_targets(dead.position, TrackLayout.CELL, 999):
		if enemy != dead:
			meter.add(&"samjogo", DamageMeter.Kind.EFFECT, enemy.take_damage(amount))
			_sun_burn(enemy, DataTables.config(&"SunBurn"), &"samjogo")


func _kill(enemy: EnemyUnit) -> void:
	kills += 1
	if enemy.sunlit > 0.0:
		_sun_blast(enemy)
	for piece: UnitPiece in enemy.marks:
		if enemy.marks[piece] > 0.0:
			var p := piece.get_params()
			piece.kill_growth = minf(piece.kill_growth + p[&"KillGrow"], p[&"KillGrowMax"])
	if enemy.stolen and _stolen < int(_get_steal_max()) and state.hp < DataTables.config_int(&"MaxHp"):
		_stolen += 1
		state.hp += 1
		state.changed.emit()
	if fx != null:
		fx.enemy_down(enemy)
	# 처치 보상: 전체의 1/n을 잡을 때마다 SC만큼
	var rewards := DataTables.config_int(&"KillRewards")
	@warning_ignore("integer_division")
	if kills * rewards / total > (kills - 1) * rewards / total:
		state.add_coins(DataTables.coins(1))


## 목야유광의 눈빛: 주기마다 무작위 칸을 잠깐 음의 자리로 바꾼다.
func _step_gaze() -> void:
	if elapsed >= _gaze_off:
		_gaze_off = INF
		state.set_gaze([])
	var boss := get_boss()
	if not _info.is_final or boss == null:
		return
	if elapsed < _gaze_next:
		return
	_gaze_next = elapsed + DataTables.config(&"GazeEvery")
	var cells: Array[int] = []
	while cells.size() < DataTables.config_int(&"GazeCells"):
		var cell := state.rng.randi_range(0, TrackLayout.CELL_COUNT - 1)
		if not cells.has(cell):
			cells.append(cell)
	_gaze_off = elapsed + DataTables.config(&"GazeSeconds")
	state.set_gaze(cells)
	if fx != null:
		fx.gaze(boss.position, cells)


#region 설화

func can_cast_story(id: StringName) -> bool:
	return is_running and not enemies.is_empty() and state.is_story_done(id) and not used_stories.has(id)


## 완성한 설화를 터뜨린다. 전투마다 한 번.
func cast_story(id: StringName) -> void:
	if not can_cast_story(id):
		return
	used_stories.append(id)
	if fx != null:
		fx.story(id)
	StoryCaster.cast(self, id)
	story_cast.emit(id)


## 아껴 둔 설화는 적이 출구에 다가오면 저절로 하나씩 터진다. 보스전에서는 보스만 본다.
func _step_stories() -> void:
	var danger := TrackLayout.length * DataTables.config(&"StoryDanger")
	var is_boss_battle: bool = not _info.boss.is_empty()
	if not enemies.any(func(e: EnemyUnit) -> bool: return not e.is_dead and e.distance >= danger and e.is_boss == is_boss_battle):
		return
	for id in DataTables.stories:
		if can_cast_story(id):
			cast_story(id)
			return

#endregion


#region 기물

func _refresh_stats() -> void:
	if is_running:
		_track_earth()
	stats.clear()
	for cell in state.units:
		if not TrackLayout.is_bench(cell):  # 대기석은 싸우지 않는다
			stats[cell] = state.get_stats(cell)
			if is_running:
				meter.join(state.units[cell].row, state.units[cell].star)


## 토 기물이 자리를 뜨면 그 자리에 직전 버프를 잠깐 남긴다.
func _track_earth() -> void:
	for cell: int in state.units:
		var piece := state.units[cell]
		if not piece.row.has_tag(&"토"):
			continue
		var at := -1 if TrackLayout.is_bench(cell) else cell
		if piece.earth_cell >= 0 and piece.earth_cell != at:
			state.earth_echoes.append({cell = piece.earth_cell, kinds = piece.earth_kinds, piece = piece, left = DataTables.config(&"EarthEchoSeconds")})
		piece.earth_cell = at
		if at >= 0:
			piece.earth_kinds = state.get_earth_kinds(at)


func _step_echoes(delta: float) -> void:
	var expired := false
	for i in range(state.earth_echoes.size() - 1, -1, -1):
		state.earth_echoes[i].left -= delta
		if state.earth_echoes[i].left <= 0.0:
			state.earth_echoes.remove_at(i)
			expired = true
	if expired:
		_refresh_stats()


func _step_units(delta: float) -> void:
	var tiger: Dictionary = DataTables.treasures[&"tiger"]
	var rush: float = tiger.value if state.treasures.has(&"tiger") and wave_time <= tiger.value2 else 0.0
	for cell: int in stats.keys():
		if not stats.has(cell):
			continue
		var piece := state.units[cell]
		_step_timers(cell, piece, delta)
		piece.cooldown -= delta
		if piece.cooldown <= 0.0:
			if _attack(cell, piece):
				piece.cooldown = maxf(piece.cooldown, -delta) + stats[cell].get_interval(piece.get_haste() + rush)
			else:
				piece.cooldown = 0.0
		if piece.energy >= piece.row.max_energy and use_skill(cell, piece):
			piece.energy = 0.0
			piece.energy_lock = DataTables.config(&"EnergyLock")


## 스킬을 쓰고, 운이 좋으면(전우치, 여의주) 한 번 더 쓴다. 대상이 없으면 false.
func use_skill(cell: int, piece: UnitPiece) -> bool:
	if not SkillCaster.cast(self, cell, piece):
		return false
	var chances: Array[float] = [piece.get_params().get(&"Echo", 0.0)]
	if state.treasures.has(&"yeouiju"):
		chances.append(DataTables.treasures[&"yeouiju"].value)
	for chance in chances:
		if chance > 0.0 and _roll(chance) and SkillCaster.cast(self, cell, piece) and fx != null:
			fx.echo(cell)
	return true


func _step_timers(cell: int, piece: UnitPiece, delta: float) -> void:
	if piece.stay_cell != cell:
		piece.stay_cell = cell
		piece.stay_time = 0.0
	var before := piece.stay_time
	piece.stay_time += delta
	if state.treasures.has(&"jinmyosu") and piece.row.has_tag(&"토"):
		var need: float = DataTables.treasures[&"jinmyosu"].value
		if before < need and piece.stay_time >= need:
			_refresh_stats()
	var s := stats[cell]
	piece.energy_lock -= delta
	var per_sec := DataTables.config(&"EnergyPerSecCaster") if piece.row.is_caster() else 0.0
	if s.effects.has(&"수"):
		per_sec += s.effects[&"수"].b
	piece.add_energy(per_sec * get_energy_mult(cell, piece) * delta)
	piece.step_buffs(delta)
	piece.aura_burn_left -= delta
	var p := piece.get_params()
	if piece.end_energy_left > 0.0:
		piece.end_energy_left -= delta
		if piece.end_energy_left <= 0.0:
			var near := get_near(cell)
			if not near.is_empty():
				near[state.rng.randi_range(0, near.size() - 1)].add_energy(p.get(&"EndEnergy", 0.0) * get_bless(piece))


## 기운 회복 배수. 비를 맞으면 음의 자리·만파식적처럼 더한다. 겹쳐 내려도 가장 센 것 하나만이고, 이무기는 맞지 않는다.
func get_energy_mult(cell: int, piece: UnitPiece) -> float:
	var rain := 0.0
	if not piece.get_params().has(&"Rain"):
		for r in rains:
			if r.cells.has(cell):
				rain = maxf(rain, r.pct)
	return stats[cell].energy_mult + rain / 100.0


## 공격력이 가장 높은 아군(이무기 제외)을 중심으로 3×3칸에 비를 내린다. 아군이 없으면 false.
func rain(seconds: float, pct: float) -> bool:
	var best := -1
	var best_atk := 0.0
	for cell: int in stats:
		var piece := state.units[cell]
		var atk := stats[cell].get_atk(piece.get_atk_bonus())
		if not piece.get_params().has(&"Rain") and atk > best_atk:
			best = cell
			best_atk = atk
	if best < 0:
		return false
	var cells: Array[int] = [best]
	cells.append_array(TrackLayout.get_neighbors(best))
	rains.append({cells = cells, left = seconds, pct = pct})
	return true


func _step_rains(delta: float) -> void:
	for i in range(rains.size() - 1, -1, -1):
		rains[i].left -= delta
		if rains[i].left <= 0.0:
			rains.remove_at(i)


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
	piece.attack_count += 1
	var chiljido: Dictionary = DataTables.treasures[&"chiljido"]
	var mult: float = chiljido.value2 if state.treasures.has(&"chiljido") and piece.attack_count % int(chiljido.value) == 0 else 1.0
	for target in targets:
		if piece.stun_next > 0.0:
			target.apply_hold(&"STUN", piece.stun_next)
			piece.stun_next = 0.0
		hit(cell, piece, target, mult, false)
	var gain := DataTables.config(&"EnergyPerAttackCaster") if piece.row.is_caster() else DataTables.config(&"EnergyPerAttack")
	var p := piece.get_params()
	if p.has(&"NameSlots"):  # 저승사자: 정확히 NameSlots번 때리면 찬다
		piece.energy = minf(piece.energy + piece.row.max_energy / p[&"NameSlots"], piece.row.max_energy)
	else:
		piece.add_energy(gain * get_energy_mult(cell, piece))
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


## 전투 중에 쌓이는 보물의 공격력(%): 신기전은 조기 호출마다, 광개토대왕릉비는 처치마다
func _get_treasure_atk() -> float:
	return calls * state.get_treasure_value(&"singijeon") + minf(kills * state.get_treasure_value(&"stele"), DataTables.treasures[&"stele"].value2)


## 한 대 때리고 시너지 효과까지 적용한다. 기본 공격과 스킬이 같이 쓴다.
func hit(cell: int, piece: UnitPiece, enemy: EnemyUnit, mult: float, is_skill: bool) -> void:
	if enemy.is_dead:
		return
	var s := stats[cell]
	var p := piece.get_params()
	var held := state.get_treasure_value(&"mirror") if piece.charge != &"" else 0.0
	var damage := s.get_atk(piece.get_atk_bonus() + harmony.get_atk() + _get_treasure_atk() + held) * mult
	var is_crit := false
	if s.effects.has(&"금") and _roll(s.effects[&"금"].chance):
		is_crit = true
		damage *= s.effects[&"금"].a
	damage *= 1.0 + ((DataTables.config(&"WeakenPct") if enemy.is_weakened() else 0.0) + enemy.get_vuln()) / 100.0
	if enemy.is_boss and s.effects.has(&"저승"):
		damage *= 1.0 + s.effects[&"저승"].b / 100.0 * (1.0 - enemy.hp / enemy.max_hp)
	if enemy.row.is_fox:
		damage *= p.get(&"FoxMult", 1.0)
	damage *= 1.0 + piece.merges_seen * p.get(&"MergeDamage", 0.0) / 100.0
	if s.is_cross and enemy.get_slow() > 0.0:
		damage += enemy.max_hp * DataTables.config(&"CrossBossDamage" if enemy.is_boss else &"CrossDamage") / 100.0
	var hp_before := enemy.hp
	if p.has(&"KillGrow"):
		enemy.marks[piece] = MARK_SECONDS
	meter.add(piece.row.id, DamageMeter.Kind.SKILL if is_skill else DamageMeter.Kind.BASIC, enemy.take_damage(damage))
	if fx != null:
		fx.damage(enemy, damage, piece, is_skill, is_crit)
	if enemy.is_dead:
		if is_crit and s.effects[&"금"].b > 0.0 and damage > hp_before:
			_spill(piece, enemy, (damage - hp_before) * s.effects[&"금"].b / 100.0)
		_summon_ghost(piece, enemy)
		return
	_apply_tags(s, piece, enemy, is_skill)
	var line := maxf(p.get(&"ExecLine", 0.0), s.effects[&"저승"].a if s.effects.has(&"저승") else 0.0)
	if not enemy.is_boss and enemy.hp / enemy.max_hp * 100.0 <= line:
		execute(piece, enemy)


## 처형: 남은 체력을 모두 없앤다.
func execute(piece: UnitPiece, enemy: EnemyUnit) -> void:
	meter.add(piece.row.id, DamageMeter.Kind.EFFECT, enemy.take_damage(enemy.hp))
	if fx != null:
		fx.execute(enemy)
	_summon_ghost(piece, enemy)


## 강림도령: 쓰러뜨린 자리에 귀신을 남긴다.
func _summon_ghost(piece: UnitPiece, dead: EnemyUnit) -> void:
	var p := piece.get_params()
	if not p.has(&"Ghosts") or ghosts.filter(func(g: Dictionary) -> bool: return g.piece == piece).size() >= int(p[&"Ghosts"]):
		return
	var view := Sprite2D.new()
	view.texture = dead._sprite.texture
	view.scale = dead._sprite.scale
	view.position = dead.position
	view.modulate = Color(0.45, 0.7, 1.0, 0.55)
	floor_layer.add_child(view)
	ghosts.append({piece = piece, pos = dead.position, charges = GHOST_CHARGES, hit = [], view = view})


func _remove_ghost(index: int) -> void:
	ghosts[index].view.queue_free()
	ghosts.remove_at(index)


## 귀신은 지나는 적을 세워 때리고, 정해진 횟수를 다 쓰면 사라진다.
func _step_ghosts() -> void:
	for i in range(ghosts.size() - 1, -1, -1):
		var ghost := ghosts[i]
		var cell: Variant = state.units.find_key(ghost.piece)
		if cell == null or not stats.has(cell):
			_remove_ghost(i)
			continue
		for enemy in get_targets(ghost.pos, GHOST_REACH * TrackLayout.CELL, 99):
			if ghost.charges <= 0:
				break
			if ghost.hit.has(enemy):
				continue
			ghost.hit.append(enemy)
			ghost.charges -= 1
			enemy.apply_hold(&"STUN", GHOST_STUN, true)
			var damage: float = stats[cell].get_atk(ghost.piece.get_atk_bonus()) * (GHOST_BOSS_MULT if enemy.is_boss else GHOST_MULT)
			meter.add(ghost.piece.row.id, DamageMeter.Kind.EFFECT, enemy.take_damage(damage))
		if ghost.charges <= 0:
			_remove_ghost(i)


## 백제 금동대향로: 무당 기물의 스킬이 주는 버프의 배수
func get_bless(piece: UnitPiece) -> float:
	return 1.0 + state.get_treasure_value(&"censer") / 100.0 if piece.row.job == &"무당" else 1.0


func _get_steal_max() -> float:
	for piece in state.get_field_pieces():
		if piece.get_params().has(&"Steal"):
			return piece.get_params()[&"Steal"]
	return 2.0


## 금 5단계: 넘친 피해를 가장 가까운 적에게 넘긴다.
func _spill(piece: UnitPiece, from: EnemyUnit, amount: float) -> void:
	var best: EnemyUnit = null
	for enemy in get_targets(from.position, 1.5 * TrackLayout.CELL, 999):
		if enemy != from and (best == null or enemy.position.distance_squared_to(from.position) < best.position.distance_squared_to(from.position)):
			best = enemy
	if best != null:
		meter.add(piece.row.id, DamageMeter.Kind.EFFECT, best.take_damage(amount))


func _apply_tags(s: UnitStats, piece: UnitPiece, enemy: EnemyUnit, is_skill: bool) -> void:
	if s.effects.has(&"화"):
		enemy.apply_burn(s.effects[&"화"].a, s.effects[&"화"].b, piece.row.id)
	if piece.aura_burn_left > 0.0:
		enemy.apply_burn(piece.aura_burn_pct, 3.0, piece.aura_burn_by)
	if s.sun_burn > 0.0:
		_sun_burn(enemy, s.sun_burn, piece.row.id)
	if s.effects.has(&"수"):
		enemy.apply_slow(s.effects[&"수"].a, s.effects[&"수"].c)
	if is_skill and s.effects.has(&"목"):
		enemy.apply_hold(&"ROOT", s.effects[&"목"].a)
	if s.effects.has(&"장수") and _roll(s.effects[&"장수"].chance):
		enemy.knock_back(s.effects[&"장수"].a)


func _on_unit_moved(piece: UnitPiece) -> void:
	if not is_running:
		return
	_refresh_stats()  # 옮긴 자리의 능력치로 쓴다
	var p := piece.get_params()
	piece.moves += 1
	if piece.moves <= int(p.get(&"MoveCoins", 0.0)):
		state.add_coins(DataTables.coins(1))
		if fx != null:
			state.notice.emit("%s 이동 +%d엽전" % [piece.row.name, DataTables.coins(1)])
	piece.stun_next = p.get(&"MoveStun", 0.0)
	_use_move_treasures(piece)
	if piece.move_casts <= 0:
		return
	piece.move_casts -= 1
	_count_move(piece.row.name)
	# 그 자리에서 닿는 적이 없으면 스킬을 아끼고 기운만 가득 채운다
	if not use_skill(state.units.find_key(piece), piece):
		piece.energy = piece.row.max_energy


## 웨이브마다 이동 횟수를 다시 채우고, 지난 웨이브에 옮겨서 얻은 강화를 지운다. 남은 횟수는 넘기지 않는다.
func _refill_moves() -> void:
	for piece: UnitPiece in state.units.values():
		piece.move_casts = int(piece.get_params().get(&"MoveCast", 0.0))
		piece.treasure_used = false
		piece.atk_buffs.erase(&"sandals")
		piece.atk_buffs.erase(&"sotdae")
		piece.hastes.erase(&"chukji")


## 옮길 때 켜지는 보물. 기물마다 웨이브당 한 번이고, 강화는 웨이브가 끝날 때까지 간다.
func _use_move_treasures(piece: UnitPiece) -> void:
	var owned := MOVE_TREASURES.filter(func(id: StringName) -> bool: return state.treasures.has(id))
	if owned.is_empty() or piece.treasure_used:
		return
	piece.treasure_used = true
	var cell: int = state.units.find_key(piece)
	for id: StringName in owned:
		var info: Dictionary = DataTables.treasures[id]
		_count_move(info.name)
		match id:
			&"sandals":
				piece.add_atk_buff(id, info.value, INF)
			&"chukji":
				piece.add_haste(id, info.value, INF)
			&"sotdae":
				for near in get_near(cell):
					near.add_atk_buff(id, info.value, INF)
			&"yut":
				var throw := _throw_yut()
				piece.add_energy(info.value * throw)
				if fx != null:
					fx.yut(cell, YUT[throw - 1], info.value * throw)


## 윷가락 네 개를 던진다. 젖혀진 수가 1~4면 도·개·걸·윷, 하나도 없으면 모(5).
func _throw_yut() -> int:
	var flat := 0
	for i in 4:
		flat += state.rng.randi_range(0, 1)
	return flat if flat > 0 else 5


func _count_move(source: String) -> void:
	move_effects[source] = move_effects.get(source, 0) + 1


func _on_unit_merged(_cell: int) -> void:
	if not is_running:
		return
	for piece in state.get_field_pieces():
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
	_step_rains(delta)
	for i in range(_zones.size() - 1, -1, -1):
		var zone := _zones[i]
		zone.left -= delta
		if not zone.has("piece"):  # 할망의 흙더미: 느리게만 한다
			if zone.left <= 0.0:
				_remove_zone(i)
				continue
			for enemy in get_targets(zone.pos, zone.radius, 99):
				enemy.apply_slow(zone.slow, 0.2)
			continue
		var cell: Variant = state.units.find_key(zone.piece)
		if zone.left <= 0.0 or cell == null or not stats.has(cell):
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
