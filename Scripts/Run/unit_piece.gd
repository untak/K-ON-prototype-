class_name UnitPiece
extends RefCounted

## 배치 칸이나 대기석의 기물 하나. 전투 중에만 쓰는 값(기운·강화)도 여기 두고, 전투를 시작할 때 reset_battle()로 지운다.

static var _next_order := 0

var row: UnitRow
var star: int = 1
## 먼저 놓인 순서. 합성하면 숫자가 작은 쪽의 기운과 강화가 남는다.
var order: int

var energy: float
var energy_lock: float
var cooldown: float
## 공격 속도 강화: 준 쪽(이름) -> {pct, left}. 같은 이름은 겹치지 않고 새로 시작한다.
var hastes: Dictionary[StringName, Dictionary]
## 공격력 강화: 준 쪽(이름) -> {pct, left}
var atk_buffs: Dictionary[StringName, Dictionary]
var atk_bonus: float
## 이번 전투의 기본 공격 횟수 (칠지도)
var attack_count: int = 0
## 척준경: 때린 적이 쓰러져 오른 공격력(%)
var kill_growth: float
## 온달·진묘수: 전투 중 한 칸에 머문 시간
var stay_cell: int = -1
var stay_time: float
var orbs: int
var moves: int
## 이번 웨이브에 남은, 옮기면 바로 스킬을 쓰는 횟수
var move_casts: int
## 옮길 때 켜지는 보물을 이번 웨이브에 이미 썼는가
var treasure_used: bool
## 젯부기 삼형제가 다음에 쓸 무구
var tool_next: int
var stun_next: float
## 목: 이번 전투에서 스킬로 자란 공격력(%)
var growth: float
## 토: 마지막으로 선 칸과 그때의 버프 종류 (떠난 자리에 남기는 데 쓴다)
var earth_cell: int = -1
var earth_kinds: Array[StringName] = []
var merges_seen: int
var aura_burn_pct: float
var aura_burn_left: float
## 화상을 나눠 준 기물의 id
var aura_burn_by: StringName
## 꽹과리가 끝날 때 기운을 나눠 주기까지 남은 시간 (0이면 없음)
var end_energy_left: float
## 머금은 기운 (&"양" / &"음", 없으면 빈 이름). 반대 자리에 닿으면 조화가 터진다.
var charge: StringName
## 지금 밟은 칸의 기운과 머금은 정도(1이면 다 머금는다)
var absorb_kind: StringName
var absorb: float


func _init(unit_row: UnitRow, unit_star: int = 1) -> void:
	row = unit_row
	star = unit_star
	order = _next_order
	_next_order += 1
	reset_battle()


func reset_battle() -> void:
	attack_count = 0
	var p := get_params()
	energy = 0.0
	energy_lock = 0.0
	cooldown = 0.0
	hastes = {}
	atk_buffs = {}
	atk_bonus = 0.0
	kill_growth = 0.0
	stay_cell = -1
	stay_time = 0.0
	orbs = int(p.get(&"OrbStart", 0.0))
	moves = 0
	move_casts = int(p.get(&"MoveCast", 0.0))
	treasure_used = false
	tool_next = 0
	stun_next = 0.0
	growth = 0.0
	earth_cell = -1
	merges_seen = 0
	aura_burn_pct = 0.0
	aura_burn_left = 0.0
	aura_burn_by = &""
	end_energy_left = 0.0
	charge = &""
	absorb_kind = &""
	absorb = 0.0


func get_params() -> Dictionary[StringName, float]:
	return row.get_params(star)


func is_same(other: UnitPiece) -> bool:
	return row == other.row and star == other.star


func get_star_mult() -> float:
	return [1.0, DataTables.config(&"Star2Atk"), DataTables.config(&"Star3Atk")][star - 1]


## 1성은 가격 그대로, 2성은 가격x2 - SC, 3성은 가격x4 - SCx2
func get_sell_price() -> int:
	return row.get_cost() * [1, 2, 4][star - 1] - DataTables.coins([0, 1, 2][star - 1])


## 저승사자(NameSlots)는 기본 공격으로만 찬다
func add_energy(amount: float) -> void:
	if energy_lock <= 0.0 and not get_params().has(&"NameSlots"):
		energy = minf(energy + amount, row.max_energy)


func add_haste(source: StringName, pct: float, seconds: float) -> void:
	hastes[source] = {pct = pct, left = seconds}


func add_atk_buff(source: StringName, pct: float, seconds: float) -> void:
	atk_buffs[source] = {pct = pct, left = seconds}


func get_haste() -> float:
	return _sum(hastes)


## 전투 중에 얻은 공격력(%) 합계
func get_atk_bonus() -> float:
	var p := get_params()
	var stay := 0.0
	if p.has(&"StayEvery"):
		stay = minf(floorf(stay_time / p[&"StayEvery"]) * p[&"StayAtk"], p[&"StayMax"])
	return atk_bonus + growth + kill_growth + stay + _sum(atk_buffs)


static func _sum(buffs: Dictionary[StringName, Dictionary]) -> float:
	var total := 0.0
	for buff: Dictionary in buffs.values():
		total += buff.pct
	return total


func step_buffs(delta: float) -> void:
	for buffs in [hastes, atk_buffs]:
		for source: StringName in buffs.keys():
			buffs[source].left -= delta
			if buffs[source].left <= 0.0:
				buffs.erase(source)
