class_name TrackLayout
extends RefCounted

## 8자 길과 30칸의 좌표 계산 (정적 함수만). 원점은 전장의 왼쪽 위, 한 칸 48픽셀, 가로 7칸 x 세로 9칸.

const CELL := 48.0
const SIZE := Vector2(7, 9) * CELL
const COLS := 5
const ROWS := 3
const CELL_COUNT := COLS * ROWS * 2
## 기획서의 꼭짓점 (왼쪽 길이 x = -1). 가운데 길은 한 바퀴에 두 번 지난다.
const CORNERS: Array[Vector2] = [Vector2(-1, 0), Vector2(5, 0), Vector2(5, 4), Vector2(-1, 4), Vector2(-1, 8), Vector2(5, 8), Vector2(5, 4), Vector2(-1, 4)]

static var cells: PackedVector2Array
static var path: PackedVector2Array
## 한 바퀴 길이(픽셀)
static var length: float

static var _starts: PackedFloat32Array
static var _coverage: Dictionary[int, Array] = {}
static var _neighbors: Array[Array] = []


static func _static_init() -> void:
	for i in CELL_COUNT:
		cells.append(to_point(get_grid(i)))
	for corner in CORNERS:
		path.append(to_point(corner))
	for i in path.size():
		_starts.append(length)
		length += path[i].distance_to(path[(i + 1) % path.size()])
	for i in CELL_COUNT:
		var near: Array[int] = []
		for j in CELL_COUNT:
			var gap := (get_grid(i) - get_grid(j)).abs()
			if i != j and maxf(gap.x, gap.y) <= 1.0:
				near.append(j)
		_neighbors.append(near)


static func to_point(grid: Vector2) -> Vector2:
	return (grid + Vector2(1.5, 0.5)) * CELL


## 칸 번호 -> 기획서 좌표 (x 0~4, y 1~3 또는 5~7)
@warning_ignore("integer_division")
static func get_grid(cell: int) -> Vector2:
	var row := cell / COLS
	return Vector2(cell % COLS, row + 1 + row / ROWS)


static func get_cell_at(point: Vector2) -> int:
	for i in cells.size():
		if Rect2(cells[i] - Vector2.ONE * CELL / 2, Vector2.ONE * CELL).has_point(point):
			return i
	return -1


## 인접 8칸 (길 건너 다른 판은 이웃이 아니다)
static func get_neighbors(cell: int) -> Array[int]:
	return _neighbors[cell]


static func _get_segment(distance: float) -> int:
	var i := path.size() - 1
	while _starts[i] > distance:
		i -= 1
	return i


## 입구에서 distance만큼 간 위치 (한 바퀴를 넘으면 이어서 돈다)
static func sample(distance: float) -> Vector2:
	var d := fposmod(distance, length)
	var i := _get_segment(d)
	return path[i].move_toward(path[(i + 1) % path.size()], d - _starts[i])


static func get_direction(distance: float) -> Vector2:
	var i := _get_segment(fposmod(distance, length))
	return (path[(i + 1) % path.size()] - path[i]).sign()


static func get_reach(range_cells: int) -> float:
	return (range_cells + DataTables.config(&"RangeExtra")) * CELL


## 길이 사거리에 많이 들어오는 순서로 정렬한 칸 목록 (자동 배치용). 두 번 지나는 길은 두 번 센다.
static func get_cells_by_coverage(range_cells: int) -> Array[int]:
	if not _coverage.has(range_cells):
		var score: Dictionary[int, int] = {}
		var order: Array[int] = []
		for i in CELL_COUNT:
			score[i] = 0
			for d in range(0, int(length), 8):
				if sample(d).distance_to(cells[i]) <= get_reach(range_cells):
					score[i] += 1
			order.append(i)
		order.sort_custom(func(a: int, b: int) -> bool: return score[a] > score[b] or (score[a] == score[b] and a < b))
		_coverage[range_cells] = order
	return _coverage[range_cells]


static func can_reach_track(cell: int, range_cells: int) -> bool:
	for d in range(0, int(length), 8):
		if sample(d).distance_to(cells[cell]) <= get_reach(range_cells):
			return true
	return false
