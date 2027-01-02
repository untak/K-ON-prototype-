class_name HarmonyTip
extends PanelContainer

## 음양 도움말. 음·양의 자리가나 태극 게이지에 커서를 올려 두면 뜨고, 터치에서는 누르면 뜬다(다시 누르거나 다른 곳을 누르면 닫힌다).
## 입력을 읽기만 하고 막지 않아서 기물 끌기와 선택은 그대로 된다.

const WIDTH := 236.0
## 커서가 이만큼(초) 머물러야 뜬다. 지나가기만 할 때는 뜨지 않게
const HOVER_DELAY := 0.3
const YANG_TEXT := "c9a24b"
const YIN_TEXT := "8fa3d9"

## 게이지를 가리키는 주제. 칸은 칸 번호(0 이상)를 쓴다.
const GAUGE := -2
const NONE := -1

var state: RunState
var battle: BattleManager
var board: BoardView
## 지금 보이는 태극(작은 게이지나 조화 패널)의 화면 위치. 없으면 빈 Rect2
var get_gauge_rect: Callable = func() -> Rect2: return Rect2()
## 전장이 화면에 있는가
var is_active: Callable = func() -> bool: return false
## 화면 좌표가 다른 창에 가려졌는가
var is_covered: Callable = func(_point: Vector2) -> bool: return false

var _text := RichTextLabel.new()
var _shown := NONE
## 떠 있는 칸의 기운. 칸이 쓰여 사라지면 도움말도 닫는다
var _kind := &""
var _hover := NONE
var _hover_time := 0.0
var _press_at := Vector2.ZERO
## 누를 때 떠 있던 주제
var _was_shown := NONE


func _init() -> void:
	add_theme_stylebox_override(&"panel", UiStyle.box(UiStyle.INNER, UiStyle.LINE, 1, 8))
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text.bbcode_enabled = true
	_text.fit_content = true
	_text.scroll_active = false
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text.custom_minimum_size.x = WIDTH - 16
	_text.add_theme_font_size_override(&"normal_font_size", 11)
	add_child(_text)
	hide()


func close() -> void:
	_shown = NONE
	_hover = NONE
	hide()


func _input(event: InputEvent) -> void:
	if state == null:
		return
	var is_touch := event.device == InputEvent.DEVICE_ID_EMULATION
	if event is InputEventMouseMotion and not is_touch:
		var topic := _get_topic(event.position)
		if topic != _hover:
			_hover = topic
			_hover_time = 0.0
			if topic != _shown:
				_open(NONE)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_press_at = event.position
			_was_shown = _shown
			_open(NONE)
			return
		var topic := _get_topic(event.position)
		_hover = topic
		_hover_time = HOVER_DELAY  # 끌어다 놓은 뒤에는 커서가 나갔다 와야 다시 뜬다
		if event.position.distance_to(_press_at) > BoardView.DRAG_THRESHOLD or (is_touch and topic == _was_shown):
			return
		if topic >= 0 and state.units.has(topic):
			return  # 기물을 누르면 기물 설명이 뜬다
		_open(topic)


func _process(delta: float) -> void:
	if state == null:
		return
	if _hover != NONE and _hover_time < HOVER_DELAY and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_hover_time += delta / Engine.time_scale
		if _hover_time >= HOVER_DELAY:
			_open(_hover)
	if _shown == NONE:
		return
	if not is_active.call() or is_covered.call(_get_anchor().get_center()) or (_shown == GAUGE and not get_gauge_rect.call().has_area()) or (_shown >= 0 and state.get_tile(_shown) != _kind):
		close()
		return
	_refresh()
	_place()
	modulate.a = minf(modulate.a + delta / Engine.time_scale * 8.0, 1.0)


func _get_topic(point: Vector2) -> int:
	if not is_active.call() or is_covered.call(point):
		return NONE
	if get_gauge_rect.call().has_point(point):
		return GAUGE
	var cell := TrackLayout.get_cell_at(board.to_local(point))
	return cell if cell >= 0 and state.get_tile(cell) != &"" else NONE


func _open(topic: int) -> void:
	_shown = topic
	visible = topic != NONE
	if not visible:
		return
	_kind = state.get_tile(topic) if topic >= 0 else &""
	modulate.a = 0.0  # 글의 높이가 정해진 다음 프레임부터 보인다
	_refresh()


func _get_anchor() -> Rect2:
	if _shown == GAUGE:
		return get_gauge_rect.call()
	var rect := TrackLayout.get_rect(_shown)
	return Rect2(board.to_global(rect.position), rect.size)


## 가리키는 것을 가리지 않게 위에, 위가 좁으면 아래에 놓는다.
func _place() -> void:
	size = get_combined_minimum_size()
	var anchor := _get_anchor()
	var y := anchor.position.y - size.y - 4
	if y < 104:
		y = anchor.end.y + 4
	position = Vector2(clampf(anchor.get_center().x - size.x / 2, 4, 356 - size.x), y)


func _refresh() -> void:
	var text := _describe_gauge() if _shown == GAUGE else _describe_tile(_kind, state.gaze.has(_shown))
	if _text.text != text:
		_text.text = text


static func _name(kind: StringName) -> String:
	return "[color=#%s]%s[/color]" % [YANG_TEXT if kind == &"양" else YIN_TEXT, kind]


static func _mult(key: StringName) -> String:
	return String.num(DataTables.config(key), 1).trim_suffix(".0")


func _describe_tile(kind: StringName, is_gaze: bool) -> String:
	var yang := "사거리 +%d · 공격력 %+d%%" % [DataTables.config_int(&"YangRange"), DataTables.config_int(&"YangAtk")]
	var energy := "기운 회복 %+d%%" % DataTables.config_int(&"YinEnergy")
	var effect := yang if kind == &"양" else energy if DataTables.config(&"YinAtk") == 0.0 else "%s · 공격력 %+d%%" % [energy, DataTables.config_int(&"YinAtk")]
	if state.treasures.has(&"taegeuk"):
		effect = "%s · %s (태극패)" % [yang, energy]
	var other := Harmony.get_opposite(kind)
	return "%s의 자리 · %s\n\n[color=#f1ebd8]음양 조화[/color]\n1. 전투 중 이 자리에 %d초 서면 %s 기운을 머금는다. 쓸 때까지 남는다.\n2. 머금은 기물을 %s의 자리로 옮기면 %s배 스킬이 사거리와 상관없이 바로 나가고, 이번 전투 동안 모두 공격력 +%s%%.\n3. 조화는 웨이브마다 %d번. 못 쓴 기회는 %d번까지 모인다. 둘을 맞바꾸면 함께 터지고 기회는 1번만 쓴다.\n[color=#b3ad9e]%s[/color]" % [
		_name(kind), effect, int(state.get_harmony_config(&"ChargeSeconds")), _name(kind), _name(other), _mult(&"HarmonyPower"), _mult(&"HarmonyAtk"), DataTables.config_int(&"HarmonyPerWave"), int(state.get_harmony_config(&"HarmonyStockMax")),
		"눈빛으로 바뀐 자리는 조화에 쓰면 사라진다." if is_gaze else "음은 가운데 열, 양은 바깥 열에 생기고 웨이브가 시작될 때 바뀐다."]


func _describe_gauge() -> String:
	var need := battle.harmony.get_need() if battle.is_running else int(state.get_harmony_config(&"TaegeukCount"))
	var bonus := int(state.get_harmony_config(&"SwapBonus"))
	var text := "[color=#f1ebd8]태극 게이지[/color]\n기운을 머금은 기물을 반대 자리(%s ↔ %s)로 옮기는 조화 1번에 1 쌓인다.%s\n%d만큼 쌓이면 [color=#f1ebd8]태극[/color]: 아군 모두가 %s배 스킬을 한꺼번에 쓴다. 전투마다 %d번." % [_name(&"양"), _name(&"음"), " 두 기물을 맞바꾸면 %d 더 쌓인다." % bonus if bonus > 0 else "", need, _mult(&"TaegeukPower"), int(state.get_harmony_config(&"TaegeukMax"))]
	var per := DataTables.config(&"HarmonyAtk")
	var cap := int(state.get_harmony_config(&"HarmonyAtkMax"))
	text += "\n\n[color=#f1ebd8]조화 공격력[/color]\n조화가 한 번 터질 때마다 이번 전투 동안 아군 전체 공격력 +%d%% (최대 %d번, +%d%%)." % [roundi(per), cap, roundi(per * cap)]
	if state.has_yinyang():
		text += "\n\n[color=#f4f0ff]음양의 조화[/color]\n태양과 달이 함께 서 있다. 태양이 강해지고 달의 느리게·기운이 커지며, 태양이 느려진 적을 때리면 최대 체력에 비례한 피해가 더해진다."
	if battle.is_running:
		text += "\n\n이번 전투: 조화 %d번 · 남은 기회 %d번 · 모두 공격력 +%s%%\n%s" % [battle.harmony.count, battle.harmony.chances, String.num(battle.harmony.get_atk(), 1).trim_suffix(".0"), "태극을 이미 썼다" if battle.harmony.is_spent() else "태극까지 %d" % maxi(need - battle.harmony.gauge, 0)]
	else:
		text += "\n[color=#b3ad9e]전투가 끝나면 처음부터 다시 쌓는다.[/color]"
	return text
