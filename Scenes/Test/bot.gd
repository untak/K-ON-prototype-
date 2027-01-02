class_name Bot
extends RefCounted

## 화면 없이 한 판을 하는 자동 플레이. 밸런스 비교용이라 전투 중에는 손대지 않고 조기 호출도 하지 않는다.
##   tags    가장 많이 모인 태그를 노려 사고, 좋은 자리에 센 기물을 놓는다
##   random  살 수 있는 것을 아무거나 산다
##   move    tags처럼 사고, 전투 중에 3초에 한 번(사람 손 속도) 옮겨 조화를 낸다
##   wave    move처럼 하되 조화 기회가 있을 때만 옮긴다 (웨이브당 조화 1번)
##   story   tags처럼 사되 설화도 노린다
##   active  move + story. casual은 같은데 7초에 한 번만 옮긴다
##   idle / fire / both  후반 체험: 그대로 / 화 5단계만 / 화와 저승 5단계 (엽전은 쓰지 않고 필요한 것만 받는다)

const STEP := 1.0 / 30.0
const MOVE_ONLY: Array[StringName] = [&"sandals", &"chukji", &"sotdae", &"yut", &"angbu", &"patjuk", &"ojakgyo", &"cheonsang"]

var state: RunState
var battle := BattleManager.new()
var plan: StringName
var plan_name: StringName
## 전투 중에 손을 쓰는가
var is_active := false
var move_every := 3.0
var likes_stories := false
## 신화 보상 레벨을 노린다 (환경 변수 MYTH): 살 기물을 다 산 뒤 전장에 일곱이 서면 새로고침 대신 레벨을 산다
var wants_myth := not OS.get_environment("MYTH").is_empty()
## 5단계가 처음 켜진 전투 번호 (0이면 없음)
var top_battle: int = 0
## 이자를 노려 남겨 두는 엽전 (환경 변수 SAVE). 마지막 전투 전에는 다 쓴다
var saves := int(OS.get_environment("SAVE"))


func _init(mode: StringName, bot_plan: StringName, seed_value: int) -> void:
	is_active = [&"active", &"casual", &"move", &"wave"].has(bot_plan)
	move_every = 7.0 if bot_plan == &"casual" else 3.0
	plan_name = bot_plan
	likes_stories = [&"active", &"casual", &"wave", &"story"].has(bot_plan)
	plan = &"tags" if is_active or likes_stories else bot_plan
	state = RunState.new(mode, seed_value)
	for id in OS.get_environment("GIVE").split(",", false):  # 처음부터 갖는 보물. 예: GIVE=irwol,ojakgyo
		state.treasures.append(StringName(id))
	battle.setup(state)


func play() -> Dictionary:
	var results: Array[Dictionary] = []
	while true:
		match state.get_segment().kind:
			&"REWARD":
				state.roll_offers(&"FIXED")
				state.take_treasure(0 if plan == &"both" or plan == &"tags" else 1)
				if plan == &"fire" or plan == &"both":
					state.receive(DataTables.units[&"onggi"], 1, state.get_best_cell(DataTables.units[&"onggi"]))
			&"BATTLE":
				state.begin_prep()
				if plan == &"tags" or plan == &"random":
					_prepare()
				_claim_myth()
				if top_battle == 0 and state.has_top_tier():
					top_battle = state.get_battle().number
				var result := _fight()
				state.end_battle()
				state.log.end_battle(result, 0.0)
				result.number = state.get_battle().number
				results.append(result)
				if state.hp > 0 and not state.is_last_segment():
					state.roll_offers(&"BATTLE" if state.get_battle().boss.is_empty() or result.boss_leaked else &"BOSS")
					state.take_treasure(_pick_offer())
			&"EVENT":
				if state.has_room():
					state.choose_event(&"shrine", 1)
			&"TREASURE":
				state.roll_offers(&"SHOP")
				state.offers.assign(state.offers.filter(func(o: Dictionary) -> bool: return RunState.get_treasure_cost(o) <= state.coins))
				if not state.offers.is_empty():
					var index := _pick_offer()
					state.take_treasure(index, RunState.get_treasure_cost(state.offers[index]))
		if state.hp <= 0 or state.is_last_segment() or (not results.is_empty() and results.back().boss_leaked and DataTables.battles[results.back().number].is_final):
			break
		state.advance()
	battle.free()
	var stars3 := state.units.values().filter(func(u: UnitPiece) -> bool: return u.star >= 3).size()
	return {results = results, stars3 = stars3, coins = state.coins, hp = state.hp, tiers = state.tiers, myth_battle = state.myth_battle, top_battle = top_battle}


## 보물 하나의 세기를 잰다. 다른 보물 없이 앞 전투는 싸우지 않고 준비만 해서 같은 진영을 만들고, number번째 전투 하나만 싸운다.
## 보물은 전투 4 앞에서 받는다. 전투마다 난수를 다시 맞추므로 엽전이나 경험치를 바꾸는 보물이 아니면 진영이 똑같다.
## 적 체력은 부르는 쪽에서 늘려 피해를 다 받아 내게 한다.
## 답: [준 피해, 5단계가 켜졌는가, 다섯 오행이 모였는가, 3성 수, 놓쳐서 잃을 생명력]
func evaluate(id: StringName, seed_value: int, number: int) -> Array[float]:
	while true:
		if state.get_segment().kind == &"BATTLE":
			var now: int = state.get_battle().number
			state.rng.seed = hash([seed_value, now])
			if now == 4:
				if id == &"token":
					state.tokens.append(state.chosen[0])
				elif id != &"":
					state.treasures.append(id)
			state.begin_prep()
			_prepare()
			state.hp = 100000
			if now == number:
				var three := state.get_field_pieces().filter(func(p: UnitPiece) -> bool: return p.star >= 3).size()
				var all := DataTables.ELEMENTS.all(func(t: StringName) -> bool: return state.counts[t] > 0)
				var top := state.has_top_tier()
				var result := _fight()
				battle.free()
				return [result.meter.get_total(), float(top), float(all), float(three), float(result.lost)]
			state.begin_battle()
			state.log.begin_battle()
			state.end_battle()
		state.advance()
	return []


## 신화는 중심(아군 전체 강화)을 먼저 고른다. 자리가 없으면 대기석 끝을 판다.
func _claim_myth() -> void:
	if not state.myth_pending:
		return
	var choices := state.get_myth_choices()
	var pick: UnitRow = choices.filter(func(r: UnitRow) -> bool: return r.unique == &"중심")[0]
	if not state.can_receive(pick):
		state.sell(TrackLayout.SLOT_COUNT - 1)
	if state.claim_myth(pick):
		_arrange()


func _pick_offer() -> int:
	for i in state.offers.size():
		if state.offers[i].id == &"token" and state.chosen.has(state.offers[i].tag) and plan != &"random":
			return i
	# 옮기지 않으면 옮겨야 쓸모 있는 보물은 건너뛴다
	if not is_active and plan != &"random":
		for i in state.offers.size():
			if not MOVE_ONLY.has(state.offers[i].id):
				return i
	return 0


func _fight() -> Dictionary:
	state.begin_battle()
	state.log.begin_battle()
	var box: Array[Dictionary] = []
	battle.finished.connect(func(r: Dictionary) -> void: box.append(r), CONNECT_ONE_SHOT)
	battle.start()
	var wait := move_every
	var wave := battle.wave
	while box.is_empty():
		battle.step(STEP)
		if battle.wave != wave:  # 웨이브마다 바뀐 상점에서 산다
			wave = battle.wave
			if plan == &"tags" or plan == &"random":
				_shop_wave()
		wait -= STEP
		if is_active and wait <= 0.0 and (plan_name != &"wave" or state.harmony_chances > 0) and _play_harmony():
			wait = move_every
	return box[0]


## 사람처럼 한 번 옮긴다. 옮겼으면 true.
## 1 기운을 머금은 기물을 반대 칸으로  2 빈 음·양 칸으로 기물 보내기  3 길이 덜 닿는 칸에 남은 기물을 좋은 빈칸으로
func _play_harmony() -> bool:
	var field: Array[int] = []
	field.assign(state.units.keys().filter(func(c: int) -> bool: return not TrackLayout.is_bench(c)))
	var gain := func(from: int, to: int) -> int:
		return TrackLayout.get_coverage(to, state.get_range_at(from, to)) - TrackLayout.get_coverage(from, state.get_range_at(from, from))
	for from in field:
		for to in TrackLayout.CELL_COUNT:
			if state.harmony_chances > 0 and state.units[from].charge != &"" and state.get_tile(to) == Harmony.get_opposite(state.units[from].charge) and TrackLayout.can_reach_track(to, state.get_range_at(from, to)):
				state.move(from, to)
				return true
	var best := [0, -1, -1]
	for from in field:
		var is_idle := state.get_tile(from) == &"" and state.units[from].charge == &""
		for to in TrackLayout.CELL_COUNT:
			if state.units.has(to) or state.get_tile(from) != &"":
				continue
			var score: int = gain.call(from, to) + (4 if is_idle and state.get_tile(to) != &"" else -1)
			if score > best[0]:
				best = [score, from, to]
	if best[1] >= 0:
		state.move(best[1], best[2])
	return best[1] >= 0


func _prepare() -> void:
	var keep := saves if state.has_next_battle() else 0
	for i in 200:
		# 자리가 찼으면 레벨부터 올린다 (무작위 봇은 레벨을 사지 않는다)
		if plan == &"tags" and state.has_field_limit and state.level < 6 and state.get_field_count() + _bench_count() >= state.get_field_limit() and state.coins >= DataTables.coins(4) + keep and state.buy_exp():
			continue
		var pick := _pick_slot(keep)
		if pick >= 0:
			state.buy(pick)
			_merge_all()
			if not state.has_room():
				_arrange()
				state.sell(TrackLayout.SLOT_COUNT - 1)
		elif wants_myth and state.level < DataTables.config_int(&"MythLevel") and state.get_field_count() >= 7:
			if state.coins < DataTables.config_coins(&"ExpCostSC") + keep or not state.buy_exp():
				break  # 새로고침 대신 남는 엽전을 레벨에 쓴다
		elif state.level < 4 and state.coins >= DataTables.coins(6) + keep and plan == &"tags":
			state.buy_exp()
		elif state.coins < DataTables.config_coins(&"RerollCostSC") + keep or not state.reroll_shop():
			break
	_arrange()


## 전투 중에는 자리를 다시 짜거나 새로고침하지 않고 살 것만 산다.
func _shop_wave() -> void:
	var keep := saves if state.has_next_battle() else 0
	for i in DataTables.config_int(&"ShopSize"):
		var pick := _pick_slot(keep)
		if pick < 0 or not state.buy(pick):
			break
		_merge_all()


func _bench_count() -> int:
	return state.units.size() - state.get_field_count()


## 짝이 있는 기물을 모두 겹친다.
func _merge_all() -> void:
	for a: int in state.units.keys():
		for b: int in state.units.keys():
			if a != b and state.units.has(a) and state.units.has(b) and RunState.can_merge(state.units[a], state.units[b]):
				state.move(a, b)
				_merge_all()
				return


func _pick_slot(keep: int) -> int:
	var best := -1
	var best_score := 0.0
	for i in state.shop.size():
		if not state.can_buy(i) or state.coins - state.shop[i].get_cost() < keep:
			continue
		var row := state.shop[i]
		var score := 1.0
		if plan == &"tags":
			score = row.grade * 0.6 + state.get_main_gains(row).size() * 3.0
			if state.units.values().any(func(p: UnitPiece) -> bool: return p.row == row and p.star < 3):
				score += 3.0
			if likes_stories:
				score += state.get_story_gains(row).size() * 2.0
			if state.units.size() > 8 and score < 2.5:
				continue
		if score > best_score:
			best_score = score
			best = i
	return best


## 길이 가장 많이 닿는 빈 배치 칸. 양의 자리는 늘어난 사거리로 센다.
func _best_cell(row: UnitRow) -> int:
	var best := -1
	var best_score := -1
	if state.is_field_full():
		return best
	for cell in TrackLayout.CELL_COUNT:
		if state.units.has(cell):
			continue
		var reach := row.range_cells + (DataTables.config_int(&"YangRange") if state.is_yang_cell(cell) else 0)
		var score := TrackLayout.get_coverage(cell, reach) * 2 + int(state.is_yang_cell(cell))  # 같으면 양의 자리
		if score > best_score:
			best = cell
			best_score = score
	return best


## 센 기물부터 길이 많이 닿는 칸에 놓고 나머지는 대기석에 둔다. 무작위 봇은 빈칸만 채운다.
func _arrange() -> void:
	var pieces: Array = state.units.values()
	var seen: Array[UnitRow] = []
	var score: Dictionary[UnitPiece, float] = {}
	for p: UnitPiece in pieces:
		score[p] = p.row.atk * p.get_star_mult() * p.row.aps * p.row.targets
		if plan == &"tags" and not seen.has(p.row):
			score[p] *= 1.0 + 0.5 * state.chosen.filter(func(t: StringName) -> bool: return p.row.has_tag(t)).size()
			seen.append(p.row)
	pieces.sort_custom(func(a: UnitPiece, b: UnitPiece) -> bool: return score[a] > score[b])
	state.units.clear()
	for p: UnitPiece in pieces:
		var cell := _best_cell(p.row) if plan == &"tags" else state.find_room(p.row)
		if plan == &"random" and not state.is_field_full():
			var free := range(TrackLayout.CELL_COUNT).filter(func(c: int) -> bool: return not state.units.has(c) and TrackLayout.can_reach_track(c, p.row.range_cells))
			cell = free[state.rng.randi_range(0, free.size() - 1)] if not free.is_empty() else state.get_best_cell(p.row)
		state.units[cell if cell >= 0 else state.find_room(p.row)] = p
	state._update()
