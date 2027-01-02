class_name RunState
extends RefCounted

## 한 판의 상태와 규칙: 구간·생명력·엽전·상점·대기석·합성·주력 태그·음/양의 자리·보물·이벤트.
## 화면을 모르는 순수 로직이라 헤드리스로 테스트할 수 있다.

## 음양 수치를 바꾸는 보물
const HARMONY_TREASURES: Dictionary[StringName, StringName] = {&"ChargeSeconds": &"angbu", &"HarmonyStockMax": &"patjuk", &"SwapBonus": &"ojakgyo", &"TaegeukCount": &"cheonsang"}

signal changed
signal unit_placed(cell: int)
## 합성 방식 비교 시험용. 켜면 짝이 모이는 대로 합쳐지고, 끄면 직접 겹쳐야 합성된다. 앱을 켜 둔 동안 다음 판에도 이어진다.
static var auto_merge: bool = true
## 출전 수 제한 비교 시험용. 판을 시작할 때의 값이 그 판 끝까지 간다.
static var limit_field: bool = true

signal unit_merged(cell: int)
signal unit_moved(piece: UnitPiece)
signal unit_sold
signal leveled_up
## 켜진 단계가 올라갔다 (5단계면 tier == DataTables.TOP_TIER)
signal tier_raised(tag: StringName, tier: int)
signal notice(text: String)
## 이 판에서 처음 완성한 설화
signal story_completed(id: StringName)

var mode: StringName
var segments: Array
var segment: int = 0
var log: RunLog
var has_field_limit: bool = limit_field
var rng := RandomNumberGenerator.new()

var hp: int
var coins: int
var level: int = 1
var experience: int = 0
## 튜토리얼의 연습판: 질 수 없고, 웨이브는 안내가 부르고, 알림은 띄우지 않는다
var practice: bool = false
## 정해 둔 [양, 음] (연습판). 비어 있으면 웨이브마다 새로 고른다
var fixed_tiles: Array = []
## 레벨 보상인 신화를 아직 고르지 않았다
var myth_pending: bool = false
## 신화 보상 레벨에 이른 전투의 번호 (0이면 아직). 밸런스를 잴 때 본다
var myth_battle: int = 0
var shop: Array[UnitRow] = []
## 칸 번호 -> 기물. 0~14는 배치 칸, 15~17은 대기석(싸우지 않고 시너지에도 세지 않는다)
var units: Dictionary[int, UnitPiece] = {}
var yang: Array[int] = []
var yin: Array[int] = []
## 다음 웨이브의 자리 (미리 흐리게 보인다)
var next_yang: Array[int] = []
var next_yin: Array[int] = []
## 지금 쓸 수 있는 조화 기회 (Harmony가 다룬다)
var harmony_chances: int
## 목야유광의 눈빛으로 잠깐 음이 된 칸
var gaze: Array[int] = []
var treasures: Array[StringName] = []
## 증표를 가진 태그
var tokens: Array[StringName] = []
## 지금 고를 수 있는 보물: [{id, tag}] (tag는 증표만)
var offers: Array[Dictionary] = []
var in_battle: bool = false
## 지난 전투에서 크게 밀렸는가 (위로 엽전을 받을 만큼 생명력을 잃음)
var has_setback := false
## 지난 전투 뒤에 받은 위로 엽전
var setback_coins := 0
var _hp_at_start := 0
## 토 기물이 떠난 자리에 잠깐 남은 버프: {cell, kinds, piece, left}
var earth_echoes: Array[Dictionary] = []
## 주력 태그 (최대 3개). 3단계와 5단계는 여기 있는 태그만 켜진다.
var chosen: Array[StringName] = []
## 많이 모인 태그부터 저절로 주력으로 삼는다. 직접 고르면 꺼진다.
var is_auto_main: bool = true
## 이번 전투에서 직접 바꾼 횟수
var main_swaps: int = 0
var counts: Dictionary[StringName, int] = {}
var tiers: Dictionary[StringName, int] = {}
## 설화마다 배치 칸에 있는 서로 다른 기물 수
var story_counts: Dictionary[StringName, int] = {}
## 이 판에서 한 번이라도 완성한 설화
var seen_stories: Array[StringName] = []

var _refund_used := false
var _star_coins_used := false
var _gifts_used := 0
var _rerolls_used := 0
var _guard_used := 0
var _token_seen := false
var _events_left: Array[StringName] = []
## 바로 전 보상에서 고르지 않은 보물. 다음 보상 한 번은 나오지 않는다 (증표는 태그가 매번 달라서 뺀다)
var _passed: Array[StringName] = []


func _init(run_mode: StringName, seed_value: int = 0) -> void:
	mode = run_mode
	segments = DataTables.stages[mode]
	log = RunLog.new(self)
	if seed_value != 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	hp = DataTables.config_int(&"MaxHp")
	coins = DataTables.config_coins(&"StartCoinsSC")
	for tag in DataTables.get_all_tags():
		counts[tag] = 0
		tiers[tag] = 0
	if mode == &"TRIAL":
		coins = DataTables.config_coins(&"TrialCoinsSC")
		level = DataTables.config_int(&"TrialLevel")
		_place_trial_units()
	_fill_shop()
	_refresh_tags()


## 후반 체험의 시작 배치: 사거리가 짧은 기물부터 길이 많이 닿는 칸에 놓는다.
func _place_trial_units() -> void:
	var list := DataTables.trial_units.duplicate()
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.unit.range_cells < b.unit.range_cells or (a.unit.range_cells == b.unit.range_cells and a.star > b.star))
	for t: Dictionary in list:
		units[get_best_cell(t.unit)] = UnitPiece.new(t.unit, t.star)


## 빈 배치 칸 가운데 길이 가장 많이 닿는 칸 (없거나 출전 수가 찼으면 -1)
func get_best_cell(row: UnitRow) -> int:
	var best := -1
	if is_field_full():
		return best
	for cell in TrackLayout.CELL_COUNT:
		if not units.has(cell) and (best < 0 or TrackLayout.get_coverage(cell, row.range_cells) > TrackLayout.get_coverage(best, row.range_cells)):
			best = cell
	return best


#region 구간

func get_segment() -> Dictionary:
	return segments[segment]


func get_battle() -> Dictionary:
	return DataTables.battles[get_segment().battle]


## 전투 준비 시간 시작: 엽전 지급, 음/양의 자리 공개. 후반 체험의 첫 전투는 시작 엽전에 이미 들어 있다.
func begin_prep() -> void:
	# 지난 전투까지 쓰고 남긴 엽전에 이자가 붙는다. 첫 전투에는 없다.
	if not log.battles.is_empty():
		var interest := get_interest()
		coins += interest
		log.interests.append(interest)
		if interest > 0:
			notice.emit("이자 +%d엽전" % interest)
	if mode != &"TRIAL" or not log.battles.is_empty():
		coins += DataTables.acts[get_battle().act].pay
		if treasures.has(&"purse"):
			coins += DataTables.coins(DataTables.treasures[&"purse"].value)
	_refund_used = false
	_gifts_used = 0
	_rerolls_used = 0
	_guard_used = 0
	_roll_tiles()
	_update()


## 지금 가진 엽전으로 받을 이자
func get_interest() -> int:
	@warning_ignore("integer_division")
	return DataTables.config_coins(&"InterestSC") * mini(coins / DataTables.config_coins(&"InterestPerSC"), get_interest_max())


## 이자를 몇 몫까지 받는가
func get_interest_max() -> int:
	return DataTables.config_int(&"InterestMax") + int(get_treasure_value(&"sangpyeong"))


## 이자를 받을 전투가 더 남았는가
func has_next_battle() -> bool:
	return segments.slice(segment + 1).any(func(s: Dictionary) -> bool: return s.kind == &"BATTLE") and not (log.battles.is_empty() and get_segment().kind == &"REWARD")


func begin_battle() -> void:
	in_battle = true
	main_swaps = 0
	_hp_at_start = hp
	for cell in units:
		var piece := units[cell]
		piece.reset_battle()
		if treasures.has(&"bell"):
			piece.energy = DataTables.treasures[&"bell"].value
		if not TrackLayout.is_bench(cell):
			coins += DataTables.coins(piece.get_params().get(&"DeployCoins", 0.0))
	if tiers[&"도깨비"] > 0:
		coins += DataTables.coins(get_tier_info(&"도깨비").a)
	_update()


## 적이 빠져나갔다. 문무대왕이 막은 만큼을 빼고 실제로 잃은 생명력을 돌려준다.
func lose_hp(amount: int, is_boss: bool) -> int:
	if not is_boss:
		var guard := 0  # 문무대왕과 거북선이 막는 양은 더한다
		for piece in get_field_pieces():
			guard = maxi(guard, int(piece.get_params().get(&"Guard", 0.0)))
		guard += int(get_treasure_value(&"geobukseon"))
		var blocked := clampi(guard - _guard_used, 0, amount)
		_guard_used += blocked
		amount -= blocked
	amount = mini(amount, hp)
	hp -= amount
	return amount


## 전투가 끝났다. 생명력은 적이 빠져나갈 때 이미 깎였다.
func end_battle() -> void:
	in_battle = false
	has_setback = _get_setback_shares() > 0
	setback_coins = get_setback_coins()
	coins += setback_coins
	gaze.clear()
	next_yang.clear()
	next_yin.clear()
	_gain_exp(DataTables.config_int(&"ExpPerBattle") + int(get_treasure_value(&"hunmin")))
	_fill_shop(segment + 1)
	_update()


@warning_ignore("integer_division")
func _get_setback_shares() -> int:
	return mini((_hp_at_start - hp) / DataTables.config_int(&"SetbackHp"), DataTables.config_int(&"SetbackMax"))


## 이번 전투에서 잃은 생명력만큼 받는 위로 엽전
func get_setback_coins() -> int:
	var shares := _get_setback_shares()
	if shares <= 0:
		return 0
	return shares * DataTables.config_coins(&"SetbackSC") + (DataTables.coins(DataTables.treasures[&"swallow"].value) if treasures.has(&"swallow") else 0)


## 다음 구간으로 간다. 전투가 아닌 구간에는 음/양의 자리가 없다.
func advance() -> void:
	segment += 1
	if get_segment().act > segments[segment - 1].act:
		var before := hp
		hp = mini(hp + DataTables.config_int(&"ActHeal"), DataTables.config_int(&"MaxHp"))
		notice.emit("%d막 시작%s" % [get_segment().act, " · 생명력 +%d" % (hp - before) if hp > before else ""])
	offers.clear()
	yang.clear()
	yin.clear()
	next_yang.clear()
	next_yin.clear()
	_update()


func is_last_segment() -> bool:
	return segment >= segments.size() - 1


func _roll_tiles() -> void:
	var tiles := _pick_tiles()
	yang = tiles[0]
	yin = tiles[1]


## 웨이브가 시작될 때: 첫 웨이브는 준비 때 본 자리를 쓰고, 그 뒤로는 미리 보인 자리로 바뀐다. has_next면 그다음 자리를 뽑는다.
func start_wave_tiles(is_first: bool, has_next: bool) -> void:
	if not is_first:
		yang = next_yang.duplicate()
		yin = next_yin.duplicate()
	next_yang.clear()
	next_yin.clear()
	if has_next:
		var tiles := _pick_tiles()
		next_yang = tiles[0]
		next_yin = tiles[1]
	_update()


## [양, 음]. 음은 가운데 열, 양은 바깥 열에만 생긴다. 양은 왼쪽과 오른쪽에 하나씩 두고, 남는 수(묵은 붓)는 바깥 열 아무 곳.
func _pick_tiles() -> Array:
	if not fixed_tiles.is_empty():
		return fixed_tiles.map(func(cells: Array) -> Array: return cells.duplicate())
	var columns: Array = [[], [], []]
	for cell in TrackLayout.CELL_COUNT:
		columns[cell % TrackLayout.COLS].append(cell)
	for column: Array in columns:
		_shuffle(column)
	var yang_count := DataTables.config_int(&"YangCount") + int(get_treasure_value(&"brush"))
	var picked_yang: Array[int] = [columns[0].pop_back(), columns[2].pop_back()]
	var rest: Array = columns[0] + columns[2]
	_shuffle(rest)
	while picked_yang.size() < yang_count:
		picked_yang.append(rest.pop_back())
	var picked_yin: Array[int] = []
	picked_yin.assign(columns[1].slice(0, DataTables.config_int(&"YinCount")))
	return [picked_yang, picked_yin]


func _shuffle(list: Array) -> void:
	for i in range(list.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var keep: Variant = list[i]
		list[i] = list[j]
		list[j] = keep


func set_gaze(cells: Array[int]) -> void:
	gaze = cells
	_update()

#endregion


#region 상점 · 엽전

## 새로고침 비용. 책가도가 있으면 전투마다 몇 번은 무료다.
func get_reroll_cost() -> int:
	if treasures.has(&"bookscreen") and _rerolls_used < int(DataTables.treasures[&"bookscreen"].value):
		return 0
	return DataTables.config_coins(&"RerollCostSC")


func reroll_shop() -> bool:
	if not _pay(get_reroll_cost()):
		return false
	log.rerolls += 1
	_rerolls_used += 1
	_fill_shop()
	if treasures.has(&"club") and _rerolls_used == 1:
		var is_legendary: bool = rng.randf() * 100.0 < DataTables.treasures[&"club"].value
		shop[rng.randi_range(0, shop.size() - 1)] = pick_unit(4 if is_legendary else 3)
	_update()
	return true


## 다음 레벨까지 필요한 경험치. 0이면 최대 레벨.
func get_exp_needed() -> int:
	return DataTables.level_exp[level - 1]


func buy_exp() -> bool:
	if get_exp_needed() == 0 or not _pay(DataTables.config_coins(&"ExpCostSC")):
		return false
	log.levelups += 1
	_gain_exp(DataTables.config_int(&"ExpGain"))
	_update()
	return true


## 전장에 세울 수 있는 기물 수. 레벨이 오르면 늘어난다.
func get_field_limit() -> int:
	if not has_field_limit:
		return TrackLayout.CELL_COUNT
	return mini(DataTables.config_int(&"FieldBase") + level * DataTables.config_int(&"FieldPerLevel"), TrackLayout.CELL_COUNT)


func get_field_count() -> int:
	return units.keys().filter(func(c: int) -> bool: return not TrackLayout.is_bench(c)).size()


func is_field_full() -> bool:
	return get_field_count() >= get_field_limit()


## 대기석이나 배치 칸에 빈자리가 있는가
func has_room() -> bool:
	return units.size() - get_field_count() < TrackLayout.SLOT_COUNT - TrackLayout.CELL_COUNT or not is_field_full()


## 살 수 있는가. cell을 주면 그 칸에 놓을 수 있는지도 본다 (빈칸이거나, 겹치면 합성되는 1성).
func can_buy(slot: int, cell: int = -1) -> bool:
	var row := shop[slot]
	if row == null or coins < row.get_cost():
		return false
	if cell < 0:
		return has_room() or (auto_merge and _find_twin(row, 1) >= 0)
	if not units.has(cell):
		return TrackLayout.is_bench(cell) or not is_field_full()
	return units[cell].row == row and units[cell].star == 1


## 기물을 사서 cell에 놓는다. 칸을 정하지 않으면 합성할 짝(자동 합성), 길이 가장 많이 닿는 배치 칸, 대기석 순이다.
## 음양의 자리와 버프는 따지지 않는다. 그건 직접 배치하는 몫이다.
func buy(slot: int, cell: int = -1) -> bool:
	if not can_buy(slot, cell):
		return false
	var row := shop[slot]
	coins -= row.get_cost()
	shop[slot] = null
	log.add_buy(row)
	if cell < 0 and not (auto_merge and _find_twin(row, 1) >= 0):
		cell = get_best_cell(row)
	receive(row, 1, cell)
	return true


## 기물을 받아 놓는다. 칸을 고르지 않으면 빈자리(자동 합성이면 짝이 있는 칸)이고, 같은 기물이 있는 칸이면 합성한다.
func receive(row: UnitRow, star: int, cell: int = -1) -> void:
	var piece := UnitPiece.new(row, star)
	if cell < 0 and auto_merge:
		cell = _find_twin(row, star)
	if cell < 0:
		cell = find_room(row)
	if units.has(cell):
		_merge(piece, cell)
	elif cell >= 0:
		units[cell] = piece
		unit_placed.emit(cell)
	if auto_merge:
		_merge_pairs()
	_update()


func set_auto_merge(on: bool) -> void:
	auto_merge = on
	log.add_merge_mode()
	if on:
		_merge_pairs()
	_update()


## 지금 1성을 사서 합성하면 되는 별. 합성할 1성이 없으면 0.
func get_merge_star(row: UnitRow) -> int:
	var stars := units.values().filter(func(p: UnitPiece) -> bool: return p.row == row).map(func(p: UnitPiece) -> int: return p.star)
	if not stars.has(1):
		return 0
	return 3 if auto_merge and stars.has(2) else 2


## 합쳐질 같은 기물의 칸. 배치 칸이 대기석보다, 먼저 놓인 쪽이 나중보다 앞선다. 없으면 -1.
func _find_twin(row: UnitRow, star: int) -> int:
	var found := -1
	for cell in units:
		var piece := units[cell]
		if piece.row != row or piece.star != star or star >= UnitRow.MAX_STAR:
			continue
		if found < 0 or (TrackLayout.is_bench(found) and not TrackLayout.is_bench(cell)) or (TrackLayout.is_bench(found) == TrackLayout.is_bench(cell) and piece.order < units[found].order):
			found = cell
	return found


## 자동 합성: 짝이 남지 않을 때까지 합친다.
func _merge_pairs() -> void:
	for cell: int in units.keys():
		var piece := units[cell]
		var twin := _find_twin(piece.row, piece.star)
		if twin >= 0 and twin != cell:
			units.erase(cell)
			_merge(piece, twin)
			_merge_pairs()
			return


func sell(cell: int) -> void:
	coins += units[cell].get_sell_price()
	log.add_sell(units[cell].row)
	units.erase(cell)
	unit_sold.emit()
	_update()


func add_coins(amount: int) -> void:
	coins += amount
	changed.emit()


func _pay(cost: int) -> bool:
	if coins < cost:
		return false
	coins -= cost
	return true


func _gain_exp(amount: int) -> void:
	if get_exp_needed() == 0:
		return
	experience += amount
	while get_exp_needed() > 0 and experience >= get_exp_needed():
		experience -= get_exp_needed()
		level += 1
		if level == DataTables.config_int(&"MythLevel"):
			myth_pending = true
			myth_battle = _get_battle_number(segment)
		leveled_up.emit()
	if get_exp_needed() == 0:
		experience = 0


## 그 전투의 등급 확률. 신화 보상 레벨부터는 신화가 크게 오르고, 그만큼 낮은 등급부터 줄어든다.
func get_shop_odds(number: int) -> Array:
	var odds: Array = DataTables.shop_odds[0].odds
	for row in DataTables.shop_odds:
		if number >= row.from:
			odds = row.odds
	if level < DataTables.config_int(&"MythLevel"):
		return odds
	odds = odds.duplicate()
	var left := maxi(DataTables.config_int(&"MythShopPct") - int(odds[-1]), 0)
	odds[-1] += left
	for i in odds.size() - 1:
		var cut := mini(left, int(odds[i]))
		odds[i] -= cut
		left -= cut
	return odds


## 신화 보상 후보
func get_myth_choices() -> Array:
	return DataTables.units_by_grade[DataTables.grades.size()]


## 고른 신화를 1성으로 받는다. 놓을 자리가 없으면 false이고 보상은 남는다.
func claim_myth(row: UnitRow) -> bool:
	if not myth_pending or not can_receive(row):
		return false
	myth_pending = false
	receive(row, 1)
	_update()
	return true


func can_receive(row: UnitRow) -> bool:
	return has_room() or (auto_merge and _find_twin(row, 1) >= 0)


## from 구간부터 처음 만나는 전투의 번호. 남은 전투가 없으면 마지막 전투.
func _get_battle_number(from: int) -> int:
	for i in range(mini(from, segments.size() - 1), segments.size()):
		if segments[i].battle > 0:
			return DataTables.battles[segments[i].battle].number
	return DataTables.battles[segments[-1].battle].number


## from: 다음 전투를 찾기 시작할 구간 (-1이면 지금 구간)
func _fill_shop(from: int = -1) -> void:
	var odds := get_shop_odds(_get_battle_number(segment if from < 0 else from))
	shop.clear()
	for i in DataTables.config_int(&"ShopSize"):
		shop.append(pick_unit(_roll_grade(odds)))


## 확률(%) 목록에서 하나를 뽑아 1부터 센 번호를 돌려준다.
func _roll_grade(odds: Array) -> int:
	var roll := rng.randi_range(1, 100)
	for i in odds.size():
		if roll <= odds[i]:
			return i + 1
		roll -= odds[i]
	return odds.size()


func pick_unit(grade: int) -> UnitRow:
	var pool: Array = DataTables.units_by_grade[grade]
	return pool[rng.randi_range(0, pool.size() - 1)]


## 사면 수가 오르는 주력 태그들
func get_main_gains(row: UnitRow) -> Array[StringName]:
	if row == null or get_field_pieces().any(func(p: UnitPiece) -> bool: return p.row == row):
		return []
	return chosen.filter(func(tag: StringName) -> bool: return row.has_tag(tag))

#endregion


#region 배치 · 합성

## 배치 칸의 기물들 (대기석 제외)
func get_field_pieces() -> Array[UnitPiece]:
	var pieces: Array[UnitPiece] = []
	for cell in units:
		if not TrackLayout.is_bench(cell):
			pieces.append(units[cell])
	return pieces


## 빈 대기석을 먼저, 없으면 길이 닿는 무작위 빈 배치 칸을 고른다. 자리가 없으면 -1.
func find_room(row: UnitRow) -> int:
	for cell in range(TrackLayout.CELL_COUNT, TrackLayout.SLOT_COUNT):
		if not units.has(cell):
			return cell
	if is_field_full():
		return -1
	var free := range(TrackLayout.CELL_COUNT).filter(func(c: int) -> bool: return not units.has(c))
	var useful := free.filter(func(c: int) -> bool: return TrackLayout.can_reach_track(c, row.range_cells))
	if useful.is_empty():
		useful = free
	return -1 if useful.is_empty() else useful[rng.randi_range(0, useful.size() - 1)]


static func can_merge(a: UnitPiece, b: UnitPiece) -> bool:
	return a != b and a.star < UnitRow.MAX_STAR and a.is_same(b)


## 이 기물과 합성할 수 있는 짝이 있는가 (대기석 포함)
func has_twin(piece: UnitPiece) -> bool:
	return units.values().any(func(p: UnitPiece) -> bool: return can_merge(p, piece))


## 기물을 끌어 놓았을 때: 같은 기물·같은 별이면 합성, 다른 기물이면 자리 교환, 빈칸이면 이동.
## '옮기면' 효과는 배치 칸에서 배치 칸으로 옮길 때만 켜진다.
func move(from: int, to: int) -> void:
	if from == to or not units.has(from):
		return
	var moving := units[from]
	var other: UnitPiece = units.get(to)
	if other == null and TrackLayout.is_bench(from) and not TrackLayout.is_bench(to) and is_field_full():
		notice.emit("출전 수가 꽉 찼다 (%d명)" % get_field_limit())
		return
	units.erase(from)
	if other != null and can_merge(moving, other):
		_merge(moving, to)
		_update()
		return
	units[to] = moving
	if other != null:
		units[from] = other
	if not TrackLayout.is_bench(from) and not TrackLayout.is_bench(to):
		if other != null:
			unit_moved.emit(other)
		unit_moved.emit(moving)
	_update()


## piece를 cell의 기물과 합친다. 결과는 그 칸에 남고, 전투 중에 쌓은 기운과 강화는 먼저 놓인 쪽 것을 잇는다.
func _merge(piece: UnitPiece, cell: int) -> void:
	var kept := piece if piece.order < units[cell].order else units[cell]
	units[cell] = kept
	kept.star += 1
	kept.orbs = maxi(kept.orbs, int(kept.get_params().get(&"OrbStart", 0.0)))
	if in_battle and treasures.has(&"samsin"):
		var info: Dictionary = DataTables.treasures[&"samsin"]
		kept.energy = kept.row.max_energy
		kept.add_atk_buff(&"samsin", info.value, info.value2)
	_apply_merge_rewards(kept)
	unit_merged.emit(cell)


func _apply_merge_rewards(kept: UnitPiece) -> void:
	var p := kept.get_params()
	if p.has(&"MergeRefund") and not _refund_used:
		_refund_used = true
		var refund := DataTables.coins(p[&"MergeRefund"])
		coins += refund
		notice.emit("%s 환급 +%d엽전" % [kept.row.name, refund])
	if p.has(&"StarCoins") and not _star_coins_used:
		_star_coins_used = true
		var reward := DataTables.coins(p[&"StarCoins"])
		coins += reward
		notice.emit("%s 3성 +%d엽전" % [kept.row.name, reward])
	# 도깨비 3·5단계: 한 등급 높은 1성 기물이 따라온다
	if tiers[&"도깨비"] < 2 or kept.row.grade >= 5 or not has_room():
		return
	var info := get_tier_info(&"도깨비")
	if _gifts_used < int(info.b) and rng.randf() * 100.0 < info.chance:
		_gifts_used += 1
		var gift := pick_unit(kept.row.grade + 1)
		notice.emit("도깨비의 선물: %s" % gift.name)
		receive(gift, 1)

#endregion


#region 시너지

func get_tier_info(tag: StringName) -> Dictionary:
	return DataTables.synergies[tag][tiers[tag] - 1]


## 태그 수만 봤을 때의 단계 (주력이 아니면 1단계까지만 켜진다)
func get_reached_tier(tag: StringName) -> int:
	return DataTables.synergies[tag].filter(func(info: Dictionary) -> bool: return counts[tag] >= info.count).size()


func has_top_tier() -> bool:
	return tiers.values().has(DataTables.TOP_TIER)


## 주력 하나를 빼고 그 자리에 다른 태그를 넣는다. 전투 중에는 전투마다 정해진 횟수만 된다.
func swap_main(from: StringName, to: StringName) -> bool:
	if not chosen.has(from) or chosen.has(to) or (in_battle and get_main_swaps_left() <= 0):
		return false
	if in_battle:
		main_swaps += 1
	chosen[chosen.find(from)] = to
	is_auto_main = false
	_update()
	return true


func get_main_swaps_left() -> int:
	return DataTables.config_int(&"MainSwapMax") - main_swaps


## 주력을 켜거나 끈다. 전투 중에는 swap_main으로만 바꾼다.
func toggle_main(tag: StringName) -> bool:
	if in_battle:
		return false
	if chosen.has(tag):
		chosen.erase(tag)
	elif chosen.size() < DataTables.config_int(&"MainTags"):
		chosen.append(tag)
	else:
		return false
	is_auto_main = false
	_update()
	return true


func set_auto_main() -> void:
	if not in_battle:
		is_auto_main = true
		_update()


## 많이 모인 태그부터 채운다. 수가 같으면 이미 주력인 쪽을 둔다.
## 전투 중에는 빈자리를 채우고, 더 높은 단계를 켤 수 있는 태그가 있을 때만 가장 낮은 주력과 바꾼다. 그래서 켜진 단계가 낮아지는 일은 없다.
func _fill_main_tags() -> void:
	var order := DataTables.get_all_tags().filter(func(t: StringName) -> bool: return counts[t] > 0)
	var score := func(t: StringName) -> int: return counts[t] * 100 + (50 if chosen.has(t) else 0) - DataTables.get_all_tags().find(t)
	order.sort_custom(func(a: StringName, b: StringName) -> bool: return score.call(a) > score.call(b))
	if not in_battle:
		chosen.assign(order.slice(0, DataTables.config_int(&"MainTags")))
		return
	for tag: StringName in order:
		if chosen.has(tag):
			continue
		if chosen.size() < DataTables.config_int(&"MainTags"):
			chosen.append(tag)
			continue
		var lowest := 0
		for i in chosen.size():
			if get_reached_tier(chosen[i]) < get_reached_tier(chosen[lowest]):
				lowest = i
		if get_reached_tier(tag) > maxi(get_reached_tier(chosen[lowest]), 1):
			chosen[lowest] = tag


## 배치 칸의 서로 다른 기물 수만 센다. 별 등급과 같은 기물 여럿은 상관없다.
func _refresh_tags() -> void:
	var rows: Dictionary[UnitRow, bool] = {}
	for piece in get_field_pieces():
		rows[piece.row] = true
	for tag in DataTables.get_all_tags():
		counts[tag] = rows.keys().filter(func(r: UnitRow) -> bool: return r.has_tag(tag)).size()
		if counts[tag] > 0 and tokens.has(tag):
			counts[tag] += int(DataTables.treasures[&"token"].value)
	if rows.keys().any(func(r: UnitRow) -> bool: return r.unique == &"중심"):
		for tag in DataTables.ELEMENTS:
			if counts[tag] > 0:
				counts[tag] += DataTables.config_int(&"CenterCount")
	_refresh_stories(rows)
	if is_auto_main:
		_fill_main_tags()
	var raised: Array[StringName] = []
	for tag in counts:
		var tier := get_reached_tier(tag)
		if not chosen.has(tag):
			tier = mini(tier, 1)
		if tier > tiers[tag]:
			raised.append(tag)
		tiers[tag] = tier
	for tag in raised:
		log.add_tier(tag, tiers[tag])
		tier_raised.emit(tag, tiers[tag])


func _refresh_stories(rows: Dictionary[UnitRow, bool]) -> void:
	for id in DataTables.stories:
		story_counts[id] = DataTables.stories[id].units.filter(func(r: UnitRow) -> bool: return rows.has(r)).size()
		if is_story_done(id) and not seen_stories.has(id):
			seen_stories.append(id)
			story_completed.emit(id)


func is_story_done(id: StringName) -> bool:
	return story_counts.get(id, 0) >= get_story_need(id)


## 설화에 드는 기물 수. 일월오봉도는 해 설화를 하나 줄인다.
func get_story_need(id: StringName) -> int:
	var need: int = DataTables.stories[id].need
	if id == &"sun" and treasures.has(&"irwol"):
		need -= int(DataTables.treasures[&"irwol"].value2)
	return need


## 이 기물을 배치하면 진행되는 설화 가운데 둘 이상 모이게 되는 것
func get_story_gains(row: UnitRow) -> Array[StringName]:
	var gains: Array[StringName] = []
	if row == null or get_field_pieces().any(func(p: UnitPiece) -> bool: return p.row == row):
		return gains
	for id in DataTables.stories:
		if DataTables.stories[id].units.has(row) and story_counts[id] > 0 and not is_story_done(id):
			gains.append(id)
	return gains


## 아군 전체에 걸리는 단계인가 (5단계만 그렇다)
static func is_for_all(tier: int) -> bool:
	return tier == DataTables.TOP_TIER

#endregion


#region 음/양의 자리 · 능력치

func is_yin_cell(cell: int) -> bool:
	return gaze.has(cell) or yin.has(cell)


func is_yang_cell(cell: int) -> bool:
	return yang.has(cell) and not gaze.has(cell)


## 그 칸의 기운: &"양" / &"음" / 없으면 빈 이름
func get_tile(cell: int) -> StringName:
	return &"음" if is_yin_cell(cell) else &"양" if is_yang_cell(cell) else &""


## 목야유광의 눈빛으로 바뀐 자리는 조화에 쓰면 사라진다. 나머지 자리는 웨이브 동안 남는다.
func use_gaze(cell: int) -> void:
	if gaze.has(cell):
		gaze.erase(cell)
		_update()


## 그 칸에 있는 기물의 능력치. 대기석이면 칸과 시너지를 뺀 기본값이다.
func get_stats(cell: int) -> UnitStats:
	var piece := units[cell]
	var row := piece.row
	var s := UnitStats.new()
	s.base_atk = row.atk * piece.get_star_mult()
	s.aps = row.aps
	s.range_cells = row.range_cells
	s.targets = row.targets
	if TrackLayout.is_bench(cell):
		return s
	_apply_tile(s, cell, piece)
	_apply_earth(s, cell, piece)
	_apply_unique(s, piece)
	for tag in tiers:
		if tiers[tag] > 0 and (row.has_tag(tag) or is_for_all(tiers[tag])):
			s.effects[tag] = get_tier_info(tag)
	if tiers[&"무당"] > 0:
		var near_shaman := TrackLayout.get_neighbors(cell).any(func(c: int) -> bool: return units.has(c) and units[c].row.job == &"무당")
		if near_shaman or is_for_all(tiers[&"무당"]):
			s.skill_pct += get_tier_info(&"무당").a
	if s.effects.has(&"도사"):
		s.atk_pct += s.effects[&"도사"].a if row.job == &"도사" else s.effects[&"도사"].b
	if s.effects.has(&"도깨비"):
		s.atk_pct += s.effects[&"도깨비"].c
	if s.effects.has(&"신궁") and row.job == &"신궁":
		s.range_cells += int(s.effects[&"신궁"].a)
	if row.range_cells == 1:
		s.range_cells += int(get_treasure_value(&"daedong"))
	s.atk_pct += get_treasure_value(&"whetstone")
	if row.grade == 1:
		s.atk_pct += get_treasure_value(&"mugwort")
	s.atk_pct += get_treasure_value(&"cheomseongdae") * get_field_pieces().filter(func(other: UnitPiece) -> bool: return other.star >= 3).size()
	if DataTables.ELEMENTS.all(func(t: StringName) -> bool: return counts[t] > 0):
		s.atk_pct += get_treasure_value(&"cheonbuin")
	if treasures.has(&"swallow") and has_setback:
		s.atk_pct += DataTables.treasures[&"swallow"].value2
	s.energy_mult += get_treasure_value(&"flute") / 100.0
	s.atk_pct += get_crown_atk()
	return s


## 천마총 금관: 5단계가 켜져 있으면 큰 값, 3단계면 작은 값
func get_crown_atk() -> float:
	if not treasures.has(&"cheonma"):
		return 0.0
	if has_top_tier():
		return DataTables.treasures[&"cheonma"].value2
	return DataTables.treasures[&"cheonma"].value if tiers.values().any(func(t: int) -> bool: return t >= 2) else 0.0


## 신화 고유 태그를 가진 기물이 선 칸. 배치되어 있지 않으면 -1.
func get_unique_cell(tag: StringName) -> int:
	for c: int in units:
		if not TrackLayout.is_bench(c) and units[c].row.unique == tag:
			return c
	return -1


## 음양의 조화: 태양과 달이 함께 배치되어 있다
func has_yinyang() -> bool:
	return get_unique_cell(&"태양") >= 0 and get_unique_cell(&"달") >= 0


## 달이 모든 적에게 거는 느리게(%). 달이 없으면 0.
func get_moon_slow() -> float:
	if get_unique_cell(&"달") < 0:
		return 0.0
	return DataTables.config(&"MoonSlow") + (DataTables.config(&"YinYangMoonSlow") if has_yinyang() else 0.0)


## 중심은 아군 전체를, 달은 아군 전체의 기운을, 태양은 자신을 키운다.
func _apply_unique(s: UnitStats, piece: UnitPiece) -> void:
	if get_unique_cell(&"중심") >= 0:
		s.atk_pct += DataTables.config(&"CenterAtk")
		s.aps_pct += DataTables.config(&"CenterAps")
	if get_unique_cell(&"달") >= 0:
		s.energy_mult += (DataTables.config(&"MoonEnergy") + (DataTables.config(&"YinYangMoonEnergy") if has_yinyang() else 0.0)) / 100.0
	if piece.row.unique != &"태양":
		return
	s.sun_burn = DataTables.config(&"SunBurn")
	if has_yinyang():
		s.atk_pct += DataTables.config(&"YinYangSunAtk")
		s.aps_pct += DataTables.config(&"YinYangSunAps")
		s.is_cross = true


## from 칸의 기물이 to 칸에 섰을 때의 사거리(칸). 끄는 동안의 표시와 자리 고르기에 쓴다.
func get_range_at(from: int, to: int) -> int:
	var now := get_stats(from)
	var base := now.range_cells - (DataTables.config_int(&"YangRange") if now.is_yang else 0)
	var there := UnitStats.new()
	_apply_tile(there, to, units[from])
	return base + (DataTables.config_int(&"YangRange") if there.is_yang else 0)


## 토 기물이 그 칸에서 주는 버프의 종류: 양의 자리 &"양" / 음의 자리 &"음" / 그 밖 &"평"
func get_earth_kinds(cell: int) -> Array[StringName]:
	var s := UnitStats.new()
	_apply_tile(s, cell, units[cell])
	var kinds: Array[StringName] = []
	if s.is_yang:
		kinds.append(&"양")
	if s.is_yin:
		kinds.append(&"음")
	if kinds.is_empty():
		kinds.append(&"평")
	return kinds


## 인접한(5단계는 모든) 토 기물과 그들이 떠난 자리의 버프를 받는다. 같은 종류는 한 번만.
func _apply_earth(s: UnitStats, cell: int, piece: UnitPiece) -> void:
	if tiers[&"토"] == 0:
		return
	var all := is_for_all(tiers[&"토"])
	var near := TrackLayout.get_neighbors(cell)
	var kinds: Array[StringName] = []
	var guarded: Array[StringName] = []  # 진묘수: 한 칸에 오래 선 토 기물이 주는 종류
	for c: int in units:
		if not TrackLayout.is_bench(c) and units[c].row.has_tag(&"토") and (all or near.has(c)):
			var given := get_earth_kinds(c)
			kinds.append_array(given)
			if treasures.has(&"jinmyosu") and units[c].stay_time >= DataTables.treasures[&"jinmyosu"].value:
				guarded.append_array(given)
	for echo in earth_echoes:
		if echo.piece != piece and (all or near.has(echo.cell)):
			kinds.append_array(echo.kinds)
	var info := get_tier_info(&"토")
	var more := 1.0
	if treasures.has(&"jinmyosu"):
		more += DataTables.treasures[&"jinmyosu"].value2 / 100.0
	if kinds.has(&"양"):
		s.earth_atk = info.a * (more if guarded.has(&"양") else 1.0)
	if kinds.has(&"평"):
		s.earth_aps = info.b * (more if guarded.has(&"평") else 1.0)
	if kinds.has(&"음"):
		s.earth_energy = info.c * (more if guarded.has(&"음") else 1.0)
	s.atk_pct += s.earth_atk
	s.aps_pct += s.earth_aps
	s.energy_mult += s.earth_energy / 100.0


func _apply_tile(s: UnitStats, cell: int, piece: UnitPiece) -> void:
	var p := piece.get_params()
	s.is_yin = is_yin_cell(cell)
	s.is_yang = is_yang_cell(cell)
	var guard := 100.0 if p.has(&"YinNoPenalty") else 0.0
	for near in TrackLayout.get_neighbors(cell):
		if not units.has(near):
			continue
		var q := units[near].get_params()
		guard = maxf(guard, q.get(&"YinGuardNear", 0.0))
		if s.is_yin and q.has(&"YinYangNear"):  # 황룡 옆의 음의 자리는 양 효과도 낸다
			s.is_yang = true
			guard = 100.0
	if treasures.has(&"taegeuk") and (s.is_yin or s.is_yang):
		s.is_yin = true
		s.is_yang = true
		guard = 100.0
	s.yin_guard = minf(guard, 100.0)
	if s.is_yang:
		s.range_cells += DataTables.config_int(&"YangRange")
		s.atk_pct += DataTables.config(&"YangAtk")
		s.aps_pct += p.get(&"YangAps", 0.0)
		s.targets = maxi(s.targets, int(p.get(&"YangTargets", 0.0)))
	if s.is_yin:
		s.atk_pct += DataTables.config(&"YinAtk") * (1.0 - guard / 100.0)
		s.energy_mult += DataTables.config(&"YinEnergy") / 100.0 * p.get(&"YinEnergyMult", 1.0)
		s.targets = maxi(s.targets, int(p.get(&"YinTargets", 0.0)))

#endregion


#region 보물 · 이벤트

## 보물을 뽑는다. source: BATTLE 전투 보상 / BOSS 보스 보상 / SHOP 상점 구간. 후반 체험의 첫 보물은 정해져 있다.
func roll_offers(source: StringName) -> void:
	offers.clear()
	if source == &"FIXED":
		offers.assign([{id = &"token", tag = &"저승"}, {id = &"brush", tag = &""}, {id = &"yeouiju", tag = &""}])
		_passed.assign([&"brush", &"yeouiju"])
		_update()
		return
	var tag := _pick_token_tag()
	if source == &"BATTLE" and not _token_seen and get_battle().number == DataTables.config_int(&"TokenBattle") and tag != &"":
		offers.append({id = &"token", tag = tag})
	var choices := DataTables.config_int(&"TreasureChoices")
	var odds: Array = DataTables.treasure_odds[source]
	# 거른 것을 빼고 남은 보물이 한 번에 보여 줄 수보다 적으면 거르기를 하지 않는다
	if _get_treasure_pool([2, 3] if odds[0] == 0 else [1, 2, 3], tag != &"").size() < choices:
		_passed.clear()
	while offers.size() < choices:
		var id := _pick_treasure(_roll_grade(odds), tag != &"", odds[0] == 0)
		if id == &"":
			break
		offers.append({id = id, tag = tag if id == &"token" else &""})
	_shuffle(offers)
	_passed.assign(offers.map(func(o: Dictionary) -> StringName: return o.id))
	_token_seen = _token_seen or offers.any(func(o: Dictionary) -> bool: return o.id == &"token")
	_update()


## 그 등급들에서 지금 나올 수 있는 보물: 아직 없고, 바로 전에 거르지 않은 것. 증표는 켤 태그가 있으면 늘 들어간다.
func _get_treasure_pool(grades: Array, allow_token: bool) -> Array:
	return DataTables.treasures.keys().filter(func(id: StringName) -> bool:
		if not grades.has(DataTables.treasures[id].grade):
			return false
		return allow_token if id == &"token" else not treasures.has(id) and not _passed.has(id))


## 그 등급의 보물 하나. 다 나왔으면 다른 등급에서 찾는다.
func _pick_treasure(grade: int, allow_token: bool, no_common: bool) -> StringName:
	for g: int in [grade, 2, 3, 1] if no_common else [grade, 2, 1, 3]:
		var pool := _get_treasure_pool([g], allow_token).filter(func(id: StringName) -> bool:
			return not offers.any(func(o: Dictionary) -> bool: return o.id == id))
		if not pool.is_empty():
			return pool[rng.randi_range(0, pool.size() - 1)]
	return &""


## 증표의 태그: 배치된 태그 중 많이 모인 순서로 몇 개를 추려 무작위로 고른다. 이미 증표가 있으면 뺀다.
func _pick_token_tag() -> StringName:
	var pool: Array = DataTables.get_all_tags().filter(func(t: StringName) -> bool: return counts[t] > 0 and not tokens.has(t))
	_shuffle(pool)
	pool.sort_custom(func(a: StringName, b: StringName) -> bool: return counts[a] > counts[b])
	pool = pool.slice(0, DataTables.config_int(&"TokenTagPool"))
	return &"" if pool.is_empty() else pool[rng.randi_range(0, pool.size() - 1)]


static func get_treasure_name(offer: Dictionary) -> String:
	return "%s 증표" % offer.tag if offer.id == &"token" else DataTables.treasures[offer.id].name


## 가진 보물의 값. 없으면 0
func get_treasure_value(id: StringName) -> float:
	return DataTables.treasures[id].value if treasures.has(id) else 0.0


## 음양 수치에 보물을 더한 값. 규칙과 도움말이 같이 쓴다.
func get_harmony_config(key: StringName) -> float:
	return DataTables.config(key) + get_treasure_value(HARMONY_TREASURES.get(key, &""))


## 조건이 있는 보물이 지금 켜졌는가. 조건이 없으면 빈 글.
func get_treasure_status(id: StringName) -> String:
	match id:
		&"cheonma":
			return "켜짐 · +%d%%" % int(get_crown_atk()) if get_crown_atk() > 0.0 else "꺼짐 · 3단계 시너지 없음"
		&"cheonbuin":
			var filled := DataTables.ELEMENTS.filter(func(t: StringName) -> bool: return counts[t] > 0).size()
			return "켜짐" if filled == DataTables.ELEMENTS.size() else "꺼짐 · 오행 %d/%d" % [filled, DataTables.ELEMENTS.size()]
		&"cheomseongdae":
			var stars := get_field_pieces().filter(func(p: UnitPiece) -> bool: return p.star >= 3).size()
			return "켜짐 · 3성 %d개" % stars if stars > 0 else "꺼짐 · 3성 없음"
		&"swallow":
			return "켜짐" if has_setback else "꺼짐"
	return ""


## 보물 상점의 값. 등급이 높을수록 비싸다.
static func get_treasure_cost(offer: Dictionary) -> int:
	return DataTables.config_coins(StringName("TreasureCost%dSC" % DataTables.treasures[offer.id].grade))


## 보물 하나를 가진다. cost는 상점 구간에서만 낸다.
func take_treasure(index: int, cost: int = 0) -> bool:
	if index >= offers.size() or not _pay(cost):
		return false
	var offer := offers[index]
	log.add_treasure(offers, index)
	offers.clear()
	if offer.id == &"token":
		tokens.append(offer.tag)
	else:
		treasures.append(offer.id)
	if offer.id == &"wellwater":
		hp = mini(hp + int(DataTables.treasures[&"wellwater"].value), DataTables.config_int(&"MaxHp"))
	_update()
	return true


## 가진 보물 [{id, tag}]
func get_owned() -> Array[Dictionary]:
	var owned: Array[Dictionary] = []
	for id in treasures:
		owned.append({id = id, tag = &""})
	for tag in tokens:
		owned.append({id = &"token", tag = tag})
	return owned


## 아직 나오지 않은 이벤트부터 나온다.
func roll_event() -> StringName:
	if _events_left.is_empty():
		_events_left.assign(DataTables.events.keys())
	return _events_left.pop_at(rng.randi_range(0, _events_left.size() - 1))


func can_choose(event: StringName, choice: int) -> bool:
	var cost: int = DataTables.events[event].cost
	match event:
		&"bet":
			return coins >= cost
		&"shaman":
			return hp > cost and has_room()
		_:
			return choice == 0 or has_room()


## 이벤트 선택을 적용하고 결과 문장을 돌려준다.
func choose_event(event: StringName, choice: int) -> String:
	var info: Dictionary = DataTables.events[event]
	var text := ""
	match event:
		&"bet":
			coins -= info.cost
			if rng.randi_range(1, 100) <= info.chance:
				coins += info.gain
				text = "이겼다! %d엽전을 받았다." % info.gain
			else:
				text = "졌다. %d엽전을 잃었다." % info.cost
		&"shaman":
			hp -= info.cost
			var rare := pick_unit(2)
			text = "%s ★★ 이(가) 합류했다." % rare.name
			receive(rare, info.gain)
		&"shrine":
			if choice == 0:
				coins += info.gain
				text = "%d엽전을 주웠다." % info.gain
			else:
				var epic := pick_unit(3)
				text = "%s 이(가) 합류했다." % epic.name
				receive(epic, 1)
	_update()
	return text

#endregion


func _update() -> void:
	_refresh_tags()
	changed.emit()
