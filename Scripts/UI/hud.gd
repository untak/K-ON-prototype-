class_name Hud
extends CanvasLayer

## 화면 UI 전체 (기준 해상도 360x720). 위 104: 정보와 시너지 / 가운데 432: 전장 / 아래 184: 상점과 버튼.
## 상태는 읽기만 하고, 게임 흐름에 관한 행동은 신호로 알린다.

signal start_pressed
signal speed_changed(speed: int)
signal menu_pressed

const BOTTOM_TOP := 536.0
const BOTTOM := Rect2(6, BOTTOM_TOP + 2, 348, 180)

var state: RunState
var battle: BattleManager
var board: BoardView
var popup := PopupBox.new()
var awaken := AwakenFx.new()
var synergy := SynergyPanel.new()

var _top := Control.new()
var _bottom := Control.new()
var _hp := UiStyle.label("", 11, Color("#ff8a7a"))
var _info := UiStyle.label("", 11, UiStyle.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
var _map := StageMap.new()
var _strip := TagStrip.new()
var _speed_button: Button
var _cards: Array[ShopCard] = []
var _coins := UiStyle.label("", 16, UiStyle.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
var _exp_button: Button
var _reroll_button: Button
var _treasure_button: Button
var _start_button: Button
var _slow_bar := ProgressBar.new()
var _slow_text := UiStyle.label("", 10, UiStyle.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
var _detail := UiStyle.panel(Color("#141822"), UiStyle.LINE.lightened(0.3), 6)
var _detail_text := RichTextLabel.new()
var _detail_sell: Button
var _detail_row: UnitRow
var _sell_zone := UiStyle.panel(Color("#5a1e1e"), Color("#ff7a5a"))
var _sell_text := UiStyle.label("", 18, UiStyle.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
var _toasts := VBoxContainer.new()
var _speed := 1


func _ready() -> void:
	for layer: Control in [_top, _bottom]:
		layer.set_anchors_preset(Control.PRESET_FULL_RECT)
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(layer)
		layer.hide()
	_build_top()
	_build_bottom()
	_build_detail()
	UiStyle.place(synergy, Rect2(8, 106, 344, 100), self)
	synergy.hide()
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiStyle.place(_toasts, Rect2(0, 388, 360, 40), self)
	add_child(awaken)
	add_child(popup)


func setup(run_state: RunState) -> void:
	state = run_state
	_map.state = state
	_strip.state = state
	synergy.state = state
	state.changed.connect(refresh)
	state.tier_raised.connect(_on_tier_raised)
	state.notice.connect(toast)
	_detail.hide()
	_sell_zone.hide()
	synergy.hide()
	popup.hide()
	_top.show()
	_bottom.show()
	refresh()


func hide_game() -> void:
	_top.hide()
	_bottom.hide()
	_detail.hide()
	synergy.hide()


#region 만들기

func _build_top() -> void:
	UiStyle.place(_hp, Rect2(6, 2, 56, 24), _top)
	UiStyle.place(_map, Rect2(58, 2, 98, 24), _top)
	UiStyle.place(_info, Rect2(150, 2, 118, 24), _top)
	_speed_button = UiStyle.button("1배속", UiStyle.BLUE, 11, func() -> void: set_speed(3 - _speed))
	UiStyle.place(_speed_button, Rect2(270, 2, 46, 24), _top)
	UiStyle.place(UiStyle.button("메뉴", UiStyle.PANEL.lightened(0.08), 11, menu_pressed.emit), Rect2(319, 2, 36, 24), _top)
	_strip.tag_pressed.connect(func(tag: StringName) -> void:
		if synergy.visible and synergy.selected == tag:
			synergy.hide()
		else:
			synergy.open(tag))
	UiStyle.place(_strip, Rect2(5, 28, 350, 73), _top)


func _build_bottom() -> void:
	_treasure_button = UiStyle.button("보물 고르기", UiStyle.PURPLE, 12, func() -> void: popup.show())
	UiStyle.place(_treasure_button, Rect2(6, 539, 108, 33), _bottom)
	_start_button = UiStyle.button("", UiStyle.RED, 13, start_pressed.emit)
	UiStyle.place(_start_button, Rect2(6, 539, 348, 33), _bottom)
	# 전투 중에는 그 자리에 '느려지기' 남은 시간을 보여 준다
	_slow_bar.show_percentage = false
	_slow_bar.max_value = DataTables.config(&"DragSlowSeconds")
	_slow_bar.add_theme_stylebox_override(&"background", UiStyle.box(Color("#12141c"), UiStyle.LINE))
	_slow_bar.add_theme_stylebox_override(&"fill", UiStyle.box(Color("#3a5a8a"), Color.TRANSPARENT, 0))
	_slow_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiStyle.place(_slow_bar, Rect2(6, 547, 348, 17), _bottom)
	UiStyle.place(_slow_text, Rect2(6, 547, 348, 17), _bottom)
	var shop := HBoxContainer.new()
	shop.add_theme_constant_override(&"separation", 3)
	UiStyle.place(shop, Rect2(6, 575, 348, 100), _bottom)
	for i in DataTables.config_int(&"ShopSize"):
		var card := ShopCard.new()
		card.buy_pressed.connect(_buy_random.bind(i))
		card.drag_started.connect(_drag_card.bind(i))
		card.info_requested.connect(show_row)
		shop.add_child(card)
		_cards.append(card)
	_exp_button = UiStyle.button("", UiStyle.BLUE, 11, func() -> void: state.buy_exp())
	UiStyle.place(_exp_button, Rect2(6, 679, 128, 38), _bottom)
	UiStyle.place(_coins, Rect2(136, 679, 88, 38), _bottom)
	_reroll_button = UiStyle.button("", UiStyle.GREEN, 11, func() -> void: state.reroll_shop())
	UiStyle.place(_reroll_button, Rect2(226, 679, 128, 38), _bottom)
	_sell_text.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sell_zone.add_child(_sell_text)
	_sell_zone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiStyle.place(_sell_zone, BOTTOM, _bottom)


func _build_detail() -> void:
	var row := HBoxContainer.new()
	_detail_text.bbcode_enabled = true
	_detail_text.scroll_active = false
	_detail_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_detail_text.add_theme_font_size_override(&"normal_font_size", 11)
	_detail_text.add_theme_constant_override(&"line_separation", 0)
	row.add_child(_detail_text)
	var side := VBoxContainer.new()
	side.custom_minimum_size.x = 60
	var close := UiStyle.button("닫기", UiStyle.PANEL.lightened(0.1), 11, func() -> void: board.select(-1))
	close.custom_minimum_size.y = 32
	side.add_child(close)
	_detail_sell = UiStyle.button("", UiStyle.RED, 11, func() -> void: board.sell_requested.emit(board.selected))
	_detail_sell.custom_minimum_size.y = 40
	side.add_child(_detail_sell)
	row.add_child(side)
	_detail.add_child(row)
	UiStyle.place(_detail, Rect2(6, 538, 348, 137), self)
	_detail.hide()

#endregion


#region 갱신

func refresh() -> void:
	refresh_info()
	for i in _cards.size():
		var row := state.shop[i]
		var mergeable := row != null and state.units.values().any(func(p: UnitPiece) -> bool: return p.row == row and p.star == 1)
		_cards[i].show_unit(row, row != null and state.coins >= row.get_cost() and (state.has_free_cell() or mergeable), mergeable)
	var need := state.get_exp_needed()
	var cost := DataTables.config_coins(&"ExpCostSC")
	_exp_button.text = "LV %d · 최대" % state.level if need == 0 else "LV %d   EXP %d/%d\n레벨업 %d엽전 (+%d)" % [state.level, state.experience, need, cost, DataTables.config_int(&"ExpGain")]
	_exp_button.disabled = need == 0 or state.coins < cost
	_coins.text = "%d 엽전" % state.coins
	_reroll_button.text = "새로고침\n%d엽전" % DataTables.config_coins(&"RerollCostSC")
	_reroll_button.disabled = state.coins < DataTables.config_coins(&"RerollCostSC")
	var is_treasure: bool = state.get_segment().kind == &"TREASURE"
	_treasure_button.visible = is_treasure and not state.treasure_offers.is_empty()
	_start_button.visible = not state.in_battle
	_start_button.position.x = 118 if _treasure_button.visible else 6
	_start_button.size.x = 354 - _start_button.position.x
	_start_button.disabled = state.get_segment().kind == &"BATTLE" and state.units.is_empty()
	_start_button.text = "%s 시작" % state.get_battle().name if state.get_segment().kind == &"BATTLE" else "다음 구간으로"
	_slow_bar.visible = state.in_battle
	_slow_text.visible = state.in_battle
	_map.queue_redraw()
	_strip.queue_redraw()
	synergy.refresh()
	if _detail.visible:
		show_detail(board.selected) if _detail_row == null else show_row(_detail_row)


## 매 프레임 불러도 되는 가벼운 부분
func refresh_info(slow_left: float = 0.0) -> void:
	_hp.text = "생명 %d" % state.hp
	if battle.is_running:
		var seconds := ceili(maxf(battle.time_left, 0.0))
		@warning_ignore("integer_division")
		_info.text = "%d:%02d  적 %d/%d" % [seconds / 60, seconds % 60, battle.enemies.size(), DataTables.config_int(&"EnemyLimit")]
		_slow_bar.value = slow_left
		_slow_text.text = "끄는 동안 느려지기 %.0f초" % slow_left
	else:
		_info.text = {&"BATTLE": "준비", &"EVENT": "이벤트", &"TREASURE": "보물 상점"}[state.get_segment().kind]


func show_detail(cell: int) -> void:
	_detail_row = null
	_detail.visible = cell >= 0 and state.units.has(cell)
	if not _detail.visible:
		return
	var piece := state.units[cell]
	var s := state.get_stats(cell)
	var head := "공격력 %d · 초당 %.2f회 · 사거리 %d" % [roundi(s.get_atk(piece.atk_bonus)), 1.0 / s.get_interval(piece.get_haste()), s.range_cells]
	if s.is_yang:
		head += " · [color=#ffd24a]양[/color]"
	if s.is_yin:
		head += " · [color=#9aa8ff]음[/color]"
	_detail_text.text = _describe(piece.row, piece.star, head)
	_detail_sell.show()
	_detail_sell.text = "판매\n+%d엽전" % piece.get_sell_price()


## 상점 카드를 길게 눌렀을 때: 사기 전에 보는 설명
func show_row(row: UnitRow) -> void:
	_detail_row = row
	_detail.show()
	_detail_text.text = _describe(row, 1, "공격력 %d · 초당 %.1f회 · 사거리 %d" % [row.atk, row.aps, row.range_cells])
	_detail_sell.hide()


func _describe(row: UnitRow, star: int, head: String) -> String:
	var grade: Dictionary = DataTables.grades[row.grade]
	var text := "[color=#%s]%s %s[/color]  %s · %s · %s\n%s\n" % [grade.color.to_html(false), row.name, "★".repeat(star), grade.name, row.element, row.job, head]
	text += "[color=#5ab4ff]%s[/color] (기운 %d) %s" % [row.skill, row.max_energy, row.desc]
	if row.passive_desc != "":
		text += "\n[color=#7affb0]항상[/color] " + row.passive_desc
	return text + "\n[color=#%s]3성[/color] %s" % ["ffe066" if star >= UnitRow.MAX_STAR else "9aa0b0", row.star3_desc]


func show_sell_zone(cell: int) -> void:
	_sell_zone.visible = cell >= 0
	if cell >= 0:
		_sell_text.text = "여기에 놓으면 판매\n+%d엽전" % state.units[cell].get_sell_price()


func show_cancel_zone(active: bool) -> void:
	_sell_zone.visible = active
	_sell_text.text = "여기에 놓으면 취소"


func _buy_random(slot: int) -> void:
	if _check_coins(slot) and not state.buy(slot):
		toast("빈칸이 없다. 같은 1성 위로 끌어 놓자")


func _drag_card(slot: int) -> void:
	if _check_coins(slot):
		board.begin_buy_drag(slot)


func _check_coins(slot: int) -> bool:
	var row := state.shop[slot]
	if row != null and state.coins < row.get_cost():
		toast("엽전이 부족하다")
	return row != null and state.coins >= row.get_cost()


func is_sell_area(point: Vector2) -> bool:
	return point.y >= BOTTOM_TOP


func _on_tier_raised(tag: StringName, tier: int) -> void:
	if tier == DataTables.get_top_tier(tag):
		synergy.hide()
		awaken.play(tag, tier)
	else:
		toast("%s %d" % [tag, DataTables.synergies[tag][tier - 1].count], BoardView.get_tag_color(tag).lightened(0.3))


func toast(text: String, color: Color = UiStyle.GOLD) -> void:
	var l := UiStyle.label(text, 17, color, HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_color_override(&"font_outline_color", UnitShape.INK)
	l.add_theme_constant_override(&"outline_size", 6)
	_toasts.add_child(l)
	if _toasts.get_child_count() > 4:
		_toasts.get_child(0).queue_free()
	var tween := l.create_tween().set_ignore_time_scale()
	tween.tween_interval(1.0)
	tween.tween_property(l, ^"modulate:a", 0.0, 0.4)
	tween.tween_callback(l.queue_free)


func set_speed(speed: int) -> void:
	_speed = speed
	_speed_button.text = "%d배속" % speed
	speed_changed.emit(speed)

#endregion


#region 대화 상자

## 구간이 넘어갈 때 크게 보여 주는 지도
func add_big_map() -> void:
	var map := StageMap.new()
	map.state = state
	map.gap = 44.0
	map.radius = 10.0
	map.custom_minimum_size = Vector2(24 + (state.segments.size() - 1) * map.gap, 30)
	map.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	popup.add(map)


func show_title(on_start: Callable) -> void:
	hide_game()
	popup.open("K-ON", UiStyle.GOLD)
	popup.add_text("첫 시험판", 12, UiStyle.TEXT_DIM)
	popup.add_button("새로 시작", UiStyle.RED, on_start.bind(&"ACT1"))
	popup.add_text("1막 여섯 구간. 처음부터 빌드를 쌓는다.", 11, UiStyle.TEXT_DIM)
	popup.add_button("후반 체험", UiStyle.PURPLE, on_start.bind(&"TRIAL"))
	popup.add_text("화 8 · 저승 7에서 9단계를 켜고 목야유광 잡기", 11, UiStyle.TEXT_DIM)
	_add_merge_button(func() -> void:
		RunState.auto_merge = not RunState.auto_merge
		show_title(on_start))


func _add_merge_button(on_toggle: Callable) -> void:
	popup.add_button("합성 방식: %s" % ("자동 (모이면 저절로)" if RunState.auto_merge else "직접 (끌어서 겹치기)"), UiStyle.BLUE, on_toggle)


func show_result(result: Dictionary, lost: int, on_next: Callable) -> void:
	popup.open("승리" if result.won else "패배", UiStyle.GOLD if result.won else Color("#ff7a6a"))
	var reason := "%d초 만에 모두 잡았다." % roundi(result.time)
	if result.overrun:
		reason = "적이 %d마리 쌓였다." % DataTables.config_int(&"EnemyLimit")
	elif not result.won:
		reason = "보스를 놓쳤다." if result.boss_alive else "적 %d/%d마리가 남았다." % [result.left, result.total]
	popup.add_text(reason)
	popup.add_text("생명력 %s → %d" % ["-%d" % lost if lost > 0 else "그대로", state.hp], 13, Color("#ff8a7a") if lost > 0 else UiStyle.TEXT)
	popup.add_text("경험치 +%d · 상점 새로고침" % DataTables.config_int(&"ExpPerBattle"), 11, UiStyle.TEXT_DIM)
	add_big_map()
	popup.add_button("다음", UiStyle.GREEN, on_next)


func show_event(id: StringName, on_done: Callable) -> void:
	var info: Dictionary = DataTables.events[id]
	popup.open(info.name)
	popup.add_text(info.desc)
	popup.add_text("생명력 %d · 엽전 %d" % [state.hp, state.coins], 11, UiStyle.TEXT_DIM)
	var labels: Array = {
		&"bet": ["%d엽전을 건다 (%d%%로 %d엽전)" % [info.cost, info.chance, info.gain]],
		&"shaman": ["생명력 %d을 내고 무작위 희귀 2성을 받는다" % info.cost],
		&"shrine": ["%d엽전을 줍는다" % info.gain, "무작위 영웅 1성을 데려간다"],
	}[id]
	for i: int in labels.size():
		popup.add_button(labels[i], UiStyle.PURPLE, func() -> void:
			var text := state.choose_event(id, i)
			state.log.events.append("%s - %s" % [info.name, text])
			popup.open(info.name)
			popup.add_text(text, 13)
			popup.add_button("다음", UiStyle.GREEN, on_done), state.can_choose(id, i))
	popup.add_button("그냥 지나간다", UiStyle.PANEL.lightened(0.1), func() -> void:
		state.log.events.append("%s - 지나감" % info.name)
		on_done.call())


func show_treasures() -> void:
	var cost := DataTables.config_coins(&"TreasureCostSC")
	popup.open("보물 상점")
	popup.add_text("하나만 살 수 있다. 가진 엽전 %d" % state.coins, 11, UiStyle.TEXT_DIM)
	for id in state.treasure_offers:
		var info: Dictionary = DataTables.treasures[id]
		popup.add_button("%s  %d엽전\n%s" % [info.name, cost, info.desc], UiStyle.PURPLE, func() -> void:
			if id == &"ribbon":
				_show_ribbon()
			else:
				_buy_treasure(id), state.coins >= cost).custom_minimum_size.y = 44
	popup.add_button("나중에 고르기 (기물 상점 보기)", UiStyle.PANEL.lightened(0.1), popup.hide)


func _show_ribbon() -> void:
	popup.open("어느 오행을 +1 할까")
	for tag in DataTables.ELEMENTS:
		popup.add_button("%s  %d → %d" % [tag, state.counts[tag], state.counts[tag] + 1], BoardView.get_tag_color(tag).darkened(0.45), func() -> void: _buy_treasure(&"ribbon", tag))
	popup.add_button("뒤로", UiStyle.PANEL.lightened(0.1), show_treasures)


func _buy_treasure(id: StringName, tag: StringName = &"") -> void:
	popup.hide()
	if state.buy_treasure(id, tag):
		GameSfx.treasure()
		toast("%s을(를) 얻었다" % DataTables.treasures[id].name)


func show_menu(on_quit: Callable, on_close: Callable) -> void:
	popup.open("잠시 멈춤")
	popup.add_text("보물: " + ("없음" if state.treasures.is_empty() else ", ".join(state.treasures.map(func(id: StringName) -> String: return "%s (%s)" % [DataTables.treasures[id].name, DataTables.treasures[id].desc]))), 11, UiStyle.TEXT_DIM)
	popup.add_button("계속하기", UiStyle.GREEN, on_close)
	var muted := AudioServer.is_bus_mute(0)
	popup.add_button("소리 켜기" if muted else "소리 끄기", UiStyle.BLUE, func() -> void:
		AudioServer.set_bus_mute(0, not muted)
		show_menu(on_quit, on_close))
	_add_merge_button(func() -> void:
		state.set_auto_merge(not RunState.auto_merge)
		show_menu(on_quit, on_close))
	popup.add_button("이번 판 그만두고 기록 보기", UiStyle.RED, on_quit)


func show_record(on_title: Callable) -> void:
	popup.open(state.log.ending)
	var record := RichTextLabel.new()
	record.custom_minimum_size = Vector2(280, 250)
	record.add_theme_font_size_override(&"normal_font_size", 11)
	popup.add(record)
	record.text = state.log.to_text()
	for q in RunLog.QUESTIONS.size():
		popup.add_text(RunLog.QUESTIONS[q], 11)
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		popup.add(row)
		var buttons: Array[Button] = []
		for score in range(1, 6):
			var b := UiStyle.button(str(score), UiStyle.PANEL.lightened(0.1), 12, func() -> void:
				state.log.answers[q] = score
				for i in buttons.size():
					UiStyle.paint_button(buttons[i], UiStyle.PURPLE if i < score else UiStyle.PANEL.lightened(0.1))
				record.text = state.log.to_text())
			b.custom_minimum_size = Vector2(44, 26)
			row.add_child(b)
			buttons.append(b)
	var copy := popup.add_button("기록 복사", UiStyle.GREEN, Callable())
	copy.pressed.connect(func() -> void:
		if OS.has_feature("web"):
			JavaScriptBridge.get_interface("window").showRecord(state.log.to_text())
			return
		DisplayServer.clipboard_set(state.log.to_text())
		copy.text = "복사했다")
	popup.add_button("처음 화면으로", UiStyle.BLUE, on_title)

#endregion
