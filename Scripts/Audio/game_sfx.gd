class_name GameSfx
extends RefCounted

## 효과음 목록 (정적 함수만). 소리는 이전 프로젝트에서 빌려 왔다. 볼륨(dB)과 최소 간격은 여기서 맞춘다.
## 여러 기물이 한꺼번에 때리므로, 같은 소리는 최소 간격(실제 시간, 초) 안에 겹치면 한 번만 낸다.

const DIR := "res://Resources/Sounds/SFX/"
const LEVEL_UP := preload(DIR + "level_up.mp3")
const SELECT := preload(DIR + "blessing_select.mp3")
const PICKUP := preload(DIR + "exp_orb_pickup.mp3")
const THUNDER := preload(DIR + "kirin_catatumbo.mp3")
const METAL := preload(DIR + "fortitude.mp3")
const FLUTE := preload(DIR + "flute_heal.mp3")
const TICK := preload(DIR + "player_hit.mp3")
const SLASH := preload(DIR + "basic_slash.mp3")
const FLAME := preload(DIR + "three_legged_crow_flame.wav")
const WIND := preload(DIR + "dash_wind_gust.wav")

## 스킬 이펙트 이름 -> [소리, dB, 최소 간격, 음높이]. 없는 이펙트는 짧은 '틱'.
const SKILLS: Dictionary[StringName, Array] = {
	&"club_hit": [SLASH, -9.0, 0.12, 1.1],
	&"club_heavy": [SLASH, -4.0, 0.12, 0.7],
	&"claw": [SLASH, -7.0, 0.12, 1.25],
	&"bite": [SLASH, -9.0, 0.12, 0.9],
	&"wood_hit": [SLASH, -9.0, 0.12, 1.4],
	&"crow_fire": [FLAME, -22.0, 0.25, 1.2],
	&"red_roar": [FLAME, -20.0, 0.25, 0.9],
	&"sun_burst": [FLAME, -15.0, 0.3, 0.8],
	&"thunder": [THUNDER, -10.0, 0.5, 1.0],
	&"quake": [THUNDER, -12.0, 0.5, 0.6],
	&"iron_shell": [METAL, -13.0, 0.3, 0.8],
	&"frost_shell": [METAL, -10.0, 0.3, 1.4],
	&"ring_wood": [METAL, -14.0, 0.3, 1.9],
	&"ring_gold": [METAL, -14.0, 0.3, 2.2],
	&"stone_claw": [SLASH, -8.0, 0.12, 0.75],
	&"ghost_fire": [FLAME, -22.0, 0.25, 1.4],
	&"ghost_bridge": [WIND, -14.0, 0.25, 0.8],
	&"star_arrow": [THUNDER, -14.0, 0.4, 1.4],
	&"tide": [WIND, -10.0, 0.3, 0.6],
	&"mud_splash": [WIND, -14.0, 0.3, 0.5],
}


static func skill(fx: StringName) -> void:
	var s: Array = SKILLS.get(fx, [TICK, -13.0, 0.08, 1.0])
	Pools.play_sound(s[0], s[1], s[3] * randf_range(0.95, 1.05), s[2])


## 기본 공격은 15칸이 쉬지 않고 때리므로 아주 작게
static func hit() -> void:
	Pools.play_sound(TICK, -24.0, randf_range(0.8, 1.2), 0.07)


## 최고 단계가 켜지는 순간
static func awaken() -> void:
	Pools.play_sound(THUNDER, -4.0, 0.8)
	Pools.play_sound(LEVEL_UP, -3.0, 0.9)


static func charged() -> void:
	Pools.play_sound(PICKUP, -13.0, 0.75, 0.1)


## 조화가 쌓일수록 음이 올라간다
static func harmony(count: int) -> void:
	Pools.play_sound(SELECT, -8.0, 1.0 + 0.1 * mini(count, 8))


static func taegeuk() -> void:
	Pools.play_sound(THUNDER, -6.0, 0.7)
	Pools.play_sound(FLUTE, -3.0, 1.2)


static func gaze() -> void:
	Pools.play_sound(METAL, -6.0, 0.45)


static func enemy_down() -> void:
	Pools.play_sound(PICKUP, -17.0, randf_range(0.9, 1.05), 0.06)


static func wave() -> void:
	Pools.play_sound(METAL, -12.0, 1.2)


static func leak(is_boss: bool) -> void:
	Pools.play_sound(THUNDER if is_boss else TICK, -6.0, 0.5 if is_boss else 0.6, 0.1)


## 전설 보물이 나올 때
static func legend() -> void:
	Pools.play_sound(LEVEL_UP, -5.0, 1.3)


static func place() -> void:
	Pools.play_sound(WIND, -20.0, 1.3)


static func star_up() -> void:
	Pools.play_sound(SELECT, -6.0)


static func level_up() -> void:
	Pools.play_sound(LEVEL_UP, -4.0)


static func coin() -> void:
	Pools.play_sound(PICKUP, -12.0)


static func treasure() -> void:
	Pools.play_sound(FLUTE, -5.0)


static func battle_start() -> void:
	Pools.play_sound(METAL, -5.0, 0.7)
