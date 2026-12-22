class_name TileRoller
extends RefCounted

## 특수 타일(명당) 배치와 황금 타일 천장 확률.
##
## 전투마다 TILES_PER_BATTLE개를 새로 놓는다. 하나를 놓을 때마다 황금 판정을 하고, 실패하면 확률이 +0.25%p 오른다.
## 전투당 2개로 두면 1스테이지(5전투 = 판정 10번)에 한 번 이상 뜰 확률이 기획서의 27%와 맞는다.
## 새로고침으로 놓는 타일은 황금 판정을 하지 않고, 이미 뜬 황금 타일은 새로고침해도 남는다.

const TILES_PER_BATTLE := 2
const GOLD_BASE := 2.0
const GOLD_STEP := 0.25

var gold_chance: float = GOLD_BASE


func roll_battle(layout: TrackLayout, rng: RandomNumberGenerator, force_gold: bool) -> Dictionary[int, TileRow]:
	var result: Dictionary[int, TileRow] = {}
	for i in TILES_PER_BATTLE:
		var tile: TileRow = null
		if _roll_gold(rng) or (force_gold and i == 0):
			tile = DataTables.tiles[TileRow.GOLD_ID]
		_place(result, layout, rng, i, tile)
	return result


func reroll(current: Dictionary[int, TileRow], layout: TrackLayout, rng: RandomNumberGenerator) -> Dictionary[int, TileRow]:
	var result: Dictionary[int, TileRow] = {}
	for cell in current:
		if current[cell].is_gold():
			result[cell] = current[cell]
	for i in range(result.size(), TILES_PER_BATTLE):
		_place(result, layout, rng, i, null)
	return result


func _roll_gold(rng: RandomNumberGenerator) -> bool:
	if rng.randf() * 100.0 < gold_chance:
		gold_chance = GOLD_BASE
		return true
	gold_chance += GOLD_STEP
	return false


## 짝수 번째는 트랙이 많이 닿는 자리, 홀수 번째는 적게 닿는 자리에 놓아 효율을 섞는다.
func _place(result: Dictionary[int, TileRow], layout: TrackLayout, rng: RandomNumberGenerator, index: int, tile: TileRow) -> void:
	var cells := layout.get_cells_by_coverage(24)
	var half := cells.size() / 2
	var side: Array[int] = cells.slice(0, half) if index % 2 == 0 else cells.slice(half)
	side = side.filter(func(cell: int) -> bool: return not result.has(cell))
	if tile == null:
		var kinds := DataTables.tiles.values().filter(func(t: TileRow) -> bool: return not t.is_gold() and not result.values().has(t))
		tile = kinds[rng.randi_range(0, kinds.size() - 1)]
	result[side[rng.randi_range(0, side.size() - 1)]] = tile
