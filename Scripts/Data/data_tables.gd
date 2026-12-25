class_name DataTables
extends RefCounted

## 데이터 테이블을 게임 시작 때 한 번 읽어 두는 곳 (정적 함수만). 밸런스 수치는 전부 Resources/Tables/*.csv에 있다.

const DIR := "res://Resources/Tables/"
const ELEMENTS: Array[StringName] = [&"목", &"화", &"토", &"금", &"수"]
const JOBS: Array[StringName] = [&"장수", &"신궁", &"도사", &"무당", &"도깨비", &"저승"]
const ENEMY_IDS: Array[StringName] = [&"fire_fox", &"white_fox", &"bimok_eo", &"dark_goblin"]

static var units: Dictionary[StringName, UnitRow] = {}
static var units_by_grade: Array = [[], [], [], [], []]
static var enemies: Dictionary[StringName, EnemyRow] = {}
static var grades: Dictionary[int, Dictionary] = {}
static var shop_odds: Array[Dictionary] = []
## 태그 -> 낮은 단계부터 [{count, chance, a, b, c, desc}]
static var synergies: Dictionary[StringName, Array] = {}
static var battles: Dictionary[int, Dictionary] = {}
static var acts: Dictionary[int, Dictionary] = {}
static var stages: Dictionary[StringName, Array] = {}
static var treasures: Dictionary[StringName, Dictionary] = {}
static var events: Dictionary[StringName, Dictionary] = {}
static var trial_units: Array[Dictionary] = []

static var _config: Dictionary[StringName, float] = {}


static func _static_init() -> void:
	for r in CsvTable.read(DIR + "Config.csv"):
		_config[StringName(r.Key)] = float(r.Value)
	for r in CsvTable.read(DIR + "Grade.csv"):
		grades[int(r.Grade)] = {name = r.Name, cost = int(r.Cost), color = Color(r.Color)}
	for r in CsvTable.read(DIR + "Unit.csv"):
		var unit := UnitRow.from_csv(r)
		units[unit.id] = unit
		units_by_grade[unit.grade].append(unit)
	for r in CsvTable.read(DIR + "Enemy.csv"):
		var enemy := EnemyRow.from_csv(r)
		enemies[enemy.id] = enemy
	for r in CsvTable.read(DIR + "ShopOdds.csv"):
		shop_odds.append({exp = int(r.Exp), odds = [int(r.Common), int(r.Rare), int(r.Epic), int(r.Legendary)]})
	for r in CsvTable.read(DIR + "Synergy.csv"):
		synergies.get_or_add(StringName(r.Tag), []).append({count = int(r.Count), chance = float(r.Chance), a = float(r.A), b = float(r.B), c = float(r.C), desc = r.Desc})
	var standard_hp := config(&"SH")
	for r in CsvTable.read(DIR + "Battle.csv"):
		var counts: Dictionary[StringName, int] = {}
		for id in ENEMY_IDS:
			counts[id] = int(r[id])
		battles[int(r.Battle)] = {number = int(r.Battle), act = int(r.Act), name = r.Name, hp = float(r.HpSH) * standard_hp, counts = counts,
			boss = StringName(r.Boss), boss_hp = float(r.BossHpSH) * standard_hp, is_final = r.Final == "1", bgm = int(r.Bgm)}
	for r in CsvTable.read(DIR + "Act.csv"):
		acts[int(r.Act)] = {pay = int(r.Pay), kill_rewards = int(r.KillRewards), max_damage = int(r.MaxDamage), boss_damage = int(r.BossDamage)}
	for r in CsvTable.read(DIR + "Stage.csv"):
		stages.get_or_add(StringName(r.Mode), []).append({kind = StringName(r.Kind), battle = int(r.Battle)})
	for r in CsvTable.read(DIR + "Treasure.csv"):
		treasures[StringName(r.Id)] = {name = r.Name, value = float(r.Value), desc = r.Desc}
	for r in CsvTable.read(DIR + "Event.csv"):
		events[StringName(r.Id)] = {name = r.Name, desc = r.Desc, cost = int(r.Cost), gain = int(r.Gain), chance = int(r.Chance)}
	for r in CsvTable.read(DIR + "Trial.csv"):
		trial_units.append({unit = units[StringName(r.Unit)], star = int(r.Star)})


static func config(key: StringName) -> float:
	return _config[key]


static func config_int(key: StringName) -> int:
	return int(_config[key])


static func get_all_tags() -> Array[StringName]:
	return ELEMENTS + JOBS


## 그 태그의 최고 단계 번호 (3단짜리는 3, 2단짜리는 2)
static func get_top_tier(tag: StringName) -> int:
	return synergies[tag].size()
