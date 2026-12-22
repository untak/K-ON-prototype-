extends Node

## 규칙 테스트 + 자동 플레이 밸런스 점검. 화면 없이 돌린다.
##   godot --headless --path . res://Scenes/Test/run_tests.tscn                규칙 테스트만
##   godot --headless --path . res://Scenes/Test/run_tests.tscn -- 20 1 smart   봇 20판 (보드 1|2, smart|casual)

var _failed := 0


func _ready() -> void:
	DataTables.load_all()
	var args := OS.get_cmdline_user_args()
	if args.size() == 3:
		_autoplay(int(args[0]), int(args[1]) - 1 as RunConfig.Board, args[2] == "smart")
		get_tree().quit()
		return
	_test_layout()
	_test_shop_and_merge()
	_test_tiles()
	_test_synergy_and_stats()
	_test_snapshot()
	_test_enemy()
	_test_limit()
	print("규칙 테스트: %s" % ("전부 통과" if _failed == 0 else "%d개 실패" % _failed))
	get_tree().quit(1 if _failed > 0 else 0)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
		printerr("실패: ", what)


func _new_state(seed_value: int = 7) -> RunState:
	return RunState.new(RunConfig.new(), seed_value)


func _test_layout() -> void:
	for double in [false, true]:
		var layout := TrackLayout.new(double)
		_check(layout.cells.size() == (30 if double else 15), "칸 수")
		for unit: UnitRow in DataTables.units.values():
			for cell in layout.cells.size():
				_check(layout.get_coverage(cell, unit.range_units) > 0, "%s가 %d번 칸에서 트랙에 안 닿음" % [unit.name, cell])
		var before := layout.sample(0.0)
		for d in range(5, int(layout.length) * 2, 5):  # 순간이동 없이 이어진 고리인지
			_check(before.distance_to(layout.sample(d)) < 5.1, "트랙이 끊김")
			before = layout.sample(d)
	_check(TrackLayout.new().get_neighbors(0).size() == 3 and TrackLayout.new().get_neighbors(7).size() == 8, "인접 칸")
	_check(not TrackLayout.new(true).get_neighbors(12).has(17), "다른 보드는 인접이 아님")


func _test_shop_and_merge() -> void:
	var s := _new_state()
	var dokkaebi := DataTables.units[&"dokkaebi"]
	s.gold = 100
	for i in 9:
		s.shop[0] = dokkaebi
		_check(s.buy(0), "구매")
	_check(s.gold == 91 and s.units.size() == 1 and s.units.values()[0].star == 3, "9개 -> 별 3개")
	s.shop[0] = dokkaebi
	s.gold = 0
	_check(not s.buy(0), "골드가 없으면 구매 불가")
	# 보드가 꽉 차도 합성이 되면 살 수 있다
	s = _new_state()
	s.gold = 100
	s.units.clear()
	var others := [&"jujak", &"gumiho", &"cheongryong"]
	for cell in 15:
		s.units[cell] = UnitPiece.new(dokkaebi if cell < 2 else DataTables.units[others[cell % 3]], 1 if cell < 2 else 3)
	s.shop[0] = dokkaebi
	s.shop[1] = DataTables.units[&"haetae"]
	_check(not s.buy(1), "꽉 찬 보드에는 새 기물 불가")
	_check(s.buy(0) and s.units.size() == 14, "꽉 찬 보드에서 합성 구매")
	# 새로고침 비용 3종
	for mode: Array in [[RunConfig.Reroll.FIXED_1, 3], [RunConfig.Reroll.INCREASING, 6], [RunConfig.Reroll.FIXED_5, 15]]:
		s = _new_state()
		s.config.reroll = mode[0]
		s.gold = 100
		for i in 3:
			s.reroll_shop()
		_check(100 - s.gold == mode[1], "새로고침 비용 방식 %s" % mode[0])
	s.level = 1
	s.experience = 0
	s.gold = 1000
	while s.buy_exp():
		pass
	_check(s.level == DataTables.shop_odds.size(), "최대 레벨")
	for odds in DataTables.shop_odds:
		_check(odds.odds.reduce(func(a: int, b: int) -> int: return a + b) == 100, "상점 확률 합")


func _test_tiles() -> void:
	var s := _new_state()
	s.tiles = {3: DataTables.tiles[TileRow.GOLD_ID], 5: DataTables.tiles[&"AMP"]}
	s.gold = 10
	for i in 3:
		_check(s.reroll_tiles(), "명당 새로고침")
		_check(s.tiles.size() == 2 and s.tiles.has(3) and s.tiles[3].is_gold(), "황금 타일은 남는다")
		_check(s.tiles.values().filter(func(t: TileRow) -> bool: return t.is_gold()).size() == 1, "새로고침으로 황금 타일이 나오지 않는다")
	_check(not s.reroll_tiles() and s.gold == 10, "명당 재배치는 무료, 전투당 3회")
	# 황금 타일 확률 실측
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	for battles: int in [5, 15]:
		var hit_runs := 0
		var total := 0
		var trials := 20000
		for i in trials:
			var roller := TileRoller.new()
			var found := 0
			for n in battles * TileRoller.TILES_PER_BATTLE:
				found += int(roller._roll_gold(rng))
			total += found
			hit_runs += int(found > 0)
		print("황금 타일 · %d전투: 한 번 이상 %.1f%%, 평균 %.2f회" % [battles, 100.0 * hit_runs / trials, float(total) / trials])


func _test_synergy_and_stats() -> void:
	var s := _new_state()
	s.tiles.clear()
	s.units = {0: UnitPiece.new(DataTables.units[&"dokkaebi"]), 14: UnitPiece.new(DataTables.units[&"dokkaebi"])}
	_check(s.get_synergy(&"WAVE_GOLD") == 0, "같은 기물은 시너지 1로 센다")
	s.units[1] = UnitPiece.new(DataTables.units[&"lantern_dokkaebi"])
	_check(s.get_synergy(&"WAVE_GOLD") == 1, "도깨비 2 시너지")
	_check(s.get_stats(0).atk == 14 and s.get_stats(14).atk == 12, "인접 버프는 옆 칸에만 (12 -> 14)")
	s.tiles = {0: DataTables.tiles[TileRow.GOLD_ID]}
	_check(s.get_stats(0).atk == 26 and s.get_stats(0).aps == 150, "황금 타일 +100%와 버프 +20%는 더한다")
	s.tiles = {6: DataTables.tiles[&"AMP"]}
	_check(s.get_stats(0).range_units == 26 and s.get_stats(14).range_units == 22, "증폭 타일은 인접 칸까지")


func _test_snapshot() -> void:
	var s := _new_state()
	s.gold = 50
	s.shop[0] = DataTables.units[&"dokkaebi"]
	s.buy(0)
	var snap := s.make_snapshot()
	var cell: int = s.units.keys()[0]
	s.sell(cell)
	s.reroll_shop()
	s.restore_snapshot(snap)
	_check(s.gold == 49 and s.units.has(cell) and s.shop[0] == null, "전투 재시작 복원")


func _test_enemy() -> void:
	var enemy := EnemyUnit.new()
	add_child(enemy)
	var changgwi := DataTables.enemies[&"changgwi"]
	enemy.setup(changgwi, 100, TrackLayout.new(), 0.0)
	_check(enemy.hp == 170 and enemy.take_damage(10, 0) == 4, "피해 = 공격력 - 방어력")
	enemy.apply_def_down(4)
	_check(enemy.take_damage(10, 0) == 8 and enemy.take_damage(10, 99) == 10, "방깎은 0 밑으로 내려가지 않는다")
	enemy.apply_cc(&"STUN", 0, 1.0)
	enemy.step(0.5, 0)
	_check(enemy.distance == 0.0, "기절")
	enemy.free()


## 공격할 수 없는 상태로 적을 계속 쌓으면 100마리에서 진다.
func _test_limit() -> void:
	var s := _new_state()
	var battle := BattleManager.new()
	battle.set_process(false)
	add_child(battle)
	battle.setup(s)
	var result := {}
	battle.finished.connect(func(won: bool) -> void: result.won = won)
	while not result.has("won") or result.won:
		if not battle.is_running:
			if result.has("won"):
				s.finish_battle()
				result.clear()
			battle.start()
		battle.step(1.0 / 30.0)
	_check(battle.enemies.size() == RunState.ENEMY_LIMIT, "100마리에서 패배 (실제 %d)" % battle.enemies.size())
	battle.clear()
	battle.free()


## smart: 새로고침·레벨업·판매·명당까지 쓰는 봇 / 아니면 상점에 보이는 대로만 사는 봇
func _autoplay(runs: int, board: RunConfig.Board, smart: bool) -> void:
	var config := RunConfig.new()
	config.board = board
	var wins := 0
	var lost_at := {}
	var peak: Array[int] = [0, 0, 0, 0, 0]
	var seconds := 0.0
	for run in runs:
		seed(run + 1)
		var s := RunState.new(config, run + 1)
		var battle := BattleManager.new()
		battle.set_process(false)
		add_child(battle)
		battle.setup(s)
		var result := {}
		battle.finished.connect(func(won: bool) -> void: result.won = won)
		while true:
			_bot_prepare(s, smart)
			battle.start()
			result.clear()
			var top := 0
			while battle.is_running:
				battle.step(1.0 / 30.0)
				seconds += 1.0 / 30.0
				top = maxi(top, battle.enemies.size())
			peak[s.battle - 1] = maxi(peak[s.battle - 1], top)
			if not result.won:
				lost_at[s.battle] = lost_at.get(s.battle, 0) + 1
				break
			if s.battle == DataTables.get_battle_count():
				wins += 1
				break
			s.finish_battle()
		battle.clear()
		battle.free()
	print("자동 플레이 · 보드 %d개 · %s: 승률 %d%%, 패배한 전투 %s, 전투별 최대 적 수 %s, 판당 교전 %d초" % [board + 1, "잘하는 봇" if smart else "대충 하는 봇", 100 * wins / runs, lost_at, peak, seconds / runs])


func _bot_prepare(s: RunState, smart: bool) -> void:
	for guard in 60:
		var bought := true
		while bought:
			bought = false
			var best := -1
			for i in s.shop.size():
				if s.can_buy(i) and (best < 0 or _want(s, s.shop[i]) > _want(s, s.shop[best])):
					best = i
			if best >= 0 and (not smart or _want(s, s.shop[best]) > 0 or s.units.size() < 8):
				bought = s.buy(best)
		if not smart:
			break
		if s.gold >= 8 and s.level < 2 + s.battle and s.buy_exp():
			continue
		if s.gold < 2 or not s.reroll_shop():
			break
	if not smart:
		return
	# 가장 센 딜러를 명당에
	for tile_cell in s.tiles:
		if s.tiles[tile_cell].id == &"GROW":
			continue
		var best_cell := -1
		for cell in s.units:
			if s.units[cell].row.role == &"DEAL" and (best_cell < 0 or s.units[cell].get_atk() * s.units[cell].row.aps > s.units[best_cell].get_atk() * s.units[best_cell].row.aps):
				best_cell = cell
		if best_cell >= 0 and not s.tiles.has(best_cell):
			s.move(best_cell, tile_cell)


func _want(s: RunState, row: UnitRow) -> int:
	var same := s.units.values().filter(func(p: UnitPiece) -> bool: return p.row == row and p.star < 3).size()
	return same * 3 + (row.grade - 1) * 2 + (1 if row.role == &"DEAL" else 0) - (3 if s.level >= 4 and row.grade == 1 and same == 0 else 0)
