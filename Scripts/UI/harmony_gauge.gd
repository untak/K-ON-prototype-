class_name HarmonyGauge
extends Control

## 전장 오른쪽 여백의 태극 게이지. 조화가 쌓일 때마다 둘레의 점이 켜지고 아래의 공격력이 오르며, 다 차면 태극이 터진다. 이번 전투의 태극을 다 쓰면 '태극 완료'로 바뀌고 흐려진다.

const RADIUS := 11.0
const YANG := Color("#ffd24a")
const YIN := Color("#5a74e8")

var battle: BattleManager

var _angle := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_angle += delta * (0.4 + (battle.harmony.gauge * 0.9 if battle.is_running and not battle.harmony.is_spent() else 0.0))
	queue_redraw()


func _draw() -> void:
	var at := Vector2(size.x / 2, 22)
	var gauge := battle.harmony.gauge if battle.is_running else 0
	var is_spent := battle.is_running and battle.harmony.is_spent()
	modulate.a = 0.6 if is_spent else 1.0
	draw_set_transform(at, _angle)
	draw_circle(Vector2.ZERO, RADIUS + 1.5, UnitShape.INK)
	draw_circle(Vector2.ZERO, RADIUS, YIN)
	var half := PackedVector2Array()
	for i in 17:
		half.append(Vector2.from_angle(-PI / 2 + PI * i / 16.0) * RADIUS)
	draw_colored_polygon(half, YANG)
	draw_circle(Vector2(0, -RADIUS / 2), RADIUS / 2, YANG)
	draw_circle(Vector2(0, RADIUS / 2), RADIUS / 2, YIN)
	draw_circle(Vector2(0, -RADIUS / 2), 1.8, YIN)
	draw_circle(Vector2(0, RADIUS / 2), 1.8, YANG)
	draw_set_transform(Vector2.ZERO)
	var need := battle.harmony.get_need() if battle.is_running else DataTables.config_int(&"TaegeukCount")
	for i in need:
		var dot := at + Vector2.from_angle(-PI / 2 + TAU * i / need) * (RADIUS + 6.0)
		draw_circle(dot, 3.6, UnitShape.INK)
		draw_circle(dot, 2.6, Color("#fff0b0") if i < gauge or is_spent else UiStyle.LINE)
	draw_string(UiStyle.get_font(), Vector2(0, 55), "태극 완료" if is_spent else "태극 %d/%d" % [mini(gauge, need), need], HORIZONTAL_ALIGNMENT_CENTER, size.x, 9, UiStyle.TEXT if gauge > 0 else UiStyle.TEXT_DIM)
	# 이번 전투에서 조화로 오른 아군 전체 공격력
	var bonus := battle.harmony.get_atk() if battle.is_running else 0.0
	draw_string(UiStyle.get_font(), Vector2(0, 68), "공격 +%d%%" % roundi(bonus), HORIZONTAL_ALIGNMENT_CENTER, size.x, 9, UiStyle.GOLD if bonus > 0.0 else UiStyle.TEXT_DIM)
	if battle.is_running:
		var chances := battle.harmony.chances
		draw_string(UiStyle.get_font(), Vector2(0, -3), "기회 %d" % chances, HORIZONTAL_ALIGNMENT_CENTER, size.x, 9, Color("#fff0b0") if chances > 0 else UiStyle.TEXT_DIM)
	# 누르면 설명이 뜬다는 표시
	var badge := Vector2(size.x - 7, 5)
	draw_circle(badge, 5.5, UiStyle.LINE)
	draw_string(UiStyle.get_font(), badge + Vector2(-5, 3.5), "?", HORIZONTAL_ALIGNMENT_CENTER, 10, 9, UiStyle.TEXT)
