class_name Harmony
extends RefCounted

## 음양 조화. 음·양의 자리에 잠깐 서면 그 기운을 머금고(쓸 때까지 남는다), 머금은 채 반대 자리에 닿으면 스킬을 사거리와 상관없이 바로 쓴다.
## 조화는 웨이브마다 기회를 받아야 터진다. 못 쓴 기회는 정해진 수까지만 다음 웨이브로 넘어간다. 옮기는 것 자체는 막지 않는다.
## 음과 양을 머금은 두 기물을 맞바꾸면 한 번에 둘 다 터지고 기회는 하나만 쓴다.
## 조화마다 아군 전체의 공격력이 그 전투 동안 오르고(상한 있음), 게이지가 차면 태극: 아군 모두가 더 센 스킬을 한꺼번에 쓴다. 태극은 전투마다 횟수가 정해져 있다.

## 이번 전투의 조화 수
var count: int
var taegeuks: int
## 태극까지 쌓인 수. 이번 전투의 태극을 다 쓰면 더 쌓이지 않는다
var gauge: int
## 지금 쓸 수 있는 조화 기회
var chances: int:
	get:
		return (_battle.get_ref() as BattleManager).state.harmony_chances
	set(value):
		(_battle.get_ref() as BattleManager).state.harmony_chances = value
## 음양의 조화 각성 {TaegeukCount, TaegeukMult, PerWave}. 비어 있으면 각성 전
var awake: Dictionary[StringName, float] = {}

var _battle: WeakRef
var _told: int = 0


func _init(battle: BattleManager) -> void:
	_battle = weakref(battle)


func reset() -> void:
	count = 0
	taegeuks = 0
	gauge = 0
	awake = {}
	if _battle.get_ref().state != null:
		chances = 0


func get_per_wave() -> int:
	return int(awake.get(&"PerWave", DataTables.config(&"HarmonyPerWave")))


## 모아 둘 수 있는 기회
func get_stock_max() -> int:
	return maxi(int(_get_config(&"HarmonyStockMax")), get_per_wave())


func start_wave() -> void:
	chances = mini(chances + get_per_wave(), get_stock_max())


## 음양의 조화 각성. 이번 웨이브의 기회가 늘어난 만큼 바로 받는다.
func awaken(params: Dictionary[StringName, float]) -> void:
	var before := get_per_wave()
	awake = params
	chances = mini(chances + get_per_wave() - before, get_stock_max())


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
	return int(awake.get(&"TaegeukCount", _get_config(&"TaegeukCount")))


## 태극으로 쓰는 스킬의 위력(배)
func get_power() -> float:
	return DataTables.config(&"TaegeukPower") * awake.get(&"TaegeukMult", 1.0)


func step(delta: float) -> void:
	var battle: BattleManager = _battle.get_ref()
	var state := battle.state
	var can := chances > 0
	var fired := 0
	for cell: int in battle.stats.keys():
		if battle.stats.has(cell):
			fired += int(_step_piece(battle, cell, state.units[cell], delta, can))
	if fired > 0:
		chances -= 1
		count += 1
	if is_spent():
		return
	if fired > 0:
		gauge += 1
		var bonus := int(_get_config(&"SwapBonus"))
		if fired >= 2 and bonus > 0:
			gauge += bonus
			if battle.fx != null:
				battle.fx.swap_bonus(bonus)
	# 태극은 아까우니 때릴 적이 있을 때 터뜨린다
	if gauge >= get_need() and battle.enemies.any(func(e: EnemyUnit) -> bool: return not e.is_dead):
		_burst(battle)


## 조화가 터졌으면 true. can이 아니면 머금기만 한다.
func _step_piece(battle: BattleManager, cell: int, piece: UnitPiece, delta: float, can: bool) -> bool:
	var kind := battle.state.get_tile(cell)
	if piece.charge != &"":
		return can and kind == get_opposite(piece.charge) and _trigger(battle, cell, piece)
	if kind != piece.absorb_kind:
		piece.absorb_kind = kind
		piece.absorb = 0.0
	if kind == &"":
		return false
	piece.absorb += delta / _get_config(&"ChargeSeconds")
	if piece.absorb < 1.0:
		return false
	piece.charge = kind
	piece.absorb_kind = &""
	if battle.fx != null:
		battle.fx.charged(cell, kind)
		if _told < 2:  # 처음 두 번은 다음에 할 일을 알려 준다
			_told += 1
			battle.state.notice.emit("%s 기운을 머금었다. %s의 자리로 옮기자" % [kind, get_opposite(kind)])
	return false


## 때릴 적이 없으면 기운과 기회를 아껴 두고 다음에 다시 본다.
func _trigger(battle: BattleManager, cell: int, piece: UnitPiece) -> bool:
	if not SkillCaster.cast(battle, cell, piece, DataTables.config(&"HarmonyPower"), true):
		return false
	piece.charge = &""
	piece.absorb = 0.0
	if battle.fx != null:
		battle.fx.harmony(cell, count + 1)
	battle.state.use_gaze(cell)
	return true


func _burst(battle: BattleManager) -> void:
	gauge = 0
	taegeuks += 1
	if battle.fx != null:
		battle.fx.taegeuk()
	for cell: int in battle.stats.keys():
		if battle.stats.has(cell):
			SkillCaster.cast(battle, cell, battle.state.units[cell], get_power(), true)
