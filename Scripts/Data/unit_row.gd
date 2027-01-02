class_name UnitRow
extends RefCounted

## Unit.csv 한 줄. 스킬·고유 효과의 수치는 Params("키=값;키=값")에, 3성에서 바뀌는 값은 Star3에 적는다.

const MAX_STAR := 3
## 마디로 잘린 그림의 관절 자리(점 단위). 적힌 차례대로 뒤에서 앞으로 그린다
const RIGS := {
	&"gamtu": [[&"body", Vector2(32, 53)], [&"head", Vector2(32, 39)], [&"arm_l", Vector2(27, 41)], [&"arm_r", Vector2(36, 41)]],
	&"baekho": [[&"tail", Vector2(41, 47)], [&"body", Vector2(32, 53)], [&"head", Vector2(30, 39)], [&"arm_l", Vector2(25, 44)], [&"arm_r", Vector2(34, 44)]],
	&"hwarang": [[&"body", Vector2(32, 53)], [&"bow", Vector2(22, 41)]],
	&"jujak": [[&"body", Vector2(34, 53)], [&"head", Vector2(34, 37)], [&"bow", Vector2(31, 43)]],
}

var id: StringName
var name: String
var short_name: String
var grade: int
var element: StringName
var job: StringName
## 전설 고유 태그 (태양 / 달 / 중심). 대부분 비어 있다
var unique: StringName
var atk: float
var aps: float
var range_cells: int
var targets: int
var max_energy: float
var skill: String
var fx: StringName
var fx_scale: float
var desc: String
var passive_desc: String
var star3_desc: String
## 기본 공격과 스킬에서 무기를 휘두르는 이펙트. 비어 있으면 획이 날아간다
var attack_fx: StringName
## 도트 그림(Resources/Unit/<Id>.png). 없으면 도형으로 그린다
var texture: Texture2D
## 그림에서 실제로 칠해진 부분
var art_rect: Rect2
## 손에 쥔 무기(<Id>_weapon.png). 왼쪽 끝이 손잡이다
var weapon: Texture2D
## 마디 그림(<Id>_<마디>.png)과 관절. 비어 있으면 한 장 그림을 통째로 움직인다
var rig: Array[Dictionary] = []

var _params: Dictionary[StringName, float]
var _params_star3: Dictionary[StringName, float]


static func from_csv(r: Dictionary) -> UnitRow:
	var u := UnitRow.new()
	u.id = r.Id
	u.name = r.Name
	u.short_name = r.Short
	u.grade = int(r.Grade)
	u.element = r.Element
	u.job = r.Job
	u.unique = r.Unique
	u.atk = float(r.AtkSA) * DataTables.config(&"SA")
	u.aps = float(r.Aps)
	u.range_cells = int(r.Range)
	u.targets = int(r.Targets)
	u.max_energy = float(r.Energy)
	u.skill = r.Skill
	u.fx = r.Fx
	u.fx_scale = float(r.FxScale)
	u.desc = DataTables.fill_coins(r.Desc)
	u.passive_desc = DataTables.fill_coins(r.Passive)
	u.star3_desc = DataTables.fill_coins(r.Star3Desc)
	u.attack_fx = r.AttackFx
	u._load_art()
	_parse(r.Params, u._params)
	u._params_star3 = u._params.duplicate()
	_parse(r.Star3, u._params_star3)
	return u


func _load_art() -> void:
	var path := "res://Resources/Unit/%s.png" % id
	if ResourceLoader.exists(path):
		texture = load(path)
		art_rect = Rect2(texture.get_image().get_used_rect())
	path = "res://Resources/Unit/%s_weapon.png" % id
	if ResourceLoader.exists(path):
		weapon = load(path)
	for joint: Array in RIGS.get(id, []):
		rig.append({"part": joint[0], "pivot": joint[1], "texture": load("res://Resources/Unit/%s_%s.png" % [id, joint[0]])})


static func _parse(text: String, into: Dictionary[StringName, float]) -> void:
	for part in text.split(";", false):
		var pair := part.split("=")
		into[StringName(pair[0].strip_edges())] = float(pair[1])


func get_params(star: int) -> Dictionary[StringName, float]:
	return _params_star3 if star >= MAX_STAR else _params


## "목 · 장수"처럼 보여 줄 태그. 태양·달은 고유 태그 하나뿐이다.
func get_tag_text() -> String:
	var tags: Array = [element, job, unique].filter(func(t: StringName) -> bool: return t != &"")
	return "태그 없음" if tags.is_empty() else " · ".join(tags)


func has_tag(tag: StringName) -> bool:
	return element == tag or job == tag


## 도사와 무당은 기운이 차는 방식이 다르다
func is_caster() -> bool:
	return job == &"도사" or job == &"무당" or unique == &"태양" or unique == &"달"


func get_cost() -> int:
	return DataTables.grades[grade].cost
