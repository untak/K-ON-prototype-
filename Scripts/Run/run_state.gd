class_name RunState
extends RefCounted

## 한 판의 상태와 규칙: 구간·생명력·엽전·상점·합성·시너지·음/양 칸·보물·이벤트.
## 화면을 모르는 순수 로직이라 헤드리스로 테스트할 수 있다.

signal changed
signal unit_placed(cell: int)
## 합성 방식 비교 시험용. 끄면 직접 겹쳐야 합성되고, 켜면 짝이 모이는 대로 합쳐진다. 앱을 켜 둔 동안 다음 판에도 이어진다.
static var auto_merge: bool = false

signal unit_merged(cell: int)
signal unit_moved(piece: UnitPiece)
signal unit_sold
signal leveled_up
## 켜진 단계가 올라갔다 (최고 단계면 tier == DataTables.get_top_tier)
signal tier_raised(tag: StringName, tier: int)
signal notice(text: String)

var mode: StringName
var segments: Array
var segment: int = 0
var log: RunLog
var rng := RandomNumberGenerator.new()

var hp: int
var coins: int
var level: int = 1
var experience: int = 0
var shop: Array[UnitRow] = []
var units: Dictionary[int, UnitPiece] = {}
var yang: Array[int] = []
var yin: Array[int] = []
## 목야유광의 눈빛으로 잠깐 음이 된 칸
var gaze: Array[int] = []
var treasures: Array[StringName] = []
var treasure_offers: Array[StringName] = []
var ribbon_tag: StringName
var in_battle: bool = false
## 목 시너지가 세는 지난 전투 수
var past_battles: int = 0
## 켜기로 고른 최고 단계 (최대 2개)
var chosen: Array[StringName] = []
var counts: Dictionary[StringName, int] = {}
var tiers: Dictionary[StringName, int] = {}

var _refund_used := false
var _upgrade_used := false
var _star_coins_used := false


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
		past_battles = DataTables.config_int(&"TrialPastBattles")
		for t in DataTables.trial_units:
			units[find_free_cell(t.unit)] = UnitPiece.new(t.unit, t.star)
	_fill_shop()
	_refresh_tags()


#region 구간

func get_segment() -> Dictionary:
	return segments[segment]


func get_battle() -> Dictionary:
	return DataTables.battles[get_segment().battle]


## 전투 준비 시간 시작: 엽전 지급, 음/양 칸 공개. 후반 체험의 첫 전투는 시작 엽전에 이미 들어 있다.
func begin_prep() -> void:
	if mode != &"TRIAL" or segment > 0:
		coins += DataTables.acts[get_battle().act].pay
		if treasures.has(&"purse"):
			coins += DataTables.coins(DataTables.treasures[&"purse"].value)
	_refund_used = false
	_upgrade_used = false
	_roll_tiles()
	_update()


func begin_battle() -> void:
	in_battle = true
	for piece: UnitPiece in units.values():
		piece.reset_battle()
		if treasures.has(&"bell"):
			piece.energy = DataTables.treasures[&"bell"].value
	if tiers[&"도깨비"] > 0:
		coins += DataTables.coins(get_tier_info(&"도깨비").a)
	_update()


## 전투 결과를 반영하고 잃은 생명력을 돌려준다.
func end_battle(result: Dictionary) -> int:
	in_battle = false
	gaze.clear()
	var act: Dictionary = DataTables.acts[get_battle().act]
	var lost := 0
	if not result.won:
		if result.overrun:
			lost = act.max_damage
		elif result.boss_alive:
			lost = act.boss_damage
		else:
			lost = ceili(float(result.left) / result.total * act.max_damage)
	hp = maxi(hp - lost, 0)
	past_battles += 1
	_gain_exp(DataTables.config_int(&"ExpPerBattle"))
	_fill_shop()
	_update()
	return lost


## 다음 구간으로 간다. 전투가 아닌 구간에는 음/양 칸이 없다.
func advance() -> void:
	segment += 1
	yang.clear()
	yin.clear()
	_update()


func is_last_segment() -> bool:
	return segment >= segments.size() - 1


func _roll_tiles() -> void:
	var order: Array[int] = []
	order.assign(range(TrackLayout.CELL_COUNT))
	_shuffle(order)
	var yang_count := DataTables.config_int(&"YangCount")
	if treasures.has(&"brush"):
		yang_count += int(DataTables.treasures[&"brush"].value)
	yang = order.slice(0, yang_count)
	yin = order.slice(yang_count, yang_count + DataTables.config_int(&"YinCount"))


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

func reroll_shop() -> bool:
	if not _pay(DataTables.config_coins(&"RerollCostSC")):
		return false
	log.rerolls += 1
	_fill_shop()
	_update()
	return true


## 다음 레벨까지 필요한 경험치. 0이면 최대 레벨.
func get_exp_needed() -> int:
	return DataTables.shop_odds[level - 1].exp


func buy_exp() -> bool:
	if get_exp_needed() == 0 or not _pay(DataTables.config_coins(&"ExpCostSC")):
		return false
	_gain_exp(DataTables.config_int(&"ExpGain"))
	_update()
	return true


func has_free_cell() -> bool:
	return units.size() < TrackLayout.CELL_COUNT


## 살 수 있는가. cell을 주면 그 칸에 놓을 수 있는지도 본다 (빈칸이거나, 겹치면 합성되는 1성).
func can_buy(slot: int, cell: int = -1) -> bool:
	var row := shop[slot]
	if row == null or coins < row.get_cost():
		return false
	if cell < 0:
		return has_free_cell() or (auto_merge and _find_twin(row, 1) >= 0)
	return not units.has(cell) or (units[cell].row == row and units[cell].star == 1)


## 기물을 사서 cell에 놓는다. 칸을 정하지 않으면 무작위 빈칸에 놓는다.
func buy(slot: int, cell: int = -1) -> bool:
	if not can_buy(slot, cell):
		return false
	var row := shop[slot]
	coins -= row.get_cost()
	shop[slot] = null
	log.add_buy(row)
	receive(row, 1, cell)
	return true


## 기물을 받아 놓는다. 칸을 고르지 않으면 무작위 빈칸(자동 합성이면 짝이 있는 칸)이고, 같은 기물이 있는 칸이면 합성한다.
func receive(row: UnitRow, star: int, cell: int = -1) -> void:
	var piece := UnitPiece.new(row, star)
	if cell < 0 and auto_merge:
		cell = _find_twin(row, star)
	if cell < 0:
		cell = find_free_cell(row)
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


## 먼저 놓인 같은 기물의 칸. 없으면 -1.
func _find_twin(row: UnitRow, star: int) -> int:
	var found := -1
	for cell in units:
		var piece := units[cell]
		if piece.row == row and piece.star == star and star < UnitRow.MAX_STAR and (found < 0 or piece.order < units[found].order):
			found = cell
	return found


## 자동 합성: 짝이 남지 않을 때까지, 먼저 놓인 쪽 자리에서 합친다.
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
		leveled_up.emit()
	if get_exp_needed() == 0:
		experience = 0


func _fill_shop() -> void:
	shop.clear()
	for i in DataTables.config_int(&"ShopSize"):
		var roll := rng.randi_range(1, 100)
		var grade := 1
		for odds: int in DataTables.shop_odds[level - 1].odds:
			if roll <= odds:
				break
			roll -= odds
			grade += 1
		shop.append(pick_unit(grade))


func pick_unit(grade: int) -> UnitRow:
	var pool: Array = DataTables.units_by_grade[grade]
	return pool[rng.randi_range(0, pool.size() - 1)]

#endregion


#region 배치 · 합성

## 무작위 빈칸. 사거리가 길에 닿지 않는 칸은 다른 빈칸이 없을 때만 고른다.
func find_free_cell(row: UnitRow) -> int:
	var free := range(TrackLayout.CELL_COUNT).filter(func(c: int) -> bool: return not units.has(c))
	var useful := free.filter(func(c: int) -> bool: return TrackLayout.can_reach_track(c, row.range_cells))
	if useful.is_empty():
		useful = free
	return -1 if useful.is_empty() else useful[rng.randi_range(0, useful.size() - 1)]


static func can_merge(a: UnitPiece, b: UnitPiece) -> bool:
	return a != b and a.star < UnitRow.MAX_STAR and a.is_same(b)


## 이 기물과 합성할 수 있는 짝이 보드에 있는가
func has_twin(piece: UnitPiece) -> bool:
	return units.values().any(func(p: UnitPiece) -> bool: return can_merge(p, piece))


## 기물을 끌어 놓았을 때: 같은 기물·같은 별이면 합성, 다른 기물이면 자리 교환, 빈칸이면 이동.
func move(from: int, to: int) -> void:
	if from == to or not units.has(from):
		return
	var moving := units[from]
	var other: UnitPiece = units.get(to)
	units.erase(from)
	if other != null and can_merge(moving, other):
		_merge(moving, to)
		_update()
		return
	units[to] = moving
	if other != null:
		units[from] = other
		unit_moved.emit(other)
	unit_moved.emit(moving)
	_update()


## piece를 cell의 기물과 합친다. 결과는 그 칸에 남고, 전투 중에 쌓은 기운과 강화는 먼저 놓인 쪽 것을 잇는다.
func _merge(piece: UnitPiece, cell: int) -> void:
	var kept := piece if piece.order < units[cell].order else units[cell]
	units[cell] = kept
	kept.star += 1
	kept.orbs = maxi(kept.orbs, int(kept.get_params().get(&"OrbStart", 0.0)))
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
	# 도깨비 6: 한 등급 높은 1성 기물이 따라온다
	if tiers[&"도깨비"] >= 2 and not _upgrade_used and kept.row.grade < 4 and has_free_cell():
		if rng.randf() * 100.0 < get_tier_info(&"도깨비").chance:
			_upgrade_used = true
			var gift := pick_unit(kept.row.grade + 1)
			notice.emit("도깨비의 선물: %s" % gift.name)
			receive(gift, 1)

#endregion


#region 시너지

func is_top_reached(tag: StringName) -> bool:
	return counts[tag] >= DataTables.synergies[tag].back().count


func get_tier_info(tag: StringName) -> Dictionary:
	return DataTables.synergies[tag][tiers[tag] - 1]


## 최고 단계를 켜거나 끈다. 전투 중에는 바꾸지 못한다.
func toggle_top(tag: StringName) -> bool:
	if in_battle or not is_top_reached(tag):
		return false
	if chosen.has(tag):
		chosen.erase(tag)
	elif chosen.size() < DataTables.config_int(&"TopTierLimit"):
		chosen.append(tag)
	else:
		return false
	_update()
	return true


## 별 등급만큼 세고, 같은 기물은 합쳐서 3까지만 인정한다.
func _refresh_tags() -> void:
	var stars: Dictionary[UnitRow, int] = {}
	for piece: UnitPiece in units.values():
		stars[piece.row] = mini(stars.get(piece.row, 0) + piece.star, UnitRow.MAX_STAR)
	for tag in DataTables.get_all_tags():
		var was_reached := is_top_reached(tag)
		counts[tag] = 0
		for row in stars:
			if row.has_tag(tag):
				counts[tag] += stars[row]
		if tag == ribbon_tag:
			counts[tag] += int(DataTables.treasures[&"ribbon"].value)
		if not is_top_reached(tag):
			chosen.erase(tag)
		elif not was_reached and not chosen.has(tag) and chosen.size() < DataTables.config_int(&"TopTierLimit"):
			chosen.append(tag)  # 새로 채운 최고 단계는 빈자리가 있으면 바로 켜진다
	var raised: Array[StringName] = []
	for tag in counts:
		var tier := 0
		for info: Dictionary in DataTables.synergies[tag]:
			if counts[tag] >= info.count:
				tier += 1
		if tier == DataTables.get_top_tier(tag) and not chosen.has(tag):
			tier -= 1
		if tier > tiers[tag]:
			raised.append(tag)
		tiers[tag] = tier
	for tag in raised:
		log.add_tier(tag, tiers[tag])
		tier_raised.emit(tag, tiers[tag])


## 최고 단계가 아군 전체에 걸리는 태그인가 (9단계만 그렇다)
static func is_for_all(tag: StringName, tier: int) -> bool:
	return tier == 3

#endregion


#region 음/양 칸 · 능력치

func is_yin_cell(cell: int) -> bool:
	return gaze.has(cell) or yin.has(cell)


func is_yang_cell(cell: int) -> bool:
	return yang.has(cell) and not gaze.has(cell)


func get_stats(cell: int) -> UnitStats:
	var piece := units[cell]
	var row := piece.row
	var p := piece.get_params()
	var s := UnitStats.new()
	s.base_atk = row.atk * piece.get_star_mult()
	s.aps = row.aps
	s.range_cells = row.range_cells
	s.targets = row.targets
	s.is_yin = is_yin_cell(cell)
	s.is_yang = is_yang_cell(cell)
	var near_shaman := false
	var yin_penalty := -DataTables.config(&"YinAtk")
	var guard := 0.0
	for near in TrackLayout.get_neighbors(cell):
		if not units.has(near):
			continue
		var other := units[near]
		var q := other.get_params()
		near_shaman = near_shaman or other.row.job == &"무당"
		guard = maxf(guard, q.get(&"YinGuardNear", 0.0))
		if s.is_yin and q.has(&"YinYangNear"):  # 황룡 옆의 음 칸은 양 효과도 낸다
			s.is_yang = true
			guard = 100.0
	if p.has(&"YinNoPenalty"):
		guard = 100.0
	if s.is_yang:
		s.atk_pct += DataTables.config(&"YangAtk")
		s.aps_pct += p.get(&"YangAps", 0.0)
		s.targets = maxi(s.targets, int(p.get(&"YangTargets", 0.0)))
	if s.is_yin:
		s.atk_pct -= yin_penalty * (1.0 - guard / 100.0)
		s.energy_mult += DataTables.config(&"YinEnergy") / 100.0 * p.get(&"YinEnergyMult", 1.0)
		s.targets = maxi(s.targets, int(p.get(&"YinTargets", 0.0)))
	for tag in tiers:
		if tiers[tag] > 0 and (row.has_tag(tag) or is_for_all(tag, tiers[tag])):
			s.effects[tag] = get_tier_info(tag)
	if tiers[&"무당"] > 0 and (near_shaman or is_for_all(&"무당", tiers[&"무당"])):
		s.atk_pct += get_tier_info(&"무당").a
		s.aps_pct += get_tier_info(&"무당").a
	if s.effects.has(&"도사"):
		s.atk_pct += s.effects[&"도사"].a
	if s.effects.has(&"목"):
		s.atk_pct += s.effects[&"목"].b * past_battles
	if s.effects.has(&"신궁"):
		s.range_cells += int(s.effects[&"신궁"].a)
	return s

#endregion


#region 보물 · 이벤트

func roll_treasures() -> void:
	treasure_offers.assign(DataTables.treasures.keys().filter(func(id: StringName) -> bool: return not treasures.has(id)))
	_shuffle(treasure_offers)
	treasure_offers = treasure_offers.slice(0, DataTables.config_int(&"TreasureChoices"))
	_update()


## 오방색 띠는 tag에 고른 오행을 넘긴다.
func buy_treasure(id: StringName, tag: StringName = &"") -> bool:
	if not treasure_offers.has(id) or not _pay(DataTables.config_coins(&"TreasureCostSC")):
		return false
	treasures.append(id)
	treasure_offers.clear()
	if id == &"ribbon":
		ribbon_tag = tag
	_update()
	return true


func roll_event() -> StringName:
	var ids := DataTables.events.keys()
	return ids[rng.randi_range(0, ids.size() - 1)]


func can_choose(event: StringName, choice: int) -> bool:
	var cost: int = DataTables.events[event].cost
	match event:
		&"bet":
			return coins >= cost
		&"shaman":
			return hp > cost and has_free_cell()
		_:
			return choice == 0 or has_free_cell()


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
