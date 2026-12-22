class_name EnemyRow
extends RefCounted

## Resources/Tables/Enemy.csv 한 줄. HpPct는 Wave.csv의 Hp에 곱하는 %, Speed는 px/초, CcResist는 CC 시간·거리 감소 %.

var id: StringName
var name: String
var hp_pct: int
var defense: int
var speed: int
var size: int
var cc_resist: int
var texture: Texture2D


static func from_csv(r: Dictionary) -> EnemyRow:
	var e := EnemyRow.new()
	e.id = r.Id
	e.name = r.Name
	e.hp_pct = int(r.HpPct)
	e.defense = int(r.Def)
	e.speed = int(r.Speed)
	e.size = int(r.Size)
	e.cc_resist = int(r.CcResist)
	e.texture = load("res://Resources/Enemy/%s.png" % e.id)
	return e
