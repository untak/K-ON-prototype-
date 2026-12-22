class_name CsvTable
extends RefCounted

## CSV 한 장을 {컬럼: 문자열} 행 목록으로 읽는다. 첫 줄이 컬럼 이름이다.
## 엑셀에서 고쳤다면 "CSV UTF-8(쉼표로 분리)"로 저장해야 한글이 깨지지 않는다.
## 칸 안에 쉼표를 쓰려면 그 칸을 큰따옴표로 감싼다.

static func read(path: String) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("CSV를 열 수 없습니다: %s" % path)
		return rows
	var header := file.get_csv_line()
	header[0] = header[0].trim_prefix("\ufeff")
	while not file.eof_reached():
		var line := file.get_csv_line()
		if "".join(line).strip_edges().is_empty():
			continue
		var row := {}
		for i in header.size():
			row[header[i].strip_edges()] = line[i].strip_edges() if i < line.size() else ""
		rows.append(row)
	return rows
