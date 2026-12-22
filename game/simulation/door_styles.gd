class_name DoorStyles
extends RefCounted
## Modelos de puerta (de paredes.json → "puertas"), como las ventanas: se cambian en Decorar →
## Puertas tocando una puerta. Valen para las interiores, las traseras y la entrada de la calle
## de un solar. Cada puerta guarda su modelo en el campo "abertura" de su tramo ("" = el de
## serie); la entrada, que no es un tramo de pared, en `RestaurantLayout.entrance_door`.
## Las que dan al comedor suman su ambiente, como las ventanas.

## Modelo de serie si no se ha elegido ninguno (si el JSON no dice otra cosa).
const DEFAULTS := { "interior": "madera", "exterior": "madera", "entrada": "cristal" }


static func catalog(layout: RestaurantLayout) -> Dictionary:
	return layout.wall_catalog.get("puertas", {})


## ¿Es este borde la puerta de la calle de un solar? (la entrada no es un tramo de pared)
static func is_street_door(layout: RestaurantLayout, e: Vector2i) -> bool:
	return layout.open_plan and LotPlan.is_entrance(layout, e)


## Bordes de la puerta de la calle que se pueden decorar (solo en un solar, donde es una
## puerta de una casilla; la del restaurante de siempre es un hueco ancho).
static func street_edges(layout: RestaurantLayout) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if layout.open_plan:
		for r in layout.door_rows:
			out.append(WallPlan.front_edge(r))
	return out


## Qué clase de puerta es: "entrada", "exterior" (trasera) o "interior"; "" si no es puerta.
static func kind_of(layout: RestaurantLayout, e: Vector2i) -> String:
	if is_street_door(layout, e):
		return "entrada"
	if layout.walls.get(e, {}).get("tipo", "") != "puerta":
		return ""
	return "exterior" if WallPlan.is_shell(layout, e) else "interior"


static func default_for(layout: RestaurantLayout, kind: String) -> String:
	var defaults: Dictionary = layout.wall_catalog.get("puerta_de_serie", {})
	return defaults.get(kind, DEFAULTS.get(kind, ""))


## El modelo que tiene la puerta de este borde ("" si ahí no hay puerta).
static func model_of(layout: RestaurantLayout, e: Vector2i) -> String:
	var kind := kind_of(layout, e)
	if kind == "":
		return ""
	var id: String = layout.entrance_door if kind == "entrada" else layout.walls[e].get("abertura", "")
	if id == "" or not catalog(layout).has(id):
		id = default_for(layout, kind)
	return id


## Datos del modelo de la puerta de este borde ({} si no hay puerta).
static func def_of(layout: RestaurantLayout, e: Vector2i) -> Dictionary:
	return catalog(layout).get(model_of(layout, e), {})


## Por qué no se puede poner el modelo `id` en este borde ("" si se puede).
static func problem(layout: RestaurantLayout, e: Vector2i, id: String) -> String:
	if not catalog(layout).has(id):
		return "Esa puerta no existe"
	var kind := kind_of(layout, e)
	if kind == "":
		if LotPlan.is_entrance(layout, e):
			return "La entrada de este local es un hueco ancho: no lleva puerta"
		if layout.walls.has(e):
			return "Ahí no hay puerta: ábrela en Construir → Muros → Puerta"
		return "Toca una puerta"
	if model_of(layout, e) == id:
		return "Ya está puesta"
	return ""


## Pone el modelo sin comprobar nada (para eso está `problem`).
static func apply(layout: RestaurantLayout, e: Vector2i, id: String) -> void:
	if kind_of(layout, e) == "entrada":
		layout.entrance_door = id
	elif layout.walls.has(e):
		layout.walls[e]["abertura"] = id


## Lo que suman al ambiente las puertas que dan al comedor (la entrada también).
static func ambience(layout: RestaurantLayout) -> float:
	var total := 0.0
	for e in layout.walls:
		if layout.walls[e]["tipo"] == "puerta" and WallPlan.faces_dining(layout, e):
			total += float(def_of(layout, e).get("ambiente", 0))
	for e in street_edges(layout):
		total += float(def_of(layout, e).get("ambiente", 0))
	return total
