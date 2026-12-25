extends Node

## 헤드리스 테스트.
##   godot --headless --path . res://Scenes/Test/run_tests.tscn                  규칙 테스트
##   godot --headless --path . res://Scenes/Test/run_tests.tscn -- 20 ACT1 tags  봇 자동 플레이 (판 수, 모드, 봇 종류는 bot.gd 참고. 뒤에 적 체력 배율과 보스 체력 배율을 붙일 수 있다)

var _failed := 0


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		for test: Callable in [_test_track, _test_tables, _test_shop, _test_merge, _test_auto_merge, _test_synergy, _test_top_tier, _test_tiles, _test_hp, _test_enemy, _test_battle, _test_skills, _test_passives, _test_events, _test_trial, _test_log]:
			test.call()
		print("규칙 테스트: %s" % ("전부 통과" if _failed == 0 else "%d개 실패" % _failed))
	else:
		var scale := float(args[3]) if args.size() > 3 else 1.0
		var boss_scale := float(args[4]) if args.size() > 4 else scale
		for battle: Dictionary in DataTables.battles.values():
			battle.hp *= scale
			battle.boss_hp *= boss_scale
		_simulate(int(args[0]), args[1], args[2])
	get_tree().quit(1 if _failed > 0 else 0)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
		printerr("실패: ", what)


func _unit(id: StringName) -> UnitRow:
	return DataTables.units[id]


## 빈 보드로 시작하는 판
func _new_state(cells: Dictionary = {}) -> RunState:
	var s := RunState.new(&"ACT1", 7)
	s.begin_prep()
	s.yang.clear()
	s.yin.clear()
	for cell: int in cells:
		s.units[cell] = UnitPiece.new(_unit(cells[cell][0]), cells[cell][1])
	s._update()
	return s


## 적 하나를 원하는 자리에 세워 둔 전투
func _new_battle(s: RunState) -> BattleManager:
	var b := BattleManager.new()
	b.setup(s)
	s.begin_battle()
	b.start()
	b._spawns.clear()
	return b


func _add_enemy(b: BattleManager, distance: float, hp: float = 1000.0, boss: bool = false) -> EnemyUnit:
	b._spawn({row = DataTables.enemies[&"fire_fox"], hp = hp, boss = boss})
	var e := b.enemies.back() as EnemyUnit
	e._lane = 0.0
	e.distance = distance
	e.step(0.0, 1.0)
	return e


func _test_track() -> void:
	_check(is_equal_approx(TrackLayout.length, 40 * 48.0), "한 바퀴 40칸")
	_check(TrackLayout.sample(0) == TrackLayout.to_point(Vector2(-1, 0)), "입구는 왼쪽 위")
	_check(TrackLayout.sample(13 * 48.0) == TrackLayout.sample(33 * 48.0), "가운데 길은 두 번 지난다")
	_check(TrackLayout.cells.size() == 30 and TrackLayout.get_grid(29) == Vector2(4, 7), "30칸 좌표")
	_check(TrackLayout.get_neighbors(6).size() == 8 and TrackLayout.get_neighbors(12).all(func(c: int) -> bool: return c < 15), "인접 칸은 판을 넘지 않는다")
	for d in range(0, 1920, 7):
		_check(TrackLayout.get_cell_at(TrackLayout.sample(d)) == -1, "길과 칸이 겹치지 않는다")


func _test_tables() -> void:
	_check(DataTables.units.size() == 21, "기물 21종")
	for id in DataTables.synergies:
		var members := DataTables.units.values().filter(func(r: UnitRow) -> bool: return r.has_tag(id))
		_check(members.size() * 3 >= DataTables.synergies[id].back().count, "%s 최고 단계를 채울 수 있다" % id)
	_check(is_equal_approx(DataTables.battles[1].hp, DataTables.config(&"SH")) and is_equal_approx(DataTables.battles[4].boss_hp, 48 * DataTables.config(&"SH")), "적 체력은 기준 체력의 배수")
	for o in DataTables.shop_odds:
		_check(o.odds[0] + o.odds[1] + o.odds[2] + o.odds[3] == 100, "등장 확률의 합 100")
	for row: UnitRow in DataTables.units.values():
		_check(ResourceLoader.exists("res://Resources/VFX/PixelFX/%s.png" % row.fx), "%s 이펙트" % row.name)


func _test_shop() -> void:
	var s := RunState.new(&"ACT1", 3)
	s.begin_prep()
	_check(s.coins == 8 and s.hp == 100, "시작 엽전 2 + 지급 6")
	s.shop[0] = _unit(&"jangseung")
	_check(s.buy(0) and s.coins == 7 and s.units.size() == 1 and not s.can_buy(0), "구매")
	_check(s.reroll_shop() and s.coins == 6, "새로고침 1엽전")
	_check(s.buy_exp() and s.level == 2 and s.coins == 2 and s.experience == 0, "레벨업")
	s.sell(s.units.keys()[0])
	_check(s.coins == 3, "1성 판매는 가격 그대로")
	_check(UnitPiece.new(_unit(&"baekho"), 2).get_sell_price() == 9 and UnitPiece.new(_unit(&"baekho"), 3).get_sell_price() == 18, "2성·3성 판매 가격")
	# 가득 찬 보드에서는 같은 1성 위에 겹쳐서만 산다
	var full := {}
	for i in 30:
		full[i] = [&"hwarang", 3]
	full[4] = [&"jangseung", 1]
	s = _new_state(full)
	s.coins = 50
	s.shop[0] = _unit(&"jangseung")
	s.shop[1] = _unit(&"bulgae")
	_check(not s.can_buy(0) and s.can_buy(0, 4) and not s.can_buy(1, 4) and not s.can_buy(0, 5), "가득 찬 보드의 구매 조건")
	_check(s.buy(0, 4) and s.units.size() == 30 and s.units[4].star == 2, "1성 위에 놓아 사면서 합성")
	# 칸을 정해 사기, 무작위로 사기
	s = _new_state({3: [&"jangseung", 1]})
	s.coins = 50
	s.shop[0] = _unit(&"jangseung")
	_check(s.buy(0, 17) and s.units[17].star == 1 and s.units[3].star == 1, "고른 칸에 놓고, 저절로 합성되지 않는다")
	var spots := {}
	for i in 40:
		spots[s.find_free_cell(_unit(&"jangseung"))] = true
	_check(spots.size() > 10 and not spots.has(3) and not spots.has(7), "짧게 누르면 무작위 빈칸 (길이 닿는 칸)")


func _test_merge() -> void:
	var s := _new_state({20: [&"jangseung", 1], 3: [&"jangseung", 1], 4: [&"jangseung", 2], 5: [&"jangseung", 3], 6: [&"jangseung", 3]})
	s.units[20].energy = 30.0
	s.move(20, 3)
	_check(s.units.size() == 4 and s.units[3].star == 2 and s.units[3].energy == 30.0, "겹치면 놓은 칸에서 합성, 먼저 놓인 쪽의 기운을 잇는다")
	s.move(3, 4)
	_check(s.units.size() == 3 and s.units[4].star == 3, "2성 2개 = 3성")
	s.move(5, 6)
	_check(s.units.size() == 3 and s.units[5].star == 3, "3성끼리는 자리만 바꾼다")
	s = _new_state({0: [&"jangseung", 1], 1: [&"jangseung", 2]})
	s.move(0, 1)
	_check(s.units[0].star == 2 and s.units[1].star == 1, "별이 다르면 자리 교환")
	s = _new_state({0: [&"dokkaebibul", 1]})
	var coins := s.coins
	s.receive(_unit(&"dokkaebibul"), 1, 0)
	_check(s.coins == coins + 1, "도깨비불 환급 1")
	s.receive(_unit(&"dokkaebibul"), 2, 0)
	_check(s.coins == coins + 6, "도깨비불 3성 5엽전, 환급은 전투마다 1번")


func _test_auto_merge() -> void:
	var s := _new_state({20: [&"jangseung", 1], 3: [&"jangseung", 1], 4: [&"jangseung", 2], 9: [&"bulgae", 1]})
	s.set_auto_merge(true)
	_check(s.units.size() == 2 and s.units[20].star == 3, "자동으로 바꾸면 남은 짝이 이어서 합쳐진다")
	s.receive(_unit(&"bulgae"), 1)
	_check(s.units.size() == 2 and s.units[9].star == 2, "자동 합성은 먼저 놓인 자리")
	s.receive(_unit(&"bulgae"), 1, 15)
	_check(s.units.size() == 3 and s.units[15].star == 1, "별이 다르면 고른 칸에 놓인다")
	s.receive(_unit(&"bulgae"), 1, 16)
	_check(s.units.size() == 2 and s.units[9].star == 3, "연달아 합성")
	_check(s.log.to_text().contains("합성 직접 → 자동(구간 1부터)"), "기록에 합성 방식")
	var full := {}
	for i in 30:
		full[i] = [&"hwarang", 3]
	full[4] = [&"jangseung", 1]
	s = _new_state(full)
	s.coins = 9
	s.shop[0] = _unit(&"jangseung")
	_check(s.buy(0) and s.units[4].star == 2 and s.units.size() == 30, "가득 차도 짝이 있으면 산다")
	RunState.auto_merge = false


func _test_synergy() -> void:
	var s := _new_state({0: [&"bulgae", 3], 1: [&"bulgae", 2], 2: [&"samjogo", 2]})
	_check(s.counts[&"화"] == 5 and s.counts[&"저승"] == 3 and s.counts[&"무당"] == 2, "별만큼 세고 같은 기물은 3까지")
	_check(s.tiers[&"화"] == 1 and s.get_stats(0).effects.has(&"화") and s.get_stats(0).effects.has(&"저승"), "3단계")
	s = _new_state({0: [&"mulgwisin", 3], 14: [&"gumiho", 3], 5: [&"jangseung", 1]})
	_check(is_equal_approx(s.get_stats(0).atk_pct, 120.0) and s.get_stats(5).atk_pct == 0.0, "도사 6은 도사만")
	s = _new_state({0: [&"pungmul", 3], 1: [&"jangseung", 1], 14: [&"hwarang", 1]})
	_check(s.get_stats(1).atk_pct == 5.0 and s.get_stats(14).atk_pct == 0.0 and s.get_stats(0).aps_pct == 0.0, "무당 3은 인접 8칸")
	s.past_battles = 4
	_check(s.get_stats(0).atk_pct == 8.0, "목 3: 지난 전투마다 +2%")


func _test_top_tier() -> void:
	var s := _new_state({0: [&"bulgae", 3], 1: [&"samjogo", 3], 2: [&"dokkaebibul", 2], 14: [&"jangseung", 1]})
	_check(s.tiers[&"화"] == 2 and s.chosen.is_empty(), "화 8은 6단계")
	var raised: Array = []
	s.tier_raised.connect(func(tag: StringName, tier: int) -> void: raised.append([tag, tier]))
	s.receive(_unit(&"dokkaebibul"), 1)
	_check(s.tiers[&"화"] == 3 and s.chosen == [&"화"] and raised.has([&"화", 3]), "화 9는 빈자리가 있으면 바로 켜진다")
	_check(s.get_stats(14).effects.has(&"화"), "9단계는 아군 전체")
	_check(s.toggle_top(&"화") and s.tiers[&"화"] == 2, "끄면 한 단계 아래")
	s.toggle_top(&"화")
	s.in_battle = true
	_check(not s.toggle_top(&"화"), "전투 중에는 못 바꾼다")
	s = _new_state({0: [&"bulgae", 3], 1: [&"samjogo", 3], 2: [&"jujak", 3], 3: [&"mulgwisin", 3], 4: [&"gumiho", 3], 5: [&"hwarang", 3], 6: [&"jumong", 3]})
	_check(s.chosen.size() == 2, "최고 단계는 2개까지")
	var left := [&"화", &"도사", &"신궁"].filter(func(t: StringName) -> bool: return not s.chosen.has(t))
	_check(left.size() == 1 and s.tiers[left[0]] == DataTables.get_top_tier(left[0]) - 1 and not s.toggle_top(left[0]), "세 번째는 못 켠다")


func _test_tiles() -> void:
	var s := RunState.new(&"ACT1", 11)
	s.begin_prep()
	_check(s.yang.size() == 2 and s.yin.size() == 2 and not s.yang.any(func(c: int) -> bool: return s.yin.has(c)), "양 2 음 2")
	s.treasures.append(&"brush")
	s.begin_prep()
	_check(s.yang.size() == 3, "묵은 붓")
	s = _new_state({6: [&"hwarang", 1], 7: [&"bari", 1], 20: [&"hyeonmu", 1], 1: [&"jujak", 1]})
	s.yang.assign([6])
	_check(s.get_stats(6).atk_pct == 30.0 and s.get_stats(6).aps_pct == 30.0, "양 칸과 화랑")
	s.yang.assign([1])
	_check(s.get_stats(1).targets == 3, "주작은 양 칸에서 3갈래")
	s.yang.clear()
	s.yin.assign([6, 20])
	_check(s.get_stats(6).atk_pct == -7.5 and s.get_stats(6).energy_mult == 1.5, "음 칸과 바리공주")
	_check(s.get_stats(20).atk_pct == 0.0 and s.get_stats(20).energy_mult == 2.0, "현무는 음 칸 감소 없음")
	s.units[7] = UnitPiece.new(_unit(&"hwangryong"))
	_check(s.get_stats(6).atk_pct == 30.0 and s.get_stats(6).is_yang, "황룡 옆 음 칸은 양 효과도")
	s.yang.assign([6])
	s.yin.clear()
	s.units.erase(7)
	s.gaze.assign([6])
	_check(s.get_stats(6).atk_pct == -15.0, "눈빛은 양 칸도 음으로 바꾼다")


func _test_hp() -> void:
	var s := _new_state()
	var base := {won = false, overrun = false, left = 7, total = 20, boss_alive = false, time = 120.0, peak = 7}
	_check(s.end_battle(base) == 6 and s.hp == 94, "비율 피해는 올림 (7/20 x 15 = 5.25)")
	_check(s.experience == 2, "전투 경험치 +2")
	_check(s.end_battle(base.merged({boss_alive = true}, true)) == 20, "보스 생존 20")
	_check(s.end_battle(base.merged({overrun = true}, true)) == 15, "100마리 최대 피해")
	_check(s.end_battle(base.merged({won = true}, true)) == 0, "승리는 피해 없음")


func _test_enemy() -> void:
	var b := _new_battle(_new_state({0: [&"jangseung", 1]}))
	var e := _add_enemy(b, 100.0)
	e.step(1.0, 1.0)
	_check(is_equal_approx(e.distance, 148.0), "초당 1칸")
	e.apply_slow(20.0, 3.0)
	e.apply_slow(10.0, 9.0)
	e.step(1.0, 1.0)
	_check(is_equal_approx(e.distance, 148.0 + 48.0 * 0.8), "가장 큰 느려짐 하나만")
	_check(e.apply_hold(&"STUN", 1.0) and not e.apply_hold(&"ROOT", 1.0), "5초 동안 다시 안 걸린다")
	var at := e.distance
	e.step(0.5, 1.0)
	_check(e.distance == at, "기절하면 멈춘다")
	e.apply_burn(10.0, 3.0)
	var burned := 0.0
	for i in 200:
		burned += e.step(1.0 / 30.0, 1.0)
	_check(absf(burned - 100.0) < 0.1, "화상은 3초에 걸쳐 최대 체력의 10%% (%.1f)" % burned)
	var boss := _add_enemy(b, 100.0, 1000.0, true)
	_check(not boss.apply_hold(&"STUN", 1.0), "보스는 멈추지 않는다")
	boss.knock_back(1.0)
	_check(boss.distance == 100.0, "보스는 밀리지 않는다")
	boss.apply_burn(10.0, 3.0)
	burned = 0.0
	for i in 200:
		burned += boss.step(1.0 / 30.0, 1.0)
	_check(absf(burned - 12.5) < 0.1, "보스 화상은 8분의 1")
	b.free()


func _test_battle() -> void:
	# 아무도 못 때리면 2분 뒤 패배
	var s := _new_state({7: [&"jangseung", 1]})  # 한가운데 칸: 사거리 1로는 길에 닿지 않는다
	var b := BattleManager.new()
	b.setup(s)
	var box: Array[Dictionary] = []
	b.finished.connect(func(r: Dictionary) -> void: box.append(r))
	s.begin_battle()
	b.start()
	for i in 4000:
		if box.is_empty():
			b.step(1.0 / 30.0)
	_check(box.size() == 1 and not box[0].won and absf(box[0].time - 120.0) < 0.1 and box[0].left == 20 and box[0].peak == 20, "2분 제한과 남은 적")
	# 센 기물이면 다 잡는 순간 끝나고, 처치 보상 2엽전
	s = _new_state({0: [&"cheongryong", 3], 2: [&"jujak", 3], 10: [&"baekho", 3]})
	b.setup(s)
	box.clear()
	s.begin_battle()
	b.start()
	var coins := s.coins
	for i in 4000:
		if box.is_empty():
			b.step(1.0 / 30.0)
	_check(box[0].won and box[0].time < 75.0 and s.coins == coins + 2, "전멸 승리와 처치 보상 (%.0f초, +%d)" % [box[0].time, s.coins - coins])
	# 100마리
	b.setup(s)
	b.start()
	for i in 100:
		_add_enemy(b, 700.0 + i, 1e9)
	box.clear()
	b.step(0.03)
	_check(box.size() == 1 and box[0].overrun, "100마리 즉시 패배")
	b.free()


## 기물 하나로 스킬을 한 번 쓰고 전투를 돌려준다.
func _cast(id: StringName, star: int, distances: Array, boss: bool = false) -> BattleManager:
	var b := _new_battle(_new_state({0: [id, star]}))
	for d: float in distances:
		_add_enemy(b, d, 10000.0, boss)
	_check(SkillCaster.cast(b, 0, b.state.units[0]), "%s 스킬 사용" % id)
	return b


func _lost(b: BattleManager) -> Array:
	return b.enemies.map(func(e: EnemyUnit) -> float: return snappedf(e.max_hp - e.hp, 0.1))


func _test_skills() -> void:
	var near := [40.0, 50.0, 60.0, 70.0]  # 0번 칸 바로 위의 길
	var b := _cast(&"jangseung", 1, near)
	_check(_lost(b) == [0.0, 19.5, 19.5, 19.5] and b.enemies[3].distance == 46.0 and b.enemies[3].is_weakened(), "장승: 앞선 3명, 밀침, 약화 %s" % [_lost(b)])
	b.free()
	b = _cast(&"hwarang", 1, near)
	_check(_lost(b) == [0.0, 0.0, 0.0, 27.0], "화랑 3발")
	b.free()
	b = _cast(&"mulgwisin", 1, near)
	b._step_zones(0.03)
	_check(_lost(b).filter(func(v: float) -> bool: return v == 16.5).size() == 3, "물귀신 웅덩이는 3명까지")
	b.free()
	b = _cast(&"bulgae", 1, [50.0])
	b.enemies[0].hp = 5000.0
	SkillCaster.cast(b, 0, b.state.units[0])
	_check(is_equal_approx(b.enemies[0].hp, 5000.0 - 12 * 3.5 * 1.5), "불개: 체력 절반 이하에 1.5배")
	b.free()
	b = _cast(&"cheongryong", 1, near + [80.0])
	_check(_lost(b).filter(func(v: float) -> bool: return v == 175.0).size() == 4, "청룡: 여의주 1 + 3명")
	b.free()
	b = _cast(&"hyeonmu", 3, near)
	_check(_lost(b).max() == 70 * 5 * 8.0 and _lost(b).count(70 * 5 * 4.0) == 3, "현무 3성: 주변 3명 절반")
	b.free()
	b = _cast(&"jujak", 1, near)
	b._step_zones(0.03)
	_check(is_equal_approx(_lost(b).max(), 42 * (2.5 + 0.25)), "주작: 불화살과 불장판")
	b.free()
	b = _cast(&"hwangryong", 3, [1900.0, 40.0, 336.0])
	_check(_lost(b)[2] > 0.0, "황룡 3성: 십자 방향 끝까지")
	b.free()
	b = _cast(&"gumiho", 3, near)
	_check(_lost(b).filter(func(v: float) -> bool: return v > 0.0).size() == 3 and is_equal_approx(_lost(b).max(), 34 * 5 * 1.2 * 2.2 * 2), "구미호 3성: 구슬 2개")
	b.free()
	# 21종 모두 1성·3성으로 오류 없이 도는지
	for row: UnitRow in DataTables.units.values():
		for star in [1, 3]:
			b = _cast(row.id, star, near, true)
			for i in 200:
				if b.is_running:
					b.step(1.0 / 30.0)
			b.free()


func _test_passives() -> void:
	var s := _new_state({0: [&"gamtu", 1], 1: [&"dokkaebiwang", 1], 14: [&"jangseung", 1], 2: [&"baekho", 1]})
	var b := _new_battle(s)
	var coins := s.coins
	s.move(0, 5)
	_check(s.coins == coins + 1 and s.units[5].energy == 40.0, "감투 도깨비 첫 이동 1엽전, 기운 +40")
	s.move(5, 0)
	_check(s.coins == coins + 1 and s.units[0].energy == 40.0, "두 번째 이동은 엽전도 기운도 없다")
	s.move(14, 2)
	_check(s.units[14].row.id == &"baekho" and s.units[14].energy == 40.0, "자리를 바꾼 백호도 옮긴 것으로 친다")
	s.receive(_unit(&"jangseung"), 1, s.units.keys().filter(func(c: int) -> bool: return s.units[c].row.id == &"jangseung")[0])
	_check(s.units[1].energy == 80.0 and s.coins == coins + 2, "도깨비왕: 전투 중 합성")
	b.free()
	s = _new_state({0: [&"gangrim", 3], 5: [&"bulgae", 3]})
	b = _new_battle(s)
	var e := _add_enemy(b, 50.0, 1000.0)
	e.hp = 200.0 + 22 * 5
	b.hit(0, s.units[0], e, 1.0, false)
	_check(e.is_dead and s.units[0].exec_count == 1 and s.units[0].atk_bonus == 2.0, "강림도령 3성 처형 20% (15 + 5)")
	b.free()
	s = _new_state({0: [&"pungmul", 3], 1: [&"jangseung", 1]})
	b = _new_battle(s)
	_add_enemy(b, 900.0, 1e9)
	SkillCaster.cast(b, 0, s.units[0])
	_check(s.units[1].get_haste() == 20.0 and s.units[0].get_haste() == 0.0, "풍물패는 인접 아군만")
	for i in 100:
		b._step_timers(0, s.units[0], 1.0 / 30.0)
		b._step_timers(1, s.units[1], 1.0 / 30.0)
	_check(s.units[1].energy == 20.0 and s.units[1].get_haste() == 0.0, "꽹과리가 끝나면 기운 +20")
	b.free()


func _test_events() -> void:
	var s := _new_state()
	s.coins = 2
	_check(not s.can_choose(&"bet", 0), "내기는 3엽전부터")
	s.choose_event(&"shaman", 0)
	var piece: UnitPiece = s.units.values()[0]
	_check(s.hp == 90 and piece.star == 2 and piece.row.grade == 2, "떠돌이 무당")
	s.choose_event(&"shrine", 0)
	_check(s.coins == 6, "무너진 사당 4엽전")
	s.roll_treasures()
	_check(s.treasure_offers.size() == 3, "보물 3개")
	s.treasure_offers.append(&"ribbon")
	_check(s.buy_treasure(&"ribbon", &"금") and s.counts[&"금"] >= 1 and s.coins == 2 and s.treasure_offers.is_empty(), "오방색 띠는 1개까지")


func _test_trial() -> void:
	var s := RunState.new(&"TRIAL", 5)
	s.begin_prep()
	_check(s.counts[&"화"] == 8 and s.counts[&"저승"] == 7 and s.coins == 40 and s.level == 6, "후반 체험 시작 상태")
	s.receive(_unit(&"dokkaebibul"), 1)
	_check(s.tiers[&"화"] == 3, "도깨비불 하나로 화 9")
	s.receive(_unit(&"amhaeng"), 1)
	s.receive(_unit(&"gangrim"), 1)
	_check(s.tiers[&"저승"] == 3, "저승 9")


func _test_log() -> void:
	var bot := Bot.new(&"ACT1", &"tags", 3)
	bot.play()
	bot.state.log.ending = "시험"
	var text := bot.state.log.to_text()
	_check(text.contains("전투 1") and text.contains("1막 보스") and text.contains("산 기물"), "기록 내용")
	if OS.has_environment("SHOW_LOG"):
		print(text)


func _simulate(runs: int, mode: StringName, plan: StringName) -> void:
	var by_battle: Dictionary = {}
	var hp := 0.0
	var tops := 0
	for i in runs:
		var r := Bot.new(mode, plan, i + 1).play()
		hp += r.hp
		for tag: StringName in r.tiers:
			tops += int(r.tiers[tag] == DataTables.get_top_tier(tag))
		for x: Dictionary in r.results:
			var row: Dictionary = by_battle.get_or_add(x.number, {n = 0, won = 0, time = 0.0, peak = 0, left = 0.0})
			row.n += 1
			row.won += int(x.won)
			row.time += x.time
			row.left += x.left
			row.peak = maxi(row.peak, x.peak)
	print("[%s %s] %d판 · 남은 생명력 평균 %.0f · 켜진 최고 단계 평균 %.1f" % [mode, plan, runs, hp / runs, float(tops) / runs])
	for number: int in by_battle:
		var row: Dictionary = by_battle[number]
		print("  %s: 승률 %d%% · 평균 %.0f초 · 남은 적 평균 %.1f · 최대로 쌓인 적 %d" % [DataTables.battles[number].name, row.won * 100 / row.n, row.time / row.n, row.left / row.n, row.peak])
