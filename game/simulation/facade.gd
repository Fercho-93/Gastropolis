class_name Facade
extends RefCounted
## La fachada del local, por partes: toldo, rótulo (la parte "cartel"), banderola, pizarra de
## la acera, plantas y luces; y dónde está la puerta de la calle. Un local comprado viene en
## bruto, como un solar de los Sims: sin nada, y la puerta se puede llevar a cualquier punto
## de la fachada. Cada parte hace que se fije más la gente que pasa (visibilidad); sin nada,
## el local pasa más desapercibido.

const PARTS := ["toldo", "cartel", "banderola", "pizarra", "plantas", "luces"]
## Nombre de cada parte para la interfaz: [nombre, texto de la tarjeta para quitarla].
const PART_NAMES := {
	"toldo": ["Toldo", "Quitar el toldo"], "cartel": ["Rótulo", "Quitar el rótulo"],
	"banderola": ["Banderola", "Quitar la banderola"], "pizarra": ["Pizarra", "Quitar la pizarra"],
	"plantas": ["Plantas", "Quitar las plantas"], "luces": ["Luces", "Quitar las luces"],
}
## Lo de serie del restaurante de siempre (el que no se compra).
const READY_MADE := { "toldo": "toldo_rayas", "cartel": "cartel_madera" }

## id -> datos (de fachada.json)
var catalog := {}
## Lo que se ve sin toldo ni cartel (multiplica la visibilidad del local).
var bare := 1.0
## Lo que cuesta mover la puerta.
var door_work := 0.0
## Lo que hay puesto: parte -> id ("" = nada).
var parts := { "toldo": "", "cartel": "", "banderola": "", "pizarra": "", "plantas": "", "luces": "" }


func _init(data: Dictionary = {}) -> void:
	for e in data.get("elementos", []):
		catalog[e["id"]] = e
	bare = float(data.get("sin_fachada", 1.0))
	door_work = float(data.get("obra_puerta", 0.0))


## Pone lo de serie (toldo y cartel) si están en el catálogo.
func set_ready_made() -> void:
	for part in READY_MADE:
		parts[part] = READY_MADE[part] if catalog.has(READY_MADE[part]) else ""


## Los elementos que se pueden poner en una parte, en el orden del JSON.
func options(part: String) -> Array:
	return catalog.values().filter(func(e: Dictionary): return e["parte"] == part)


## Lo puesto en una parte ({} si nada).
func item(part: String) -> Dictionary:
	return catalog.get(parts.get(part, ""), {})


## Cuánto se fija la gente que pasa (1,0 = toldo y cartel normales). Multiplica la visibilidad
## del local.
func visibility_factor() -> float:
	if catalog.is_empty():
		return 1.0
	var total := bare
	for part in PARTS:
		total += float(item(part).get("visibilidad", 0.0))
	return total


## Por qué no se puede poner (id "" = quitar). "" si se puede; no mira el dinero.
func problem(part: String, id: String) -> String:
	if not part in PARTS:
		return "Eso no va en la fachada"
	if id != "" and (not catalog.has(id) or catalog[id]["parte"] != part):
		return "Eso no va ahí"
	if parts[part] == id:
		return "Ya está puesto" if id != "" else "No hay nada que quitar"
	return ""


func serialize() -> Dictionary:
	return parts.duplicate()


func restore(saved: Dictionary) -> void:
	for part in PARTS:
		var id: String = saved.get(part, "")
		parts[part] = id if id == "" or catalog.has(id) else ""


# --- Puerta de la calle ------------------------------------------------------------------

## Fila de la puerta (la de la recepción).
static func door_row(layout: RestaurantLayout) -> int:
	return layout.reception_cell.y


## Filas en las que puede ir la puerta (sus 3 casillas tienen que caber en la fachada).
static func door_range(layout: RestaurantLayout) -> Vector2i:
	return Vector2i(1, layout.size.y - 2)


## El plano con la puerta en otra fila: todo lo construido se queda donde está; la fachada
## se tapia donde estaba la puerta y se abre donde va ahora.
static func layout_with_door(layout: RestaurantLayout, row: int) -> RestaurantLayout:
	return LocalExpansion.build(layout, 0, 0, row)


## Por qué no se puede llevar la puerta a esa fila ("" si se puede). No mira el dinero.
static func door_problem(layout: RestaurantLayout, row: int) -> String:
	if not layout.open_plan:
		return "La puerta de este local no se puede mover"
	var span := door_range(layout)
	if row < span.x or row > span.y:
		return "Ahí no cabe la puerta"
	if row == door_row(layout):
		return "La puerta ya está ahí"
	var fresh := layout_with_door(layout, row)
	var reason := LocalExpansion.problem(layout, fresh, "mover la puerta")
	if reason != "":
		return reason
	return fresh.accessibility_problem()
