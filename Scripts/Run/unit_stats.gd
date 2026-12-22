class_name UnitStats
extends RefCounted

## 버프까지 합친 최종 능력치 (전부 정수).

var atk: int
var aps: int
var range_units: int
## 표시용: 버프로 붙은 %
var bonus_atk: int
var bonus_aps: int


func _init(piece: UnitPiece, atk_pct: int, aps_pct: int, total_range: int) -> void:
	bonus_atk = atk_pct
	bonus_aps = aps_pct
	atk = maxi(piece.get_atk() * (100 + atk_pct) / 100, 1)
	aps = maxi(piece.row.aps * (100 + aps_pct) / 100, 1)
	range_units = total_range


func get_interval() -> float:
	return 100.0 / aps


func get_range_px() -> float:
	return range_units * TrackLayout.UNIT_PX
