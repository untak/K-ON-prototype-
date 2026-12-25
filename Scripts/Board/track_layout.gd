class_name TrackLayout
extends RefCounted

## 문(門)자 길과 배치 15칸, 대기석 3칸의 좌표 계산 (정적 함수만). 원점은 전장의 왼쪽 위, 한 칸 55픽셀, 가로 5칸 x 세로 7칸.
## 맨 아랫줄은 입구와 출구만 있고 그 사이에는 놓을 수 없다.
## 칸 번호 0~14는 배치 칸, 15~17은 대기석이다.

const CELL := 55.0
const SIZE := Vector2(5, 7) * CELL
const COLS := 3
const ROWS := 5
const CELL_COUNT := COLS * ROWS
const BENCH_COUNT := 3
const SLOT_COUNT := CELL_COUNT + BENCH_COUNT
const BENCH_SIZE := 54.0
## 기획서의 꼭짓점 (왼쪽 길이 x = -1). 왼쪽 아래 입구에서 오른쪽 아래 출구까지.
const CORNERS: Array[Vector2] = [Vector2(-1, 6), Vector2(-1, 0), Vector2(3, 0), Vector2(3, 6)]

static var cells: PackedVector2Array
static var path: PackedVector2Array
## 입구에서 출구까지의 길이(픽셀)
static var length: float

static var _starts: PackedFloat32Array
static var _coverage: Dictionary[int, PackedInt32Array] = {}
static var _neighbors: Array[Array] = []


static func _static_init() -> void:
	for i in CELL_COUNT:
		cells.append(to_point(get_grid(i)))
	for i in BENCH_COUNT:
		cells.append(Vector2(-8 + i * 58, 416))
	for corner in CORNERS:
		path.append(to_point(corner))
	_starts.append(0.0)
	for i in path.size() - 1:
		length += path[i].distance_to(path[i + 1])
		_starts.append(length)
	for i in SLOT_COUNT:
		var near: Array[int] = []
		if not is_bench(i):
			for j in CELL_COUNT:
				var gap := (get_grid(i) - get_grid(j)).abs()
				if i != j and maxf(gap.x, gap.y) <= 1.0:
					near.append(j)
		_neighbors.append(near)


static func to_point(grid: Vector2) -> Vector2:
	return (grid + Vector2(1.5, 0.5)) * CELL


## 배치 칸 번호 -> 기획서 좌표 (x 0~2, y 1~5)
@warning_ignore("integer_division")
static func get_grid(cell: int) -> Vector2:
	return Vector2(cell % COLS, cell / COLS + 1)


static func is_bench(cell: int) -> bool:
	return cell >= CELL_COUNT


static func get_rect(cell: int) -> Rect2:
	var side := Vector2.ONE * (BENCH_SIZE if is_bench(cell) else CELL)
	return Rect2(cells[cell] - side / 2, side)


static func get_cell_at(point: Vector2) -> int:
	for i in SLOT_COUNT:
		if get_rect(i).has_point(point):
			return i
	return -1


## 인접 8칸의 배치 칸 (대기석은 이웃이 없다)
static func get_neighbors(cell: int) -> Array[int]:
	return _neighbors[cell]


static func _get_segment(distance: float) -> int:
	var i := path.size() - 2
	while i > 0 and _starts[i] > distance:
		i -= 1
	return i


## 입구에서 distance만큼 간 위치
static func sample(distance: float) -> Vector2:
	var i := _get_segment(distance)
	return path[i].move_toward(path[i + 1], maxf(distance - _starts[i], 0.0))


static func get_direction(distance: float) -> Vector2:
	var i := _get_segment(distance)
	return (path[i + 1] - path[i]).sign()


static func get_reach(range_cells: int) -> float:
	return (range_cells + DataTables.config(&"RangeExtra")) * CELL


## 배치 칸에서 때릴 수 있는 길의 길이 (칸 단위로 반올림)
static func get_coverage(cell: int, range_cells: int) -> int:
	if is_bench(cell):
		return 0
	if not _coverage.has(range_cells):
		var counts := PackedInt32Array()
		for i in CELL_COUNT:
			var count := 0
			for d in int(length):
				count += int(sample(d + 0.5).distance_to(cells[i]) < get_reach(range_cells))
			counts.append(roundi(count / CELL))
		_coverage[range_cells] = counts
	return _coverage[range_cells][cell]


static func can_reach_track(cell: int, range_cells: int) -> bool:
	return get_coverage(cell, range_cells) > 0
