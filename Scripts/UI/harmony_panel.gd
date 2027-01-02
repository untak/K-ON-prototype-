class_name HarmonyPanel
extends Control

## 전투 중 상점을 접은 자리의 음양 조화 안내: 큰 태극, 옮길 기물과 갈 자리 한 줄, 기회·태극·아군 공격.

var battle: BattleManager
var board: BoardView
var gauge := HarmonyGauge.new()


func _init() -> void:
	gauge.compact = true
	gauge.show_chances = false
	gauge.position = Vector2(8, 10)
	gauge.size = Vector2(42, 44)
	gauge.scale = Vector2.ONE * 1.9
	add_child(gauge)


func _process(_delta: float) -> void:
	if is_visible_in_tree():
		queue_redraw()


func _draw() -> void:
	draw_style_box(UiStyle.box(UiStyle.INNER, UiStyle.LINE), Rect2(Vector2.ZERO, size))
	if battle == null or not battle.is_running:
		return
	var harmony := battle.harmony
	var state := board.state
	var title := "음양 조화"
	var sub := "음·양의 자리에 선 기물이 기운을 머금는다"
	var pair := board.get_ready_pair()
	if harmony.is_spent():
		title = "태극 완료"
		sub = "이번 전투의 태극을 다 썼다"
	elif not pair.is_empty():
		var piece := state.units[pair[0]]
		var kind := Harmony.get_opposite(piece.charge)
		title = "%s → %s의 자리" % [piece.row.name, kind]
		sub = "%s 기운을 머금었다. 옮기면 조화" % piece.charge
	elif harmony.chances <= 0:
		sub = "이번 웨이브의 기회를 다 썼다"
	var font := UiStyle.get_font()
	draw_string(UiStyle.TITLE_FONT, Vector2(104, 32), title, HORIZONTAL_ALIGNMENT_LEFT, size.x - 112, 16, UiStyle.TEXT)
	draw_string(font, Vector2(104, 54), sub, HORIZONTAL_ALIGNMENT_LEFT, size.x - 112, 12, UiStyle.TEXT_DIM)
	var need := harmony.get_need()
	draw_string(font, Vector2(104, 82), "기회 %d    태극 %d/%d    아군 공격 +%d%%" % [harmony.chances, mini(harmony.gauge, need), need, roundi(harmony.get_atk())], HORIZONTAL_ALIGNMENT_LEFT, size.x - 108, 12, UiStyle.TEXT)
	var badge := Vector2(size.x - 12, 12)
	draw_circle(badge, 6.5, UiStyle.LINE)
	draw_string(font, badge + Vector2(-5, 4), "?", HORIZONTAL_ALIGNMENT_CENTER, 10, 11, UiStyle.TEXT)
