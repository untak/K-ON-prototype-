class_name PixelFxSprite
extends Sprite2D

## PixelFX 시트 재생기. tools/pixelfx/export_godot.mjs가 만든 <이름>.png / _glow.png / .json을 이름만으로 불러온다.
##   PixelFxSprite.spawn(parent, &"thunder", position)     한 번 재생하고 풀로 돌아간다
##   var fx := PixelFxSprite.new(); fx.setup(&"gold_tile")  반복 이펙트는 붙여 두면 계속 돈다
## 빛 시트는 가산 합성으로 겹쳐서 바닥 색과 상관없이 빛으로 보인다.

const DIR := "res://Resources/VFX/PixelFX/"
const PIXEL_SCALE := 2.0
## 동시에 재생하는 한 번짜리 이펙트 수. 넘으면 새 이펙트를 건너뛴다 (판정에는 영향 없음).
const MAX_ACTIVE := 48
## 빛 세기. 적이 뭉친 곳에서 하얗게 포화되지 않게 1보다 낮춘다.
const GLOW_STRENGTH := 0.55

static var _sheets: Dictionary[StringName, Dictionary] = {}
static var _active: int = 0

var _sheet: Dictionary
var _time: float
var _glow := Sprite2D.new()


static func spawn(parent: Node, fx_name: StringName, at: Vector2, size: float = 1.0) -> void:
	if _active >= MAX_ACTIVE:
		return
	var fx := Pools.acquire(&"pixel_fx", PixelFxSprite.new, parent) as PixelFxSprite
	_active += 1
	fx.position = at
	fx.setup(fx_name, size)


func _init() -> void:
	centered = false
	_glow.centered = false
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = additive
	_glow.self_modulate = Color(GLOW_STRENGTH, GLOW_STRENGTH, GLOW_STRENGTH)
	add_child(_glow)


func setup(fx_name: StringName, size: float = 1.0) -> void:
	if not _sheets.has(fx_name):
		var info: Dictionary = (load(DIR + fx_name + ".json") as JSON).data
		info.color = load(DIR + fx_name + ".png")
		info.glow = load(DIR + fx_name + "_glow.png")
		_sheets[fx_name] = info
	_sheet = _sheets[fx_name]
	scale = Vector2.ONE * PIXEL_SCALE * size
	_time = 0.0
	for sprite: Sprite2D in [self, _glow]:
		sprite.frame = 0
		sprite.texture = _sheet.color if sprite == self else _sheet.glow
		sprite.hframes = int(_sheet.columns)
		sprite.vframes = ceili(_sheet.frames / _sheet.columns)
		sprite.offset = -Vector2(_sheet.pivot[0], _sheet.pivot[1])


func _process(delta: float) -> void:
	_time += delta
	var index := int(_time * _sheet.fps)
	if index >= int(_sheet.frames):
		if not _sheet.loop:
			_active -= 1
			Pools.release(self)
			return
		index %= int(_sheet.frames)
	frame = index
	_glow.frame = index
