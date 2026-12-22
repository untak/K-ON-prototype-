class_name WaveRow
extends RefCounted

## Resources/Tables/Wave.csv 한 줄. 전투 1번 = 3웨이브.
##   Time    다음 웨이브까지의 시간(초). 전멸시키면 바로 넘어간다.
##   Spawns  "적Id:수|적Id:수" 순서대로 나온다.

var wave: int
var battle: int
var hp: int
var gold: int
var time: float
var spawns: Array[StringName] = []
var summary: String


static func from_csv(r: Dictionary) -> WaveRow:
	var w := WaveRow.new()
	w.wave = int(r.Wave)
	w.battle = int(r.Battle)
	w.hp = int(r.Hp)
	w.gold = int(r.Gold)
	w.time = float(r.Time)
	var parts: PackedStringArray = []
	for group: String in r.Spawns.split("|"):
		var pair := group.split(":")
		for i in int(pair[1]):
			w.spawns.append(StringName(pair[0]))
		parts.append("%s %s" % [DataTables.enemies[StringName(pair[0])].name, pair[1]])
	w.summary = " · ".join(parts)
	return w
