class_name RunLog
extends RefCounted

## 시험 기록. 한 판이 끝나면 to_text()를 보여 주고 복사하게 한다.

const QUESTIONS: Array[String] = ["빌드가 완성될 때 짜릿했는가", "무엇을 뺄지 고민했는가", "보물 고르기가 기다려졌는가", "전투 중 옮기기가 재미있었는가", "전투 중 옮기기가 힘들었는가"]

var battles: Array[Dictionary] = []
var rerolls: int = 0
## 레벨업 버튼을 누른 횟수
var levelups: int = 0
## 전투 준비마다 받은 이자
var interests: Array[int] = []
## 기물 이름 -> 산 횟수 / 판 횟수
var bought: Dictionary[String, int] = {}
var sold: Dictionary[String, int] = {}
## "화 5" -> 처음 켜진 구간
var tier_battles: Dictionary[String, String] = {}
## 제시된 보물과 고른 보물
var treasures: Array[String] = []
## 전투마다 받은 위로 엽전
var setbacks: Array[int] = []
var events: Array[String] = []
var answers: Array[int] = [0, 0, 0, 0, 0]
var ending: String
## 이 판에서 쓴 합성 방식. 도중에 바꾸면 바꾼 때와 함께 이어 적는다.
var merge_modes: Array[String] = [get_merge_name()]

var _state: WeakRef


func _init(state: RunState) -> void:
	_state = weakref(state)


static func get_merge_name() -> String:
	return "자동" if RunState.auto_merge else "직접"


func add_merge_mode() -> void:
	merge_modes.append("%s(구간 %d부터)" % [get_merge_name(), _state.get_ref().segment + 1])


func add_buy(row: UnitRow) -> void:
	bought[row.name] = bought.get(row.name, 0) + 1


func add_sell(row: UnitRow) -> void:
	sold[row.name] = sold.get(row.name, 0) + 1


func add_treasure(offers: Array[Dictionary], index: int) -> void:
	var names := offers.map(RunState.get_treasure_name)
	names[index] = "[%s]" % names[index]
	treasures.append("%s: %s" % [_get_place(), " / ".join(names)])


func _get_place() -> String:
	var segment: Dictionary = _state.get_ref().get_segment()
	return DataTables.battles[segment.battle].name if segment.kind == &"BATTLE" else {&"EVENT": "이벤트", &"TREASURE": "%d막 상점" % segment.act, &"REWARD": "시작"}[segment.kind]


func add_tier(tag: StringName, tier: int) -> void:
	var state: RunState = _state.get_ref()
	if tier < 2 or state == null or state.shop.is_empty():
		return
	tier_battles.get_or_add("%s %d" % [tag, DataTables.synergies[tag][tier - 1].count], _get_place())


## 전투를 시작할 때 부른다. 음/양의 자리에 누가 있는지 남긴다.
func begin_battle() -> void:
	var state: RunState = _state.get_ref()
	var on_tile := func(cells: Array[int]) -> Array:
		return cells.filter(func(c: int) -> bool: return state.units.has(c)).map(func(c: int) -> String: return state.units[c].row.name)
	battles.append({name = state.get_battle().name, moves = 0, pauses = 0, slow = 0.0, yang = on_tile.call(state.yang), yin = on_tile.call(state.yin),
		field = "%d/%d" % [state.get_field_count(), state.get_field_limit()]})


func end_battle(result: Dictionary, slow: float) -> void:
	var state: RunState = _state.get_ref()
	var on: Array = state.tiers.keys().filter(func(t: StringName) -> bool: return state.tiers[t] >= 2).map(func(t: StringName) -> String: return "%s %d" % [t, state.get_tier_info(t).count])
	setbacks.append(state.setback_coins)
	battles.back().merge(result.merged({slow = slow, tiers = on, main = state.chosen.duplicate()}), true)


## 가장 최근 전투의 피해량 (전투 중이면 지금까지)
func get_last_meter() -> DamageMeter:
	return DamageMeter.new() if battles.is_empty() else battles.back().get("meter", DamageMeter.new())


## 이번 판의 모든 전투를 더한 피해량
func get_run_meter() -> DamageMeter:
	var sum := DamageMeter.new()
	for b in battles:
		if b.has("meter"):
			sum.absorb(b.meter)
	return sum


func to_text() -> String:
	var state: RunState = _state.get_ref()
	var lines: Array[String] = ["[K-ON 출구 방어 시험 기록] %s · %s" % ["후반 체험" if state.mode == &"TRIAL" else "본편 %d막" % state.get_segment().act, ending],
		"생명력 %d · 레벨 %d · 남은 엽전 %d · 새로고침 %d번 · 레벨업 구매 %d번 · 이자 %s · 위로 엽전 %s · 출전 제한 %s · 합성 %s" % [state.hp, state.level, state.coins, rerolls, levelups, "없음" if interests.is_empty() else "+".join(interests.map(str)), "없음" if setbacks.is_empty() else "+".join(setbacks.map(str)), "켬" if state.has_field_limit else "끔", " → ".join(merge_modes)], ""]
	for b in battles:
		if not b.has("time"):
			lines.append("%s: 도중에 그만둠" % b.name)
			continue
		lines.append("%s: %d초 · 빠져나간 적 %d/%d · 생명력 -%d · 조기 호출 %d번" % [b.name, roundi(b.time), b.leaked, b.total, b.lost, b.calls])
		lines.append("  주력 %s · 켜진 시너지 %s" % [_join(b.main), _join(b.tiers)])
		lines.append("  출전 %s · 이동 %d번 · 느려진 시간 %.1f초 · 일시 정지 %d번 · 양: %s / 음: %s" % [b.field, b.moves, b.slow, b.pauses, _join(b.yang), _join(b.yin)])
		lines.append("  조화 %d번 · 태극 %d번 · 설화 %s" % [b.harmonies, b.taegeuks, _join(b.stories.map(func(id: StringName) -> String: return DataTables.stories[id].name))])
		if not b.move_effects.is_empty():
			lines.append("  이동 효과 %s" % _join(b.move_effects.keys().map(func(id: String) -> String: return "%s %d번" % [id, b.move_effects[id]])))
		lines.append("  피해량 " + b.meter.to_text())
	lines.append("")
	lines.append("피해량 합계: " + get_run_meter().to_text())
	lines.append("보물 (고른 것 [ ])")
	for t in treasures:
		lines.append("  " + t)
	lines.append("처음 켜진 때: " + _join(tier_battles.keys().map(func(k: String) -> String: return "%s(%s)" % [k, tier_battles[k]])))
	lines.append("산 기물: " + _join_counts(bought))
	lines.append("판 기물: " + _join_counts(sold))
	lines.append("이벤트: " + _join(events))
	for i in QUESTIONS.size():
		lines.append("%s: %s" % [QUESTIONS[i], str(answers[i]) if answers[i] > 0 else "-"])
	return "\n".join(lines)


static func _join_counts(counts: Dictionary[String, int]) -> String:
	return _join(counts.keys().map(func(k: String) -> String: return "%s %d" % [k, counts[k]]))


static func _join(list: Array) -> String:
	return "없음" if list.is_empty() else ", ".join(list)
