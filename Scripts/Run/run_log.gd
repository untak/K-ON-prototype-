class_name RunLog
extends RefCounted

## 시험 기록. 한 판이 끝나면 to_text()를 보여 주고 복사하게 한다.

const QUESTIONS: Array[String] = ["빌드가 완성될 때 짜릿했는가", "운이 재미있었는가 (1 짜증 ~ 5 재미)", "전투 중 옮기기가 힘들었는가"]

var battles: Array[Dictionary] = []
var rerolls: int = 0
## 기물 이름 -> 산 횟수
var bought: Dictionary[String, int] = {}
## "화 9" -> 처음 켜진 전투
var tier_battles: Dictionary[String, String] = {}
var events: Array[String] = []
var answers: Array[int] = [0, 0, 0]
var ending: String

## 이 판에서 쓴 합성 방식. 도중에 바꾸면 바꾼 때와 함께 이어 적는다.
var merge_modes: Array[String] = [get_merge_name()]

var _state: WeakRef


func _init(state: RunState) -> void:
	_state = weakref(state)


static func get_merge_name() -> String:
	return "자동" if RunState.auto_merge else "직접"


func add_merge_mode() -> void:
	var state: RunState = _state.get_ref()
	merge_modes.append("%s(구간 %d부터)" % [get_merge_name(), state.segment + 1])


func add_buy(row: UnitRow) -> void:
	bought[row.name] = bought.get(row.name, 0) + 1


func add_tier(tag: StringName, tier: int) -> void:
	var state: RunState = _state.get_ref()
	if state == null or state.segments.is_empty():
		return
	var where := "시작"
	if state.segment > 0 or state.log.battles.size() > 0 or state.in_battle or not state.yang.is_empty():
		var kind: StringName = state.get_segment().kind
		where = {&"EVENT": "이벤트", &"TREASURE": "보물 상점"}.get(kind, "") if kind != &"BATTLE" else state.get_battle().name
	var key := "%s %d" % [tag, DataTables.synergies[tag][tier - 1].count]
	tier_battles.get_or_add(key, where)


## 전투를 시작할 때 부른다. 음/양 칸에 누가 있는지와 고른 최고 단계를 남긴다.
func begin_battle() -> void:
	var state: RunState = _state.get_ref()
	var on_tile := func(cells: Array[int]) -> Array:
		return cells.filter(func(c: int) -> bool: return state.units.has(c)).map(func(c: int) -> String: return state.units[c].row.name)
	battles.append({name = state.get_battle().name, moves = 0, slow = 0.0, yang = on_tile.call(state.yang), yin = on_tile.call(state.yin), top = state.chosen.duplicate(),
		won = false, time = 0.0, peak = 0, left = 0, lost = 0})


func end_battle(result: Dictionary, lost: int, slow: float) -> void:
	battles.back().merge({won = result.won, time = result.time, peak = result.peak, left = result.left, lost = lost, slow = slow, top = _state.get_ref().chosen.duplicate()}, true)


func to_text() -> String:
	var state: RunState = _state.get_ref()
	var lines: Array[String] = ["[K-ON 시험 기록] %s · %s" % ["후반 체험" if state.mode == &"TRIAL" else "1막", ending],
		"생명력 %d · 레벨 %d · 남은 엽전 %d · 새로고침 %d번 · 합성 %s" % [state.hp, state.level, state.coins, rerolls, " → ".join(merge_modes)], ""]
	for b in battles:
		lines.append("%s: %s · %d초 · 최대 %d마리 · 남은 적 %d · 생명력 -%d" % [b.name, "승" if b.won else "패", roundi(b.time), b.peak, b.left, b.lost])
		lines.append("  이동 %d번 · 느려진 시간 %.1f초 · 최고 단계 %s" % [b.moves, b.slow, _join(b.top)])
		lines.append("  양: %s / 음: %s" % [_join(b.yang), _join(b.yin)])
	lines.append("")
	lines.append("켜진 시너지: " + _join(tier_battles.keys().map(func(k: String) -> String: return "%s(%s)" % [k, tier_battles[k]])))
	lines.append("산 기물: " + _join(bought.keys().map(func(k: String) -> String: return "%s %d" % [k, bought[k]])))
	lines.append("보물: " + _join(state.treasures.map(func(id: StringName) -> String: return DataTables.treasures[id].name)))
	lines.append("이벤트: " + _join(events))
	for i in QUESTIONS.size():
		lines.append("%s: %s" % [QUESTIONS[i], str(answers[i]) if answers[i] > 0 else "-"])
	return "\n".join(lines)


static func _join(list: Array) -> String:
	return "없음" if list.is_empty() else ", ".join(list)
