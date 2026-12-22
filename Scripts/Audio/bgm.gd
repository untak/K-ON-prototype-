class_name Bgm
extends Node

## 배경 음악. 전투 번호에 맞는 곡을 틀고, 곡이 바뀌거나 반복될 때 두 재생기를 겹쳐 부드럽게 잇는다.
## 곡 끝에 약 2초 무음이 있어 엔진 반복 대신 loop_end에서 처음으로 넘긴다.

const DIR := "res://Resources/Sounds/BGM/"
## from_battle번째 전투(정비 포함)부터 이 곡
const TRACKS: Array[Dictionary] = [
	{from_battle = 1, stream = preload(DIR + "stage_bgm_early.mp3"), loop_end = 177.0},
	{from_battle = 3, stream = preload(DIR + "stage_bgm_mid.mp3"), loop_end = 150.5},
	{from_battle = 5, stream = preload(DIR + "stage_bgm_late.mp3"), loop_end = 174.4},
]
const VOLUME := 0.4
const FADE := 1.5

var track: int = -1

var _players: Array[AudioStreamPlayer] = []
var _active: int = 0


func _ready() -> void:
	for i in 2:
		var player := AudioStreamPlayer.new()
		player.volume_linear = 0.0
		add_child(player)
		_players.append(player)


func play_for_battle(battle: int) -> void:
	var want := 0
	for i in TRACKS.size():
		if battle >= TRACKS[i].from_battle:
			want = i
	if want != track:
		_switch_to(want)


func _process(delta: float) -> void:
	if track < 0:
		return
	# 배속과 상관없이 실제 시간으로 섞는다
	var amount := delta / maxf(Engine.time_scale, 0.01) / FADE * VOLUME
	for i in _players.size():
		_players[i].volume_linear = move_toward(_players[i].volume_linear, VOLUME if i == _active else 0.0, amount)
		if i != _active and _players[i].volume_linear == 0.0:
			_players[i].stop()
	if _players[_active].get_playback_position() >= TRACKS[track].loop_end - FADE:
		_switch_to(track)


func _switch_to(next: int) -> void:
	track = next
	_active = 1 - _active
	_players[_active].stream = TRACKS[next].stream
	_players[_active].volume_linear = 0.0
	_players[_active].play()
