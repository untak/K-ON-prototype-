class_name TrackLayout
extends RefCounted

## 5x3 보드와 그 둘레를 도는 트랙의 좌표 계산. 원점은 보드 구역의 왼쪽 위.
## 보드 2개일 때는 가운데 통로를 두 번 지나는 8자 트랙이라, 가운데에서 위아래 화력이 겹친다.

const COLS := 5
const ROWS := 3
const CELL := 104.0
const TRACK := 70.0
## 사거리 10 = 한 칸
const UNIT_PX := CELL / 10.0

var is_double: bool
var size: Vector2
var cells: Array[Vector2] = []
var path: PackedVector2Array
var length: float

var _starts: PackedFloat32Array = []
var _coverage_cache: Dictionary[int, Array] = {}


func _init(double_board: bool = false) -> void:
	is_double = double_board
	var boards := 2 if is_double else 1
	size = Vector2(COLS * CELL + TRACK * 2, boards * (ROWS * CELL + TRACK) + TRACK)
	for board in boards:
		for row in ROWS:
			for col in COLS:
				cells.append(Vector2(TRACK + (col + 0.5) * CELL, TRACK + board * (ROWS * CELL + TRACK) + (row + 0.5) * CELL))
	var left := TRACK / 2
	var right := size.x - TRACK / 2
	var top := TRACK / 2
	var middle := top + ROWS * CELL + TRACK
	if is_double:
		var bottom := middle + ROWS * CELL + TRACK
		path = [Vector2(left, middle), Vector2(left, top), Vector2(right, top), Vector2(right, middle),
			Vector2(left, middle), Vector2(left, bottom), Vector2(right, bottom), Vector2(right, middle)]
	else:
		path = [Vector2(left, top), Vector2(right, top), Vector2(right, middle), Vector2(left, middle)]
	for i in path.size():
		_starts.append(length)
		length += path[i].distance_to(path[(i + 1) % path.size()])


## 트랙을 distance만큼 따라간 위치 (한 바퀴를 넘으면 이어서 돈다)
func sample(distance: float) -> Vector2:
	var d := fposmod(distance, length)
	var i := path.size() - 1
	while _starts[i] > d:
		i -= 1
	return path[i].move_toward(path[(i + 1) % path.size()], d - _starts[i])


## 그 지점에서 트랙의 옆 방향 (적을 살짝 흩어 놓을 때 쓴다)
func get_side(distance: float) -> Vector2:
	return (sample(distance + 1.0) - sample(distance)).normalized().orthogonal()


func get_cell_at(point: Vector2) -> int:
	for i in cells.size():
		if Rect2(cells[i] - Vector2.ONE * CELL / 2, Vector2.ONE * CELL).has_point(point):
			return i
	return -1


## 주변 8칸 (다른 보드는 이웃이 아니다)
func get_neighbors(cell: int) -> Array[int]:
	var result: Array[int] = []
	var per_board := COLS * ROWS
	@warning_ignore("integer_division")
	var board := cell / per_board
	var local := cell % per_board
	@warning_ignore("integer_division")
	var row := local / COLS
	var col := local % COLS
	for r in range(maxi(row - 1, 0), mini(row + 2, ROWS)):
		for c in range(maxi(col - 1, 0), mini(col + 2, COLS)):
			if r != row or c != col:
				result.append(board * per_board + r * COLS + c)
	return result


## 이 칸에서 사거리 안에 들어오는 트랙 길이(px). 두 번 지나는 통로는 두 번 센다.
func get_coverage(cell: int, range_units: int) -> int:
	var reach := range_units * UNIT_PX
	var covered := 0
	for d in range(0, int(length), 8):
		if sample(d).distance_to(cells[cell]) <= reach:
			covered += 8
	return covered


## 트랙이 많이 닿는 순서로 정렬한 칸 목록
func get_cells_by_coverage(range_units: int) -> Array[int]:
	if not _coverage_cache.has(range_units):
		var score := {}
		var order: Array[int] = []
		for i in cells.size():
			score[i] = get_coverage(i, range_units)
			order.append(i)
		order.sort_custom(func(a: int, b: int) -> bool: return score[a] > score[b] or (score[a] == score[b] and a < b))
		_coverage_cache[range_units] = order
	return _coverage_cache[range_units]
