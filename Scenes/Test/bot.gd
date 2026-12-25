class_name Bot
extends RefCounted

## 화면 없이 한 판을 하는 자동 플레이. 밸런스 비교용이라 전투 중에는 손대지 않는다.
##   tags    가장 많이 모인 태그를 노려 사고, 엽전이 남으면 새로고침
##   random  살 수 있는 것을 아무거나 산다
##   idle / fire / both  후반 체험: 그대로 / 화 9만 완성 / 화 9와 저승 9 완성 (엽전은 무시하고 필요한 기물만 놓는다)

const STEP := 1.0 / 30.0

var state: RunState
var battle := BattleManager.new()
var plan: StringName


func _init(mode: StringName, bot_plan: StringName, seed_value: int) -> void:
	plan = bot_plan
	state = RunState.new(mode, seed_value)
	battle.setup(state)


func play() -> Dictionary:
	var results: Array[Dictionary] = []
	while true:
		match state.get_segment().kind:
			&"BATTLE":
				state.begin_prep()
				_prepare()
				var number: int = state.get_battle().number
				var result := _fight()
				result.lost = state.end_battle(result)
				state.log.end_battle(result, result.lost, 0.0)
				result.number = number
				results.append(result)
			&"EVENT":
				state.choose_event(&"shrine", 1)
			&"TREASURE":
				state.roll_treasures()
				state.buy_treasure(state.treasure_offers[0], &"화")
		if state.hp <= 0 or state.is_last_segment():
			break
		state.advance()
	battle.free()
	return {results = results, hp = state.hp, level = state.level, units = state.units.size(), tiers = state.tiers, log = state.log}


func _fight() -> Dictionary:
	state.begin_battle()
	state.log.begin_battle()
	var box: Array[Dictionary] = []
	battle.finished.connect(func(r: Dictionary) -> void: box.append(r), CONNECT_ONE_SHOT)
	battle.start()
	while box.is_empty():
		battle.step(STEP)
	return box[0]


func _prepare() -> void:
	match plan:
		&"idle":
			return
		&"fire", &"both":
			var wanted: Array[StringName] = [&"dokkaebibul"]
			if plan == &"both":
				wanted.append_array([&"amhaeng", &"gangrim"])
			for id in wanted:
				if state.segment == 0:
					state.receive(DataTables.units[id], 1)
			return
	_put_on_tiles()
	for i in 200:
		var pick := _pick_slot()
		if pick >= 0:
			state.buy(pick)
			_merge_all()
		elif state.level < 4 and state.coins >= DataTables.coins(6) and plan == &"tags":
			state.buy_exp()
		elif state.coins < DataTables.coins(1) or not state.reroll_shop():
			break
	_put_on_tiles()


## 짝이 있는 기물을 모두 겹친다.
func _merge_all() -> void:
	for a: int in state.units.keys():
		for b: int in state.units.keys():
			if a != b and state.units.has(a) and state.units.has(b) and RunState.can_merge(state.units[a], state.units[b]):
				state.move(a, b)
				_merge_all()
				return


func _pick_slot() -> int:
	var best := -1
	var best_score := 0.0
	for i in state.shop.size():
		if not state.can_buy(i):
			continue
		var row := state.shop[i]
		var score := 1.0
		if plan == &"tags":
			score = row.grade * 0.6 + state.counts[row.element] + state.counts[row.job] * 0.8
			if state.units.values().any(func(p: UnitPiece) -> bool: return p.row == row and p.star < 3):
				score += 3.0
			if state.units.size() > 3 and score < 3.0:
				continue
		if score > best_score:
			best_score = score
			best = i
	return best


## 공격력이 가장 높은 기물을 양 칸에 올린다.
func _put_on_tiles() -> void:
	if plan != &"tags" or state.units.is_empty():
		return
	for cell in state.yang:
		var best := -1
		for c in state.units:
			if not state.yang.has(c) and (best < 0 or state.get_stats(c).get_atk() > state.get_stats(best).get_atk()):
				best = c
		if best >= 0 and TrackLayout.get_cells_by_coverage(state.units[best].row.range_cells).find(cell) < 24:
			state.move(best, cell)
