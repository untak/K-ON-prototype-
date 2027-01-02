class_name HarmonyGauge
extends Control

## 태극 게이지(전장 오른쪽 여백의 작은 것과 조화 패널의 큰 것). 조화가 쌓일 때마다 둘레의 점이 켜지고 아래의 공격력이 오르며, 다 차면 태극이 터진다. 이번 전투의 태극을 다 쓰면 '태극 완료'로 바뀌고 흐려진다.

const RADIUS := 11.0
const YANG := UiStyle.GOLD
const YIN := UiStyle.YIN_LINE

var battle: BattleManager
## 태극과 둘레의 점만 그린다
var compact := false
var show_chances := true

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
		draw_circle(dot, 2.6, UiStyle.TEXT if i < gauge or is_spent else UiStyle.LINE)
	if not compact:
		draw_string(UiStyle.get_font(), Vector2(0, 55), "태극 완료" if is_spent else "태극 %d/%d" % [mini(gauge, need), need], HORIZONTAL_ALIGNMENT_CENTER, size.x, 11, UiStyle.TEXT if gauge > 0 else UiStyle.TEXT_DIM)
	if show_chances and battle.is_running:
		var chances := battle.harmony.chances
		draw_string(UiStyle.get_font(), Vector2(0, 57 if compact else -3), "기회 %d" % chances, HORIZONTAL_ALIGNMENT_CENTER, size.x, 11, UiStyle.TEXT if chances > 0 else UiStyle.TEXT_DIM)
	if compact:
		return
	# 누르면 설명이 뜬다는 표시
	var badge := Vector2(size.x - 7, 5)
	draw_circle(badge, 5.5, UiStyle.LINE)
	draw_string(UiStyle.get_font(), badge + Vector2(-5, 3.5), "?", HORIZONTAL_ALIGNMENT_CENTER, 10, 9, UiStyle.TEXT)
