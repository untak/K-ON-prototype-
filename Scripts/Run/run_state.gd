class_name RunState
extends RefCounted

## 한 판의 상태와 규칙: 골드·레벨·상점·보드·명당·시너지. 화면을 모르는 순수 로직이라 헤드리스로 테스트할 수 있다.

signal changed
signal unit_placed(cell: int)
signal unit_merged(cell: int)
signal unit_sold
signal leveled_up

const SHOP_SIZE := 5
const START_GOLD := 8
const EXP_COST := 4
const EXP_GAIN := 4
const EXP_PER_BATTLE := 4
const TILE_REROLL_MAX := 3
const ENEMY_LIMIT := 100

var config: RunConfig
var layout: TrackLayout
var rng := RandomNumberGenerator.new()
var tile_roller := TileRoller.new()

var battle: int = 1
var gold: int = START_GOLD
var level: int = 1
var experience: int = 0
var shop: Array[UnitRow] = []
var units: Dictionary[int, UnitPiece] = {}
var tiles: Dictionary[int, TileRow] = {}
var rerolls_this_battle: int = 0
var tile_rerolls_left: int = TILE_REROLL_MAX


func _init(run_config: RunConfig, seed_value: int = 0) -> void:
	DataTables.load_all()
	config = run_config
	layout = TrackLayout.new(config.board == RunConfig.Board.DOUBLE)
	if seed_value != 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	_fill_shop()
	tiles = tile_roller.roll_battle(layout, rng, config.force_gold_tile)


#region 상점 · 경제

func get_reroll_cost() -> int:
	match config.reroll:
		RunConfig.Reroll.INCREASING:
			return 1 + rerolls_this_battle
		RunConfig.Reroll.FIXED_5:
			return 5
	return 1


func reroll_shop() -> bool:
	if not _pay(get_reroll_cost()):
		return false
	rerolls_this_battle += 1
	_fill_shop()
	changed.emit()
	return true


## 다음 레벨까지 필요한 경험치. 0이면 최대 레벨.
func get_exp_needed() -> int:
	return DataTables.shop_odds[level - 1].exp


func buy_exp() -> bool:
	if get_exp_needed() == 0 or not _pay(EXP_COST):
		return false
	_gain_exp(EXP_GAIN)
	changed.emit()
	return true


func can_buy(slot: int) -> bool:
	var row := shop[slot]
	return row != null and gold >= row.get_cost() and (units.size() < layout.cells.size() or _count_same(UnitPiece.new(row)) >= 2)


func buy(slot: int) -> bool:
	if not can_buy(slot):
		return false
	var piece := UnitPiece.new(shop[slot])
	gold -= piece.row.get_cost()
	shop[slot] = null
	var cell := find_free_cell(piece.row)
	if cell >= 0:
		units[cell] = piece
		unit_placed.emit(cell)
		_merge(piece)
	else:
		_merge(piece, true)
	changed.emit()
	return true


func sell(cell: int) -> void:
	gold += units[cell].get_sell_price()
	units.erase(cell)
	unit_sold.emit()
	changed.emit()


func add_gold(amount: int) -> void:
	gold += amount
	changed.emit()


func _pay(cost: int) -> bool:
	if gold < cost:
		return false
	gold -= cost
	return true


func _gain_exp(amount: int) -> void:
	experience += amount
	while get_exp_needed() > 0 and experience >= get_exp_needed():
		experience -= get_exp_needed()
		level += 1
		leveled_up.emit()
	if get_exp_needed() == 0:
		experience = 0


func _fill_shop() -> void:
	shop.clear()
	for i in SHOP_SIZE:
		var roll := rng.randi_range(1, 100)
		var grade := 1
		for odds: int in DataTables.shop_odds[level - 1].odds:
			if roll <= odds:
				break
			roll -= odds
			grade += 1
		var pool: Array = DataTables.units_by_grade[grade]
		shop.append(pool[rng.randi_range(0, pool.size() - 1)])

#endregion


#region 보드

## 새 기물이 놓일 빈칸: 트랙이 가장 많이 닿는 칸. 명당은 플레이어가 고르도록 마지막에 쓴다.
func find_free_cell(row: UnitRow) -> int:
	var fallback := -1
	for cell in layout.get_cells_by_coverage(row.range_units):
		if units.has(cell):
			continue
		if not tiles.has(cell):
			return cell
		if fallback < 0:
			fallback = cell
	return fallback


## 추천 배치 칸: 이 기물의 사거리로 트랙이 가장 많이 닿는 칸들
func get_recommended_cells(row: UnitRow, amount: int = 3) -> Array[int]:
	return layout.get_cells_by_coverage(row.range_units).slice(0, amount)


## 옮기거나, 다른 기물이 있으면 자리를 바꾼다.
func move(from: int, to: int) -> void:
	if from == to or not units.has(from):
		return
	var moving := units[from]
	units.erase(from)
	if units.has(to):
		units[from] = units[to]
	units[to] = moving
	changed.emit()


func _count_same(piece: UnitPiece) -> int:
	return units.values().filter(piece.is_same).size()


## 같은 기물 3개를 하나로. extra면 보드가 꽉 차서 손에 든 1개까지 셋으로 센다.
## 남는 자리는 명당에 있던 것 > 먼저 놓은 것 순서다.
func _merge(piece: UnitPiece, extra: bool = false) -> void:
	if piece.star >= UnitPiece.MAX_STAR:
		return
	var cells: Array[int] = []
	for cell in units:
		if units[cell].is_same(piece):
			cells.append(cell)
	if cells.size() + int(extra) < 3:
		return
	var keep := cells[0]
	for cell in cells:
		if tiles.has(cell):
			keep = cell
			break
	for cell in cells:
		if cell != keep:
			units.erase(cell)
	var merged := UnitPiece.new(piece.row, piece.star + 1)
	units[keep] = merged
	unit_merged.emit(keep)
	_merge(merged)


func reroll_tiles() -> bool:
	if tile_rerolls_left <= 0:
		return false
	tile_rerolls_left -= 1
	tiles = tile_roller.reroll(tiles, layout, rng)
	changed.emit()
	return true

#endregion


#region 시너지 · 전투 능력치

## 계보별 서로 다른 기물 수 (같은 기물을 여러 개 놓아도 1로 센다)
func get_lineage_counts() -> Dictionary[StringName, int]:
	var seen := {}
	var counts: Dictionary[StringName, int] = {}
	for piece: UnitPiece in units.values():
		if not seen.has(piece.row.id):
			seen[piece.row.id] = true
			counts[piece.row.lineage] = counts.get(piece.row.lineage, 0) + 1
	return counts


## 켜진 시너지 효과값. 같은 계보에서는 가장 높은 단계 하나만 적용된다.
func get_synergy(effect: StringName) -> int:
	var counts := get_lineage_counts()
	var best := 0
	for s in DataTables.synergies:
		if s.effect == effect and counts.get(s.lineage, 0) >= s.count:
			best = maxi(best, s.value)
	return best


## 시너지 + 명당 + 인접 버프를 합친 최종 능력치. 같은 종류의 %는 더한다.
func get_stats(cell: int) -> UnitStats:
	var piece := units[cell]
	var atk := get_synergy(&"ATK")
	var aps := get_synergy(&"APS")
	var range_units := piece.row.range_units
	if tiles.has(cell):
		atk += tiles[cell].atk
		aps += tiles[cell].aps
		range_units += tiles[cell].range_units
	for near in layout.get_neighbors(cell):
		if units.has(near):
			atk += units[near].row.aura_atk * units[near].star
			aps += units[near].row.aura_aps * units[near].star
		if tiles.has(near) and tiles[near].aura:
			aps += tiles[near].aps
			range_units += tiles[near].range_units
	return UnitStats.new(piece, atk, aps, range_units)

#endregion


## 전투에서 이겼을 때: 경험치, 상점 무료 새로고침, 명당 위치 갱신
func finish_battle() -> void:
	battle += 1
	rerolls_this_battle = 0
	tile_rerolls_left = TILE_REROLL_MAX
	_gain_exp(EXP_PER_BATTLE)
	_fill_shop()
	tiles = tile_roller.roll_battle(layout, rng, config.force_gold_tile)
	changed.emit()


#region 전투 재시작

func make_snapshot() -> Dictionary:
	return {gold = gold, level = level, experience = experience, shop = shop.duplicate(), units = units.duplicate(),
		tiles = tiles.duplicate(), rerolls = rerolls_this_battle, tile_rerolls = tile_rerolls_left}


func restore_snapshot(s: Dictionary) -> void:
	gold = s.gold
	level = s.level
	experience = s.experience
	shop = s.shop.duplicate()
	units = s.units.duplicate()
	tiles = s.tiles.duplicate()
	rerolls_this_battle = s.rerolls
	tile_rerolls_left = s.tile_rerolls
	changed.emit()

#endregion
