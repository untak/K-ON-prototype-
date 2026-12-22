extends Node

## 오브젝트 풀 (autoload 이름: Pools). 초당 수십 번 생기는 이펙트·적을 지우지 않고 재사용한다.
##   var fx := Pools.acquire(&"fx", PixelFxSprite.new, parent) as PixelFxSprite
##   Pools.release(fx)   # queue_free() 대신

const KEY := &"pool_key"
## 풀 하나에 보관할 최대 수. 넘치면 지운다.
@export var max_idle: int = 128

## 효과음 동시 재생 수. 넘치면 이번 소리는 건너뛴다.
const MAX_VOICES := 16

var _idle: Dictionary = {}
var _voices: Array[AudioStreamPlayer] = []
var _last_played: Dictionary[AudioStream, int] = {}


func acquire(key: StringName, factory: Callable, parent: Node) -> Node:
	var list: Array = _idle.get_or_add(key, [])
	var node: Node = list.pop_back() if not list.is_empty() else null
	if node == null:
		node = factory.call()
		node.set_meta(KEY, key)
	parent.add_child(node)
	return node


func release(node: Node) -> void:
	var parent := node.get_parent()
	if parent == null:
		return  # 이미 돌려준 노드
	parent.remove_child(node)
	var list: Array = _idle.get_or_add(node.get_meta(KEY, &""), [])
	if node.has_meta(KEY) and list.size() < max_idle:
		list.append(node)
	else:
		node.queue_free()


func play_sound(stream: AudioStream, volume_db: float = 0.0, pitch: float = 1.0, min_interval: float = 0.0) -> void:
	var now := Time.get_ticks_msec()
	if now - _last_played.get(stream, -100000) < min_interval * 1000.0:
		return
	var voice: AudioStreamPlayer = null
	for v in _voices:
		if not v.playing:
			voice = v
			break
	if voice == null:
		if _voices.size() >= MAX_VOICES:
			return
		voice = AudioStreamPlayer.new()
		add_child(voice)
		_voices.append(voice)
	_last_played[stream] = now
	voice.stream = stream
	voice.volume_db = volume_db
	voice.pitch_scale = pitch
	voice.play()


func _exit_tree() -> void:
	for list: Array in _idle.values():
		for node: Node in list:
			node.free()
	_idle.clear()
