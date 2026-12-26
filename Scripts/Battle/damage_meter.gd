class_name DamageMeter
extends RefCounted

## 기물 종류별 피해량. 적이 실제로 잃은 체력만 센다(남은 체력을 넘긴 피해는 빼서, 합계가 적이 잃은 체력과 같다).
## 같은 기물은 여러 개여도 한 줄로 합친다. 그래야 전투 중에 합성하거나 팔아도 기록이 남는다.

enum Kind { BASIC, SKILL, EFFECT }

## 기물 id -> {row, star(가장 높았던 별), amounts(Kind 순서)}
var entries: Dictionary[StringName, Dictionary] = {}


## 피해를 주지 않는 기물도 0으로 보이도록 싸우는 기물을 올려 둔다.
func join(row: UnitRow, star: int) -> void:
	var entry: Dictionary = entries.get_or_add(row.id, {row = row, star = star, amounts = [0.0, 0.0, 0.0]})
	entry.star = maxi(entry.star, star)


func add(id: StringName, kind: Kind, amount: float) -> void:
	if entries.has(id):
		entries[id].amounts[kind] += amount


func absorb(other: DamageMeter) -> void:
	for id in other.entries:
		var entry := other.entries[id]
		join(entry.row, entry.star)
		for kind: Kind in Kind.values():
			add(id, kind, entry.amounts[kind])


static func get_sum(entry: Dictionary) -> float:
	return entry.amounts[Kind.BASIC] + entry.amounts[Kind.SKILL] + entry.amounts[Kind.EFFECT]


func get_total() -> float:
	var total := 0.0
	for entry: Dictionary in entries.values():
		total += get_sum(entry)
	return total


## 피해가 큰 순서
func get_sorted() -> Array[Dictionary]:
	var list := entries.values()
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return get_sum(a) > get_sum(b))
	return list


## 시험 기록에 적을 한 줄
func to_text() -> String:
	var total := maxf(get_total(), 1.0)
	return ", ".join(get_sorted().map(func(e: Dictionary) -> String: return "%s %d(%d%%)" % [e.row.name, roundi(get_sum(e)), roundi(get_sum(e) / total * 100.0)]))
