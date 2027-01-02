class_name SkillCaster
extends RefCounted

## 스킬 30종 (정적 함수만). 기물마다 따로 짜지 않고 Unit.csv의 Params에 적힌 키를 읽어 조합한다.
##
## 피해      Count 대상 수 / Mult 배 / Repeat 반복 / TopHp 체력이 가장 높은 적(보스 우선) / FoxMult 여우에게 추가
##           LowHp·LowHpMult 체력 낮으면 추가 / RootMult 속박 중이면 추가 / BurnBossMult 화상 중인 보스면 추가
##           Splash·SplashRadius·SplashCount 주변에 나눠 주는 피해(%) / Bounce 앞 대상에서 가까운 적으로 튕김
## 상태      Knock 밀침(칸) / Weaken 약화 / Slow·SlowSec / Burn·BurnSec / Stun / Root / Freeze (초)
## 아군      Haste·HasteSec·HasteNear(0 자신, 1 인접, 2 둘 다) / NearEnergy·YinNearEnergy(음의 자리 아군에게 더) / AuraBurn·AuraBurnSec / EndEnergy / Rain(초)·RainPct 비
## 젯부기    BellEnergy 요령 / KnifeCount·KnifeMult 신칼 / BoardAtk·BoardSec 산판 / CycleAll 셋을 한꺼번에
## 장판      PuddleSec·Puddles·PuddleRadius / FloorSec·FloorMult·FloorRadius

const BOUNCE_REACH := 3.0
const PUDDLE_RADIUS := 0.6


## 쓸 대상이 없으면 false를 돌려주고 기운을 아낀다. boost는 위력(배), anywhere면 사거리를 보지 않는다 (조화와 태극).
static func cast(battle: BattleManager, cell: int, piece: UnitPiece, boost: float = 1.0, anywhere: bool = false) -> bool:
	var p := piece.get_params()
	var s := battle.stats[cell]
	if p.has(&"BellEnergy"):
		var used := _cast_tools(battle, cell, piece, p, boost, anywhere)
		if used:
			_grow(s, piece)
		return used
	var targets: Array[EnemyUnit] = []
	if p.has(&"Count"):
		targets = _pick(battle, cell, piece, p, _get_reach(battle, cell, anywhere))
		if targets.is_empty():
			return false
	elif battle.enemies.is_empty():
		return false
	var power: float = boost * (p.get(&"YangSkill", 1.0) if s.is_yang else 1.0) * (1.0 + s.skill_pct / 100.0)
	if p.has(&"Rain") and not battle.rain(p[&"Rain"], p[&"RainPct"] * battle.get_bless(piece) * power):
		return false
	if battle.fx != null:
		battle.fx.skill(cell, piece, targets)
	if p.has(&"PuddleSec"):
		for i in mini(int(p[&"Puddles"]), targets.size()):
			battle.add_zone({pos = targets[i].position, radius = p.get(&"PuddleRadius", PUDDLE_RADIUS) * TrackLayout.CELL, left = p[&"PuddleSec"], mult = p[&"Mult"] * power, piece = piece,
				max_hits = int(p[&"Count"]), slow = p[&"Slow"], slow_sec = p[&"SlowSec"], fx = &"mud" if piece.row.element == &"토" else &"puddle"})
	else:
		for i in int(p.get(&"Repeat", 1.0)):
			for target in targets:
				_hit(battle, cell, piece, target, p, power)
	if p.has(&"FloorSec"):
		battle.add_zone({pos = targets[0].position, radius = p[&"FloorRadius"] * TrackLayout.CELL, left = p[&"FloorSec"], mult = p[&"FloorMult"] * power, piece = piece, tick = 0.0, fx = &"fire_floor"})
	_support(battle, cell, piece, p, power)
	_grow(s, piece)
	return true


static func _is_on_yin(battle: BattleManager, ally: UnitPiece) -> bool:
	var cell: Variant = battle.state.units.find_key(ally)
	return cell != null and battle.stats.has(cell) and battle.stats[cell].is_yin


## 목: 스킬을 쓸 때마다 이번 전투 동안 자란다.
static func _grow(s: UnitStats, piece: UnitPiece) -> void:
	if s.effects.has(&"목"):
		piece.growth = minf(piece.growth + s.effects[&"목"].b, s.effects[&"목"].b * s.effects[&"목"].c)


## 젯부기 삼형제: 요령(기운) -> 신칼(피해) -> 산판(공격력)을 차례로 쓴다. 3성은 한꺼번에.
static func _cast_tools(battle: BattleManager, cell: int, piece: UnitPiece, p: Dictionary, boost: float, anywhere: bool) -> bool:
	var tools: Array = [0, 1, 2] if p.has(&"CycleAll") else [piece.tool_next]
	var targets: Array[EnemyUnit] = []
	if tools.has(1):
		targets = battle.get_targets(TrackLayout.cells[cell], _get_reach(battle, cell, anywhere), int(p[&"KnifeCount"]))
	if battle.enemies.is_empty() or (tools == [1] and targets.is_empty()):
		return false
	piece.tool_next = (piece.tool_next + 1) % 3
	if battle.fx != null:
		battle.fx.skill(cell, piece, targets)
	for target in targets:
		battle.hit(cell, piece, target, p[&"KnifeMult"] * boost, true)
	for ally in battle.get_near(cell):
		if tools.has(0):
			ally.add_energy(p[&"BellEnergy"] * boost)
		if tools.has(2):
			ally.add_atk_buff(piece.row.id, p[&"BoardAtk"] * boost, p[&"BoardSec"])
	return true


static func _get_reach(battle: BattleManager, cell: int, anywhere: bool) -> float:
	return INF if anywhere else battle.stats[cell].get_reach()


static func _pick(battle: BattleManager, cell: int, piece: UnitPiece, p: Dictionary, reach: float) -> Array[EnemyUnit]:
	var at := TrackLayout.cells[cell]
	var count := int(p[&"Count"]) + piece.orbs
	if p.has(&"PuddleSec"):
		count = int(p[&"Puddles"])
	var found := battle.get_targets(at, reach, 999)
	if p.has(&"BurnOnly"):
		found.assign(found.filter(func(e: EnemyUnit) -> bool: return e.burn_left > 0.0))
	if p.has(&"LowOnly"):
		found.assign(found.filter(func(e: EnemyUnit) -> bool: return e.hp / e.max_hp * 100.0 <= p[&"LowOnly"]))
	if p.has(&"TopHp"):
		found.sort_custom(func(a: EnemyUnit, b: EnemyUnit) -> bool: return a.hp > b.hp if a.is_boss == b.is_boss else a.is_boss)
	elif p.has(&"Bounce") and not found.is_empty():
		return _chain(battle, found[0], count)
	return found.slice(0, count)


## 첫 대상에서 가까운 적으로 옮겨 간다.
static func _chain(battle: BattleManager, first: EnemyUnit, count: int) -> Array[EnemyUnit]:
	var chain: Array[EnemyUnit] = [first]
	while chain.size() < count:
		var last := chain.back() as EnemyUnit
		var best: EnemyUnit = null
		for enemy in battle.get_targets(last.position, BOUNCE_REACH * TrackLayout.CELL, 999):
			if not chain.has(enemy) and (best == null or enemy.position.distance_squared_to(last.position) < best.position.distance_squared_to(last.position)):
				best = enemy
		if best == null:
			break
		chain.append(best)
	return chain


static func _hit(battle: BattleManager, cell: int, piece: UnitPiece, target: EnemyUnit, p: Dictionary, power: float) -> void:
	if target.is_dead:
		return
	var mult: float = p[&"Mult"] * power
	if p.has(&"LowHp") and target.hp / target.max_hp * 100.0 <= p[&"LowHp"]:
		mult *= p[&"LowHpMult"]
	if p.has(&"BurnBossMult") and target.is_boss and target.burn_left > 0.0:
		mult *= p[&"BurnBossMult"]
	if p.has(&"RootMult") and target.hold == &"ROOT":
		mult *= p[&"RootMult"]
	if p.has(&"Judge") and not target.is_boss and target.hp / target.max_hp * 100.0 <= p[&"Judge"]:
		battle.execute(piece, target)
		return
	if p.has(&"Vuln"):
		target.apply_vuln(p[&"Vuln"], p[&"VulnSec"])
	if p.has(&"Steal"):
		target.stolen = true
	var around: Array[EnemyUnit] = []
	if p.has(&"Splash"):
		around = battle.get_targets(target.position, p[&"SplashRadius"] * TrackLayout.CELL, int(p[&"SplashCount"]) + 1)
		around.erase(target)
	battle.hit(cell, piece, target, mult, true)
	for enemy in around.slice(0, int(p.get(&"SplashCount", 0.0))):
		battle.hit(cell, piece, enemy, mult * p[&"Splash"] / 100.0, true)
	if target.is_dead:
		return
	if p.has(&"Weaken"):
		target.apply_weaken()
	if p.has(&"Knock"):
		target.knock_back(p[&"Knock"])
	if p.has(&"Slow"):
		target.apply_slow(p[&"Slow"], p[&"SlowSec"])
	if p.has(&"Burn"):
		target.apply_burn(p[&"Burn"], p[&"BurnSec"], piece.row.id)
	for kind: StringName in [&"Stun", &"Root", &"Freeze"]:
		if p.has(kind):
			target.apply_hold(StringName(String(kind).to_upper()), p[kind])


static func _support(battle: BattleManager, cell: int, piece: UnitPiece, p: Dictionary, power: float) -> void:
	piece.atk_bonus += p.get(&"SkillAtk", 0.0)
	var near := battle.get_near(cell)
	var bless := battle.get_bless(piece)
	if p.has(&"Haste"):
		var who := int(p.get(&"HasteNear", 0.0))
		if who != 1:
			piece.add_haste(piece.row.id, p[&"Haste"] * bless, p[&"HasteSec"])
		if who > 0:
			for ally in near:
				ally.add_haste(piece.row.id, p[&"Haste"] * bless * (power if who == 1 else 1.0), p[&"HasteSec"])
	if p.has(&"EndEnergy"):
		piece.end_energy_left = p[&"HasteSec"]
	for ally in near:
		if p.has(&"NearEnergy"):
			var extra: float = p.get(&"YinNearEnergy", 0.0) if _is_on_yin(battle, ally) else 0.0
			ally.add_energy((p[&"NearEnergy"] + extra) * bless * power)
		if p.has(&"AuraBurn"):
			ally.aura_burn_pct = p[&"AuraBurn"] * power
			ally.aura_burn_by = piece.row.id
			ally.aura_burn_left = p[&"AuraBurnSec"]
