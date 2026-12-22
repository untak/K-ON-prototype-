class_name TileRow
extends RefCounted

## Resources/Tables/Tile.csv 한 줄. 특수 타일(명당). Aura 1이면 인접 칸에도 Aps·Range가 적용된다.

const GOLD_ID := &"GOLD"

var id: StringName
var name: String
var short_name: String
var color: Color
var atk: int
var aps: int
var range_units: int
var aura: bool
var gold: int
var desc: String


static func from_csv(r: Dictionary) -> TileRow:
	var t := TileRow.new()
	t.id = r.Id
	t.name = r.Name
	t.short_name = r.Short
	t.color = Color(r.Color)
	t.atk = int(r.Atk)
	t.aps = int(r.Aps)
	t.range_units = int(r.Range)
	t.aura = r.Aura == "1"
	t.gold = int(r.Gold)
	t.desc = r.Desc
	return t


func is_gold() -> bool:
	return id == GOLD_ID
