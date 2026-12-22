class_name Hud
extends CanvasLayer

## 화면 UI 전체. 상단: 진행·생존 수·시너지 / 하단: 상점과 버튼. 상태는 읽기만 하고, 행동은 신호로 알린다.

signal start_pressed
signal restart_battle_pressed
signal new_run_pressed
signal speed_changed(speed: float)
signal config_changed(needs_new_run: bool)

## 하단 영역(판매 구역)의 위쪽 끝. 위에서부터 정비 버튼 줄 / 상점 카드 / 레벨업·골드·새로고침
const BOTTOM_TOP := 988.0

var state: RunState
var battle: BattleManager
var board: BoardView

var _progress := UiStyle.label("", 24)
var _limit_bar := ProgressBar.new()
var _limit_text := UiStyle.label("", 19, UiStyle.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
var _synergy_row := HFlowContainer.new()
var _cards: Array[ShopCard] = []
var _gold := UiStyle.label("", 26, UiStyle.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
var _exp_button: Button
var _reroll_button: Button
var _tile_button: Button
var _start_button: Button
var _speed_button: Button
var _detail := UiStyle.panel()
var _detail_text := RichTextLabel.new()
var _detail_sell: Button
var _sell_zone := UiStyle.panel(Color("#5a1e1e"), Color("#ff7a5a"))
var _sell_text := UiStyle.label("", 30, UiStyle.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
var _dialog := UiStyle.panel(Color("#161a24"), UiStyle.GOLD, 24)
var _dialog_title := UiStyle.label("", 38, UiStyle.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
var _dialog_body := UiStyle.label("", 21, UiStyle.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
var _dialog_retry: Button
var _lab := UiStyle.panel(Color("#161a24"), UiStyle.PURPLE.lightened(0.3), 18)
var _toast := UiStyle.label("", 32, UiStyle.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
var _speed := 1


func _ready() -> void:
	_build_top()
	_build_bottom()
	_build_detail()
	_build_dialog()
	_build_lab()
	_toast.add_theme_color_override(&"font_outline_color", Color("#0c0a14"))
	_toast.add_theme_constant_override(&"outline_size", 10)
	_place(_toast, Rect2(0, 560, 720, 50))
	_toast.modulate.a = 0.0


func setup(run_state: RunState) -> void:
	state = run_state
	state.changed.connect(refresh)
	_dialog.hide()
	_detail.hide()
	_sell_zone.hide()
	refresh()


#region 만들기

func _place(node: Control, rect: Rect2, parent: Node = self) -> void:
	parent.add_child(node)
	node.position = rect.position
	node.size = rect.size


func _build_top() -> void:
	_place(_progress, Rect2(24, 10, 340, 44))
	_speed_button = UiStyle.button("1x", UiStyle.BLUE, 24, cycle_speed)
	_place(_speed_button, Rect2(624, 10, 72, 44))
	_place(UiStyle.button("전투 재시작", UiStyle.PANEL.lightened(0.08), 18, restart_battle_pressed.emit), Rect2(496, 10, 120, 44))
	_place(UiStyle.button("실험실", UiStyle.PURPLE, 18, func() -> void: _lab.visible = not _lab.visible), Rect2(404, 10, 84, 44))
	_limit_bar.show_percentage = false
	_limit_bar.max_value = RunState.ENEMY_LIMIT
	_limit_bar.add_theme_stylebox_override(&"background", UiStyle.box(Color("#12141c"), UiStyle.LINE))
	_place(_limit_bar, Rect2(24, 62, 672, 30))
	_place(_limit_text, Rect2(24, 62, 672, 28))
	_synergy_row.add_theme_constant_override(&"h_separation", 6)
	_place(_synergy_row, Rect2(24, 100, 672, 34))


func _build_bottom() -> void:
	var shop := HBoxContainer.new()
	shop.add_theme_constant_override(&"separation", 8)
	_place(shop, Rect2(24, 1042, 672, 154))
	for i in RunState.SHOP_SIZE:
		var card := ShopCard.new()
		card.pressed.connect(func() -> void: state.buy(i))
		shop.add_child(card)
		_cards.append(card)
	_exp_button = UiStyle.button("", UiStyle.BLUE, 18, func() -> void: state.buy_exp())
	_place(_exp_button, Rect2(24, 1204, 250, 60))
	_place(_gold, Rect2(280, 1204, 160, 60))
	_reroll_button = UiStyle.button("", UiStyle.GREEN, 18, func() -> void: state.reroll_shop())
	_place(_reroll_button, Rect2(446, 1204, 250, 60))
	_tile_button = UiStyle.button("", UiStyle.PURPLE, 17, func() -> void: state.reroll_tiles())
	_place(_tile_button, Rect2(24, BOTTOM_TOP, 200, 48))
	_start_button = UiStyle.button("", UiStyle.RED, 19, start_pressed.emit)
	_start_button.clip_text = true
	_place(_start_button, Rect2(232, BOTTOM_TOP, 464, 48))
	_sell_text.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sell_zone.add_child(_sell_text)
	_sell_zone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_sell_zone, Rect2(24, BOTTOM_TOP, 672, 276))
	_sell_zone.hide()


func _build_detail() -> void:
	var row := HBoxContainer.new()
	_detail_text.bbcode_enabled = true
	_detail_text.fit_content = true
	_detail_text.scroll_active = false
	_detail_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_detail_text.add_theme_font_size_override(&"normal_font_size", 19)
	row.add_child(_detail_text)
	_detail_sell = UiStyle.button("", UiStyle.RED, 19, func() -> void: board.sell_requested.emit(board.selected))
	_detail_sell.custom_minimum_size = Vector2(110, 0)
	row.add_child(_detail_sell)
	_detail.add_child(row)
	_place(_detail, Rect2(24, 872, 672, 108))
	_detail.hide()


func _build_dialog() -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 18)
	box.add_child(_dialog_title)
	box.add_child(_dialog_body)
	_dialog_retry = UiStyle.button("이 전투 다시 하기", UiStyle.GREEN, 24, restart_battle_pressed.emit)
	_dialog_retry.custom_minimum_size.y = 60
	box.add_child(_dialog_retry)
	var again := UiStyle.button("처음부터", UiStyle.BLUE, 24, new_run_pressed.emit)
	again.custom_minimum_size.y = 60
	box.add_child(again)
	_dialog.add_child(box)
	_place(_dialog, Rect2(120, 470, 480, 0))
	_dialog.hide()


## 기획서 8장의 검증 과제를 켜고 끄는 패널
func _build_lab() -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 10)
	box.add_child(UiStyle.label("실험실: 규칙 비교", 24, UiStyle.GOLD))
	_lab.add_child(box)
	_lab.set_meta(&"box", box)
	_place(_lab, Rect2(110, 62, 586, 100))
	_lab.hide()


func bind_config(config: RunConfig) -> void:
	var box: VBoxContainer = _lab.get_meta(&"box")
	_add_choice(box, "보드 (바꾸면 새 판)", ["5x3 1개", "5x3 2개"], config.board, func(i: int) -> void:
		config.board = i as RunConfig.Board
		config_changed.emit(true))
	_add_choice(box, "상점 새로고침 비용", ["1골드 고정", "+1씩 증가", "5골드 고정"], config.reroll, func(i: int) -> void:
		config.reroll = i as RunConfig.Reroll
		config_changed.emit(false))
	_add_choice(box, "전투 중 기물 이동", ["금지", "허용"], int(config.move_in_battle), func(i: int) -> void:
		config.move_in_battle = i == 1
		config_changed.emit(false))
	_add_choice(box, "황금 타일 (다음 전투부터)", ["확률대로", "항상 등장"], int(config.force_gold_tile), func(i: int) -> void:
		config.force_gold_tile = i == 1
		config_changed.emit(false))
	_add_choice(box, "소리", ["켬", "끔"], 0, func(i: int) -> void: AudioServer.set_bus_mute(0, i == 1))
	box.add_child(UiStyle.button("새 판 시작", UiStyle.RED, 20, new_run_pressed.emit))


func _add_choice(box: VBoxContainer, title: String, options: Array[String], current: int, on_pick: Callable) -> void:
	box.add_child(UiStyle.label(title, 18, UiStyle.TEXT_DIM))
	var row := HBoxContainer.new()
	box.add_child(row)
	var buttons: Array[Button] = []
	var paint := func(active: int) -> void:
		for i in buttons.size():
			UiStyle.paint_button(buttons[i], UiStyle.PURPLE if i == active else UiStyle.PANEL.lightened(0.06))
	for i in options.size():
		var b := UiStyle.button(options[i], UiStyle.PANEL, 19, func() -> void:
			paint.call(i)
			on_pick.call(i))
		b.custom_minimum_size.y = 44
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
		buttons.append(b)
	paint.call(current)

#endregion


#region 갱신

func refresh() -> void:
	refresh_enemies()
	for i in _cards.size():
		var row := state.shop[i]
		var owned := 0
		for piece: UnitPiece in state.units.values():
			if piece.row == row and piece.star == 1:
				owned += 1
		_cards[i].show_unit(row, row != null and state.can_buy(i), owned)
	var need := state.get_exp_needed()
	_exp_button.text = "LV %d · 최대" % state.level if need == 0 else "LV %d   EXP %d/%d\n레벨업 %d골드 (+%d)" % [state.level, state.experience, need, RunState.EXP_COST, RunState.EXP_GAIN]
	_exp_button.disabled = need == 0 or state.gold < RunState.EXP_COST
	_exp_button.tooltip_text = "일반 %d%% · 희귀 %d%% · 영웅 %d%% · 전설 %d%%" % DataTables.shop_odds[state.level - 1].odds
	_gold.text = "%d 골드" % state.gold
	_reroll_button.text = "새로고침\n%d골드" % state.get_reroll_cost()
	_reroll_button.disabled = state.gold < state.get_reroll_cost()
	_tile_button.text = "명당 재배치 (%d회)" % state.tile_rerolls_left
	_tile_button.disabled = state.tile_rerolls_left <= 0
	# 정비 때만 쓰는 버튼은 전투 중과 결과 화면에서 숨긴다
	var preparing := not battle.is_running and not is_result_open()
	_tile_button.visible = preparing
	_start_button.visible = preparing
	_start_button.disabled = state.units.is_empty()
	if preparing:
		var names: Array[StringName] = []
		for wave in DataTables.get_battle_waves(state.battle):
			for id in wave.spawns:
				if not names.has(DataTables.enemies[id].name):
					names.append(DataTables.enemies[id].name)
		_start_button.text = "전투 시작 (%s)" % " · ".join(names)
	_refresh_synergies()
	if _detail.visible:
		show_detail(board.selected)


## 매 프레임 불러도 되는 가벼운 부분
func refresh_enemies() -> void:
	var alive := battle.enemies.size()
	_limit_bar.value = alive
	var danger := alive / float(RunState.ENEMY_LIMIT)
	_limit_bar.add_theme_stylebox_override(&"fill", UiStyle.box(Color("#3c8a6a").lerp(Color("#d8402e"), danger), Color.TRANSPARENT, 0))
	_limit_text.text = "백귀 %d / %d" % [alive, RunState.ENEMY_LIMIT]
	var text := "전투 %d/%d" % [mini(state.battle, DataTables.get_battle_count()), DataTables.get_battle_count()]
	if battle.is_running:
		text += "   웨이브 %d/3   %d초" % [battle.wave_index + 1, ceili(maxf(battle.wave_time_left, 0.0))]
	_progress.text = text


func _refresh_synergies() -> void:
	for child in _synergy_row.get_children():
		child.queue_free()
	var counts := state.get_lineage_counts()
	for lineage in counts:
		var tiers := DataTables.synergies.filter(func(s: Dictionary) -> bool: return s.lineage == lineage)
		var active := {}
		var next: int = tiers.back().count
		for i in range(tiers.size() - 1, -1, -1):
			if counts[lineage] >= tiers[i].count:
				active = tiers[i]
				break
			next = tiers[i].count
		var on := not active.is_empty()
		var chip := UiStyle.panel(Color("#4a3a14") if on else UiStyle.PANEL, UiStyle.GOLD if on else UiStyle.LINE, 4)
		chip.tooltip_text = "\n".join(tiers.map(func(s: Dictionary) -> String: return "%d: %s" % [s.count, s.desc]))
		chip.add_child(UiStyle.label("%s %d/%d" % [lineage, counts[lineage], next], 17, UiStyle.GOLD if on else UiStyle.TEXT_DIM))
		_synergy_row.add_child(chip)


func show_detail(cell: int) -> void:
	_detail.visible = cell >= 0 and state.units.has(cell)
	if not _detail.visible:
		return
	var piece := state.units[cell]
	var stats := state.get_stats(cell)
	var row := piece.row
	var text := "[color=#%s]%s %s[/color]  %s · %s · %s" % [UnitRow.GRADE_COLORS[row.grade].to_html(false), row.name, "★".repeat(piece.star), UnitRow.GRADE_NAMES[row.grade], UnitRow.ROLE_NAMES[row.role], row.lineage]
	text += "\n공격력 %d   공속 %d   사거리 %d" % [stats.atk, stats.aps, stats.range_units]
	text += "\n[color=#9aa0b0]%s[/color]" % row.desc
	if state.tiles.has(cell):
		text += "  [color=#%s]%s[/color]" % [state.tiles[cell].color.to_html(false), state.tiles[cell].name]
	_detail_text.text = text
	_detail_sell.text = "판매\n+%d골드" % piece.get_sell_price()


func show_sell_zone(cell: int) -> void:
	_sell_zone.visible = cell >= 0
	if cell >= 0:
		_sell_text.text = "여기에 놓으면 판매  +%d골드" % state.units[cell].get_sell_price()


func is_sell_area(point: Vector2) -> bool:
	return point.y >= BOTTOM_TOP


func show_result(won: bool, kills: int) -> void:
	_dialog_title.text = "1스테이지 돌파" if won else "백귀에 잠식당했다"
	_dialog_body.text = "처치 %d · 레벨 %d · 전투 %d/%d" % [kills, state.level, mini(state.battle, DataTables.get_battle_count()), DataTables.get_battle_count()]
	_dialog_retry.visible = not won
	_dialog.size.y = 0
	_dialog.show()


func is_result_open() -> bool:
	return _dialog.visible


func hide_result() -> void:
	_dialog.hide()


func toast(text: String, color: Color = UiStyle.TEXT) -> void:
	_toast.text = text
	_toast.modulate = color
	var tween := create_tween()
	tween.tween_interval(0.9)
	tween.tween_property(_toast, ^"modulate:a", 0.0, 0.4)


func cycle_speed() -> void:
	set_speed(_speed % 3 + 1)


func set_speed(speed: int) -> void:
	_speed = speed
	_speed_button.text = "%dx" % speed
	speed_changed.emit(float(speed))

#endregion
