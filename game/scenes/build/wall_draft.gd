extends RefCounted
## Selección provisional del panel Muros. Las reglas y el dinero pertenecen
## a la simulación. Tanto al elegir una variante como al confirmar se vuelve
## a consultar el mismo plan, sin guardar referencias al local de prueba.

var railing := false
var convert := false
var partial := false
var close_door := false
var open_zone := false
var whole_line := false
var bend := 0
var edge := RoomDoor.NONE
var target := RestaurantLayout.NONE
var rails: Array[Vector2i] = []
var _stroke: Array[Vector2i] = []
var _kind := ""
var summary := ""


static func conversion_only(quote: Dictionary) -> bool:
	return quote.paredes.is_empty() and quote.suelo.is_empty() and quote.posibles > 0


func removing(tool: String) -> bool:
	return tool == "quitar" or (tool == "rodear" and open_zone)


func hint(tool: String, lot: bool) -> String:
	match tool:
		"cubrir":
			return "Dibuja la planta cubierta con dos esquinas. Añade otro rectángulo para ampliarla."
		"descubrir":
			return "Dibuja el patio dentro del edificio. Para volver a cubrirlo, usa Edificio."
		"pared":
			return "Arrastra o toca dos esquinas. Si están en diagonal, podrás elegir el giro."
		"puerta":
			if close_door:
				return "Toca la puerta para reponer su muro o valla."
			return "Toca un muro o una valla para abrir un paso." + (" En la fachada moverás la entrada." if lot else "")
		"quitar":
			return "Toca un tramo o arrastra entre dos esquinas para elegir varios."
		"rodear":
			if open_zone:
				return "Toca una habitación para retirar sus tabiques propios. Se conservan el suelo y los muebles."
			return "Toca una zona para cerrarla o el interior de un rectángulo de muros para registrarlo." if lot else "Toca una zona para cerrarla con muros y puerta."
		"mover":
			return "Toca una puerta o su habitación y después el nuevo tramo."
	return ""


func _line(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	if bend == 0 or a.x == b.x or a.y == b.y:
		return EdgeGrid.line_edges(a, b)
	var corner := Vector2i(b.x, a.y) if bend == 1 else Vector2i(a.x, b.y)
	return EdgeGrid.line_edges(a, corner) + EdgeGrid.line_edges(corner, b)


func plan(sim: RestaurantSim, tool: String, a: Vector2i, b: Vector2i, door: Vector2i) -> Dictionary:
	rails.clear()
	_stroke = []
	var layout := sim.layout
	if tool in ["edificio", "patio"]:
		var work := LotBuilder.building_plan(sim, tool == "patio", convert)
		partial = work.posibles > 0 and not conversion_only(work)
		rails.assign(work.nuevas_vallas)
		if tool == "patio" and not work.has("retirados"):
			rails.append_array(work.cambios)
		var parts: Array[String] = []
		if work.muros > 0:
			parts.append("%d tramos de muro" % work.muros)
		if work.vallas > 0:
			parts.append("%d tramos de valla" % work.vallas)
		if work.get("modificadas", 0) > 0:
			parts.append("%d m² de reforma" % work.modificadas)
		elif not work.cambios.is_empty():
			parts.append("%d %s a %s" % [work.cambios.size(), "tramo" if work.cambios.size() == 1 else "tramos", "valla" if tool == "patio" else "muro"])
		if not work.suelo.is_empty():
			parts.append("%d casillas de suelo" % work.suelo.size())
		if not work.protegidos.is_empty():
			parts.append("%d protegidos" % work.protegidos.size())
		summary = "%s · %d €" % [", ".join(parts), int(work.coste)]
		work["bordes"] = work.paredes + work.cambios
		return work
	if tool == "rodear":
		if not open_zone:
			var room := sim.surround_plan(target, door)
			summary = "Cerrar zona · %d €" % int(room.coste)
			if room.get("con_puerta", false):
				summary += " · Se mantiene la puerta"
			return room
	elif tool == "puerta":
		_stroke.assign([edge])
	elif tool == "quitar" and edge != RoomDoor.NONE:
		if whole_line and layout.walls.has(edge):
			_stroke = EdgeGrid.run_through(edge, layout.walls)
		else:
			_stroke.assign([edge])
	else:
		_stroke = _line(a, b)
	if tool != "rodear" and _stroke.is_empty():
		return {"problema": "Arrastra hasta otra esquina"}
	if removing(tool):
		var gone := sim.open_surround_plan(target) if tool == "rodear" else WallPlan.demolition_plan(sim, _stroke)
		_stroke.assign(gone.bordes)
		summary = "%d %s" % [_stroke.size(), "tramo" if _stroke.size() == 1 else "tramos"]
		if gone.puertas > 0:
			summary += " · %d %s" % [gone.puertas, "puerta" if gone.puertas == 1 else "puertas"]
		if gone.acabados > 0:
			summary += " · Se pierde un acabado" if gone.acabados == 1 else " · Se pierden %d acabados" % gone.acabados
		summary += " · +%d €" % int(gone.reembolso) if gone.reembolso > 0 else " · Sin devolución"
		return gone
	_kind = ("tapiar" if close_door else "puerta") if tool == "puerta" else ("barandilla" if railing else "pared")
	var changes := WallPlan.changed_edges(layout, _stroke, _kind)
	var problem := WallPlan.build_problem(layout, _stroke, _kind, sim.people_cells())
	var cost := 0.0 if sim.free_build else sim.inner_cost(_stroke, _kind)
	if problem == "" and cost > 0.0 and cost > sim.finances.money:
		problem = "Faltan fondos · %d €" % int(cost)
	var segment: Dictionary = layout.walls.get(edge, {})
	if _kind == "barandilla" or (_kind == "tapiar" and segment.get("sobre_barandilla", false)):
		rails.assign(changes)
	if tool == "puerta":
		summary = ("Reponer muro" if rails.is_empty() else "Reponer valla") if close_door else "Abrir puerta"
		if close_door and segment.get("abertura", "") != "":
			summary += " · Se pierde el modelo de puerta"
	else:
		summary = "%s · %d %s" % ["Valla" if railing else "Muro", changes.size(), "tramo" if changes.size() == 1 else "tramos"]
	summary += " · %d €" % int(cost)
	return {"bordes": changes, "problema": problem, "puerta": edge if _kind == "puerta" else RoomDoor.NONE}


func apply(sim: RestaurantSim, tool: String, door: Vector2i) -> String:
	if tool in ["edificio", "patio"]:
		return LotBuilder.raise_building(sim, tool == "patio", convert)
	if tool == "rodear":
		return sim.open_surround(target) if open_zone else sim.surround_room(target, door)
	if tool == "quitar":
		return sim.demolish_inner(_stroke)
	return sim.build_inner(_stroke, _kind)


## Detecta un cuarto trazado a mano. Una puerta cuenta como límite, incluso
## abierta. No se inventan los lados que falten ni se rellena una planta en L.
static func enclosed_room(layout: RestaurantLayout, start: Vector2i) -> Rect2i:
	var lot := Rect2i(Vector2i.ZERO, layout.size)
	var rect := Rect2i(start, Vector2i.ONE)
	var queue: Array[Vector2i] = [start]
	var visited := {start: true}
	for cell in queue:
		if not lot.has_point(cell) or not layout.room_at(cell).is_empty():
			return Rect2i()
		rect = rect.merge(Rect2i(cell, Vector2i.ONE))
		for dir in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
			var other: Vector2i = cell + dir
			if not visited.has(other) and not layout.walls.has(EdgeGrid.edge_between(cell, other)):
				visited[other] = true
				queue.append(other)
	return rect if rect != lot and rect.get_area() == visited.size() else Rect2i()
