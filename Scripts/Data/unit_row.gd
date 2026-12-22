class_name UnitRow
extends RefCounted

## Resources/Tables/Unit.csv 한 줄. 수치는 전부 정수다.
##   Aps   공속. 100 = 1초에 1번
##   Range / Radius   10 = 한 칸 (어느 칸에서든 트랙에 닿으려면 사거리 20 이상)
##   CcTime   10 = 1초
##   CcValue   SLOW는 %, KNOCKBACK은 10 = 한 칸

const GRADE_NAMES: Array[String] = ["", "일반", "희귀", "영웅", "전설"]
const GRADE_COLORS: Array[Color] = [Color.WHITE, Color("#aeb6c4"), Color("#4aa0ff"), Color("#b46aff"), Color("#ffc23c")]
const COSTS: Array[int] = [0, 1, 2, 3, 5]
const ROLE_NAMES := {&"DEAL": "딜링", &"CC": "CC", &"SUP": "서포팅"}

var id: StringName
var name: String
var grade: int
var role: StringName
var lineage: StringName
var keyword: String
var atk: int
var aps: int
var range_units: int
var attack: StringName
var radius: int
var count: int
var cc: StringName
var cc_value: int
var cc_time: int
var def_down: int
var aura_atk: int
var aura_aps: int
var fx: StringName
var color: Color
var desc: String
var texture: Texture2D


static func from_csv(r: Dictionary) -> UnitRow:
	var u := UnitRow.new()
	u.id = r.Id
	u.name = r.Name
	u.grade = int(r.Grade)
	u.role = r.Role
	u.lineage = r.Lineage
	u.keyword = r.Keyword
	u.atk = int(r.Atk)
	u.aps = int(r.Aps)
	u.range_units = int(r.Range)
	u.attack = r.Attack
	u.radius = int(r.Radius)
	u.count = int(r.Count)
	u.cc = r.Cc
	u.cc_value = int(r.CcValue)
	u.cc_time = int(r.CcTime)
	u.def_down = int(r.DefDown)
	u.aura_atk = int(r.AuraAtk)
	u.aura_aps = int(r.AuraAps)
	u.fx = r.Fx
	u.color = Color(r.Color)
	u.desc = r.Desc
	u.texture = load("res://Resources/Unit/%s.png" % u.id)
	return u


func get_cost() -> int:
	return COSTS[grade]
