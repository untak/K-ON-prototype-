extends Node

## 헤드리스 테스트.
##   godot --headless --path . res://Scenes/Test/run_tests.tscn                  규칙 테스트
##   godot --headless --path . res://Scenes/Test/run_tests.tscn -- 20 RUN tags  봇 자동 플레이 (판 수, 모드, 봇 종류는 bot.gd 참고. 뒤에 적 체력 배율과 보스 체력 배율을 붙일 수 있다)

var _failed := 0


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	for pair in OS.get_environment("CFG").split(",", false):  # 예: CFG=HarmonyAtk:8,YinCount:2
		DataTables._config[StringName(pair.get_slice(":", 0))] = float(pair.get_slice(":", 1))
	for pair in OS.get_environment("HP").split(",", false):  # 예: HP=2:2.0,4b:24 (전투 번호와 SH의 배수, b는 보스)
		var part := pair.split(":")
		DataTables.battles[int(part[0])][&"boss_hp" if part[0].ends_with("b") else &"hp"] = float(part[1]) * DataTables.config(&"SH")
	if args.is_empty():
		_check(RunState.auto_merge, "기본은 자동 합성")
		RunState.auto_merge = false  # 아래 규칙 테스트는 직접 합성을 기준으로 쓴다
	RunState.limit_field = not OS.has_environment("NOLIMIT")
	if args.is_empty():
		for test: Callable in [_test_track, _test_tables, _test_shop, _test_merge, _test_auto_merge, _test_synergy, _test_main_tags, _test_tiles, _test_enemy, _test_waves, _test_leak, _test_skills, _test_passives, _test_treasures, _test_events, _test_trial, _test_log, _test_field_limit, _test_damage_meter, _test_myth_level, _test_rain, _test_yin_near, _test_wave_shop, _test_stories, _test_harmony, _test_interest, _test_setback, _test_acts, _test_new_treasures, _test_roster_treasures, _test_move_treasures, _test_move_cast, _test_harmony_treasures, _test_wood_and_metal, _test_legends]:
			test.call()
		print("규칙 테스트: %s" % ("전부 통과" if _failed == 0 else "%d개 실패" % _failed))
	else:
		var scale := float(args[3]) if args.size() > 3 else 1.0
		var boss_scale := float(args[4]) if args.size() > 4 else scale
		for battle: Dictionary in DataTables.battles.values():
			battle.hp *= scale
			battle.boss_hp *= boss_scale
			battle.hp_free *= scale
			battle.boss_hp_free *= boss_scale
		if args[1] == "EVAL":  # 보물 평가: -- 판수 EVAL 보물,보물,... 체력배수. atk20은 '아군 전체 공격력 +20%'로, 점수의 자가 된다
			_evaluate(int(args[0]), args[2])
		else:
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
	var s := RunState.new(&"RUN", 7)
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
	b.wave = BattleManager.WAVES  # 다음 웨이브가 끼어들지 않게
	return b


func _add_enemy(b: BattleManager, distance: float, hp: float = 1000.0, boss: bool = false) -> EnemyUnit:
	b._spawn({row = DataTables.enemies[&"fire_fox"], hp = hp, boss = boss})
	var e := b.enemies.back() as EnemyUnit
	e._lane = 0.0
	e.distance = distance
	e.step(0.0, 1.0)
	return e


func _test_track() -> void:
	_check(is_equal_approx(TrackLayout.length, 16 * TrackLayout.CELL), "길이 16칸")
	_check(TrackLayout.sample(0) == TrackLayout.to_point(Vector2(-1, 6)) and TrackLayout.sample(TrackLayout.length) == TrackLayout.to_point(Vector2(3, 6)), "입구와 출구")
	_check(TrackLayout.get_direction(0) == Vector2.UP and TrackLayout.get_direction(400) == Vector2.RIGHT and TrackLayout.get_direction(TrackLayout.length) == Vector2.DOWN, "위 -> 오른쪽 -> 아래")
	var expected := [7, 9, 7, 7, 9, 7, 5, 6, 5, 4, 6, 4, 3, 5, 3]
	for i in 15:
		_check(TrackLayout.get_coverage(i, 2) == expected[i], "사거리 2칸이 닿는 길: %d번 칸 %d (기획 %d)" % [i, TrackLayout.get_coverage(i, 2), expected[i]])
		_check(TrackLayout.can_reach_track(i, 1) == (i % 3 != 1 or i == 1), "사거리 1칸은 가운데 줄 y 2~5에서 닿지 않는다")
	_check(TrackLayout.get_neighbors(4).size() == 8 and TrackLayout.get_neighbors(0).size() == 3 and TrackLayout.get_neighbors(16).is_empty(), "인접 8칸")
	for d in range(0, int(TrackLayout.length), 7):
		_check(TrackLayout.get_cell_at(TrackLayout.sample(d)) == -1, "길과 칸이 겹치지 않는다")
	for i in 18:
		_check(TrackLayout.get_cell_at(TrackLayout.cells[i]) == i, "칸 찾기")


func _test_tables() -> void:
	_check(DataTables.units.size() == 37, "기물 37종")
	_check(DataTables.units_by_grade.map(func(l: Array) -> int: return l.size()) == [0, 10, 9, 8, 7, 3], "등급 10 / 9 / 8 / 7 / 3")
	_check(DataTables.units_by_grade[5].map(func(r: UnitRow) -> StringName: return r.unique).all(func(u: StringName) -> bool: return u != &""), "신화는 고유 태그를 가진다")
	for tag in DataTables.synergies:
		_check(DataTables.synergies[tag].map(func(t: Dictionary) -> int: return t.count) == [1, 3, 5], "1 / 3 / 5 단계")
	_check(is_equal_approx(DataTables.battles[1].hp, DataTables.config(&"SH")) and is_equal_approx(DataTables.battles[4].boss_hp, 20 * DataTables.config(&"SH")), "적 체력은 기준 체력의 배수")
	for o in DataTables.shop_odds:
		_check(o.odds[0] + o.odds[1] + o.odds[2] + o.odds[3] + o.odds[4] == 100, "등장 확률의 합 100")
	for odds: Array in DataTables.treasure_odds.values():
		_check(odds[0] + odds[1] + odds[2] == 100, "보물 확률의 합 100")
	for row: UnitRow in DataTables.units.values():
		_check(ResourceLoader.exists("res://Resources/VFX/PixelFX/%s.png" % row.fx), "%s 이펙트" % row.name)


func _test_shop() -> void:
	var s := RunState.new(&"RUN", 3)
	s.begin_prep()
	_check(s.coins == 10 and s.hp == 100, "시작 엽전 2 + 지급 8")
	s.shop[0] = _unit(&"pojol")
	var best := s.get_best_cell(_unit(&"pojol"))
	_check(s.buy(0) and s.coins == 9 and s.units.keys() == [best] and not s.can_buy(0), "산 기물은 길이 가장 많이 닿는 칸에")
	_check(s.reroll_shop() and s.coins == 7, "새로고침 2엽전")
	_check(s.buy_exp() and s.level == 2 and s.coins == 3 and s.experience == 0, "레벨업")
	s.sell(best)
	_check(s.coins == 4, "1성 판매는 가격 그대로")
	_check(UnitPiece.new(_unit(&"hwangryong"), 2).get_sell_price() == 9 and UnitPiece.new(_unit(&"hwangryong"), 3).get_sell_price() == 18, "2성·3성 판매 가격")
	for i in 3:
		s.receive(_unit(&"hwarang"), 3)
	var spots := {}
	for i in 60:
		spots[s.find_room(_unit(&"pojol"))] = true
	_check(spots.size() == 11 and spots.keys().all(func(c: int) -> bool: return TrackLayout.can_reach_track(c, 1)), "대기석이 차면 길이 닿는 빈 배치 칸")
	# 가득 차면 같은 1성 위에 겹쳐서만 산다
	var full := {}
	for i in 18:
		full[i] = [&"hwarang", 3]
	full[4] = [&"pojol", 1]
	s = _new_state(full)
	s.coins = 50
	s.shop[0] = _unit(&"pojol")
	s.shop[1] = _unit(&"yeomra")
	_check(not s.can_buy(0) and s.can_buy(0, 4) and not s.can_buy(1, 4) and not s.can_buy(0, 5), "가득 찬 보드의 구매 조건")
	_check(s.buy(0, 4) and s.units.size() == 18 and s.units[4].star == 2, "1성 위에 놓아 사면서 합성")
	s = _new_state({3: [&"pojol", 1]})
	s.coins = 50
	s.shop[0] = _unit(&"pojol")
	_check(s.buy(0, 12) and s.units[12].star == 1 and s.units[3].star == 1, "고른 칸에 놓고, 저절로 합성되지 않는다")

	s = _new_state({})
	s.coins = 50
	while not s.is_field_full():
		s.receive(_unit(&"hwarang"), 3, s.get_best_cell(_unit(&"hwarang")))
	s.shop[0] = _unit(&"pojol")
	_check(s.buy(0) and TrackLayout.is_bench(s.units.find_key(s.units.values().back())), "출전 자리가 차면 대기석에")
	_check(s.get_merge_star(_unit(&"pojol")) == 2 and s.get_merge_star(_unit(&"yeomra")) == 0, "합성 뒤의 별 2")
	s = _new_state({0: [&"pojol", 1], 1: [&"pojol", 2]})
	_check(s.get_merge_star(_unit(&"pojol")) == (3 if RunState.auto_merge else 2), "이어서 합성되면 별 3")


func _test_merge() -> void:
	var s := _new_state({10: [&"pojol", 1], 3: [&"pojol", 1], 4: [&"pojol", 2], 5: [&"pojol", 3], 6: [&"pojol", 3]})
	s.units[10].energy = 30.0
	s.move(10, 3)
	_check(s.units.size() == 4 and s.units[3].star == 2 and s.units[3].energy == 30.0, "겹치면 놓은 칸에서 합성, 먼저 놓인 쪽의 기운을 잇는다")
	s.move(3, 4)
	_check(s.units.size() == 3 and s.units[4].star == 3, "2성 2개 = 3성")
	s.move(5, 6)
	_check(s.units.size() == 3 and s.units[5].star == 3, "3성끼리는 자리만 바꾼다")
	s = _new_state({15: [&"yeomra", 1], 16: [&"yeomra", 1], 0: [&"pojol", 1]})
	s.move(15, 16)
	_check(s.units[16].star == 2 and s.units.size() == 2, "대기석끼리 합성")
	s.move(16, 0)
	_check(s.units[0].row.id == &"yeomra" and s.units[16].row.id == &"pojol", "대기석과 자리 교환")
	s = _new_state({0: [&"dokkaebibul", 1]})
	var coins := s.coins
	s.receive(_unit(&"dokkaebibul"), 1, 0)
	_check(s.coins == coins + 1, "도깨비불 환급 1")
	s.receive(_unit(&"dokkaebibul"), 2, 0)
	_check(s.coins == coins + 6, "도깨비불 3성 5엽전, 환급은 전투마다 1번")


func _test_auto_merge() -> void:
	var s := _new_state({15: [&"pojol", 1], 3: [&"pojol", 1], 4: [&"pojol", 2], 9: [&"yeomra", 1]})
	s.set_auto_merge(true)
	_check(s.units.size() == 2 and s.units.values().any(func(p: UnitPiece) -> bool: return p.star == 3) and not s.units.has(15), "자동으로 바꾸면 이어서 합쳐지고 배치 칸에 남는다")
	s.receive(_unit(&"yeomra"), 1)
	_check(s.units.size() == 2 and s.units[9].star == 2, "자동 합성")
	_check(s.log.to_text().contains("합성 직접 → 자동(구간 1부터)"), "기록에 합성 방식")
	RunState.auto_merge = false


func _test_synergy() -> void:
	var s := _new_state({0: [&"yeomra", 3], 1: [&"yeomra", 2], 2: [&"jujak", 2], 15: [&"gakseori", 3]})
	_check(s.counts[&"화"] == 2 and s.counts[&"저승"] == 1 and s.counts[&"도사"] == 0, "서로 다른 기물만 세고 대기석은 빼고 별은 상관없다")
	_check(s.tiers[&"화"] == 1 and s.get_stats(0).effects.has(&"화") and s.get_stats(15).effects.is_empty(), "1단계")
	s.move(15, 14)
	_check(s.counts[&"화"] == 3 and s.tiers[&"화"] == 2, "배치하면 3단계")
	s = _new_state({0: [&"pungmul", 3], 1: [&"pojol", 1], 14: [&"hwarang", 1]})
	_check(s.get_stats(1).skill_pct == 5.0 and s.get_stats(14).skill_pct == 0.0 and s.get_stats(1).atk_pct == 0.0, "무당 1단계는 인접 8칸의 스킬 위력")
	s = _new_state({0: [&"baekjeong", 1], 1: [&"hwarang", 1], 14: [&"geotaji", 1]})
	s.yang.clear()
	s.yin.clear()
	_check(s.get_stats(1).aps_pct == 8.0 and s.get_stats(14).aps_pct == 0.0 and s.get_stats(0).aps_pct == 0.0, "토 1단계: 보통 칸이면 인접 아군 공속")
	s.yang.append(0)
	_check(s.get_stats(1).earth_atk == 8.0 and s.get_stats(1).earth_aps == 0.0, "토: 양의 자리면 공격력")
	s.earth_echoes.append({cell = 0, kinds = [&"평"] as Array[StringName], piece = s.units[0], left = 1.0})
	_check(s.get_stats(1).earth_atk == 8.0 and s.get_stats(1).earth_aps == 8.0, "토: 떠난 자리의 버프가 겹친다")
	s = _new_state({0: [&"honggildong", 1], 1: [&"temp2", 1], 2: [&"gakseori", 1], 3: [&"jeonwoochi", 1], 14: [&"pojol", 1], 4: [&"cheongryong", 1]})
	_check(s.tiers[&"도사"] == 3 and s.get_stats(0).atk_pct == 140.0 and s.get_stats(14).atk_pct == 25.0, "도사 5단계: 도사 +140%%, 다른 아군 +25%% (%s)" % s.get_stats(14).atk_pct)
	s = _new_state({0: [&"hwarang", 1], 1: [&"jumong", 1], 2: [&"geotaji", 1], 3: [&"pojol", 1]})
	_check(s.get_stats(0).range_cells == 4 and s.get_stats(3).range_cells == 1, "신궁 3단계: 사거리 +1칸")


func _test_main_tags() -> void:
	# 화 5, 저승 3, 도사 3, 수 3 -> 주력은 셋뿐
	var s := _new_state({0: [&"yeomra", 1], 1: [&"jujak", 1], 2: [&"dokkaebibul", 1], 3: [&"gakseori", 1], 14: [&"pojol", 1]})
	_check(s.tiers[&"화"] == 2 and s.chosen.size() == 3 and s.chosen.has(&"화"), "많은 태그부터 주력")
	var raised: Array = []
	s.tier_raised.connect(func(tag: StringName, tier: int) -> void: raised.append([tag, tier]))
	s.in_battle = true
	s.receive(_unit(&"cheok"), 1, 5)
	_check(s.tiers[&"화"] == 3 and raised.has([&"화", 3]), "주력의 단계는 전투 중에도 오른다")
	_check(s.get_stats(14).effects.has(&"화"), "5단계는 아군 전체")
	_check(not s.toggle_main(&"화"), "전투 중에는 못 바꾼다")
	s.in_battle = false
	_check(s.toggle_main(&"화") and s.tiers[&"화"] == 1 and not s.is_auto_main, "주력에서 빼면 1단계만")
	_check(s.toggle_main(&"저승") != s.chosen.is_empty() and s.chosen.size() <= 3, "직접 고르기")
	s.set_auto_main()
	_check(s.tiers[&"화"] == 3, "자동으로 되돌리기")
	_test_main_swap()
	for i in 4:
		s.toggle_main(DataTables.get_all_tags()[i])
	_check(s.chosen.size() <= 3 and s.tiers.values().filter(func(t: int) -> bool: return t >= 2).size() <= 3, "3단계 이상은 셋까지")


func _test_main_swap() -> void:
	# 전투 중에 셋이 된 태그가 주력이 아니어도, 자동이면 낮은 주력과 바뀐다
	var s := _new_state({0: [&"pojol", 1], 1: [&"pungmul", 1], 2: [&"yeomra", 1], 3: [&"samjogo", 1]})
	s.chosen.assign([&"화", &"신궁", &"도깨비"])
	s.begin_battle()
	s._update()
	_check(not s.chosen.has(&"목"), "전투 중 수가 같으면 그대로")
	s.receive(_unit(&"jumong"), 1, 5)
	_check(s.counts[&"목"] == 3 and s.chosen.has(&"목") and s.tiers[&"목"] == 2 and s.chosen.size() == 3, "전투 중에 셋을 채우면 자동으로 주력")
	# 직접 바꾸기: 전투마다 한 번
	var out: StringName = s.chosen.filter(func(t: StringName) -> bool: return t != &"목")[0]
	_check(s.swap_main(&"목", &"저승") and s.tiers[&"목"] == 1 and not s.is_auto_main, "전투 중 교체")
	_check(not s.swap_main(out, &"목") and not s.chosen.has(&"목"), "전투마다 한 번")
	s.end_battle()
	_check(s.swap_main(&"저승", &"목") and s.swap_main(&"목", &"저승") and s.swap_main(&"저승", &"목") and s.tiers[&"목"] == 2, "준비 중에는 몇 번이든")
	_check(not s.swap_main(&"목", out) and not s.swap_main(&"금", &"토"), "잘못된 교체")


func _test_tiles() -> void:
	var s := RunState.new(&"RUN", 11)
	s.begin_prep()
	_check(s.yang.size() == DataTables.config_int(&"YangCount") and s.yin.size() == DataTables.config_int(&"YinCount") and not s.yang.any(s.yin.has), "양과 음은 겹치지 않는다")
	s.treasures.append(&"brush")
	s.begin_prep()
	_check(s.yang.size() == DataTables.config_int(&"YangCount") + 1, "묵은 붓")
	for i in 50:
		s.begin_prep()
		_check(s.yin.all(func(c: int) -> bool: return c % 3 == 1) and s.yang.all(func(c: int) -> bool: return c % 3 != 1) and s.yang.any(func(c: int) -> bool: return c % 3 == 0) and s.yang.any(func(c: int) -> bool: return c % 3 == 2), "음은 가운데, 양은 양쪽 바깥 열")
	var first := [s.yang.duplicate(), s.yin.duplicate()]
	s.start_wave_tiles(true, true)
	var next := [s.next_yang.duplicate(), s.next_yin.duplicate()]
	_check([s.yang, s.yin] == first and next[0].size() == s.yang.size(), "첫 웨이브는 본 자리, 다음 자리는 미리")
	s.start_wave_tiles(false, false)
	_check([s.yang, s.yin] == next and s.next_yang.is_empty(), "다음 웨이브에 바뀐다")
	s = _new_state({6: [&"honggildong", 1], 7: [&"bari", 1], 14: [&"hyeonmu", 1], 1: [&"jujak", 1], 0: [&"hwarang", 1]})
	var plain := s.get_stats(6).atk_pct
	s.yang.assign([0, 1])
	_check(s.get_stats(0).aps_pct == 30.0 and s.get_stats(1).targets == 3, "양의 자리의 화랑과 주작")
	_check(s.get_stats(0).range_cells == _unit(&"hwarang").range_cells + 1 and s.get_range_at(0, 6) == _unit(&"hwarang").range_cells and s.get_range_at(6, 0) == s.get_stats(6).range_cells + 1, "양의 자리: 사거리 +1")
	s.yang.clear()
	s.yin.assign([6, 14])
	_check(s.get_stats(6).atk_pct == plain and s.get_stats(6).energy_mult == 1.5, "음의 자리: 공격력 감소 없이 기운 +50%")
	_check(s.get_stats(14).energy_mult == 2.0 and s.get_stats(14).atk_pct == 0.0, "현무는 음의 자리 기운 회복 두 배")
	s.units[7] = UnitPiece.new(_unit(&"hwangryong"))
	s._update()
	_check(s.get_stats(6).is_yang and s.get_stats(6).atk_pct >= 30.0, "황룡 옆 음의 자리는 양 효과도")
	s = _new_state({6: [&"pojol", 1]})
	s.gaze.assign([6])
	s.yang.assign([6])
	_check(s.get_stats(6).is_yin and not s.get_stats(6).is_yang and s.get_stats(6).atk_pct == 0.0, "눈빛은 양의 자리도 음으로 바꾼다")
	s.treasures.append(&"taegeuk")
	_check(s.get_stats(6).atk_pct == 30.0 and s.get_stats(6).energy_mult == 1.5, "태극패")


func _test_enemy() -> void:
	var b := _new_battle(_new_state({0: [&"pojol", 1]}))
	var e := _add_enemy(b, 100.0)
	e.step(1.0, 1.0)
	_check(is_equal_approx(e.distance, 100.0 + TrackLayout.CELL), "초당 1칸")
	e.apply_slow(20.0, 3.0)
	e.apply_slow(10.0, 9.0)
	e.step(1.0, 1.0)
	_check(is_equal_approx(e.distance, 100.0 + TrackLayout.CELL * 1.8), "가장 큰 느려짐 하나만")
	_check(e.apply_hold(&"STUN", 1.0) and not e.apply_hold(&"ROOT", 1.0) and e.hold_left == 1.0, "남은 시간보다 짧으면 늘지 않는다")
	var at := e.distance
	e.step(0.5, 1.0)
	_check(e.distance == at, "기절하면 멈춘다")
	e.knock_back(0.5)
	e.knock_back(0.5)
	_check(e.distance == at - TrackLayout.CELL / 2, "밀침은 2초에 한 번")
	e.apply_burn(10.0, 3.0)
	var burned := 0.0
	for i in 200:
		burned += e.step(1.0 / 30.0, 1.0)
	_check(absf(burned - 100.0) < 0.1, "화상은 3초에 걸쳐 최대 체력의 10%% (%.1f)" % burned)
	var boss := _add_enemy(b, 100.0, 1000.0, true)
	_check(not boss.apply_hold(&"STUN", 1.0), "보스는 멈추지 않는다")
	var held := _add_enemy(b, 100.0, 1000.0)
	var lengths: Array[float] = []
	for i in 4:
		held.apply_hold(&"STUN", 1.0)
		lengths.append(held.hold_left)
		held.step(1.01, 1.0)
	_check(lengths == [1.0, 0.5, 0.25, 0.25], "연속 정지는 100 → 50 → 25%% %s" % [lengths])
	for i in 100:
		held.step(1.0 / 30.0, 1.0)
	held.apply_hold(&"STUN", 1.0)
	_check(held.hold_left == 1.0, "3초 멈추지 않으면 초기화")
	boss.knock_back(1.0)
	_check(boss.distance == 100.0, "보스는 밀리지 않는다")
	boss.apply_burn(10.0, 3.0)
	burned = 0.0
	for i in 200:
		burned += boss.step(1.0 / 30.0, 1.0)
	_check(absf(burned - 12.5) < 0.1, "보스 화상은 8분의 1")
	b.free()


func _test_stories() -> void:
	for info: Dictionary in DataTables.stories.values():
		_check(info.units.size() >= info.need - int(info.name == "해를 좇는 이들") and ResourceLoader.exists("res://Resources/VFX/PixelFX/%s.json" % info.fx), "%s 표" % info.name)
	var s := _new_state({0: [&"bihyeong", 1], 1: [&"geotaji", 1], 2: [&"geotaji", 2], 15: [&"hwarang", 1]})
	_check(s.story_counts[&"silla"] == 2 and not s.is_story_done(&"silla"), "설화는 배치 칸의 서로 다른 기물만 센다")
	_check(s.get_story_gains(_unit(&"hwarang")).is_empty() == false and s.get_story_gains(_unit(&"geotaji")).is_empty(), "사면 진행되는 설화")
	s.move(15, 3)
	_check(s.is_story_done(&"silla") and s.seen_stories == [&"silla"], "셋이면 완성")
	_check(StoryCaster.get_members(s, &"silla").has(2) and not StoryCaster.get_members(s, &"silla").has(1), "같은 기물은 별이 높은 하나만")
	var b := _new_battle(s)
	_check(not b.can_cast_story(&"silla"), "적이 없으면 못 쓴다")
	var e := _add_enemy(b, 600.0, 100000.0)
	var boss := _add_enemy(b, 600.0, 100000.0, true)
	b.cast_story(&"silla")
	_check(is_equal_approx(e.distance, 600.0 - 5 * TrackLayout.CELL) and is_equal_approx(boss.distance, 600.0 - 1.5 * TrackLayout.CELL), "신라의 밤은 모두 되돌린다")
	_check(e.hp < e.max_hp and not b.can_cast_story(&"silla"), "피해를 주고 전투마다 한 번")
	b.free()
	# 아껴 두면 위험할 때 저절로
	s = _new_state({0: [&"bari", 1], 1: [&"gangrim", 1], 2: [&"saja", 1]})
	b = _new_battle(s)
	e = _add_enemy(b, TrackLayout.length * 0.5, 100000.0)
	b.step(0.01)
	_check(b.used_stories.is_empty(), "멀면 터지지 않는다")
	e.hp = 25000.0
	e.distance = TrackLayout.length * 0.9
	b.step(0.01)
	_check(b.used_stories == [&"hwangcheon"] and e.is_dead, "위험하면 저절로 터지고 30% 이하는 처형")
	b.free()


func _test_harmony() -> void:
	var s := _new_state({0: [&"hwarang", 1], 1: [&"geotaji", 1], 2: [&"jumong", 1]})
	s.yang.assign([0])
	s.yin.assign([1])
	var b := _new_battle(s)
	var e := _add_enemy(b, 300.0, 1000000.0, true)
	e.row = DataTables.enemies[&"nine_tail"]
	var yang_piece := s.units[0]
	var yin_piece := s.units[1]
	for i in 119:
		b.harmony.step(1.0 / 30.0)
	_check(yang_piece.charge == &"", "4초가 되기 전에는 머금지 않는다")
	for i in 3:
		b.harmony.step(1.0 / 30.0)
	_check(yang_piece.charge == &"양" and yin_piece.charge == &"음" and s.units[2].charge == &"", "4초 서면 기운을 머금는다")
	_check(b.harmony.count == 0 and s.yang == [0], "머물기만 하면 터지지 않는다")
	b.harmony.chances = 0
	s.move(0, 1)
	b.harmony.step(0.01)
	_check(b.harmony.count == 0 and yang_piece.charge == &"양", "기회가 없으면 반대 자리에서도 머금은 채다")
	b.harmony.start_wave()
	b.harmony.step(0.01)
	_check(b.harmony.count == 1 and yang_piece.charge == &"" and yin_piece.charge == &"", "맞바꾸면 둘 다 터진다")
	_check(b.harmony.chances == 0 and b.harmony.gauge == 1 and is_equal_approx(b.harmony.get_atk(), 7.0), "기회·게이지·공격력은 한 번 몫")
	_check(s.yang == [0] and s.yin == [1], "쓴 칸도 웨이브 동안 남는다")
	for i in 3:
		b.harmony.start_wave()
	_check(b.harmony.chances == 2, "기회는 두 번까지 모인다")
	b.harmony.gauge = DataTables.config_int(&"TaegeukCount") - 1
	yang_piece.charge = &"양"
	s.yin.assign([s.units.find_key(yang_piece)])
	s.yang.clear()
	b.harmony.step(0.01)
	_check(b.harmony.taegeuks == 1 and b.harmony.gauge == 0 and b.harmony.chances == 1, "세 번째 조화가 태극")
	b.harmony.count = 9
	_check(is_equal_approx(b.harmony.get_atk(), 35.0), "공격력은 다섯 번까지만 쌓인다")
	# 목야유광의 눈빛도 음의 자리로 쓸 수 있고, 쓰면 사라진다
	yin_piece.charge = &"양"
	s.set_gaze([s.units.find_key(yin_piece)])
	b.harmony.step(0.01)
	_check(s.gaze.is_empty() and yin_piece.charge == &"", "눈빛 칸으로 조화")
	b.harmony.start_wave()
	b.harmony.gauge = 99
	b.harmony.step(0.01)
	_check(b.harmony.taegeuks == 1 and b.harmony.is_spent(), "태극은 전투마다 한 번")
	# 때릴 적이 없으면 기운을 아낀다
	e.distance = 0.0
	b.enemies.clear()
	yin_piece.charge = &"음"
	s.yang.assign([s.units.find_key(yin_piece)])
	b.harmony.step(0.01)
	_check(yin_piece.charge == &"음", "적이 없으면 기다린다")
	b.harmony.reset()
	b.harmony.start_wave()
	b.harmony.gauge = 5
	b.harmony.step(0.01)
	_check(b.harmony.taegeuks == 0 and b.harmony.gauge == 5, "적이 없으면 태극도 기다린다")
	e.free()
	b.free()


func _test_interest() -> void:
	var s := RunState.new(&"RUN", 1)
	var pay: int = DataTables.acts[1].pay
	for pair: Array in [[0, 0], [4, 0], [5, 1], [14, 2], [15, 3], [40, 3]]:
		s.coins = pair[0]
		_check(s.get_interest() == pair[1], "%d엽전의 이자는 %d" % pair)
	s.coins = 15
	s.begin_prep()
	_check(s.coins == 15 + pay, "첫 전투에는 이자가 없다")
	s.begin_battle()
	s.log.begin_battle()
	s.coins = 11
	s.begin_prep()
	_check(s.coins == 11 + 2 + pay and s.log.interests == [2], "남긴 엽전에 이자가 붙고 그다음 지급")
	_check(s.has_next_battle(), "보스 전에는 다음 이자가 있다")
	s.segment = s.segments.size() - 1
	_check(not s.has_next_battle(), "마지막 전투에는 다음 이자가 없다")


func _test_setback() -> void:
	var s := _new_state({0: [&"hwarang", 1]})
	var base := s.get_stats(0).atk_pct
	for pair: Array in [[0, 0], [9, 0], [10, 1], [19, 1], [20, 2], [60, 2]]:
		s.hp = 90
		s.begin_battle()
		s.hp -= pair[0]
		var before := s.coins
		s.end_battle()
		_check(s.coins == before + pair[1], "생명력 %d을 잃으면 위로 엽전 %d" % pair)
	_check(is_equal_approx(s.get_stats(0).atk_pct, base), "박씨가 없으면 공격력은 그대로")
	s.treasures.append(&"swallow")
	s._update()
	_check(is_equal_approx(s.get_stats(0).atk_pct, base + 20.0), "밀린 뒤에 고른 박씨는 바로 다음 전투부터")
	s.begin_battle()
	s.hp -= 10
	s.end_battle()
	_check(s.setback_coins == 3, "박씨가 있으면 2엽전 더")
	s.begin_battle()
	s.end_battle()
	_check(s.setback_coins == 0 and is_equal_approx(s.get_stats(0).atk_pct, base), "잘 막으면 위로도 공격력도 없다")


func _test_acts() -> void:
	var s := RunState.new(&"RUN", 1)
	var numbers: Array = s.segments.filter(func(x: Dictionary) -> bool: return x.kind == &"BATTLE").map(func(x: Dictionary) -> int: return x.battle)
	_check(numbers == range(1, 13) and s.segments.size() == 18, "세 막에 전투 열두 번")
	_check(numbers.all(func(n: int) -> bool: return DataTables.battles[n].act == (n + 3) / 4 and DataTables.battles[n].is_final == (n == 12)), "막 번호와 최종 보스")
	for pair: Array in [[4, 40, 40], [5, 40, 70], [11, 95, 100]]:
		s.segment = pair[0]
		s.hp = pair[1]
		s.advance()
		_check(s.hp == pair[2], "막을 넘길 때만 생명력 회복 %s" % [pair])
	var seen: Array = [s.roll_event(), s.roll_event(), s.roll_event()]
	_check(seen[0] != seen[1] and seen[1] != seen[2] and seen[0] != seen[2], "이벤트 셋이 겹치지 않는다")
	# 보물을 끝까지 다 골라도 늘 셋이 나온다
	for seed_value in 30:
		s = _new_state({0: [&"yeomra", 1], 1: [&"samjogo", 1]})
		s.rng.seed = seed_value + 1
		for source: StringName in [&"BATTLE", &"BATTLE", &"BATTLE", &"SHOP", &"BOSS", &"BATTLE", &"BATTLE", &"BATTLE", &"SHOP", &"BOSS", &"BATTLE", &"BATTLE", &"BATTLE", &"SHOP"]:
			s.roll_offers(source)
			_check(s.offers.size() == 3, "%d개를 고른 뒤에도 셋" % s.get_owned().size())
			s.take_treasure(0)


func _test_new_treasures() -> void:
	var own := func(s: RunState, id: StringName) -> void:
		s.treasures.append(id)
		s._update()
	_check(DataTables.treasures.size() == 39, "보물 39종")
	var s := _new_state({0: [&"hwarang", 1], 1: [&"yeomra", 1], 2: [&"jeonwoochi", 3], 3: [&"pojol", 3]})
	var atk := func(cell: int) -> float: return s.get_stats(cell).atk_pct
	var common: float = atk.call(0)
	var epic: float = atk.call(2)
	own.call(s, &"mugwort")
	_check(is_equal_approx(atk.call(0), common + 25) and is_equal_approx(atk.call(2), epic), "쑥과 마늘은 일반만")
	own.call(s, &"cheomseongdae")
	_check(is_equal_approx(atk.call(2), epic + 12), "첨성대는 3성 둘에 +12%")
	own.call(s, &"cheonbuin")
	_check(is_equal_approx(atk.call(2), epic + 12), "오행이 모자라면 천부인은 잠잠하다")
	s.units[4] = UnitPiece.new(_unit(&"mulgwishin") if DataTables.units.has(&"mulgwishin") else DataTables.units.values().filter(func(u: UnitRow) -> bool: return u.element == &"수")[0], 1)
	s.units[5] = UnitPiece.new(DataTables.units.values().filter(func(u: UnitRow) -> bool: return u.element == &"토")[0], 1)
	s._update()
	_check(atk.call(2) >= epic + 12 + 70, "다섯 오행이면 천부인 +70%")
	var reach: int = s.get_stats(3).range_cells
	var far: int = s.get_stats(2).range_cells
	own.call(s, &"daedong")
	_check(s.get_stats(3).range_cells == reach + int(_unit(&"pojol").range_cells == 1) and s.get_stats(2).range_cells == far, "대동여지도는 사거리 1칸만")
	s.coins = 40
	own.call(s, &"sangpyeong")
	_check(s.get_interest() == 5, "상평통보로 이자 최대 5")
	own.call(s, &"geobukseon")
	s.begin_prep()
	s.hp = 100
	_check(s.lose_hp(5, false) == 0 and s.lose_hp(5, false) == 2 and s.lose_hp(50, true) == 50, "거북선은 처음 8까지, 보스는 못 막는다")
	own.call(s, &"hunmin")
	s.level = 5
	s.experience = 0
	s.begin_battle()
	s.end_battle()
	_check(s.experience == DataTables.config_int(&"ExpPerBattle") + 2, "훈민정음 경험치 +2")
	s = _new_state({0: [&"hwarang", 1]})
	var b := _new_battle(s)
	for id: StringName in [&"singijeon", &"stele"]:
		own.call(s, id)
	b.calls = 2
	b.kills = 10
	_check(is_equal_approx(b._get_treasure_atk(), 21.0), "신기전 2번과 처치 10마리")
	b.kills = 100
	_check(is_equal_approx(b._get_treasure_atk(), 46.0), "릉비는 30%까지")
	b.free()
	# 칠지도: 여섯 번은 그대로, 일곱 번째만 3배
	s = _new_state({0: [&"hwarang", 1]})
	b = _new_battle(s)
	own.call(s, &"chiljido")
	b._refresh_stats()
	var e := _add_enemy(b, 300.0, 1000000.0)
	e.distance = range(0, int(TrackLayout.length), 10).filter(func(d: int) -> bool: return TrackLayout.sample(d).distance_to(TrackLayout.cells[0]) < b.stats[0].get_reach())[0]
	e.step(0.0, 1.0)
	var dealt: Array[float] = []
	for i in 7:
		var before := e.hp
		b._attack(0, s.units[0])
		dealt.append(before - e.hp)
	_check(dealt[0] > 0.0 and is_equal_approx(dealt[5], dealt[0]) and absf(dealt[6] - dealt[0] * 3) < 1.0, "칠지도는 일곱 번째만 3배")
	b.free()


func _test_roster_treasures() -> void:
	var s := _new_state({0: [&"baekjeong", 1], 1: [&"hwarang", 1]})
	s.yang.clear()
	s.yin.clear()
	s.treasures.assign([&"jinmyosu"])
	var b := _new_battle(s)
	_check(s.get_stats(1).earth_aps == 8.0, "진묘수: 5초 전")
	for i in 160:
		b._step_timers(0, s.units[0], 1.0 / 30.0)
	_check(s.get_stats(1).earth_aps == 12.0, "진묘수: 5초 뒤 1.5배")
	s.treasures.assign([&"halmang", &"flute", &"cheonma"])
	s._update()
	_check(s.get_stats(1).energy_mult == 1.4 and s.get_crown_atk() == 0.0, "만파식적과 금관")
	b.free()
	s = _new_state({0: [&"pungmul", 1], 1: [&"hwarang", 1]})
	s.treasures.assign([&"censer", &"halmang"])
	b = _new_battle(s)
	var e := _add_enemy(b, TrackLayout.CELL * 2.0, 1e9)
	b._step_zones(0.03)
	_check(e.get_slow() == 30.0, "할망의 치마폭")
	SkillCaster.cast(b, 0, s.units[0])
	_check(is_equal_approx(s.units[1].get_haste(), 30.0), "향로: 무당 버프 1.5배")
	b.free()


func _test_move_treasures() -> void:
	var s := _new_state({0: [&"hwarang", 1], 14: [&"geotaji", 1], 7: [&"yeomra", 1]})
	s.yang.clear()
	s.yin.clear()
	s.treasures.assign([&"chukji", &"sotdae", &"yut"])
	var b := _new_battle(s)
	var mover := s.units[0]
	mover.energy = 0.0
	b.start()
	mover.energy = 0.0
	s.move(0, 6)
	_check(mover.get_haste() == 18.0, "축지부 공격 속도 +18%")
	_check(s.units[7].get_atk_bonus() == 7.0 and s.units[14].get_atk_bonus() == 0.0 and mover.get_atk_bonus() == 0.0, "솟대는 도착한 자리의 이웃만")
	_check([10.0, 20.0, 30.0, 40.0, 50.0].has(mover.energy), "윷판 기운 10~50")
	var got := mover.energy
	for i in 600:
		mover.step_buffs(1.0 / 30.0)
	_check(mover.get_haste() == 18.0, "웨이브 동안 유지")
	s.move(6, 0)
	_check(mover.energy == got and b.move_effects["윷판"] == 1, "웨이브당 한 번")
	b._start_wave()
	_check(mover.get_haste() == 0.0 and s.units[7].get_atk_bonus() == 0.0, "다음 웨이브에 지워진다")
	s.move(0, 1)
	_check(b.move_effects["윷판"] == 2, "다음 웨이브에 다시")
	s.move(14, 1)
	_check(b.move_effects["윷판"] == 3, "맞바꾸면 아직 안 쓴 쪽만")
	var seen := [0, 0, 0, 0, 0]
	for i in 16000:
		seen[b._throw_yut() - 1] += 1
	for i in 5:
		_check(absf(seen[i] / 1000.0 - [4, 6, 4, 1, 1][i]) < 0.4, "윷 확률 %s" % [seen])
	b.free()


func _test_move_cast() -> void:
	var s := _new_state({0: [&"baekho", 1], 14: [&"gamtu", 1]})
	s.yang.clear()
	s.yin.clear()
	var b := _new_battle(s)
	b.start()
	var tiger := s.units[0]
	var nati := s.units[14]
	var e := _add_enemy(b, TrackLayout.length * 0.5, 1e9)
	e.position = TrackLayout.cells[3]
	var hp := e.hp
	s.move(0, 3)
	_check(e.hp < hp and tiger.move_casts == 1, "백호: 옮기면 바로 포효")
	e.position = Vector2(-1000, -1000)
	tiger.energy = 0.0
	s.move(3, 4)
	_check(tiger.energy == tiger.row.max_energy and tiger.move_casts == 0, "닿는 적이 없으면 기운만 채운다")
	tiger.energy = 0.0
	s.move(4, 3)
	_check(tiger.energy == 0.0, "두 번을 다 쓰면 효과 없음")
	_check(nati.move_casts == 1, "나티는 한 번")
	b._start_wave()
	_check(tiger.move_casts == 2 and nati.move_casts == 1, "웨이브마다 다시 채운다")
	b.clear()
	b.free()


func _test_wood_and_metal() -> void:
	var b := _new_battle(_new_state({0: [&"jumong", 1]}))
	var e := _add_enemy(b, 100.0, 100000.0)
	_check(b.use_skill(0, b.state.units[0]) and b.state.units[0].growth == 2.0, "목 1단계: 스킬을 쓰면 자란다")
	_check(e.hold == &"ROOT", "목: 스킬에 맞은 적은 속박")
	for i in 20:
		b.use_skill(0, b.state.units[0])
	_check(b.state.units[0].growth == 16.0, "목: 8번까지")
	b.clear()
	b.free()
	b = _new_battle(_new_state({0: [&"hwarang", 1]}))
	b.stats[0].effects[&"금"] = {chance = 100.0, a = 2.0, b = 100.0, c = 0.0}
	var front := _add_enemy(b, 101.0, 1.0)
	var back := _add_enemy(b, 100.0, 1000.0)
	b.hit(0, b.state.units[0], front, 1.0, false)
	_check(front.is_dead and back.hp < 1000.0, "금 5단계: 치명타로 처치하면 남은 피해가 옆 적에게")
	b.clear()
	b.free()


func _test_legends() -> void:
	var s := _new_state({0: [&"samjogo", 1], 1: [&"hwarang", 1]})
	_check(s.get_stats(0).sun_burn == 5.0 and s.get_stats(1).sun_burn == 0.0 and s.get_moon_slow() == 0.0, "태양: 자신의 공격에 화상")
	_check(s.counts[&"화"] == 0 and s.counts[&"무당"] == 0, "태양은 오행·직업에 세지 않는다")
	s = _new_state({0: [&"samjogo", 1], 1: [&"hwarang", 1], 2: [&"oktokki", 1]})
	_check(s.has_yinyang() and s.get_moon_slow() == 35.0 and s.get_stats(0).is_cross and not s.get_stats(1).is_cross, "음양의 조화: 태양 강화와 일월 교차")
	_check(s.is_story_done(&"yinyang"), "삼족오와 옥토끼로 음양의 조화")
	_check(s.get_shop_odds(1)[4] == 0 and s.get_shop_odds(6)[4] == 0 and s.get_shop_odds(7)[4] == 2 and s.get_shop_odds(21)[4] == 2, "전투 구간별 확률")
	var b := _new_battle(s)
	var far := _add_enemy(b, 100.0, 1000.0)
	var near := _add_enemy(b, 101.0, 100000000.0)
	far.sunlit = 1.0
	far.take_damage(far.hp)
	b._remove_gone()
	_check(near.hp < near.max_hp and near.sunlit > 0.0, "태양: 화상 중에 죽으면 터져 옮는다")
	b.step(1.0 / 30.0)
	_check(near.get_slow() == 35.0, "달: 모든 적 느리게")
	b.cast_story(&"yinyang")
	_check(b.harmony.get_need() == 2 and is_equal_approx(b.harmony.get_power(), DataTables.config(&"TaegeukPower") * 2.5), "각성: 필요 2, 위력 2.5배")
	for i in 3:
		b.harmony.gauge = 2
		b.harmony.step(1.0 / 30.0)
	_check(b.harmony.taegeuks == 3 and not b.harmony.is_spent(), "각성: 태극 횟수 제한 없음")
	b.harmony.start_wave()
	_check(b.harmony.chances == 2, "각성: 웨이브당 기회 2번")
	b.clear()
	b.free()
	s = _new_state({0: [&"hwangryong", 1], 1: [&"hwarang", 1], 2: [&"jeonwoochi", 1]})
	_check(s.counts[&"금"] == 3 and s.get_stats(1).atk_pct >= 20.0, "중심: 오행 수 +1, 아군 강화")


func _test_harmony_treasures() -> void:
	var s := _new_state({0: [&"hwarang", 1], 1: [&"geotaji", 1]})
	s.yang.assign([0])
	s.yin.assign([1])
	s.treasures.assign([&"angbu", &"patjuk", &"mirror", &"ojakgyo", &"irwol", &"cheonsang"])
	s._update()
	var b := _new_battle(s)
	var e := _add_enemy(b, 300.0, 1000000.0, true)
	var step := func(count: int) -> void:
		for i in count:
			b.harmony.step(1.0 / 30.0)
	step.call(88)
	_check(s.units[0].charge == &"", "앙부일구: 3초 전")
	b.hit(0, s.units[0], e, 1.0, false)
	var plain := e.max_hp - e.hp
	step.call(4)
	_check(s.units[0].charge == &"양", "앙부일구: 3초면 머금는다")
	e.hp = e.max_hp
	b.hit(0, s.units[0], e, 1.0, false)
	var stats := b.stats[0]
	_check(is_equal_approx((e.max_hp - e.hp) / plain, stats.get_atk(20.0) / stats.get_atk()), "청동거울 +20%")
	b.harmony.start_wave()
	s.move(0, 1)
	b.harmony.step(0.01)
	_check(b.harmony.count == 1 and b.harmony.taegeuks == 1, "오작교 + 천문도: 맞바꾸기 한 번으로 태극")
	for i in 4:
		b.harmony.start_wave()
	_check(b.harmony.chances == 3, "동지 팥죽: 기회 3번까지")
	_check(b.harmony.get_need() == DataTables.config_int(&"TaegeukCount") - 1, "천문도: 태극 필요 -1")
	b.harmony.count = 30
	_check(is_equal_approx(b.harmony.get_atk(), 35.0) and s.get_story_need(&"sun") == 2, "일월오봉도: 해 설화 2명")
	b.free()


func _start(s: RunState) -> BattleManager:
	var b := BattleManager.new()
	b.setup(s)
	s.begin_battle()
	b.start()
	return b


func _run(b: BattleManager, seconds: float) -> void:
	for i in int(seconds * 30.0):
		if b.is_running:
			b.step(1.0 / 30.0)


func _test_waves() -> void:
	# 아무도 없으면 25초마다 웨이브가 오고, 15마리가 모두 빠져나가 30을 잃는다
	var s := _new_state({15: [&"baekho", 3]})
	var b := _start(s)
	var box: Array[Dictionary] = []
	b.finished.connect(func(r: Dictionary) -> void: box.append(r))
	_check(b.wave == 1 and b._spawns.size() == 5 and is_equal_approx(b._spawns[1].time, 2.4), "웨이브마다 5마리, 12초 동안 고르게")
	_run(b, 24.0)
	_check(b.wave == 1, "24초에는 아직 1웨이브")
	_run(b, 2.0)
	_check(b.wave == 2 and is_equal_approx(b._spawns.back().hp, DataTables.config(&"SH") * 1.15), "25초 뒤 2웨이브, 체력 x1.15")
	_run(b, 200.0)
	_check(box.size() == 1 and box[0].leaked == 15 and box[0].lost == 30 and s.hp == 70, "대기석은 싸우지 않는다. 빠져나간 만큼 바로 깎인다")
	# 다 잡으면 2초 뒤 다음 웨이브, 처치 보상 2엽전
	s = _new_state({0: [&"cheongryong", 3], 2: [&"jujak", 3], 3: [&"baekho", 3]})
	b.free()
	b = _start(s)
	box.clear()
	b.finished.connect(func(r: Dictionary) -> void: box.append(r))
	var coins := s.coins
	_run(b, 200.0)
	_check(box[0].kills == 15 and box[0].time < 65.0 and s.coins == coins + 2 and s.hp == 100, "빨리 잡으면 빨리 끝난다 (%.0f초)" % box[0].time)
	b.free()
	# 조기 호출
	s = _new_state({0: [&"yeonggam", 3]})
	b = _start(s)
	coins = s.coins
	_run(b, 5.0)
	_check(b.has_call_bonus(), "20초 남았으면 보너스")
	s.units[0].energy = 0.0
	s.units[0].energy_lock = 0.0
	b.call_wave()
	_check(b.wave == 2 and s.coins == coins + 2 and s.units[0].energy == 30.0, "조기 호출 1엽전 + 영감신 3성 1엽전, 기운 +30")
	_run(b, 16.0)
	_check(not b.has_call_bonus(), "10초도 안 남으면 보너스가 없다")
	b.call_wave()
	_check(b.wave == 3 and b.calls == 2 and not b.can_call_wave(), "마지막 웨이브 뒤에는 못 부른다")
	b.free()
	# 앞 웨이브를 다 잡고 기다리는 동안
	s = _new_state({0: [&"pojol", 1]})
	b = _start(s)
	b._spawns.clear()
	b.step(0.03)
	_check(not b.has_call_bonus() and b.get_wave_left() <= 2.0, "다 잡으면 2초 뒤, 보너스 없음")
	b.free()


func _test_leak() -> void:
	var s := _new_state({0: [&"eulji", 1]})
	var b := _new_battle(s)
	_add_enemy(b, TrackLayout.length)
	b._remove_gone()
	_check(s.hp == 98, "놓친 만큼 깎인다")
	_add_enemy(b, TrackLayout.length, 1000.0, true)
	b._remove_gone()
	_check(s.hp == 48, "1막 보스는 -50")
	b.free()
	# 목야유광이 빠져나가면 바로 끝난다
	s = RunState.new(&"TRIAL", 3)
	s.segment = 2
	b = _start(s)
	var box: Array[Dictionary] = []
	b.finished.connect(func(r: Dictionary) -> void: box.append(r))
	b._spawn({row = DataTables.enemies[&"mokya_yugwang"], hp = 1e9, boss = true})
	b.enemies[0].distance = TrackLayout.length
	b.step(0.03)
	_check(box.size() == 1 and box[0].boss_leaked, "목야유광이 빠져나가면 끝")
	b.free()


## 기물 하나로 스킬을 한 번 쓰고 전투를 돌려준다.
func _cast(id: StringName, star: int, distances: Array, boss: bool = false) -> BattleManager:
	var placed := {0: [id, star]}
	if id == &"imugi":  # 비는 다른 아군이 있어야 내린다
		placed[1] = [&"pojol", 1]
	var b := _new_battle(_new_state(placed))
	for d: float in distances:
		_add_enemy(b, d, 10000.0, boss)
	b.stats[0].atk_pct = 0.0
	var p := b.state.units[0].get_params()
	for e in b.enemies:
		if p.has(&"BurnOnly"):
			e.apply_burn(0.001, 100.0)
		if p.has(&"LowOnly"):
			e.hp = e.max_hp * 0.3
	for tag: StringName in b.stats[0].effects.keys():
		b.stats[0].effects.erase(tag)
	_check(SkillCaster.cast(b, 0, b.state.units[0]), "%s 스킬 사용" % id)
	return b


func _lost(b: BattleManager) -> Array:
	return b.enemies.map(func(e: EnemyUnit) -> float: return snappedf(e.max_hp - e.hp, 0.1))


func _test_skills() -> void:
	var near := [250.0, 260.0, 270.0, 280.0]  # 0번 칸 바로 왼쪽 길
	var b := _cast(&"pojol", 1, near)
	_check(_lost(b) == [0.0, 19.5, 19.5, 19.5] and is_equal_approx(b.enemies[3].distance, 280.0 - TrackLayout.CELL / 2) and b.enemies[3].is_weakened(), "포졸: 앞선 3명, 밀침, 약화 %s" % [_lost(b)])
	b.free()
	b = _cast(&"geotaji", 3, near)
	_check(is_equal_approx(_lost(b)[3], 16 * 5 * 3 * 1.3 * 2), "거타지 3성: 여우에게 1.3배, 2발")
	b.free()
	b = _cast(&"temp2", 1, near)
	_check(_lost(b).filter(func(v: float) -> bool: return v > 0.0).size() == 3, "임시2: 3명")
	b.free()
	b = _cast(&"cheongryong", 1, near + [290.0])
	_check(_lost(b).count(175.0) == 4, "청룡: 여의주 2(첫 웨이브) + 2명")
	b.free()
	b = _cast(&"hyeonmu", 1, near)
	_check(b.enemies.all(func(e: EnemyUnit) -> bool: return e.hold == &"ROOT"), "현무: 무리를 속박")
	b.free()
	b = _cast(&"hwangryong", 3, near + near)
	_check(_lost(b).count(400.0) == 8, "황룡 3성: 사거리 안 모두")
	b.free()
	b = _cast(&"saja", 1, near)
	_check(_lost(b).filter(func(v: float) -> bool: return v > 0.0).size() == 1 and not b.state.units[0].energy > 0.0, "저승사자: 한 명")
	b.free()
	# 저승사자는 세 번 때려야 찬다
	var s := _new_state({0: [&"saja", 1]})
	b = _new_battle(s)
	_add_enemy(b, 260.0, 1e9)
	s.units[0].add_energy(100.0)
	_check(s.units[0].energy == 0.0, "저승사자: 다른 기운은 받지 않는다")
	b._attack(0, s.units[0])
	b._attack(0, s.units[0])
	_check(s.units[0].energy == 20.0, "저승사자: 2타")
	b._attack(0, s.units[0])
	_check(s.units[0].energy == 30.0, "저승사자: 3타면 가득")
	b.free()
	# 각설이: 불타는 적만
	s = _new_state({0: [&"gakseori", 1]})
	b = _new_battle(s)
	var e := _add_enemy(b, 260.0, 1e6)
	_check(not SkillCaster.cast(b, 0, s.units[0]), "각설이: 불타는 적이 없으면 아낀다")
	e.apply_burn(1.0, 5.0)
	_check(SkillCaster.cast(b, 0, s.units[0]) and e.get_vuln() == 20.0, "각설이: 받는 피해 +20%")
	b.free()
	# 염라대왕: 낮은 체력만, 20% 이하는 처형
	s = _new_state({0: [&"yeomra", 1]})
	b = _new_battle(s)
	var high := _add_enemy(b, 250.0, 1e6)
	var mid := _add_enemy(b, 260.0, 1e6)
	var low := _add_enemy(b, 270.0, 1e6)
	mid.hp = 3e5
	low.hp = 1e5
	SkillCaster.cast(b, 0, s.units[0])
	_check(high.hp == high.max_hp and mid.hp < 3e5 and not mid.is_dead and low.is_dead, "염라대왕의 심판")
	b.free()
	# 척준경: 때린 적이 3초 안에 쓰러지면 강해진다
	s = _new_state({0: [&"cheok", 1]})
	b = _new_battle(s)
	e = _add_enemy(b, 260.0, 1e6)
	b.hit(0, s.units[0], e, 1.0, false)
	e.step(2.0, 0.0)
	e.take_damage(e.hp)
	b._remove_gone()
	_check(s.units[0].get_atk_bonus() == 3.0, "척준경: +3%")
	b.free()
	# 강림도령: 처치하면 귀신, 최대 2
	s = _new_state({0: [&"gangrim", 1]})
	b = _new_battle(s)
	for i in 3:
		e = _add_enemy(b, 260.0, 1.0)
		b.hit(0, s.units[0], e, 1.0, false)
	b._remove_gone()
	_check(b.ghosts.size() == 2, "귀신은 둘까지")
	b._remove_ghost(1)
	e = _add_enemy(b, 260.0, 1e6)
	b._step_ghosts()
	_check(e.hold == &"STUN" and e.hp < e.max_hp and b.ghosts[0].charges == 2, "귀신이 세우고 때린다")
	for i in 2:
		_add_enemy(b, 260.0, 1e6)
	b._step_ghosts()
	_check(b.ghosts.is_empty(), "세 번이면 사라진다")
	b.free()
	# 홍길동: 훔친 적이 쓰러지면 생명력
	s = _new_state({0: [&"honggildong", 1]})
	s.hp = 90
	b = _new_battle(s)
	for i in 3:
		e = _add_enemy(b, 260.0, 1e6)
		e.stolen = true
		e.take_damage(e.hp)
	b._remove_gone()
	_check(s.hp == 92, "홍길동: 전투마다 2까지")
	b.free()
	# 온달: 머물수록 강해지고 옮기면 초기화
	s = _new_state({0: [&"ondal", 1]})
	b = _new_battle(s)
	for i in 200:
		b._step_timers(0, s.units[0], 1.0 / 30.0)
	_check(s.units[0].get_atk_bonus() == 16.0, "온달: 6초에 +16% " + str(s.units[0].get_atk_bonus()))
	s.move(0, 1)
	b._step_timers(1, s.units[1], 1.0 / 30.0)
	_check(s.units[1].get_atk_bonus() == 0.0, "온달: 옮기면 초기화")
	b.free()
	# 30종 모두 1성·3성으로 오류 없이 도는지
	for row: UnitRow in DataTables.units.values():
		for star in [1, 3]:
			b = _cast(row.id, star, near, true)
			_run(b, 7.0)
			b.free()


func _test_passives() -> void:
	var s := _new_state({0: [&"gamtu", 1], 1: [&"dokkaebiwang", 1], 14: [&"pojol", 1], 2: [&"baekho", 1], 15: [&"pojol", 1]})
	var b := _new_battle(s)
	var coins := s.coins
	s.move(0, 16)
	_check(s.coins == coins and s.units[16].energy == 0.0, "대기석으로 빼는 것은 옮긴 것이 아니다")
	s.move(16, 5)
	s.move(5, 8)
	_check(s.coins == coins + 1 and s.units[8].move_casts == 0, "나티: 첫 이동 1엽전, 이동 스킬 사용")
	s.move(8, 0)
	_check(s.coins == coins + 1 and s.units[0].move_casts == 0, "두 번째 이동은 엽전이 없다")
	s.move(14, 2)
	_check(s.units[14].row.id == &"baekho" and s.units[14].move_casts == 1, "자리를 바꾼 백호도 옮긴 것으로 친다")
	s.move(15, 2)
	_check(s.units[1].energy == 80.0 and s.coins == coins + 2, "도깨비왕: 전투 중 합성")
	b.free()
	s = _new_state({0: [&"gangrim", 1]})
	b = _new_battle(s)
	var e := _add_enemy(b, 250.0, 1000.0)
	e.hp = 140.0 + 33.0
	b.hit(0, s.units[0], e, 1.0, false)
	_check(e.is_dead, "강림도령: 15% 이하 처형")
	b.free()
	s = _new_state({0: [&"pungmul", 3], 1: [&"pojol", 1]})
	b = _new_battle(s)
	_add_enemy(b, 100.0, 1e9)
	SkillCaster.cast(b, 0, s.units[0])
	_check(s.units[1].get_haste() == 20.0 and s.units[0].get_haste() == 0.0, "풍물패는 인접 아군만")
	for i in 100:
		b._step_timers(0, s.units[0], 1.0 / 30.0)
		b._step_timers(1, s.units[1], 1.0 / 30.0)
	_check(s.units[1].energy == 20.0 and s.units[1].get_haste() == 0.0, "꽹과리가 끝나면 기운 +20")
	b.free()
	s = _new_state({0: [&"cheongryong", 1], 1: [&"jeonwoochi", 3]})
	coins = s.coins
	b = _start(s)
	_check(s.units[0].orbs == 2 and s.coins == coins + 2, "청룡은 웨이브마다 여의주 +1, 전우치 3성은 2엽전")
	b.free()


func _test_treasures() -> void:
	var s := _new_state({0: [&"yeomra", 1], 1: [&"jujak", 1]})
	var passed: Array = []
	for i in 40:
		s.roll_offers(&"SHOP")
		var ids := s.offers.map(func(o: Dictionary) -> StringName: return o.id)
		_check(s.offers.size() == 3 and ids[0] != ids[1] and ids[1] != ids[2] and ids[0] != ids[2], "서로 다른 보물 3개")
		_check(not ids.any(func(id: StringName) -> bool: return id != &"token" and passed.has(id)), "바로 전에 거른 보물은 나오지 않는다")
		s.roll_offers(&"BOSS")
		passed = s.offers.map(func(o: Dictionary) -> StringName: return o.id)
		_check(s.offers.all(func(o: Dictionary) -> bool: return DataTables.treasures[o.id].grade >= 2), "보스 보상은 희귀 이상")
	# 남은 보물이 3개 미만이면 거른 것도 다시 나온다 (배치가 없어 증표도 없는 상태)
	var few := RunState.new(&"RUN", 7)
	few.treasures.assign(DataTables.treasures.keys().filter(func(id: StringName) -> bool: return not [&"token", &"purse", &"map", &"brush", &"flute", &"club"].has(id)))
	for count in [5, 4, 3]:
		few._passed.assign([&"purse", &"map", &"brush"])
		few.roll_offers(&"SHOP")
		_check(few.offers.size() == 3, "거른 것을 빼고 3개 미만이면 거르기를 풀어 3개를 채운다 (남은 보물 %d)" % count)
		few.treasures.append([&"flute", &"club", &"map"][5 - count])
	few._passed.assign([&"purse"])
	few.treasures.assign(few.treasures.filter(func(id: StringName) -> bool: return not [&"map", &"flute"].has(id)))
	for i in 20:
		few._passed.assign([&"purse"])
		few.roll_offers(&"SHOP")
		_check(few.offers.all(func(o: Dictionary) -> bool: return o.id != &"purse"), "딱 3개가 남으면 거른 것은 나오지 않는다")
	s.segment = 3
	s._token_seen = false
	s.roll_offers(&"BATTLE")
	var index := 0
	for i in 3:
		if s.offers[i].id == &"token":
			index = i
	_check(s.offers[index].id == &"token", "전투 3까지 증표가 없었으면 반드시 하나")
	s.offers[index].tag = &"화"
	s.take_treasure(index)
	_check(s.counts[&"화"] == 3 and s.tiers[&"화"] == 2 and s.offers.is_empty(), "증표는 수 +1")
	s.sell(0)
	s.sell(1)
	_check(s.counts[&"화"] == 0, "배치된 기물이 없으면 증표도 세지 않는다")
	s.hp = 90
	s.offers.assign([{id = &"wellwater", tag = &""}])
	s.coins = 3
	s.treasures.assign([&"cheonma", &"cheonbuin", &"purse"])
	_check(s.get_treasure_status(&"cheonma") != "" and s.get_treasure_status(&"cheonbuin").contains("오행") and s.get_treasure_status(&"purse") == "", "보물 상태 글")
	s.treasures.clear()
	_check(RunState.get_treasure_cost({id = &"whetstone"}) == 2 and RunState.get_treasure_cost({id = &"brush"}) == 4 and RunState.get_treasure_cost({id = &"flute"}) == 8, "등급별 보물 값")
	_check(not s.take_treasure(0, 4) and s.take_treasure(0) and s.hp == 100, "정화수는 100까지")
	s.offers.assign([{id = &"brush", tag = &""}])
	s.coins = 5
	_check(s.take_treasure(0, 4) and s.coins == 1 and s.treasures.has(&"brush"), "상점에서는 4엽전에 산다")
	s = _new_state({0: [&"yeomra", 1], 1: [&"pojol", 1]})
	s.treasures.assign([&"bookscreen", &"club", &"whetstone", &"bell", &"sandals", &"samsin"])
	var coins := s.coins
	s.reroll_shop()
	_check(s.shop.any(func(r: UnitRow) -> bool: return r.grade >= 3), "도깨비방망이")
	s.reroll_shop()
	_check(s.coins == coins and s.get_reroll_cost() == 2, "책가도: 2번 무료")
	_check(s.get_stats(0).atk_pct == 6.0, "숫돌")
	var b := _new_battle(s)
	_check(s.units[0].energy == 20.0, "청동 방울")
	s.move(0, 5)
	_check(s.units[5].get_atk_bonus() == 15.0, "짚신")
	s.receive(_unit(&"pojol"), 1, 1)
	_check(s.units[1].energy == 60.0 and s.units[1].get_atk_bonus() == 30.0, "삼신상")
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
	for i in 18:
		s.units[i] = UnitPiece.new(_unit(&"hwarang"), 3)
	_check(not s.can_choose(&"shrine", 1) and not s.can_choose(&"shaman", 0), "자리가 없으면 먼저 비워야 한다")


func _test_trial() -> void:
	var s := RunState.new(&"TRIAL", 5)
	_check(s.counts[&"화"] == 4 and s.counts[&"저승"] == 4 and s.counts[&"목"] == 4 and s.coins == 30 and s.level == 6 and s.units.size() == 13, "후반 체험 시작 상태")
	_check(s.units.keys().all(func(c: int) -> bool: return c < 15 and TrackLayout.can_reach_track(c, s.units[c].row.range_cells)), "모두 길이 닿는 칸")
	_check(s.chosen.has(&"화") and s.chosen.has(&"저승") and s.chosen.has(&"목") and s.tiers[&"목"] == 2, "주력 셋이 3단계")
	s.roll_offers(&"FIXED")
	s.take_treasure(0)
	_check(s.tiers[&"저승"] == 3, "저승 증표로 저승 5")
	s.receive(_unit(&"jujak"), 1, s.get_best_cell(_unit(&"jujak")))
	_check(s.tiers[&"화"] == 3, "주작으로 화 5")
	s.advance()
	s.begin_prep()
	_check(s.coins == 30, "첫 전투 지급은 시작 엽전에 들어 있다")


func _test_log() -> void:
	var bot := Bot.new(&"RUN", &"tags", 3)
	bot.play()
	bot.state.log.ending = "시험"
	var text := bot.state.log.to_text()
	_check(text.contains("전투 1") and text.contains("산 기물") and text.contains("[") and text.contains("주력"), "기록 내용")
	if OS.has_environment("SHOW_LOG"):
		print(text)


func _test_field_limit() -> void:
	var s := _new_state({0: [&"pojol", 1], 1: [&"yeomra", 1], 2: [&"hwarang", 1], 3: [&"bari", 1], 15: [&"gakseori", 1], 16: [&"jumong", 1], 17: [&"pojol", 1]})
	s.coins = 50
	_check(s.get_field_limit() == 5 and s.get_field_count() == 4 and s.has_room(), "레벨 1은 5명")
	s.move(15, 4)
	_check(s.is_field_full() and s.units.has(4), "다섯째까지 배치")
	s.move(16, 5)
	_check(s.units.has(16) and not s.units.has(5), "꽉 차면 대기석에서 빈칸으로 못 나간다")
	s.move(16, 4)
	_check(s.units[4].row.id == &"jumong" and s.units[16].row.id == &"gakseori", "꽉 차도 자리 교환은 된다")
	s.move(3, 9)
	_check(s.units.has(9), "꽉 차도 전장 안에서는 옮긴다")
	s.shop[0] = _unit(&"geotaji")
	s.shop[1] = _unit(&"yeomra")
	_check(s.can_buy(0) and not s.can_buy(0, 6) and s.can_buy(1, 1), "빈칸 구매는 막히고 합성 구매는 된다")
	s.move(17, 0)
	_check(s.units[0].star == 2 and s.get_field_count() == 5, "대기석에서 겹쳐 합성")
	s.receive(_unit(&"geotaji"), 1)
	s.receive(_unit(&"geotaji"), 1)
	s.shop[2] = _unit(&"geotaji")
	_check(not s.has_room() and s.find_room(_unit(&"yeomra")) == -1 and not s.can_buy(2), "대기석까지 차면 못 산다")
	s.buy_exp()
	_check(s.level == 2 and s.get_field_limit() == 7 and s.has_room() and s.can_buy(2, 6), "레벨업하면 두 명 더")
	s.level = 7
	_check(s.get_field_limit() == 15, "칸 수를 넘지 않는다")
	RunState.limit_field = false
	_check(RunState.new(&"RUN", 1).get_field_limit() == 15 and s.has_field_limit, "제한을 꺼도 하던 판은 그대로")
	RunState.limit_field = true


func _test_myth_level() -> void:
	var s := RunState.new(&"RUN", 5)
	_check(DataTables.level_exp == [4, 6, 10, 16, 20, 24, 0], "레벨 경험치 표")
	s.level = 6
	s.experience = 20
	s.coins = 10
	_check(not s.myth_pending and s.buy_exp() and s.level == 7 and s.myth_pending, "레벨 7이 되면 신화 보상")
	var odds := s.get_shop_odds(1)
	_check(odds == [55, 28, 7, 0, 10] and s.get_shop_odds(21) == [7, 23, 27, 33, 10], "레벨 7: 신화 10%%, 낮은 등급부터 줄인다 (%s %s)" % [odds, s.get_shop_odds(21)])
	_check(s.get_myth_choices().size() == 3, "신화 셋")
	var row := _unit(&"hwangryong")
	_check(s.claim_myth(row) and not s.myth_pending and s.units.values().any(func(p: UnitPiece) -> bool: return p.row == row and p.star == 1), "골라서 1성")
	_check(not s.claim_myth(row), "한 판에 한 번")
	s = _new_state({0: [&"pojol", 1], 1: [&"hwarang", 1], 2: [&"geotaji", 1], 3: [&"gamtu", 1], 4: [&"jumong", 1]})
	s.level = 1
	s.units[15] = UnitPiece.new(_unit(&"saja"))
	s.units[16] = UnitPiece.new(_unit(&"bari"))
	s.units[17] = UnitPiece.new(_unit(&"yeomra"))
	s.myth_pending = true
	_check(not s.claim_myth(row) and s.myth_pending, "자리가 없으면 보상이 남는다")


func _test_yin_near() -> void:
	# 바리공주의 생명수는 음의 자리에 선 이웃에게 기운을 더 준다
	var s := _new_state({7: [&"bari", 1], 6: [&"pojol", 1], 8: [&"yeomra", 1]})
	s.yang.clear()
	s.yin.assign([6])
	var b := _new_battle(s)
	_add_enemy(b, 100.0, 1000000.0)
	s.units[6].energy = 0.0
	s.units[8].energy = 0.0
	b.use_skill(7, s.units[7])
	_check(is_equal_approx(s.units[6].energy - s.units[8].energy, 10.0), "생명수: 음의 자리 이웃은 +10")


func _test_wave_shop() -> void:
	var s := _new_state({0: [&"pojol", 1]})
	var b := _new_battle(s)
	_add_enemy(b, 100.0, 1000000.0)
	b.wave = 1
	s.shop.fill(null)
	b.call_wave()
	_check(b.wave == 2 and not s.shop.has(null) and s.log.rerolls == 0 and s.get_reroll_cost() == DataTables.config_coins(&"RerollCostSC"), "2번째 웨이브에 상점이 새로 나오고 새로고침으로 세지 않는다")


func _test_rain() -> void:
	var s := _new_state({7: [&"imugi", 1], 0: [&"yeomra", 1], 14: [&"pojol", 1]})
	var b := _new_battle(s)
	_add_enemy(b, 100.0, 1000000.0)
	var base := b.stats[0].energy_mult
	_check(b.use_skill(7, s.units[7]) and b.rains.size() == 1 and b.rains[0].left == 6.0, "운무: 비 6초")
	_check(is_equal_approx(b.get_energy_mult(0, s.units[0]), base + 0.5) and b.get_energy_mult(14, s.units[14]) == b.stats[14].energy_mult, "비 안의 가장 센 아군만 기운 +50%")
	_check(b.get_energy_mult(7, s.units[7]) == b.stats[7].energy_mult, "이무기는 비를 맞지 않는다")
	b.use_skill(7, s.units[7])
	_check(is_equal_approx(b.get_energy_mult(0, s.units[0]), base + 0.5), "겹쳐 내려도 한 번")
	s.move(0, 13)
	_check(b.get_energy_mult(13, s.units[13]) == b.stats[13].energy_mult, "비 밖으로 나가면 끝")
	b._step_rains(6.1)
	_check(b.rains.is_empty(), "비가 그친다")


func _test_damage_meter() -> void:
	var s := _new_state({4: [&"yeomra", 1], 7: [&"samjogo", 1]})
	var b := _new_battle(s)
	_check(b.meter.entries.size() == 2 and b.meter.get_total() == 0.0, "싸우는 기물은 0부터 보인다")
	var e := _add_enemy(b, 200.0, 1000.0)
	b.hit(4, s.units[4], e, 1.0, false)
	b.hit(4, s.units[4], e, 1.0, true)
	var amounts: Array = b.meter.entries[&"yeomra"].amounts
	_check(amounts[0] > 0.0 and amounts[1] > 0.0 and is_equal_approx(amounts[0] + amounts[1], 1000.0 - e.hp), "기본 공격과 스킬을 나눠 센다")
	b.hit(4, s.units[4], e, 1000.0, true)
	_check(is_equal_approx(b.meter.get_total(), 1000.0), "넘친 피해는 세지 않는다")
	e = _add_enemy(b, 200.0, 1000.0)
	e.apply_burn(3.0, 3.0, &"samjogo")
	e.apply_burn(1.0, 3.0, &"yeomra")
	for i in 20:
		var burned := e.step(0.1, 0.0)
		b.meter.add(e.burn_by, DamageMeter.Kind.EFFECT, burned)
	_check(b.meter.entries[&"samjogo"].amounts[2] > 0.0 and b.meter.entries[&"yeomra"].amounts[2] == 0.0, "화상은 센 화상을 건 기물의 몫")
	b.free()
	# 실제 전투 하나를 돌려 합계가 적이 잃은 체력과 맞는지 본다
	s = _new_state({1: [&"yeomra", 3], 4: [&"gakseori", 3], 3: [&"dokkaebibul", 3], 5: [&"samjogo", 3], 7: [&"gangrim", 3]})
	b = BattleManager.new()
	b.setup(s)
	s.begin_battle()
	b.start()
	var lost := 0.0
	while b.is_running:
		b.step(1.0 / 30.0)
	var info := s.get_battle()
	for wave in BattleManager.WAVES:
		var ids: Array = b._waves[wave]
		for id: StringName in ids:
			lost += info.hp * DataTables.config(StringName("Wave%dHp" % (wave + 1))) * DataTables.enemies[id].hp_mult
	_check(b.leaked == 0 and absf(b.meter.get_total() - lost) < 1.0, "합계 = 잡은 적의 체력 (%.1f / %.1f)" % [b.meter.get_total(), lost])
	b.free()


func _evaluate(runs: int, list: String) -> void:
	for item in list.split(","):
		var id := StringName(item)
		if item.begins_with("atk"):
			id = &"whetstone"
			DataTables.treasures[id].value = float(item.trim_prefix("atk"))
		for i in runs:
			for number in [5, 7, 9, 10, 12]:
				print("EVAL ", item, " ", i, " ", number, " ", " ".join(Bot.new(&"RUN", &"casual", i + 1).evaluate(id, i + 1, number).map(func(x: float) -> String: return "%.1f" % x)))


func _simulate(runs: int, mode: StringName, plan: StringName) -> void:
	var by_battle: Dictionary = {}
	var myths := {}
	var tops := {}
	var clears := 0
	var hp := 0.0
	var stars := 0
	var coins := 0
	var tiers := [0, 0, 0, 0]
	for i in runs:
		var r := Bot.new(mode, plan, i + 1 + int(OS.get_environment("SEED"))).play()  # SEED로 판 번호를 밀어 다른 판을 잰다
		hp += r.hp
		stars += r.stars3
		coins += r.coins
		myths[r.myth_battle] = myths.get(r.myth_battle, 0) + 1
		tops[r.top_battle] = tops.get(r.top_battle, 0) + 1
		var last: Dictionary = r.results.back()
		clears += int(r.hp > 0 and DataTables.battles[last.number].is_final and not last.boss_leaked)
		for tag: StringName in r.tiers:
			tiers[r.tiers[tag]] += 1
		for x: Dictionary in r.results:
			var row: Dictionary = by_battle.get_or_add(x.number, {n = 0, clean = 0, boss = 0, time = 0.0, leaked = 0.0, lost = 0.0, boss_hp = 0.0, harmonies = 0.0, moves = {}, taegeuks = 0.0, stories = 0.0})
			row.n += 1
			row.clean += int(x.leaked == 0)
			row.boss += int(not x.boss_leaked)
			row.time += x.time
			row.boss_hp += x.boss_hp
			row.leaked += x.leaked
			row.lost += x.lost
			row.harmonies += x.harmonies
			row.taegeuks += x.taegeuks
			row.stories += x.stories.size()
			for id: String in x.move_effects:
				row.moves[id] = row.moves.get(id, 0) + x.move_effects[id]
	print("[%s %s] %d판 · 남은 생명력 평균 %.0f · 끝날 때 3단계 %.1f개, 5단계 %.1f개" % [mode, plan, runs, hp / runs, float(tiers[2]) / runs, float(tiers[3]) / runs])
	print("끝날 때 3성 합 %d · 남은 엽전 합 %d" % [stars, coins])
	print("성장 완주 %d/%d · 신화레벨 %s · 첫5단계 %s" % [clears, runs, JSON.stringify(myths), JSON.stringify(tops)])
	for number: int in by_battle:
		var row: Dictionary = by_battle[number]
		var boss := "" if DataTables.battles[number].boss.is_empty() else " · 보스를 막은 판 %d%% (빠져나갈 때 남은 체력 %d%%)" % [row.boss * 100 / row.n, roundi(row.boss_hp * 100 / maxi(row.n - row.boss, 1))]
		print("  %s: %d판 · 하나도 안 놓친 판 %d%%%s · 평균 %.0f초 · 놓친 적 %.1f · 생명력 -%.1f · 조화 %.1f 태극 %.1f 설화 %.1f · 이동 효과 %s" % [DataTables.battles[number].name, row.n, row.clean * 100 / row.n, boss, row.time / row.n, row.leaked / row.n, row.lost / row.n, row.harmonies / row.n, row.taegeuks / row.n, row.stories / row.n, row.moves])
