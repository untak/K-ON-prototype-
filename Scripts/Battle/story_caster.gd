class_name StoryCaster
extends RefCounted

## 설화의 효과 (정적 함수만). 모인 기물이 저마다 자기 공격력으로 모든 적을 때리므로 별과 시너지가 그대로 실린다.
##
## Story.csv Params: Mult 각자의 피해(배) / Push·BossPush 되돌림(칸) / Exec 처형 체력(%) / Stun·Freeze (초)
##                   Slow·SlowSec / Burn·BurnSec / Weaken (초) / Haste·HasteSec·Energy 아군 모두


static func cast(battle: BattleManager, id: StringName) -> void:
	var info: Dictionary = DataTables.stories[id]
	var p: Dictionary[StringName, float] = info.params
	if p.has(&"TaegeukCount"):  # 때리지 않고 태극을 각성시킨다
		battle.harmony.awake = p
		return
	var cells := get_members(battle.state, id)
	var first := battle.state.units[cells[0]]
	for enemy: EnemyUnit in battle.enemies.duplicate():
		for cell in cells:
			battle.hit(cell, battle.state.units[cell], enemy, p[&"Mult"], true)
		if not enemy.is_dead:
			_apply(battle, enemy, p, first.row.id)
	for piece in battle.state.get_field_pieces():
		if p.has(&"Haste"):
			piece.add_haste(id, p[&"Haste"], p[&"HasteSec"])
		piece.add_energy(p.get(&"Energy", 0.0))


## 설화에 드는 배치 칸들. 같은 기물이 여럿이면 별이 가장 높은 하나만 든다.
static func get_members(state: RunState, id: StringName) -> Array[int]:
	var best: Dictionary[UnitRow, int] = {}
	for cell in state.units:
		var piece := state.units[cell]
		if TrackLayout.is_bench(cell) or not DataTables.stories[id].units.has(piece.row):
			continue
		if not best.has(piece.row) or state.units[best[piece.row]].star < piece.star:
			best[piece.row] = cell
	return best.values()


static func _apply(battle: BattleManager, enemy: EnemyUnit, p: Dictionary[StringName, float], by: StringName) -> void:
	if not enemy.is_boss and enemy.hp / enemy.max_hp * 100.0 <= p.get(&"Exec", 0.0):
		battle.meter.add(by, DamageMeter.Kind.EFFECT, enemy.take_damage(enemy.hp))
		if battle.fx != null:
			battle.fx.execute(enemy)
		return
	enemy.push(p.get(&"BossPush" if enemy.is_boss else &"Push", 0.0))
	if p.has(&"Weaken"):
		enemy.apply_weaken(p[&"Weaken"])
	if p.has(&"Slow"):
		enemy.apply_slow(p[&"Slow"], p[&"SlowSec"])
	if p.has(&"Burn"):
		enemy.apply_burn(p[&"Burn"], p[&"BurnSec"], by)
	for kind: StringName in [&"Stun", &"Freeze"]:
		if p.has(kind):
			enemy.apply_hold(StringName(String(kind).to_upper()), p[kind])
