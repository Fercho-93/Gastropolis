class_name SaveLibrary
extends RefCounted
## Las partidas guardadas en el móvil. Cada partida (un restaurante) tiene su carpeta y en
## ella sus guardados:
##   auto.save        autoguardado: se sobrescribe (cada hora de juego, tras obras, al salir)
##   dia_<N>.save     inicio de cada día: se guardan los DAY_SLOTS_KEPT últimos, para
##                    poder volver atrás si una decisión sale mal
##   manual_<t>.save  guardado manual: no se sobrescribe nunca; se borra a mano
## Cada archivo lleva primero sus datos de cabecera (nombre, día, dinero...) y luego la
## partida (SaveGame): para listar solo se lee la cabecera.

## Cambió lo que hay guardado (se escribió o se borró algo). El menú principal lo escucha
## para que «Continuar» y «Cargar partida» digan siempre la verdad.
signal changed

const ROOT := "user://partidas"
const DAY_SLOTS_KEPT := 3
const TYPE_AUTO := "auto"
const TYPE_DAY := "dia"
const TYPE_MANUAL := "manual"
## Marca al principio de cada archivo: así un archivo que no es una partida se descarta
## sin intentar leerlo.
const MAGIC := "GSTP"

var root: String


func _init(root_path: String = ROOT) -> void:
	root = root_path


## Identificador de una partida nueva (único y ordenable por fecha).
static func new_game_id() -> String:
	return "%d_%04d" % [int(Time.get_unix_time_from_system()), randi() % 10000]


## Guarda la partida en uno de sus huecos. kind: TYPE_AUTO, TYPE_DAY o TYPE_MANUAL.
## Se escribe en un archivo temporal y luego se cambia de nombre: si el móvil corta a
## mitad, el guardado anterior sigue entero. Devuelve la ruta o "" si no se pudo.
func write(game_id: String, game_name: String, kind: String, state: Dictionary) -> String:
	var folder := root.path_join(game_id)
	DirAccess.make_dir_recursive_absolute(folder)
	var slot := kind
	if kind == TYPE_DAY:
		slot = "dia_%d" % SaveGame.summary(state)["dia"]
	elif kind == TYPE_MANUAL:
		slot = "manual_%d" % int(Time.get_unix_time_from_system() * 1000.0)
		while FileAccess.file_exists(folder.path_join(slot + ".save")):
			slot += "b"
	var path := folder.path_join(slot + ".save")
	var meta := SaveGame.summary(state)
	meta.merge({ "partida": game_id, "nombre": game_name, "tipo": kind, "guardado": Time.get_unix_time_from_system(),
			"version": SaveGame.VERSION })
	var tmp := path + ".tmp"
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		return ""
	file.store_buffer(MAGIC.to_ascii_buffer())
	file.store_var(meta)
	file.store_var(state)
	file.close()
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	if DirAccess.rename_absolute(tmp, path) != OK:
		return ""
	if kind == TYPE_DAY:
		_prune_days(game_id)
	changed.emit()
	return path


## Cabecera de un guardado (con su "ruta"), o {} si el archivo no vale.
func read_meta(path: String) -> Dictionary:
	var file := _open(path)
	if file == null:
		return {}
	var meta = file.get_var()
	if not meta is Dictionary or not meta.has("partida") or int(meta.get("version", 999)) > SaveGame.VERSION:
		return {}
	meta["ruta"] = path
	return meta


## La partida guardada en ese archivo (lo que espera SaveGame.restore), o {}.
func read_state(path: String) -> Dictionary:
	var file := _open(path)
	if file == null:
		return {}
	file.get_var()
	var state = file.get_var()
	if not state is Dictionary or not state.has("version") or int(state["version"]) > SaveGame.VERSION:
		return {}
	return state


## Abre un guardado y se salta la marca; null si no es un guardado del juego.
func _open(path: String) -> FileAccess:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() < 12 or file.get_buffer(4).get_string_from_ascii() != MAGIC:
		return null
	return file


## Todos los guardados, del más reciente al más antiguo.
func list() -> Array[Dictionary]:
	var saves: Array[Dictionary] = []
	for game_id in _game_ids():
		saves.append_array(list_game(game_id))
	saves.sort_custom(_newer)
	return saves


## Los guardados de una partida, del más reciente al más antiguo.
func list_game(game_id: String) -> Array[Dictionary]:
	var saves: Array[Dictionary] = []
	var folder := root.path_join(game_id)
	for file_name in DirAccess.get_files_at(folder):
		if file_name.ends_with(".save"):
			var meta := read_meta(folder.path_join(file_name))
			if not meta.is_empty():
				saves.append(meta)
	saves.sort_custom(_newer)
	return saves


## Orden de más reciente a más antiguo (si se guardaron a la vez, el de día más avanzado).
static func _newer(a: Dictionary, b: Dictionary) -> bool:
	if float(a["guardado"]) != float(b["guardado"]):
		return float(a["guardado"]) > float(b["guardado"])
	return int(a["dia"]) * 1440 + _minutes(a["hora"]) > int(b["dia"]) * 1440 + _minutes(b["hora"])


static func _minutes(hhmm: String) -> int:
	return int(hhmm.get_slice(":", 0)) * 60 + int(hhmm.get_slice(":", 1))


## Las partidas (restaurantes), cada una con su guardado más reciente y todos los suyos:
## [{partida, nombre, ultimo, guardados}], de la jugada más recientemente a la más antigua.
func games() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for game_id in _game_ids():
		var saves := list_game(game_id)
		if not saves.is_empty():
			result.append({ "partida": game_id, "nombre": saves[0]["nombre"], "ultimo": saves[0], "guardados": saves })
	result.sort_custom(func(a: Dictionary, b: Dictionary): return float(a["ultimo"]["guardado"]) > float(b["ultimo"]["guardado"]))
	return result


func latest() -> Dictionary:
	var all := list()
	return all[0] if not all.is_empty() else {}


func delete(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	var folder := path.get_base_dir()
	if DirAccess.dir_exists_absolute(folder) and DirAccess.get_files_at(folder).is_empty():
		DirAccess.remove_absolute(folder)
	changed.emit()


func delete_game(game_id: String) -> void:
	var folder := root.path_join(game_id)
	for file_name in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file_name))
	DirAccess.remove_absolute(folder)
	changed.emit()


func delete_all() -> void:
	for game_id in _game_ids():
		delete_game(game_id)


## Cómo se llama un guardado en la lista: «Autoguardado», «Inicio del día 4», «Guardado manual».
static func kind_text(meta: Dictionary) -> String:
	match meta.get("tipo", TYPE_AUTO):
		TYPE_DAY:
			return "Inicio del día %d" % int(meta["dia"])
		TYPE_MANUAL:
			return "Guardado manual"
	return "Autoguardado"


## Cuándo se guardó, en tiempo real: «ahora mismo», «hace 5 min», «ayer», «3 dic».
static func when_text(unix_time: float, now: float = -1.0) -> String:
	if now < 0.0:
		now = Time.get_unix_time_from_system()
	var ago := now - unix_time
	if ago < 60.0:
		return "ahora mismo"
	if ago < 3600.0:
		return "hace %d min" % int(ago / 60.0)
	if ago < 86400.0:
		return "hace %d h" % int(ago / 3600.0)
	if ago < 2.0 * 86400.0:
		return "ayer"
	var bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var d := Time.get_datetime_dict_from_unix_time(int(unix_time) + bias)
	return "%d %s" % [d["day"], Calendar.MONTHS[int(d["month"]) - 1].substr(0, 3)]


## Las carpetas de partida que hay (ninguna si aún no se ha guardado nada).
func _game_ids() -> PackedStringArray:
	return DirAccess.get_directories_at(root) if DirAccess.dir_exists_absolute(root) else PackedStringArray()


## Deja solo los DAY_SLOTS_KEPT inicios de día más recientes de la partida.
func _prune_days(game_id: String) -> void:
	var days := list_game(game_id).filter(func(m: Dictionary): return m["tipo"] == TYPE_DAY)
	for i in range(DAY_SLOTS_KEPT, days.size()):
		DirAccess.remove_absolute(days[i]["ruta"])
