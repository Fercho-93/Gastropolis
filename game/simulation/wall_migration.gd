class_name WallMigration
extends RefCounted
## Pasa las paredes de las partidas de antes (versión 1 del guardado) a paredes finas.
## Antes la pared del fondo y la fachada iban por claves ("N" + columna, "O" + fila) y los
## tabiques ocupaban una casilla entera. Ahora todo va en el borde entre casillas (EdgeGrid).
## Un tabique pegado a una habitación pasa al borde de la habitación (con su puerta); uno
## suelto, que no rodeaba nada, se quita (su casilla queda libre).


## Rellena layout.walls a partir de las paredes antiguas. Las habitaciones ya tienen que
## estar cargadas en el plano.
static func from_v1(layout: RestaurantLayout, old_walls: Dictionary, old_inner: Dictionary) -> void:
	layout.walls.clear()
	for key in old_walls:
		var text := String(key)
		var index := int(text.substr(1))
		var seg: Dictionary = old_walls[key]
		var edge := WallPlan.back_edge(index) if text.begins_with("N") else WallPlan.front_edge(index)
		layout.walls[edge] = WallPlan.segment("pared", seg.get("estilo", RestaurantLayout.DEFAULT_WALL),
				seg.get("abertura", ""), seg.get("adorno", ""))
	for c in old_inner:
		var kind: String = old_inner[c]
		var edges := _edges_to_rooms(layout, c)
		if kind == "puerta":
			# Una puerta da a una sola habitación: el primer borde recto que la toca.
			edges = edges.slice(0, 1)
		for e in edges:
			if WallPlan.is_shell(layout, e):
				continue
			if not layout.walls.has(e) or kind == "puerta":
				layout.walls[e] = WallPlan.segment(kind, RestaurantLayout.DEFAULT_WALL)


## Bordes entre esta casilla (que estaba fuera de una habitación) y las casillas de al lado
## que son de una habitación.
static func _edges_to_rooms(layout: RestaurantLayout, c: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for d in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
		var n: Vector2i = c + d
		if layout.room_at(c).is_empty() and not layout.room_at(n).is_empty():
			out.append(EdgeGrid.edge_between(c, n))
	return out
