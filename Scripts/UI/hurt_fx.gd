class_name HurtFx
extends Control

## 적이 빠져나갈 때 화면 가장자리가 붉어진다. 잃은 생명력이 클수록 짙다.

const DEPTH := 46.0

var _power := 0.0


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func play(amount: int) -> void:
	_power = maxf(_power, clampf(0.35 + amount * 0.06, 0.35, 1.0) if amount > 0 else 0.0)
	queue_redraw()


func _process(delta: float) -> void:
	if _power > 0.0:
		_power = maxf(_power - delta / Engine.time_scale * 1.6, 0.0)
		queue_redraw()


func _draw() -> void:
	if _power <= 0.0:
		return
	var edge := Color(0.9, 0.1, 0.08, 0.75 * _power)
	var clear := Color(edge, 0.0)
	var o := Rect2(Vector2.ZERO, size)
	var i := o.grow(-DEPTH)
	var a: Array[Vector2] = [o.position, Vector2(o.end.x, 0), o.end, Vector2(0, o.end.y)]
	var b: Array[Vector2] = [i.position, Vector2(i.end.x, i.position.y), i.end, Vector2(i.position.x, i.end.y)]
	for k in 4:
		var n := (k + 1) % 4
		draw_polygon([a[k], a[n], b[n], b[k]], [edge, edge, clear, clear])
