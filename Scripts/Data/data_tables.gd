class_name DataTables
extends RefCounted

## 데이터 테이블을 게임 시작 때 한 번 읽어 두는 곳 (정적 함수만). 밸런스 수치는 전부 Resources/Tables/*.csv에 있다.
## 주의: 읽기 함수 이름을 reload()로 짓지 않는다 (Godot 스크립트 내장 함수와 겹친다).

const DIR := "res://Resources/Tables/"

static var units: Dictionary[StringName, UnitRow] = {}
static var units_by_grade: Array = [[], [], [], [], []]
static var enemies: Dictionary[StringName, EnemyRow] = {}
static var tiles: Dictionary[StringName, TileRow] = {}
static var waves: Array[WaveRow] = []
static var shop_odds: Array[Dictionary] = []
static var synergies: Array[Dictionary] = []


static func load_all() -> void:
	if not units.is_empty():
		return
	for r in CsvTable.read(DIR + "Unit.csv"):
		var unit := UnitRow.from_csv(r)
		units[unit.id] = unit
		units_by_grade[unit.grade].append(unit)
	for r in CsvTable.read(DIR + "Enemy.csv"):
		var enemy := EnemyRow.from_csv(r)
		enemies[enemy.id] = enemy
	for r in CsvTable.read(DIR + "Tile.csv"):
		var tile := TileRow.from_csv(r)
		tiles[tile.id] = tile
	for r in CsvTable.read(DIR + "Wave.csv"):
		waves.append(WaveRow.from_csv(r))
	for r in CsvTable.read(DIR + "ShopOdds.csv"):
		shop_odds.append({exp = int(r.Exp), odds = [int(r.Common), int(r.Rare), int(r.Epic), int(r.Legendary)]})
	for r in CsvTable.read(DIR + "Synergy.csv"):
		synergies.append({lineage = StringName(r.Lineage), count = int(r.Count), effect = StringName(r.Effect), value = int(r.Value), desc = r.Desc})


static func get_battle_count() -> int:
	return waves.back().battle


static func get_battle_waves(battle: int) -> Array[WaveRow]:
	return waves.filter(func(w: WaveRow) -> bool: return w.battle == battle)
