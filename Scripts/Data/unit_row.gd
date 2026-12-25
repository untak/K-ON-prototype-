class_name UnitRow
extends RefCounted

## Unit.csv 한 줄. 스킬·고유 효과의 수치는 Params("키=값;키=값")에, 3성에서 바뀌는 값은 Star3에 적는다.

const MAX_STAR := 3

var id: StringName
var name: String
var short_name: String
var grade: int
var element: StringName
var job: StringName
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
	_parse(r.Params, u._params)
	u._params_star3 = u._params.duplicate()
	_parse(r.Star3, u._params_star3)
	return u


static func _parse(text: String, into: Dictionary[StringName, float]) -> void:
	for part in text.split(";", false):
		var pair := part.split("=")
		into[StringName(pair[0].strip_edges())] = float(pair[1])


func get_params(star: int) -> Dictionary[StringName, float]:
	return _params_star3 if star >= MAX_STAR else _params


func has_tag(tag: StringName) -> bool:
	return element == tag or job == tag


## 도사와 무당은 기운이 차는 방식이 다르다
func is_caster() -> bool:
	return job == &"도사" or job == &"무당"


func get_cost() -> int:
	return DataTables.grades[grade].cost
