class_name Harmony
extends RefCounted

## 음양 조화. 음·양 칸에 잠깐 서면 그 기운을 머금고, 머금은 채 반대 칸에 닿으면 강해진 스킬을 사거리와 상관없이 바로 쓴다.
## 쓴 칸은 사라졌다가 다른 자리에 생긴다. 그래서 같은 두 칸을 오가지 못하고 매번 새로 판단한다.
## 음과 양을 머금은 두 기물을 맞바꾸면 한 번에 둘 다 터지고, 새로 생긴 칸이 기운을 머금은 기물 밑이면 저절로 이어진다.
## 조화마다 아군 전체의 공격력이 그 전투 동안 오르고, 조화가 쌓이면 태극: 아군 모두가 더 센 스킬을 한꺼번에 쓴다.

## 이번 전투의 조화 수
var count: int
var taegeuks: int
## 태극까지 쌓인 수
var gauge: int

var _battle: WeakRef
## 다시 생길 칸 [{kind, left, avoid}]
var _returning: Array[Dictionary] = []
var _told: int = 0


func _init(battle: BattleManager) -> void:
	_battle = weakref(battle)


func reset() -> void:
	count = 0
	taegeuks = 0
	gauge = 0
	_returning.clear()


static func get_opposite(kind: StringName) -> StringName:
	return &"음" if kind == &"양" else &"양"


## 이번 전투에서 조화로 오른 아군 전체 공격력(%)
func get_atk() -> float:
	return count * DataTables.config(&"HarmonyAtk")


func step(delta: float) -> void:
	var battle: BattleManager = _battle.get_ref()
	var state := battle.state
	for tile: Dictionary in _returning.duplicate():
		tile.left -= delta
		if tile.left <= 0.0:
			_returning.erase(tile)
			state.add_tile(tile.kind, tile.avoid)
	for cell: int in battle.stats.keys():
		if battle.stats.has(cell):
			_step_piece(battle, cell, state.units[cell], delta)


func _step_piece(battle: BattleManager, cell: int, piece: UnitPiece, delta: float) -> void:
	var kind := battle.state.get_tile(cell)
	if piece.charge != &"":
		if kind == get_opposite(piece.charge):
			_trigger(battle, cell, piece, kind)
		return
	if kind != piece.absorb_kind:
		piece.absorb_kind = kind
		piece.absorb = 0.0
	if kind == &"":
		return
	piece.absorb += delta
	if piece.absorb < DataTables.config(&"ChargeSeconds"):
		return
	piece.charge = kind
	piece.absorb_kind = &""
	if battle.fx != null:
		battle.fx.charged(cell, kind)
		if _told < 2:  # 처음 두 번은 다음에 할 일을 알려 준다
			_told += 1
			battle.state.notice.emit("%s 기운을 머금었다. %s 칸으로 옮기자" % [kind, get_opposite(kind)])


## 때릴 적이 없으면 기운을 아껴 두고 다음에 다시 본다.
func _trigger(battle: BattleManager, cell: int, piece: UnitPiece, kind: StringName) -> void:
	if not SkillCaster.cast(battle, cell, piece, DataTables.config(&"HarmonyPower")):
		return
	piece.charge = &""
	piece.absorb = 0.0
	count += 1
	gauge += 1
	if battle.fx != null:
		battle.fx.harmony(cell, gauge)
	if battle.state.use_tile(cell):
		_returning.append({kind = kind, left = DataTables.config(&"TileReturn"), avoid = cell})
	if gauge >= DataTables.config_int(&"TaegeukCount"):
		_burst(battle)


func _burst(battle: BattleManager) -> void:
	gauge = 0
	taegeuks += 1
	if battle.fx != null:
		battle.fx.taegeuk()
	for cell: int in battle.stats.keys():
		if battle.stats.has(cell):
			SkillCaster.cast(battle, cell, battle.state.units[cell], DataTables.config(&"TaegeukPower"))
