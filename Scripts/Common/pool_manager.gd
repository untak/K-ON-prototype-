extends Node

## 오브젝트 풀 (autoload 이름: Pools). 초당 수십 번 생기는 이펙트·적을 지우지 않고 재사용한다.
##   var fx := Pools.acquire(&"fx", PixelFxSprite.new, parent) as PixelFxSprite
##   Pools.release(fx)   # queue_free() 대신

const KEY := &"pool_key"
## 풀 하나에 보관할 최대 수. 넘치면 지운다.
@export var max_idle: int = 128

var _idle: Dictionary = {}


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


func _exit_tree() -> void:
	for list: Array in _idle.values():
		for node: Node in list:
			node.free()
	_idle.clear()
