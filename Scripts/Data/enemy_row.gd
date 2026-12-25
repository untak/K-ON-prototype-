class_name EnemyRow
extends RefCounted

## Enemy.csv 한 줄. View: DIR = 방향별 그림, TURN = 위를 보는 그림을 돌림, WHALE = 왼쪽을 보는 그림을 돌리거나 뒤집음

const DIR := "res://Resources/Enemy/"
const DIRECTIONS: Dictionary[Vector2, String] = {Vector2.RIGHT: "east", Vector2.DOWN: "south", Vector2.LEFT: "west", Vector2.UP: "north"}

var id: StringName
var name: String
var hp_mult: float
var speed: float
## 빠져나갈 때 잃는 생명력 (보스는 막마다 다르다)
var leak: int
## 거타지가 더 아프게 때리는 여우인가
var is_fox: bool
var view: StringName
var scale: float
## 진행 방향 -> 그림 (한 장짜리는 모두 같은 그림)
var textures: Dictionary[Vector2, Texture2D] = {}


static func from_csv(r: Dictionary) -> EnemyRow:
	var e := EnemyRow.new()
	e.id = r.Id
	e.name = r.Name
	e.hp_mult = float(r.HpMult)
	e.speed = float(r.Speed)
	e.leak = int(r.Leak)
	e.is_fox = r.Fox == "1"
	e.view = r.View
	e.scale = float(r.Scale)
	for d in DIRECTIONS:
		var file: String = {&"TURN": "up", &"WHALE": "left"}.get(e.view, DIRECTIONS[d])
		e.textures[d] = load("%s%s/%s.png" % [DIR, r.Folder, file])
	return e
