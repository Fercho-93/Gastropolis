class_name LocalExpansion
extends RefCounted
## Ampliar el local comprado: se arrastra la pared de un lado (más columnas para el comedor)
## o la de abajo (más filas: el comedor y la cocina crecen; el almacén y el despacho bajan). Se rehace el plano con LocalFactory y
## se traslada todo lo construido (muebles, habitaciones, tabiques, suelos y paredes).

## Lo que cuesta la obra por casilla, además del terreno (comprar el bajo de al lado).
const WORK_PER_CELL := 90.0
## Tope de tamaño, para que el local siga cabiendo en pantalla. Deja al local más grande que se
## vende sitio para un par de ampliaciones.
const MAX_WIDTH := 28
const MAX_HEIGHT := 22
## Licencia de obras si el barrio no dice otra cosa.
const DEFAULT_LICENSE := { "tasa": 400, "dias": 3, "probabilidad": 0.75, "max_columnas": 3, "max_filas": 3,
		"denegacion": "El proyecto no cumple la normativa municipal" }


## Dónde queda una casilla del local viejo en el nuevo. Las columnas nuevas se meten en el
## comedor justo antes de la franja de la barra (los puestos de la derecha del comedor y toda la
## columna del fondo se desplazan `dw`), y las filas nuevas, justo antes de la franja de abajo
## (recepción, puesto del gestor, final de la cocina, almacén y despacho bajan `dh`).
static func move_cell(c: Vector2i, comedor_w: int, height: int, dw: int, dh: int, open_plan := false) -> Vector2i:
	if open_plan:
		# Local diáfano: las columnas nuevas van a la derecha y las filas nuevas, justo encima
		# de la franja de la entrada (las tres de abajo bajan).
		return Vector2i(c.x, c.y + (dh if c.y >= open_seam_y(height) else 0))
	return Vector2i(c.x + (dw if c.x >= seam_x(comedor_w) else 0), c.y + (dh if c.y >= seam_y(height) else 0))


static func seam_x(comedor_w: int) -> int:
	return maxi(1, comedor_w - 5)


static func seam_y(height: int) -> int:
	return maxi(3, height - 6)


static func open_seam_y(height: int) -> int:
	return height - 3


## Un plano nuevo con `dw` columnas y `dh` filas más, con todo lo del viejo trasladado.
## `door_row`: la fila de la puerta en el plano nuevo (-1 = donde estaba, trasladada; así
## también se mueve la puerta, con dw = dh = 0). No comprueba nada: para eso está problem().
static func build(old: RestaurantLayout, dw: int, dh: int, door_row := -1) -> RestaurantLayout:
	var cw := old.size.x - LocalFactory.BACK_WIDTH
	var h := old.size.y
	var op := old.open_plan
	# Al ampliar un solar trazado a medida se compra terreno en los bordes
	# libres. Se mantienen los cuartos, el jardín y el hueco del patio en su sitio.
	var measured := not old.coverage.is_empty()
	var built := op and LotPlan.missing(old).is_empty()
	var finishes := { "suelos": old.floor_catalog, "paredes": old.wall_catalog, "habitaciones": old.room_types, "colecciones": old.collections }
	if door_row < 0:
		door_row = old.reception_cell.y if measured else move_cell(old.reception_cell, cw, h, dw, dh, op).y
	var fresh := RestaurantLayout.new(LocalFactory.build(cw + dw, h + dh, door_row), old.catalog, finishes)
	fresh.furniture.clear()
	fresh.entrance_door = old.entrance_door
	if measured:
		fresh.coverage = old.coverage.duplicate()
		fresh.surface_edges = old.surface_edges.duplicate(true)
		fresh.rooms.assign(old.rooms.duplicate(true))
		fresh.furniture.assign(old.furniture.duplicate(true))
		fresh._next_room_id = old._next_room_id
		fresh._next_uid = old._next_uid
		fresh.floors.merge(old.floors, true)
		fresh.walls = old.walls.duplicate(true)
		if door_row != old.reception_cell.y:
			var source := WallPlan.front_edge(old.reception_cell.y)
			var target := WallPlan.front_edge(door_row)
			if fresh.walls.has(target):
				fresh.walls[source] = fresh.walls[target]
				fresh.walls.erase(target)
			if fresh.surface_edges.has(target):
				fresh.surface_edges[source] = fresh.surface_edges[target]
				fresh.surface_edges.erase(target)
		fresh._rebuild()
		fresh._recompute_finish_effects()
		return fresh
	for f in old.furniture:
		var moved: Dictionary = f.duplicate(true)
		moved["celda"] = move_cell(f["celda"], cw, h, dw, dh, op)
		fresh.furniture.append(moved)
	fresh._next_uid = old._next_uid
	# El despacho de fábrica ya lo trae el plano nuevo (más grande si se alarga): se le deja el
	# id del viejo. El resto de habitaciones se trasladan.
	var old_office := _factory_office(old)
	var new_office := _factory_office(fresh)
	fresh.rooms.clear()
	var enclosed_edges := {}
	var seam := open_seam_y(h) if op else seam_y(h)
	for r in old.rooms:
		var rect: Rect2i = r["rect"]
		if old_office.has_area() and r["tipo"] == "despacho" and rect == old_office:
			if new_office.has_area():
				var office: Dictionary = r.duplicate(true)
				office["rect"] = new_office
				fresh.rooms.append(office)
			continue
		var a := move_cell(rect.position, cw, h, dw, dh, op)
		var b := move_cell(rect.end - Vector2i.ONE, cw, h, dw, dh, op)
		var moved_room: Dictionary = r.duplicate(true)
		moved_room["rect"] = RestaurantLayout.rect_between(a, b)
		var previous := {}
		for cell in r["suelo_anterior"]:
			previous[move_cell(cell, cw, h, dw, dh, op)] = r["suelo_anterior"][cell]
		moved_room["suelo_anterior"] = previous
		if op and not r.get("abierta", false) and r["tipo"] != "terraza" and RoomReview.is_walled(old, rect):
			for edge in EdgeGrid.rect_border(rect):
				enclosed_edges[edge] = true
		# Se prolonga el dibujo del suelo si las filas nuevas cruzan la habitación.
		if op and dh > 0 and rect.position.y < seam and rect.end.y > seam:
			for x in range(rect.position.x, rect.end.x):
				var material: String = old.floors[Vector2i(x, seam - 1)]
				for k in dh:
					var cell := Vector2i(x, seam + k)
					var base: String = LotPlan.SLAB if built else fresh.floors[cell]
					if material != base:
						previous[cell] = base
					fresh.floors[cell] = material
		fresh.rooms.append(moved_room)
	fresh._next_room_id = old._next_room_id
	# Paredes: cada una sigue a sus dos casillas. Las de la carcasa del local nuevo ya están
	# (solo se copian sus acabados); las del jugador se trasladan.
	var perimeter := LotPlan.perimeter(fresh)
	for e in old.walls:
		var cells := EdgeGrid.edge_cells(e)
		var a := move_cell(cells[0], cw, h, dw, dh, op)
		var b := move_cell(cells[1], cw, h, dw, dh, op)
		if absi(a.x - b.x) + absi(a.y - b.y) != 1:
			# Si el cuarto de abajo se mueve, su pared norte va con él. Cuando
			# era medianera, se conserva un tabique para el vecino de arriba.
			if op and enclosed_edges.has(e) and old.room_at(cells[1]).get("rect", Rect2i()).position.y == seam:
				fresh.walls[EdgeGrid.edge_between(b + Vector2i.UP, b)] = old.walls[e].duplicate(true)
				if old.room_at(cells[0]).is_empty():
					continue
				fresh.walls[e] = WallPlan.segment(old.walls[e]["tipo"], old.walls[e]["estilo"])
				continue
			# Entre las dos se han abierto filas o columnas nuevas: la pared se queda pegada a la
			# casilla de arriba (o de la izquierda).
			b = a + Vector2i(signi(b.x - a.x), signi(b.y - a.y)) * Vector2i(1 if a.y == b.y else 0, 1 if a.x == b.x else 0)
		var to := EdgeGrid.edge_between(a, b)
		if WallPlan.is_shell(old, e):
			# La fachada lateral pasa al perímetro nuevo, excepto los tramos que
			# deben seguir cerrando una habitación del jugador.
			if op and dw > 0 and e.x == 2 * old.size.x - 1 and not enclosed_edges.has(e):
				to.x += 2 * dw
			if fresh.walls.has(to) or (op and (perimeter.has(to) or (enclosed_edges.has(e) and not WallPlan.is_shell(fresh, to)))):
				fresh.walls[to] = old.walls[e].duplicate(true)
		else:
			fresh.walls[to] = old.walls[e].duplicate(true)
	if dh > 0:
		# Una pared vertical que cruzaba por donde se abren las filas nuevas se alarga con ellas.
		for e in old.walls:
			if EdgeGrid.runs_along_x(e) or (WallPlan.is_shell(old, e) and not op):
				continue
			var row: int = EdgeGrid.edge_cells(e)[0].y
			if row == seam - 1 and old.walls.has(e + Vector2i(0, 2)):
				var start: Vector2i = e
				if op and e.x == 2 * old.size.x - 1 and not enclosed_edges.has(e):
					start.x += 2 * dw
				for k in dh:
					var segment := WallPlan.segment("pared", old.walls[e]["estilo"])
					if old.walls[e].get("barandilla", false):
						segment["barandilla"] = true
					fresh.walls[start + Vector2i(0, 2 * (k + 1))] = segment
	for c in old.floors:
		var to := move_cell(c, cw, h, dw, dh, op)
		if fresh.floors.has(to):
			fresh.floors[to] = old.floors[c]
	# Intercambiar puerta y tramo conserva la pintura o barandilla y no abre
	# otro hueco si el solar aún no tiene solera o faltan paredes por construir.
	if op and dw == 0 and dh == 0 and door_row != old.reception_cell.y:
		var target := WallPlan.front_edge(door_row)
		if old.walls.has(target):
			fresh.walls[WallPlan.front_edge(old.reception_cell.y)] = old.walls[target].duplicate(true)
	# Si el edificio ya estaba levantado, la obra lo deja cerrado: tapia el hueco viejo de la
	# puerta y levanta las paredes y la solera de lo ampliado.
	if built:
		var gaps := LotPlan.missing_walls(fresh)
		LotPlan.raise_building(fresh)
		for e in gaps:
			# Las ampliaciones de un patio continúan su valla baja.
			var source: Vector2i = e
			if EdgeGrid.runs_along_x(e):
				source.x = mini(e.x, 2 * old.size.x - 2)
				source.y = mini(e.y, 2 * h - 1)
			else:
				source.x = mini(e.x, 2 * old.size.x - 1)
				source.y = mini(e.y, 2 * h - 2)
			if old.walls.get(source, {}).get("barandilla", false):
				fresh.walls[e]["barandilla"] = true
	fresh._rebuild()
	fresh._recompute_finish_effects()
	return fresh


## Rectángulo de la zona de despacho de fábrica, o vacío.
static func _factory_office(layout: RestaurantLayout) -> Rect2i:
	for zone in layout.zones:
		if zone["nombre"] == "Despacho":
			return zone["rect"]
	return Rect2i()


## Por qué no se puede ampliar así ("" si se puede), con el plano nuevo ya hecho. `work`: la
## obra que se hace, para los mensajes ("ampliar", "mover la puerta").
static func problem(old: RestaurantLayout, fresh: RestaurantLayout, work := "ampliar") -> String:
	var cw := old.size.x - LocalFactory.BACK_WIDTH
	for r in (old.rooms if not old.open_plan else []):
		var rect: Rect2i = r["rect"]
		if rect.position.x < cw and rect.end.x > cw:
			return "Hay una habitación entre el comedor y el despacho: derríbala antes"
	var office := _factory_office(fresh)
	for r in fresh.rooms:
		var rect: Rect2i = r["rect"]
		if rect == office:
			continue
		for x in range(rect.position.x, rect.end.x):
			for y in range(rect.position.y, rect.end.y):
				var closed: bool = r.get("libre", false) and not r.get("abierta", false)
				var reason := fresh.room_cell_problem(r["tipo"], Vector2i(x, y), closed)
				if reason != "":
					return "%s · %s" % [fresh.room_types.get(r["tipo"], {}).get("nombre", "Habitación"), reason]
	var furniture := fresh.furniture_problem()
	if furniture != "":
		return furniture + ". Muévelo antes de " + work
	return ""
