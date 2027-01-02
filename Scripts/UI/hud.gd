class_name Hud
extends CanvasLayer

## 화면 UI 전체 (기준 해상도 360x720). 위 104: 정보와 시너지 / 전장 384 / 대기석과 시작·웨이브 버튼 60 / 상점과 버튼 172.
## 상태는 읽기만 하고, 게임 흐름에 관한 행동은 신호로 알린다.

signal start_pressed
signal speed_changed(speed: int)
signal menu_pressed
signal pause_pressed
signal myth_pressed
signal tutorial_pressed

## 여기부터 아래에 기물을 놓으면 판매
const BOTTOM_TOP := 550.0
const BOTTOM := Rect2(6, BOTTOM_TOP + 1, 348, 167)
## 대기석 오른쪽 자리
const SIDE := Rect2(184, 492, 170, 56)
## 길 오른쪽 여백의 피해량 버튼
const DAMAGE_BUTTON := Rect2(320, 440, 38, 44)

var state: RunState
var battle: BattleManager
var board: BoardView
var popup := PopupBox.new()
## 전투를 멈추고 정보만 보는 중
var is_paused := false
var awaken := AwakenFx.new()
var synergy := SynergyPanel.new()
var hurt := HurtFx.new()
var damage := DamagePanel.new()
var stories := StoryPanel.new()
var treasures := TreasurePanel.new()
var story_bar := StoryBar.new()
var gauge := HarmonyGauge.new()
var tip := HarmonyTip.new()

var _top := Control.new()
var _bottom := Control.new()
var _hp := UiStyle.label("", 11, Color("#ff8a7a"))
var _info := UiStyle.label("", 11, UiStyle.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
var _map := StageMap.new()
var _strip := TagStrip.new()
var _speed_button: Button
var _pause_button: Button
## 전장을 두르는 테두리. 일시 정지 중에만 보인다
var _pause_frame := Panel.new()
var _shop := HBoxContainer.new()
var _cards: Array[ShopCard] = []
var _coins := UiStyle.label("", 16, UiStyle.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
var _exp_button: Button
var _treasure_button: Button
var _reroll_button: Button
## 보드를 보려고 잠깐 닫은 선택 창을 다시 여는 함수
var _pending := Callable()
var _wave_text := UiStyle.label("", 11, UiStyle.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
var _start_button: Button
var _slow_bar := ProgressBar.new()
var _slow_text := UiStyle.label("", 9, UiStyle.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
var _detail := UiStyle.panel(UiStyle.INNER, UiStyle.LINE.lightened(0.3), 6)
var _detail_text := RichTextLabel.new()
var _detail_sell: Button
var _detail_row: UnitRow
var _sell_zone := UiStyle.panel(Color("#5a1e1e"), Color("#ff7a5a"))
var _sell_text := UiStyle.label("", 18, UiStyle.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
var _interest := UiStyle.label("", 10, UiStyle.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER)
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
	UiStyle.place(stories, Rect2(8, 104, 344, 100), self)
	stories.hide()
	tip.gauge = gauge
	tip.is_covered = func(point: Vector2) -> bool:
		return popup.visible or [synergy, stories, treasures, damage, _detail].any(func(c: Control) -> bool: return c.visible and c.get_global_rect().has_point(point))
	add_child(tip)
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiStyle.place(_toasts, Rect2(0, 340, 360, 40), self)
	add_child(hurt)
	add_child(awaken)
	add_child(popup)
	UiStyle.place(treasures, Rect2(8, 104, 344, 60), self)
	for panel: Control in [treasures, damage]:  # 보상 창의 전설 카드보다도 위에 보인다
		panel.z_index = 2
	treasures.hide()
	UiStyle.place(damage, Rect2(6, 551, 348, 163), self)  # 보상과 기록 창 위에서도 보이게


func setup(run_state: RunState) -> void:
	state = run_state
	_map.state = state
	_strip.state = state
	synergy.state = state
	damage.state = state
	treasures.state = state
	stories.state = state
	story_bar.state = state
	story_bar.battle = battle
	gauge.battle = battle
	tip.state = state
	tip.battle = battle
	tip.board = board
	tip.close()
	state.changed.connect(refresh)
	state.tier_raised.connect(_on_tier_raised)
	state.notice.connect(toast)
	state.story_completed.connect(_on_story_completed)
	_detail.hide()
	_sell_zone.hide()
	synergy.hide()
	stories.hide()
	treasures.hide()
	damage.hide()
	popup.hide()
	_pending = Callable()
	_top.show()
	_bottom.show()
	refresh()


func hide_game() -> void:
	_top.hide()
	_bottom.hide()
	_detail.hide()
	synergy.hide()
	stories.hide()
	treasures.hide()
	damage.hide()


#region 만들기

func _build_top() -> void:
	UiStyle.place(_hp, Rect2(6, 2, 56, 24), _top)
	UiStyle.place(_map, Rect2(58, 2, 98, 24), _top)
	UiStyle.place(_info, Rect2(144, 2, 86, 24), _top)
	_pause_button = UiStyle.button("멈춤", UiStyle.PANEL.lightened(0.08), 11, pause_pressed.emit)
	UiStyle.place(_pause_button, Rect2(231, 2, 36, 24), _top)
	_speed_button = UiStyle.button("1배속", UiStyle.BUTTON, 11, func() -> void: set_speed(3 - _speed))
	UiStyle.place(_speed_button, Rect2(270, 2, 46, 24), _top)
	UiStyle.place(UiStyle.button("메뉴", UiStyle.PANEL.lightened(0.08), 11, menu_pressed.emit), Rect2(319, 2, 36, 24), _top)
	_strip.tag_pressed.connect(func(tag: StringName) -> void:
		if synergy.visible and synergy.selected == tag:
			synergy.hide()
		else:
			treasures.hide()
			synergy.open(tag))
	UiStyle.place(_strip, Rect2(5, 28, 350, 73), _top)


func _build_bottom() -> void:
	UiStyle.place(UiStyle.button("설화\n책", UiStyle.PANEL.lightened(0.08), 11, _toggle_stories), Rect2(2, 440, 38, 44), _bottom)
	story_bar.story_pressed.connect(_press_story)
	UiStyle.place(story_bar, Rect2(2, 106, 38, 330), _bottom)
	UiStyle.place(gauge, Rect2(318, 364, 42, 74), _bottom)
	_treasure_button = UiStyle.button("", UiStyle.PANEL.lightened(0.08), 11, toggle_treasures)
	UiStyle.place(_treasure_button, Rect2(320, 106, 38, 44), _bottom)
	UiStyle.place(UiStyle.button("피해\n통계", UiStyle.PANEL.lightened(0.08), 11, toggle_damage), DAMAGE_BUTTON, _bottom)
	_start_button = UiStyle.button("", UiStyle.ACTION, 14, start_pressed.emit)
	UiStyle.titled(_start_button)
	UiStyle.place(_start_button, SIDE, _bottom)
	UiStyle.place(_wave_text, Rect2(SIDE.position, Vector2(SIDE.size.x, 14)), _bottom)
	# 전투 중에는 부르기 버튼 아래에 '느려지기' 남은 시간을 보여 준다
	_slow_bar.show_percentage = false
	_slow_bar.max_value = DataTables.config(&"DragSlowSeconds")
	_slow_bar.add_theme_stylebox_override(&"background", UiStyle.box(UiStyle.BG, UiStyle.LINE))
	_slow_bar.add_theme_stylebox_override(&"fill", UiStyle.box(UiStyle.TEXT_DIM, Color.TRANSPARENT, 0))
	_slow_bar.add_theme_font_size_override(&"font_size", 1)
	_slow_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiStyle.place(_slow_bar, Rect2(SIDE.position.x, 533, SIDE.size.x, 15), _bottom)
	UiStyle.place(_slow_text, Rect2(SIDE.position.x, 533, SIDE.size.x, 15), _bottom)
	_shop.add_theme_constant_override(&"separation", 3)
	UiStyle.place(_shop, Rect2(6, 553, 348, 110), _bottom)
	for i in DataTables.config_int(&"ShopSize"):
		var card := ShopCard.new()
		card.buy_pressed.connect(_buy.bind(i))
		card.drag_started.connect(_drag_card.bind(i))
		card.info_requested.connect(show_row)
		_shop.add_child(card)
		_cards.append(card)
	_exp_button = UiStyle.button("", UiStyle.BUTTON, 11, func() -> void:
		if _is_blocked():
			return
		if state.myth_pending:
			myth_pressed.emit()
		else:
			state.buy_exp())
	UiStyle.place(_exp_button, Rect2(6, 668, 128, 46), _bottom)
	UiStyle.place(_coins, Rect2(136, 670, 88, 26), _bottom)
	UiStyle.place(_interest, Rect2(136, 696, 88, 16), _bottom)
	_reroll_button = UiStyle.button("", UiStyle.BUTTON, 11, func() -> void:
		if not _is_blocked():
			state.reroll_shop())
	UiStyle.place(_reroll_button, Rect2(226, 668, 128, 46), _bottom)
	_pause_frame.add_theme_stylebox_override(&"panel", UiStyle.box(Color(UiStyle.TEXT, 0.06), UiStyle.TEXT, 2, 0))
	_pause_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pause_frame.hide()
	UiStyle.place(_pause_frame, Rect2(41, 103, 278, 386), _bottom)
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
	_detail_sell = UiStyle.button("", UiStyle.ACTION, 11, func() -> void: board.sell_requested.emit(board.selected))
	_detail_sell.custom_minimum_size.y = 40
	side.add_child(_detail_sell)
	row.add_child(side)
	_detail.add_child(row)
	UiStyle.place(_detail, Rect2(6, 515, 348, 199), self)
	_detail.hide()

#endregion


#region 갱신

func refresh() -> void:
	refresh_info()
	for i in _cards.size():
		var row := state.shop[i]
		var merge_star := 0 if row == null else state.get_merge_star(row)
		_cards[i].show_unit(row, row != null and state.coins >= row.get_cost() and (state.has_room() or merge_star > 0), merge_star, state.get_main_gains(row), state.get_story_gains(row))
	var need := state.get_exp_needed()
	var cost := DataTables.config_coins(&"ExpCostSC")
	var myth_level := DataTables.config_int(&"MythLevel")
	var next := "\nLV %d 보상: 신화 선택" % myth_level if state.level < myth_level else ""
	_exp_button.text = "LV %d · %s" % [state.level, "신화 고르기" if state.myth_pending else "최대"] if need == 0 else "LV %d   EXP %d/%d\n레벨업 %d엽전 (+%d)%s" % [state.level, state.experience, need, cost, DataTables.config_int(&"ExpGain"), next]
	_exp_button.add_theme_font_size_override(&"font_size", 11 if next.is_empty() else 10)
	_exp_button.disabled = not state.myth_pending and (need == 0 or state.coins < cost)
	_coins.text = "%d 엽전" % state.coins
	var interest := state.get_interest()
	_interest.text = "다음 이자 +%d%s" % [interest, " (최대)" if interest >= DataTables.config_coins(&"InterestSC") * state.get_interest_max() else ""] if state.has_next_battle() else ""
	_interest.add_theme_color_override(&"font_color", UiStyle.GOLD if interest > 0 else UiStyle.TEXT_DIM)
	var reroll_cost := state.get_reroll_cost()
	_reroll_button.text = "새로고침\n%s" % ("%d엽전" % reroll_cost if reroll_cost > 0 else "무료")
	_reroll_button.disabled = state.coins < reroll_cost
	_map.gap = 12.5
	_map.queue_redraw()
	_strip.queue_redraw()
	synergy.refresh()
	stories.refresh()
	treasures.refresh()
	_treasure_button.text = "보물\n%d" % state.get_owned().size()
	if _detail.visible:
		show_detail(board.selected) if _detail_row == null else show_row(_detail_row)


## 매 프레임 불러도 되는 가벼운 부분
func refresh_info(slow_left: float = 0.0) -> void:
	_hp.text = "생명 %d" % state.hp
	var fighting := battle.is_running
	_pause_button.disabled = not fighting
	_pause_button.text = "계속" if is_paused else "멈춤"
	for node: CanvasItem in [_wave_text, _slow_bar, _slow_text]:
		node.visible = fighting
	_start_button.position.y = SIDE.position.y + (15 if fighting else 2)
	_start_button.size = Vector2(SIDE.size.x, 25 if fighting else 52)
	_start_button.add_theme_font_size_override(&"font_size", 11 if fighting else 14)
	if fighting:
		_info.text = "적 %d · 놓침 %d" % [battle.enemies.size(), battle.leaked]
		_wave_text.text = "웨이브 %d/%d" % [battle.wave, BattleManager.WAVES]
		if battle.can_call_wave():
			_wave_text.text += " · 다음까지 %d초" % ceili(battle.get_wave_left())
		_start_button.disabled = not battle.can_call_wave()
		_start_button.text = "마지막 웨이브" if _start_button.disabled else "다음 웨이브 부르기" + (" (+%d엽전)" % DataTables.config_coins(&"CallBonusSC") if battle.has_call_bonus() else "")
		_slow_bar.value = slow_left
		_slow_text.text = "끄는 동안 느려지기 %.0f초" % slow_left
		if is_paused:
			_wave_text.text = "일시 정지 · 보기만 된다"
			_start_button.disabled = false
			_start_button.text = "전투 계속"
		return
	var kind: StringName = state.get_segment().kind
	_info.text = {&"BATTLE": "준비", &"EVENT": "이벤트", &"TREASURE": "상점", &"REWARD": "보물"}[kind]
	_start_button.disabled = not has_pending() and state.get_field_pieces().is_empty()
	_start_button.text = "고르러 돌아가기" if has_pending() else "기물을 끌어\n칸에 놓으세요" if _start_button.disabled else "%s 시작" % state.get_battle().name if kind == &"BATTLE" else ""


## 멈춘 동안 정보는 볼 수 있고 판을 바꾸는 단추는 흐려진다.
func set_paused(paused: bool, slow_left: float) -> void:
	is_paused = paused
	synergy.is_locked = paused
	synergy.refresh()
	_pause_frame.visible = paused
	for node: CanvasItem in [_shop, _exp_button, _reroll_button]:
		node.modulate.a = 0.55 if paused else 1.0
	if state != null:
		refresh_info(slow_left)
		if _detail.visible:
			show_detail(board.selected) if _detail_row == null else show_row(_detail_row)


func _is_blocked() -> bool:
	if is_paused:
		toast("일시 정지 중에는 볼 수만 있다")
	return is_paused


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo() and (event as InputEventKey).physical_keycode == KEY_P:
		pause_pressed.emit()


func _toggle_stories() -> void:
	board.select(-1)
	synergy.hide()
	treasures.hide()
	if stories.visible:
		stories.hide()
	else:
		stories.open()


## 전투 중이면 터뜨리고, 준비 중이면 설화 책을 연다.
func _press_story(id: StringName) -> void:
	if battle.can_cast_story(id):
		if _is_blocked():
			return
		stories.hide()
		battle.cast_story(id)
	elif battle.is_running:
		toast("이번 전투에서 이미 썼다" if battle.used_stories.has(id) else "적이 나오면 쓸 수 있다" if state.is_story_done(id) else "%d명이 더 필요하다" % (state.get_story_need(id) - state.story_counts[id]))
	else:
		_toggle_stories()


func show_story_cast(id: StringName) -> void:
	var info: Dictionary = DataTables.stories[id]
	awaken.play_text(info.name, info.desc, info.color)


func _on_story_completed(id: StringName) -> void:
	toast("설화 완성: %s" % DataTables.stories[id].name, DataTables.stories[id].color.lightened(0.2))
	GameSfx.legend()


func toggle_damage() -> void:
	if damage.visible:
		damage.hide()
		return
	board.select(-1)
	_detail.hide()
	damage.open()


func show_detail(cell: int) -> void:
	_detail_row = null
	_detail.visible = cell >= 0 and state.units.has(cell)
	if not _detail.visible:
		return
	damage.hide()
	var piece := state.units[cell]
	var s := state.get_stats(cell)
	var head := "공격력 %d · 초당 %.2f회 · 사거리 %d" % [roundi(s.get_atk(piece.get_atk_bonus())), 1.0 / s.get_interval(piece.get_haste()), s.range_cells]
	if TrackLayout.is_bench(cell):
		head += " · 대기석"
	head += _describe_tile_effects(piece, s)
	_detail_text.text = _describe(piece.row, piece.star, head)
	_detail_sell.show()
	_detail_sell.disabled = is_paused
	_detail_sell.text = "판매\n+%d엽전" % piece.get_sell_price()


## 서 있는 음·양의 자리가 이 기물에 주고 있는 효과. 칸이 아니면 빈 글.
func _describe_tile_effects(piece: UnitPiece, s: UnitStats) -> String:
	var p := piece.get_params()
	var text := ""
	if s.is_yang:
		var parts: Array[String] = ["사거리 +%d" % DataTables.config_int(&"YangRange"), "공격력 %+d%%" % DataTables.config_int(&"YangAtk")]
		if p.get(&"YangAps", 0.0) > 0.0:
			parts.append("공격 속도 %+d%%" % int(p[&"YangAps"]))
		if p.get(&"YangTargets", 0.0) > 1.0:
			parts.append("동시 공격 %d명" % int(p[&"YangTargets"]))
		text += "\n[color=#c9a24b]양의 자리[/color] " + " · ".join(parts)
	if s.is_yin:
		var parts: Array[String] = ["기운 회복 %+d%%" % roundi(DataTables.config(&"YinEnergy") * p.get(&"YinEnergyMult", 1.0))]
		var penalty := roundi(DataTables.config(&"YinAtk") * (1.0 - s.yin_guard / 100.0))
		parts.append("공격력 %d%%" % penalty if penalty != 0 else "공격력 감소 없음")
		if p.get(&"YinTargets", 0.0) > 1.0:
			parts.append("동시 공격 %d명" % int(p[&"YinTargets"]))
		text += "\n[color=#9aa8ff]음의 자리[/color] " + " · ".join(parts)
	var earth: Array[String] = []
	if s.earth_atk > 0.0:
		earth.append("공격력 +%d%%" % int(s.earth_atk))
	if s.earth_aps > 0.0:
		earth.append("공격 속도 +%d%%" % int(s.earth_aps))
	if s.earth_energy > 0.0:
		earth.append("기운 회복 +%d%%" % int(s.earth_energy))
	if not earth.is_empty():
		text += "\n[color=#e6bc3c]땅의 버프[/color] " + " · ".join(earth)
	if piece.growth > 0.0:
		text += "\n[color=#45a05a]성장[/color] 이번 전투 공격력 +%d%%" % int(piece.growth)
	if piece.charge != &"":
		text += "\n%s 기운을 머금었다. %s의 자리로 옮기면 조화" % [piece.charge, Harmony.get_opposite(piece.charge)]
	return text


## 상점 카드를 길게 눌렀을 때: 사기 전에 보는 설명
func show_row(row: UnitRow) -> void:
	_detail_row = row
	_detail.show()
	_detail_text.text = _describe(row, 1, "공격력 %d · 초당 %.1f회 · 사거리 %d" % [row.atk, row.aps, row.range_cells])
	_detail_sell.hide()


func _describe(row: UnitRow, star: int, head: String) -> String:
	var grade: Dictionary = DataTables.grades[row.grade]
	var tags := row.get_tag_text()
	if row.unique != &"":
		tags = tags.replace(String(row.unique), "[color=#f1ebd8]%s[/color]" % row.unique)
	var text := "[color=#%s]%s %s[/color]  %s · %s\n%s\n" % [grade.color.to_html(false), row.name, "★".repeat(star), grade.name, tags, head]
	if row.unique != &"":
		text += "[color=#f1ebd8]%s[/color] %s\n" % [row.unique, _describe_unique(row.unique)]
		if row.unique != &"중심":
			text += "[color=#f4f0ff]음양의 조화[/color] (태양+달) 태양 강화 · 달 증폭 · 일월 교차 추가 피해\n"
	text += "[color=#5ab4ff]%s[/color] (기운 %d) %s" % [row.skill, row.max_energy, row.desc]
	if row.passive_desc != "":
		text += "\n[color=#7affb0]항상[/color] " + row.passive_desc
	if row.star3_desc == "":
		return text
	return text + "\n[color=#%s]3성[/color] %s" % ["f1ebd8" if star >= UnitRow.MAX_STAR else "b3ad9e", row.star3_desc]


func _describe_unique(tag: StringName) -> String:
	var v := func(key: StringName) -> int: return DataTables.config_int(key)
	match tag:
		&"태양":
			return "공격마다 화상 %d%% · 화상 중에 죽으면 터져 옮겨 붙는다" % v.call(&"SunBurn")
		&"달":
			return "모든 적 느리게 %d%% · 아군 전체 기운 +%d%%" % [v.call(&"MoonSlow"), v.call(&"MoonEnergy")]
	return "아군 전체 공격력 +%d%%, 공속 +%d%% · 배치한 오행 태그 수 +%d" % [v.call(&"CenterAtk"), v.call(&"CenterAps"), v.call(&"CenterCount")]


func show_sell_zone(cell: int) -> void:
	_sell_zone.visible = cell >= 0
	damage.modulate.a = 0.0 if cell >= 0 else 1.0  # 끄는 동안에는 판매 자리를 가리지 않는다
	if cell >= 0:
		_sell_text.text = "여기에 놓으면 판매\n+%d엽전" % state.units[cell].get_sell_price()


func show_cancel_zone(active: bool) -> void:
	_sell_zone.visible = active
	_sell_text.text = "여기에 놓으면 취소"


func _buy(slot: int) -> void:
	if not _is_blocked() and _check_coins(slot) and not state.buy(slot):
		toast("자리가 없다. 합성하거나 레벨업하자" if state.has_field_limit else "자리가 없다. 같은 1성 위로 끌어 놓자")


func _drag_card(slot: int) -> void:
	if not _is_blocked() and _check_coins(slot):
		board.begin_buy_drag(slot)


func _check_coins(slot: int) -> bool:
	var row := state.shop[slot]
	if row != null and state.coins < row.get_cost():
		toast("엽전이 부족하다")
	return row != null and state.coins >= row.get_cost()


func toggle_treasures() -> void:
	board.select(-1)
	synergy.hide()
	stories.hide()
	if treasures.visible:
		treasures.hide()
	else:
		treasures.open()


## 상점 카드와 설화 단추의 화면 위치 (튜토리얼이 밝힌다)
func get_card_rect(slot: int) -> Rect2:
	return _cards[slot].get_global_rect()


func get_story_rect(id: StringName) -> Rect2:
	var rect := story_bar.get_rect_of(story_bar.get_shown().find(id))
	return Rect2(story_bar.global_position + rect.position, rect.size)


func is_sell_area(point: Vector2) -> bool:
	return point.y >= BOTTOM_TOP


func _on_tier_raised(tag: StringName, tier: int) -> void:
	if tier == DataTables.TOP_TIER:
		synergy.hide()
		awaken.play(tag, tier)
	elif tier > 1:
		toast("%s %d" % [tag, DataTables.synergies[tag][tier - 1].count], BoardView.get_tag_color(tag).lightened(0.3))


func toast(text: String, color: Color = UiStyle.TEXT, seconds: float = 1.0) -> void:
	if state != null and state.practice:
		return
	var l := UiStyle.label(text, 17, color, HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_color_override(&"font_outline_color", UnitShape.INK)
	l.add_theme_constant_override(&"outline_size", 6)
	if seconds > 1.0:
		l.add_theme_font_size_override(&"font_size", 13)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 320
	_toasts.add_child(l)
	if _toasts.get_child_count() > 4:
		_toasts.get_child(0).queue_free()
	var tween := l.create_tween().set_ignore_time_scale()
	tween.tween_interval(seconds)
	tween.tween_property(l, ^"modulate:a", 0.0, 0.4)
	tween.tween_callback(l.queue_free)


func show_hurt(amount: int) -> void:
	hurt.play(amount)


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
	map.custom_minimum_size = map.get_needed_size()
	map.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	popup.add(map)


func show_title(on_start: Callable) -> void:
	hide_game()
	popup.open("K-ON")
	popup.add_text("출구 방어 시험판", 12, UiStyle.TEXT_DIM)
	popup.add_button("새로 시작", UiStyle.ACTION, on_start.bind(&"RUN"))
	popup.add_text("3막 열여덟 구간. 처음부터 빌드를 쌓아 목야유광까지 간다.", 11, UiStyle.TEXT_DIM)
	popup.add_button("후반 체험", UiStyle.BUTTON, on_start.bind(&"TRIAL"))
	popup.add_text("화·저승·목 4에서 5단계를 켜고 목야유광 막기", 11, UiStyle.TEXT_DIM)
	popup.add_button("튜토리얼 (음양과 설화, 약 2분)", UiStyle.BUTTON, tutorial_pressed.emit)
	_add_merge_button(func() -> void:
		RunState.auto_merge = not RunState.auto_merge
		show_title(on_start))
	popup.add_button("출전 수 제한: %s" % ("켬 (레벨에 따라)" if RunState.limit_field else "끔 (15칸 모두)"), UiStyle.BUTTON, func() -> void:
		RunState.limit_field = not RunState.limit_field
		show_title(on_start))
	_add_fx_slider()


func _add_fx_slider() -> void:
	popup.add_slider("이펙트 투명도 %d%%", GameSettings.get_fx_transparency(), GameSettings.MAX_FX_TRANSPARENCY, GameSettings.set_fx_transparency, GameSettings.save)


func _add_merge_button(on_toggle: Callable) -> void:
	popup.add_button("합성 방식: %s" % ("자동 (모이면 저절로)" if RunState.auto_merge else "직접 (끌어서 겹치기)"), UiStyle.BUTTON, on_toggle)


func has_pending() -> bool:
	return _pending.is_valid()


## 자리를 비우거나 기물을 보려고 닫아 둔 선택 창을 다시 연다.
func resume_pending() -> void:
	_pending.call()


func clear_pending() -> void:
	_pending = Callable()


## 레벨 보상: 신화 셋 가운데 하나를 1성으로 받는다. 자리가 없으면 나중에 레벨 단추로 다시 연다.
func show_myth(on_done: Callable) -> void:
	popup.open("신화를 맞이한다")
	popup.add_text("하나를 골라 1성으로 받는다. 이번 판에 한 번뿐이다.", 11, UiStyle.TEXT_DIM)
	var has_space := false
	for row: UnitRow in state.get_myth_choices():
		var can := state.can_receive(row)
		has_space = has_space or can
		var button := popup.add_button("%s · %s\n%s" % [row.name, row.unique, row.desc], UiStyle.BUTTON, func() -> void:
			if state.claim_myth(row):
				GameSfx.treasure()
				state.log.events.append("레벨 %d 보상 - %s" % [state.level, row.name])
				popup.hide()
				toast("%s을(를) 맞이했다" % row.name)
				on_done.call(), can)
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.custom_minimum_size.x = 270
	if not has_space:
		popup.add_text("놓을 자리가 없다. 자리를 비운 뒤 레벨 단추를 누르면 다시 고른다.", 11, Color("#ff8a7a"))
		popup.add_button("나중에 고르기", UiStyle.BUTTON, func() -> void:
			popup.hide()
			on_done.call())


func _add_peek_button(text: String) -> void:
	popup.add_button(text, UiStyle.PANEL.lightened(0.1), func() -> void:
		popup.hide()
		refresh_info())


func _finish_choice(on_done: Callable) -> void:
	treasures.hide()
	clear_pending()
	on_done.call()


## 전투 보상: 보물 3개 중 1개를 고른다.
func show_reward(title: String, summary: String, on_done: Callable) -> void:
	_pending = popup.show
	popup.open(title)
	popup.add_text(summary, 12)
	add_big_map()
	popup.add_text("보물을 하나 고른다", 12, UiStyle.TEXT)
	_add_cards(false, true, on_done)
	if not state.log.battles.is_empty():
		popup.add_button("기물별 피해량", UiStyle.BUTTON, toggle_damage)
	popup.add_button("가진 보물 %d개 보기" % state.get_owned().size(), UiStyle.BUTTON, toggle_treasures)
	_add_peek_button("내 기물과 시너지 보기")


func show_treasure_shop(on_done: Callable, is_first: bool = true) -> void:
	_pending = show_treasure_shop.bind(on_done, false)
	popup.open("보물 상점")
	popup.add_text("하나만 살 수 있다. 가진 엽전 %d · 남기면 다음 전투에 이자 +%d" % [state.coins, state.get_interest()], 11, UiStyle.TEXT_DIM)
	_add_cards(true, is_first, on_done)
	popup.add_button("가진 보물 %d개 보기" % state.get_owned().size(), UiStyle.BUTTON, toggle_treasures)
	_add_peek_button("내 기물과 시너지 보기")
	popup.add_button("사지 않고 떠난다", UiStyle.BUTTON, _finish_choice.bind(on_done))


## 카드 석 장. 차례로 뒤집히고, 덮인 카드를 누르면 모두 바로 열린다.
func _add_cards(is_shop: bool, animated: bool, on_done: Callable) -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override(&"separation", 6)
	popup.add(row)
	var cards: Array[TreasureCard] = []
	var delay := 0.35
	for i in state.offers.size():
		var cost := RunState.get_treasure_cost(state.offers[i]) if is_shop else 0
		var card := TreasureCard.new(state.offers[i], delay, cost, state.coins >= cost)
		delay += 0.25 + (TreasureCard.LEAK if card.is_legendary() else 0.0)
		card.skip_requested.connect(func() -> void:
			for c in cards:
				c.open_now())
		card.picked.connect(func() -> void:
			var treasure_name := RunState.get_treasure_name(state.offers[i])
			if state.take_treasure(i, cost):
				GameSfx.treasure()
				toast("%s을(를) 얻었다" % treasure_name)
				_finish_choice(on_done))
		cards.append(card)
		row.add_child(card)
		if not animated:
			card.open_now()


func show_event(id: StringName, on_done: Callable) -> void:
	_pending = show_event.bind(id, on_done)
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
		popup.add_button(labels[i], UiStyle.BUTTON, func() -> void:
			var text := state.choose_event(id, i)
			state.log.events.append("%s - %s" % [info.name, text])
			_pending = popup.show
			popup.open(info.name)
			popup.add_text(text, 13)
			popup.add_button("다음", UiStyle.BUTTON, _finish_choice.bind(on_done)), state.can_choose(id, i))
	if not state.has_room() and id != &"bet":
		popup.add_text("받은 기물을 놓을 자리가 없다. 먼저 자리를 비우자.", 11, Color("#ff8a7a"))
	_add_peek_button("내 기물 보기")
	popup.add_button("그냥 지나간다", UiStyle.BUTTON, func() -> void:
		state.log.events.append("%s - 지나감" % info.name)
		_finish_choice(on_done))


## 처음 새로 시작할 때 한 번 묻는다.
func ask_tutorial(on_learn: Callable, on_start: Callable) -> void:
	popup.open("처음이신가요?")
	popup.add_text("음양과 설화를 배워 볼까요? (약 2분)", 13)
	popup.add_button("배우기", UiStyle.BUTTON, on_learn)
	popup.add_button("바로 시작", UiStyle.BUTTON, on_start)


func show_menu(on_quit: Callable, on_close: Callable) -> void:
	popup.open("잠시 멈춤")
	popup.add_button("계속하기", UiStyle.BUTTON, func() -> void:
		treasures.hide()
		on_close.call())
	popup.add_button("가진 보물 %d개 보기" % state.get_owned().size(), UiStyle.BUTTON, toggle_treasures)
	var muted := AudioServer.is_bus_mute(0)
	popup.add_button("소리 켜기" if muted else "소리 끄기", UiStyle.BUTTON, func() -> void:
		AudioServer.set_bus_mute(0, not muted)
		show_menu(on_quit, on_close))
	_add_fx_slider()
	if not is_paused:  # 자동으로 바꾸면 그 자리에서 합성된다
		_add_merge_button(func() -> void:
			state.set_auto_merge(not RunState.auto_merge)
			show_menu(on_quit, on_close))
	popup.add_button("튜토리얼 보기 (이번 판은 끝난다)", UiStyle.BUTTON, tutorial_pressed.emit)
	popup.add_button("이번 판 그만두고 기록 보기", UiStyle.ACTION, on_quit)


func show_record(on_title: Callable) -> void:
	popup.open(state.log.ending)
	var record := RichTextLabel.new()
	record.custom_minimum_size = Vector2(290, 190)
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
					UiStyle.paint_button(buttons[i], UiStyle.BUTTON if i < score else UiStyle.PANEL.lightened(0.1))
				record.text = state.log.to_text())
			b.custom_minimum_size = Vector2(44, 26)
			row.add_child(b)
			buttons.append(b)
	popup.add_button("기물별 피해량", UiStyle.BUTTON, toggle_damage)
	var copy := popup.add_button("기록 복사", UiStyle.BUTTON, Callable())
	copy.pressed.connect(func() -> void:
		if OS.has_feature("web"):
			JavaScriptBridge.get_interface("window").showRecord(state.log.to_text())
			return
		DisplayServer.clipboard_set(state.log.to_text())
		copy.text = "복사했다")
	popup.add_button("처음 화면으로", UiStyle.BUTTON, on_title)

#endregion
