class_name DataTables
extends RefCounted

## 데이터 테이블을 게임 시작 때 한 번 읽어 두는 곳 (정적 함수만). 밸런스 수치는 전부 Resources/Tables/*.csv에 있다.

const DIR := "res://Resources/Tables/"
const ELEMENTS: Array[StringName] = [&"목", &"화", &"토", &"금", &"수"]
const JOBS: Array[StringName] = [&"장수", &"신궁", &"도사", &"무당", &"도깨비", &"저승"]
## 시너지의 최고 단계 번호 (1 / 3 / 5 중 5)
const TOP_TIER := 3
const ENEMY_IDS: Array[StringName] = [&"fire_fox", &"white_fox", &"bimok_eo", &"dark_goblin"]

static var units: Dictionary[StringName, UnitRow] = {}
static var units_by_grade: Array = [[], [], [], [], [], []]
static var enemies: Dictionary[StringName, EnemyRow] = {}
static var grades: Dictionary[int, Dictionary] = {}
## 몇 번째 전투부터 -> 등급별 확률(%)
static var shop_odds: Array[Dictionary] = []
## 레벨별 다음 레벨까지의 경험치 (0이면 최대)
static var level_exp: Array[int] = []
## 태그 -> 낮은 단계부터 [{count, chance, a, b, c, desc}]
static var synergies: Dictionary[StringName, Array] = {}
static var battles: Dictionary[int, Dictionary] = {}
static var acts: Dictionary[int, Dictionary] = {}
static var stages: Dictionary[StringName, Array] = {}
static var treasures: Dictionary[StringName, Dictionary] = {}
## 나오는 곳(BATTLE, BOSS, SHOP) -> 등급별 확률(%)
static var treasure_odds: Dictionary[StringName, Array] = {}
static var events: Dictionary[StringName, Dictionary] = {}
static var trial_units: Array[Dictionary] = []
## 설화 id -> {name, short, need, units, color, fx, fx_scale, params, desc, lore}
static var stories: Dictionary[StringName, Dictionary] = {}

static var _config: Dictionary[StringName, float] = {}


static func _static_init() -> void:
	for r in CsvTable.read(DIR + "Config.csv"):
		_config[StringName(r.Key)] = float(r.Value)
	for r in CsvTable.read(DIR + "Grade.csv"):
		grades[int(r.Grade)] = {name = r.Name, cost = coins(float(r.CostSC)), color = Color(r.Color)}
	for r in CsvTable.read(DIR + "Unit.csv"):
		var unit := UnitRow.from_csv(r)
		units[unit.id] = unit
		units_by_grade[unit.grade].append(unit)
	for r in CsvTable.read(DIR + "Enemy.csv"):
		var enemy := EnemyRow.from_csv(r)
		enemies[enemy.id] = enemy
	for r in CsvTable.read(DIR + "ShopOdds.csv"):
		shop_odds.append({from = int(r.From), odds = [int(r.Common), int(r.Uncommon), int(r.Rare), int(r.Epic), int(r.Legendary)]})
	for r in CsvTable.read(DIR + "Level.csv"):
		level_exp.append(int(r.Exp))
	for r in CsvTable.read(DIR + "Synergy.csv"):
		synergies.get_or_add(StringName(r.Tag), []).append({count = int(r.Count), chance = float(r.Chance), a = float(r.A), b = float(r.B), c = float(r.C), desc = fill_coins(r.Desc)})
	var standard_hp := config(&"SH")
	for r in CsvTable.read(DIR + "Battle.csv"):
		var counts: Dictionary[StringName, int] = {}
		for id in ENEMY_IDS:
			counts[id] = int(r[id])
		battles[int(r.Battle)] = {number = int(r.Battle), act = int(r.Act), name = r.Name, hp = float(r.HpSH) * standard_hp, counts = counts,
			boss = StringName(r.Boss), boss_hp = float(r.BossHpSH) * standard_hp,
			hp_free = float(r.HpFreeSH) * standard_hp, boss_hp_free = float(r.BossHpFreeSH) * standard_hp, is_final = r.Final == "1", bgm = int(r.Bgm)}
	for r in CsvTable.read(DIR + "Act.csv"):
		acts[int(r.Act)] = {pay = coins(float(r.PaySC)), boss_damage = int(r.BossDamage)}
	for r in CsvTable.read(DIR + "Stage.csv"):
		stages.get_or_add(StringName(r.Mode), []).append({act = int(r.Act), kind = StringName(r.Kind), battle = int(r.Battle)})
	for r in CsvTable.read(DIR + "Treasure.csv"):
		treasures[StringName(r.Id)] = {name = r.Name, grade = int(r.Grade), value = float(r.Value), value2 = float(r.Value2), desc = fill_coins(r.Desc)}
	for r in CsvTable.read(DIR + "TreasureOdds.csv"):
		treasure_odds[StringName(r.Source)] = [int(r.Common), int(r.Rare), int(r.Legendary)]
	for r in CsvTable.read(DIR + "Event.csv"):
		# 떠돌이 무당의 값은 생명력과 별 수라 엽전으로 환산하지 않는다
		var unit_value := 1.0 if r.Id == "shaman" else config(&"SC")
		events[StringName(r.Id)] = {name = r.Name, desc = r.Desc, cost = roundi(float(r.Cost) * unit_value), gain = roundi(float(r.Gain) * unit_value), chance = int(r.Chance)}
	for r in CsvTable.read(DIR + "Trial.csv"):
		trial_units.append({unit = units[StringName(r.Unit)], star = int(r.Star)})
	for r in CsvTable.read(DIR + "Story.csv"):
		var rows: Array[UnitRow] = []
		for id: String in r.Units.split(";"):
			rows.append(units[StringName(id)])
		var params: Dictionary[StringName, float] = {}
		UnitRow._parse(r.Params, params)
		stories[StringName(r.Id)] = {name = r.Name, short = r.Short, need = int(r.Need), units = rows, color = Color(r.Color), fx = StringName(r.Fx), fx_scale = float(r.FxScale), params = params, desc = r.Desc, lore = r.Lore}


static func config(key: StringName) -> float:
	return _config[key]


static func config_int(key: StringName) -> int:
	return int(_config[key])


## 기준 엽전(SC)의 배수를 실제 엽전으로
static func coins(mult: float) -> int:
	return roundi(mult * config(&"SC"))


static func config_coins(key: StringName) -> int:
	return coins(config(key))


## 설명 속 "{배수}엽전"을 실제 엽전으로 바꾼다.
static func fill_coins(text: String) -> String:
	for part: String in text.split("{").slice(1):
		var mult := part.get_slice("}", 0)
		text = text.replace("{%s}" % mult, str(coins(float(mult))))
	return text


static func get_all_tags() -> Array[StringName]:
	return ELEMENTS + JOBS
