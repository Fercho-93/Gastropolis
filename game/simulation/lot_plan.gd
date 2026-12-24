class_name LotPlan
extends RefCounted
## El solar de un local comprado, como en los Sims: se compra hierba y encima se levanta el
## edificio. Aquí está qué falta para que el edificio esté hecho (paredes alrededor con el
## hueco de la entrada y suelo en vez de césped) y cómo levantarlo de una vez.

## El suelo del solar recién comprado y el que queda debajo del edificio (la solera).
const GRASS := "cesped"
const SLAB := RestaurantLayout.RAW_FLOOR
## Ancho de la puerta de la calle de un solar (en casillas): una puerta normal, no un hueco.
const ENTRANCE_WIDTH := 1
const BUILDING := "edificio"
const YARD := "patio"


## ¿Es un solar que el jugador construye? (todos los locales comprados)
static func is_lot(layout: RestaurantLayout) -> bool:
	return layout.open_plan


## Con un edificio a medida, el terreno sin urbanizar puede seguir siendo
## jardín. Una terraza amueblable también cuenta para los pasillos y el servicio.
static func in_use(layout: RestaurantLayout, cell: Vector2i) -> bool:
	return layout.inside(cell) and (layout.coverage.is_empty() or layout.coverage.has(cell) \
			or layout.room_at(cell).get("tipo", "") == "terraza")


## Una terraza puede estar adosada al edificio fuera de la planta cubierta.
## Su retirada no debe convertirla en un patio permanente.
static func service_area(layout: RestaurantLayout) -> Dictionary:
	var area := layout.coverage.duplicate()
	for room in layout.rooms:
		if room.tipo == "terraza":
			for cell in layout.room_cells(room):
				area[cell] = YARD
	return area


## Conexión física entre zonas de la planta, sin usar el jardín o la calle
## como atajo. El recorrido alrededor del mobiliario se valida en WallPlan.
static func connected(layout: RestaurantLayout, area: Dictionary) -> Dictionary:
	if area.is_empty():
		return {}
	var start := layout.reception_cell
	if not area.has(start):
		start = area.keys()[0]
	var visited := {start: true}
	var queue: Array[Vector2i] = [start]
	for cell in queue:
		for dir in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next: Vector2i = cell + dir
			if not area.has(next) or visited.has(next) or layout.walls.get(cell + next, {}).get("tipo") == "pared":
				continue
			visited[next] = true
			queue.append(next)
	return visited


## Al quitar una habitación se conserva la envolvente del edificio que la
## contiene, incluso si una de sus paredes recibió una ventana o pintura.
static func surface_border(layout: RestaurantLayout, e: Vector2i) -> bool:
	if layout.coverage.is_empty():
		return false
	var sides := EdgeGrid.edge_cells(e)
	return layout.coverage.get(sides[0], "") != layout.coverage.get(sides[1], "")


## El clima se calcula en la mesa y no a partir del tamaño del solar.
## En las partidas sin cubierta dibujada sigue decidiendo el perímetro.
static func outdoors(layout: RestaurantLayout, cell: Vector2i, general: bool) -> bool:
	var room := layout.room_at(cell)
	if room.get("tipo", "") == "terraza":
		return true
	if layout.coverage.is_empty():
		return general and open_to_patio(layout, room)
	return layout.coverage.get(cell, "") != BUILDING and (room.is_empty() or room.tipo in ["comedor", "barra", "ropero"])


## Bordes del contorno del solar: el fondo, la fachada (sin el hueco de la puerta), el lado
## derecho y el de abajo.
static func perimeter(layout: RestaurantLayout) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var w := layout.size.x
	var h := layout.size.y
	for x in w:
		out.append(WallPlan.back_edge(x))
		out.append(Vector2i(2 * x, 2 * h - 1))
	for z in h:
		if not layout.door_rows.has(z):
			out.append(WallPlan.front_edge(z))
		out.append(Vector2i(2 * w - 1, 2 * z))
	return out


## ¿Es este borde el hueco de la entrada? (ahí no va pared: se cambia en Fachada)
static func is_entrance(layout: RestaurantLayout, e: Vector2i) -> bool:
	return e.x == -1 and posmod(e.y, 2) == 0 and layout.door_rows.has(e.y / 2)


## Un sector de sala abierto comparte el clima y la valla del patio.
static func open_to_patio(layout: RestaurantLayout, room: Dictionary) -> bool:
	return room.is_empty() or (room.tipo != "terraza" and (room.get("abierta", false)
			or (room.tipo == "comedor" and not RoomReview.is_walled(layout, room.rect))))


## El patio exterior solo afecta a las zonas sin cierre propio. Los muros
## de cocina o la valla de una terraza no deciden el clima del resto de la sala.
static func is_patio(layout: RestaurantLayout) -> bool:
	if not is_lot(layout):
		return false
	var sides := 0
	var rail := 0
	for e in perimeter(layout):
		for c in EdgeGrid.edge_cells(e):
			if layout.inside(c) and open_to_patio(layout, layout.room_at(c)):
				sides += 1
				if layout.walls.get(e, {}).get("barandilla", false):
					rail += 1
	return rail * 2 > sides


## Se comparte con la herramienta de tramos. La puerta de la calle es un
## hueco del plano y las puertas de servicio son tramos con modelo propio.
static func perimeter_kind_problem(layout: RestaurantLayout, e: Vector2i, patio: bool) -> String:
	if not is_lot(layout) or not EdgeGrid.is_edge(e) or not WallPlan.is_shell(layout, e):
		return "Elige un tramo del perímetro del solar"
	if is_entrance(layout, e):
		return "Es la entrada del local"
	var seg: Dictionary = layout.walls.get(e, {})
	if seg.get("tipo", "") == "puerta":
		return "Mueve antes la puerta de servicio"
	if seg.get("abertura", "") == WallPlan.HATCH:
		return "Es la ventanilla del pase"
	if seg.get("abertura", "") != "" or seg.get("adorno", "") != "":
		return "Retira antes la ventana o el adorno"
	for c in EdgeGrid.edge_cells(e):
		if not layout.inside(c):
			continue
		var room := layout.room_at(c)
		if open_to_patio(layout, room):
			return ""
		# La estancia pudo colocarse sobre un cierre anterior. La vista ya
		# representa su propio muro o valla, independientemente de lo que
		# vuelva a verse al quitar la estancia. No cobrar ese tramo otra vez.
		if room.tipo == "terraza":
			if not patio:
				return "La terraza necesita barandilla. Cambia su uso antes de cerrarla"
			return "" if seg.is_empty() else "La terraza ya tiene barandilla"
		if patio:
			return "Esa habitación necesita un muro"
		return "" if seg.is_empty() else "La habitación ya tiene muro"
	return "Elige un tramo del perímetro del solar"


## El modo normal completa huecos respetando los tramos hechos a mano.
## En una reforma solo se cambia el material de cierre, nunca los accesos,
## la pintura ni el uso de una sala.
static func perimeter_work(layout: RestaurantLayout, patio: bool, convert: bool) -> Dictionary:
	var missing: Array[Vector2i] = []
	var railings: Array[Vector2i] = []
	var changes: Array[Vector2i] = []
	var keep: Array[Vector2i] = []
	var possible := 0
	for e in perimeter(layout):
		var seg: Dictionary = layout.walls.get(e, {})
		if seg.is_empty():
			missing.append(e)
			# Si se ha demolido un tramo de terraza o habitación, se
			# restituye el cierre que necesita, incluso en un local mixto.
			var compatible := perimeter_kind_problem(layout, e, patio) == ""
			var use_railing := patio if compatible else not patio
			if use_railing:
				railings.append(e)
			continue
		if seg.get("barandilla", false) == patio:
			continue
		if perimeter_kind_problem(layout, e, patio) != "":
			keep.append(e)
			continue
		possible += 1
		if convert:
			changes.append(e)
	return { "patio": patio, "paredes": missing, "nuevas_vallas": railings, "cambios": changes,
			"protegidos": keep, "posibles": possible, "vallas": railings.size(), "muros": missing.size() - railings.size() }


## Tramos del contorno que aún no tienen pared.
static func missing_walls(layout: RestaurantLayout) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for e in perimeter(layout):
		if not layout.walls.has(e):
			out.append(e)
	return out


## Casillas del local que aún son césped.
static func grass_cells(layout: RestaurantLayout) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for c in layout.floors:
		if layout.floors[c] == GRASS:
			out.append(c)
	return out


## Lo que falta del edificio, para la lista de requisitos para abrir ([] si está hecho).
static func missing(layout: RestaurantLayout) -> Array[String]:
	var out: Array[String] = []
	if not is_lot(layout):
		return out
	if not layout.coverage.is_empty():
		return _missing_surface(layout)
	var walls := missing_walls(layout).size()
	if walls > 0:
		out.append("completar el perímetro (faltan %d tramo%s de muro o valla)" % [walls, "" if walls == 1 else "s"])
	var grass := grass_cells(layout).size()
	if grass > 0:
		out.append("poner suelo (quedan %d casilla%s de césped)" % [grass, "" if grass == 1 else "s"])
	return out


## La parte de jardín que queda fuera de la obra no necesita solera ni
## vallado. Los espacios de uso público sí deben tener suelo y conexión
## con la entrada, aunque la parcela no se haya aprovechado por completo.
static func _missing_surface(layout: RestaurantLayout) -> Array[String]:
	var out: Array[String] = []
	var area := service_area(layout)
	if not area.has(layout.reception_cell):
		out.append("conectar la entrada con el edificio o un patio de acceso")
	elif connected(layout, area).size() != area.size():
		out.append("abrir un paso entre la entrada y las zonas incomunicadas")
	var gaps := {}
	var grass := 0
	for c in layout.coverage:
		if layout.floors.get(c, "") == GRASS:
			grass += 1
		for d in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]:
			var other: Vector2i = c + d
			var e := EdgeGrid.edge_between(c, other)
			if layout.walls.has(e) or is_entrance(layout, e) or not surface_border(layout, e):
				continue
			if layout.coverage[c] == YARD and layout.room_at(other).get("tipo") == "terraza":
				continue
			gaps[e] = true
	if not gaps.is_empty():
		out.append("completar el contorno de la obra (falta un tramo)" if gaps.size() == 1 else "completar el contorno de la obra (faltan %d tramos)" % gaps.size())
	if grass > 0:
		out.append("poner suelo dentro de la obra (quedan %d casillas de césped)" % grass)
	for f in layout.furniture:
		if not area.has(f.celda) and layout.needs_surface(f.tipo):
			out.append("incluir %s en el edificio o en una terraza" % String(layout.catalog[f.tipo].nombre).to_lower())
			break
	return out


## Aplica el cierre presupuestado, con solera solo donde hay césped.
## Sin plan completa el edificio. Las comprobaciones y el cobro se hacen en LotBuilder.
static func raise_building(layout: RestaurantLayout, plan: Dictionary = {}) -> void:
	if plan.is_empty():
		plan = perimeter_work(layout, false, false)
		plan["suelo"] = grass_cells(layout)
	for e in plan.paredes:
		layout.walls[e] = WallPlan.segment("pared", RestaurantLayout.RAW_WALL)
	for e in plan.nuevas_vallas:
		layout.walls[e]["barandilla"] = true
	for e in plan.cambios:
		if plan.patio:
			layout.walls[e]["barandilla"] = true
		else:
			layout.walls[e].erase("barandilla")
	for c in plan.suelo:
		layout.floors[c] = SLAB
	layout._rebuild()
	layout._recompute_finish_effects()
