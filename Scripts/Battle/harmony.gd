class_name Harmony
extends RefCounted

## 음양 조화. 음·양의 자리에 잠깐 서면 그 기운을 머금고, 머금은 채 반대 자리에 닿으면 스킬을 사거리와 상관없이 바로 쓴다.
## 쓴 칸은 사라졌다가 다른 자리에 생긴다. 그래서 같은 두 칸을 오가지 못하고 매번 새로 판단한다.
## 음과 양을 머금은 두 기물을 맞바꾸면 한 번에 둘 다 터지고 게이지가 하나 더 쌓인다. 새로 생긴 칸이 기운을 머금은 기물 밑이면 저절로 이어진다.
## 조화마다 아군 전체의 공격력이 그 전투 동안 오르고(상한 있음), 게이지가 차면 태극: 아군 모두가 더 센 스킬을 한꺼번에 쓴다. 태극은 전투마다 횟수가 정해져 있다.

## 이번 전투의 조화 수
var count: int
var taegeuks: int
## 태극까지 쌓인 수. 이번 전투의 태극을 다 쓰면 더 쌓이지 않는다
var gauge: int
## 음양의 조화 각성 {TaegeukCount, TaegeukMult}. 비어 있으면 각성 전
var awake: Dictionary[StringName, float] = {}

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
	awake = {}
	_returning.clear()


static func get_opposite(kind: StringName) -> StringName:
	return &"음" if kind == &"양" else &"양"


## 보물까지 더한 음양 수치
func _get_config(key: StringName) -> float:
	return (_battle.get_ref() as BattleManager).state.get_harmony_config(key)


## 이번 전투에서 조화로 오른 아군 전체 공격력(%)
func get_atk() -> float:
	return mini(count, int(_get_config(&"HarmonyAtkMax"))) * DataTables.config(&"HarmonyAtk")


## 이번 전투의 태극을 다 썼는가
func is_spent() -> bool:
	return awake.is_empty() and taegeuks >= int(_get_config(&"TaegeukMax"))


## 태극에 필요한 게이지
func get_need() -> int:
	return int(awake.get(&"TaegeukCount", DataTables.config(&"TaegeukCount")))


## 태극으로 쓰는 스킬의 위력(배)
func get_power() -> float:
	return DataTables.config(&"TaegeukPower") * awake.get(&"TaegeukMult", 1.0)


func step(delta: float) -> void:
	var battle: BattleManager = _battle.get_ref()
	var state := battle.state
	for tile: Dictionary in _returning.duplicate():
		tile.left -= delta
		if tile.left <= 0.0:
			_returning.erase(tile)
			state.add_tile(tile.kind, tile.avoid)
	var before := count
	for cell: int in battle.stats.keys():
		if battle.stats.has(cell):
			_step_piece(battle, cell, state.units[cell], delta)
	if is_spent():
		return
	gauge += count - before
	if count - before >= 2:
		var bonus := int(_get_config(&"SwapBonus"))
		gauge += bonus
		if battle.fx != null:
			battle.fx.swap_bonus(bonus)
	# 태극은 아까우니 때릴 적이 있을 때 터뜨린다
	if gauge >= get_need() and battle.enemies.any(func(e: EnemyUnit) -> bool: return not e.is_dead):
		_burst(battle)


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
	piece.absorb += delta / _get_config(&"ChargeSeconds")
	if piece.absorb < 1.0:
		return
	piece.charge = kind
	piece.absorb_kind = &""
	if battle.fx != null:
		battle.fx.charged(cell, kind)
		if _told < 2:  # 처음 두 번은 다음에 할 일을 알려 준다
			_told += 1
			battle.state.notice.emit("%s 기운을 머금었다. %s의 자리로 옮기자" % [kind, get_opposite(kind)])


## 때릴 적이 없으면 기운을 아껴 두고 다음에 다시 본다.
func _trigger(battle: BattleManager, cell: int, piece: UnitPiece, kind: StringName) -> void:
	if not SkillCaster.cast(battle, cell, piece, DataTables.config(&"HarmonyPower"), true):
		return
	piece.charge = &""
	piece.absorb = 0.0
	count += 1
	if battle.fx != null:
		battle.fx.harmony(cell, count)
	if battle.state.use_tile(cell):
		_returning.append({kind = kind, left = _get_config(&"TileReturn"), avoid = cell})


func _burst(battle: BattleManager) -> void:
	gauge = 0
	taegeuks += 1
	if battle.fx != null:
		battle.fx.taegeuk()
	for cell: int in battle.stats.keys():
		if battle.stats.has(cell):
			SkillCaster.cast(battle, cell, battle.state.units[cell], get_power(), true)
