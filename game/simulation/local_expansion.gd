class_name LocalExpansion
extends RefCounted
## Ampliar el local comprado: se arrastra la pared de un lado (más columnas para el comedor)
## o la de abajo (más filas: el comedor y la cocina crecen; el almacén y el despacho bajan). Se rehace el plano con LocalFactory y
## se traslada todo lo construido (muebles, habitaciones, tabiques, suelos y paredes).

## Lo que cuesta la obra por casilla, además del terreno (comprar el bajo de al lado).
const WORK_PER_CELL := 90.0
## Tope de tamaño, para que el local siga cabiendo en pantalla.
const MAX_WIDTH := 24
const MAX_HEIGHT := 18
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
	var finishes := { "suelos": old.floor_catalog, "paredes": old.wall_catalog, "habitaciones": old.room_types, "colecciones": old.collections }
	if door_row < 0:
		door_row = move_cell(old.reception_cell, cw, h, dw, dh, op).y
	var fresh := RestaurantLayout.new(LocalFactory.build(cw + dw, h + dh, door_row), old.catalog, finishes)
	fresh.furniture.clear()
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
		fresh.rooms.append(moved_room)
	fresh._next_room_id = old._next_room_id
	fresh.inner_walls.clear()
	for c in old.inner_walls:
		fresh.inner_walls[move_cell(c, cw, h, dw, dh, op)] = old.inner_walls[c]
	if op and dh > 0:
		# Un tabique que cruzaba por donde se abren las filas nuevas se alarga con ellas.
		var seam := open_seam_y(h)
		for c in old.inner_walls:
			if c.y == seam - 1 and old.inner_walls.get(Vector2i(c.x, seam), "") != "":
				for k in dh:
					fresh.inner_walls[Vector2i(c.x, seam + k)] = "pared"
	for c in old.floors:
		var to := move_cell(c, cw, h, dw, dh, op)
		if fresh.floors.has(to):
			fresh.floors[to] = old.floors[c]
	# Paredes decoradas: la del fondo (N + columna) sigue a su columna y la fachada (O + fila)
	# a su fila, salvo donde ahora está la puerta.
	for key in old.walls:
		var side: String = key.substr(0, 1)
		var index := int(key.substr(1))
		var new_key: String = key
		if side == "N":
			new_key = "N%d" % move_cell(Vector2i(index, 0), cw, h, dw, dh, op).x
		elif side == "O":
			new_key = "O%d" % move_cell(Vector2i(-1, index), cw, h, dw, dh, op).y
		if fresh.walls.has(new_key):
			fresh.walls[new_key] = old.walls[key].duplicate(true)
	fresh._rebuild()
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
				if not fresh.buildable.has(Vector2i(x, y)):
					return "%s quedaría encima de un puesto del personal: muévela antes" % fresh.room_types.get(r["tipo"], {}).get("nombre", "Una habitación")
	for c in fresh.inner_walls:
		if not fresh.buildable.has(c):
			return "Hay un tabique donde irá un puesto del personal: tíralo antes"
	var furniture := fresh.furniture_problem()
	if furniture != "":
		return furniture + ". Muévelo antes de " + work
	return ""
