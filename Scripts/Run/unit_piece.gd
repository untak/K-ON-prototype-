class_name UnitPiece
extends RefCounted

## 보드에 놓인 기물 하나 (종류 + 별등급).

const MAX_STAR := 3
const STAR_ATK: Array[int] = [0, 100, 220, 500]

var row: UnitRow
var star: int = 1


func _init(unit_row: UnitRow, unit_star: int = 1) -> void:
	row = unit_row
	star = unit_star


func is_same(other: UnitPiece) -> bool:
	return row == other.row and star == other.star


## 판매가: 들어간 기물 값을 그대로 돌려준다 (실험을 막지 않기 위해)
func get_sell_price() -> int:
	return row.get_cost() * int(pow(3, star - 1))


func get_atk() -> int:
	return row.atk * STAR_ATK[star] / 100


## 별이 오르면 CC 시간도 길어진다: ★2 +25%, ★3 +50%
func get_cc_seconds() -> float:
	return row.cc_time / 10.0 * (1.0 + 0.25 * (star - 1))


func get_def_down() -> int:
	return row.def_down * star
