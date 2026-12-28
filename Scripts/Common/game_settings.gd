class_name GameSettings
extends RefCounted

## 다시 켜도 남는 설정. 기기마다 user://settings.cfg에 저장한다 (웹에서는 브라우저 저장소).

const PATH := "user://settings.cfg"
const MAX_FX_TRANSPARENCY := 70

static var _file: ConfigFile


static func _get_file() -> ConfigFile:
	if _file == null:
		_file = ConfigFile.new()
		_file.load(PATH)  # 처음이면 없다. 그때는 기본값을 쓴다
	return _file


## 이펙트 투명도(%). 0이면 그대로, 70이면 가장 옅다.
static func get_fx_transparency() -> int:
	return clampi(int(_get_file().get_value("display", "fx_transparency", 0)), 0, MAX_FX_TRANSPARENCY)


static func set_fx_transparency(percent: int) -> void:
	_get_file().set_value("display", "fx_transparency", clampi(percent, 0, MAX_FX_TRANSPARENCY))
	PixelFxSprite.opacity = 1.0 - get_fx_transparency() / 100.0


static func save() -> void:
	_get_file().save(PATH)
