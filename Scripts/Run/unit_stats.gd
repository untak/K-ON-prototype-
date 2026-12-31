class_name UnitStats
extends RefCounted

## 별·칸·시너지를 합친 능력치. 같은 능력치의 %는 서로 더한다. 전투 중 강화는 BattleManager가 따로 더한다.

var base_atk: float
var atk_pct: float
var aps: float
var aps_pct: float
var range_cells: int
var targets: int
var energy_mult: float = 1.0
## 무당에게 받는 스킬 위력(%)
var skill_pct: float
var is_yang: bool
var is_yin: bool
## 음의 자리의 공격력 감소를 막는 비율(%)
var yin_guard: float
## 토 버프로 받는 공격력·공격 속도·기운 회복(%)
var earth_atk: float
var earth_aps: float
var earth_energy: float
## 태양의 공격에 붙는 화상(%). 0이면 태양이 아니다
var sun_burn: float
## 음양의 조화가 켜진 태양: 느려진 적에게 일월 교차
var is_cross: bool
## 이 기물에 적용되는 시너지: 태그 -> 단계 정보
var effects: Dictionary[StringName, Dictionary] = {}


func get_atk(extra_pct: float = 0.0) -> float:
	return base_atk * maxf(1.0 + (atk_pct + extra_pct) / 100.0, 0.1)


func get_interval(extra_pct: float = 0.0) -> float:
	return 1.0 / (aps * (1.0 + (aps_pct + extra_pct) / 100.0))


func get_reach() -> float:
	return TrackLayout.get_reach(range_cells)
