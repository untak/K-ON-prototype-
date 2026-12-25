class_name UnitPiece
extends RefCounted

## 보드에 놓인 기물 하나. 전투 중에만 쓰는 값(기운·강화)도 여기 두고, 전투를 시작할 때 reset_battle()로 지운다.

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
var atk_bonus: float
var exec_count: int
var orbs: int
var orb_left: float
var moves: int
var move_cooldown: float
var stun_next: float
var merges_seen: int
var aura_burn_pct: float
var aura_burn_left: float
## 꽹과리가 끝날 때 기운을 나눠 주기까지 남은 시간 (0이면 없음)
var end_energy_left: float


func _init(unit_row: UnitRow, unit_star: int = 1) -> void:
	row = unit_row
	star = unit_star
	order = _next_order
	_next_order += 1
	reset_battle()


func reset_battle() -> void:
	var p := get_params()
	energy = 0.0
	energy_lock = 0.0
	cooldown = 0.0
	hastes = {}
	atk_bonus = 0.0
	exec_count = 0
	orbs = int(p.get(&"OrbStart", 0.0))
	orb_left = p.get(&"OrbEvery", 0.0)
	moves = 0
	move_cooldown = 0.0
	stun_next = 0.0
	merges_seen = 0
	aura_burn_pct = 0.0
	aura_burn_left = 0.0
	end_energy_left = 0.0


func get_params() -> Dictionary[StringName, float]:
	return row.get_params(star)


func is_same(other: UnitPiece) -> bool:
	return row == other.row and star == other.star


func get_star_mult() -> float:
	return [1.0, DataTables.config(&"Star2Atk"), DataTables.config(&"Star3Atk")][star - 1]


## 1성은 가격 그대로, 2성은 가격x2 - SC, 3성은 가격x4 - SCx2
func get_sell_price() -> int:
	return row.get_cost() * [1, 2, 4][star - 1] - DataTables.coins([0, 1, 2][star - 1])


func add_energy(amount: float) -> void:
	if energy_lock <= 0.0:
		energy = minf(energy + amount, row.max_energy)


func add_haste(source: StringName, pct: float, seconds: float) -> void:
	hastes[source] = {pct = pct, left = seconds}


func get_haste() -> float:
	var total := 0.0
	for h: Dictionary in hastes.values():
		total += h.pct
	return total
