class_name FxSettings
extends RefCounted
## El ajuste «Efectos» (todos / pocos / ninguno): se guarda en el móvil junto a los volúmenes
## (user://ajustes.cfg) y vale para todas las partidas.

const SETTINGS_PATH := "user://ajustes.cfg"

static var _quality := ""


static func quality() -> String:
	if _quality == "":
		var file := ConfigFile.new()
		var saved := String(file.get_value("efectos", "calidad", "todos")) if file.load(SETTINGS_PATH) == OK else "todos"
		_quality = saved if saved in FxMix.QUALITIES else "todos"
	return _quality


static func set_quality(value: String) -> void:
	if not value in FxMix.QUALITIES:
		return
	_quality = value
	var file := ConfigFile.new()
	file.load(SETTINGS_PATH)
	file.set_value("efectos", "calidad", value)
	file.save(SETTINGS_PATH)
