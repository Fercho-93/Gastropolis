class_name SaveGame
extends RefCounted
## Guardar y cargar la partida. Lógica pura: pasa una simulación a un diccionario de datos
## (y al revés) sin tocar archivos ni pantalla; Game se encarga de escribirlo en el móvil.
##
## Se guarda todo lo que dura: el local con lo construido, el dinero y el historial, el
## personal, la carta y la despensa, el horario, los permisos, los vecinos con su memoria y
## la fecha y hora. No se guarda lo que está pasando en ese momento (clientes en la sala,
## platos en marcha, tareas a medias): al cargar, el restaurante sigue a la misma hora con la
## sala vacía y cada uno en su puesto.

## Sube si cambia el formato, para poder adaptar (o rechazar) partidas antiguas.
## 2: paredes finas (en el borde entre casillas); las de la versión 1 se convierten al cargar.
## 3: el local comprado es un solar con paredes en sus cuatro lados; en las partidas de antes,
## el edificio ya estaba hecho: se le ponen las paredes de la derecha y de abajo al cargar.
## 4: la entrada de un solar es una puerta de una casilla.
## 5: baños con cabinas individuales; los inodoros sueltos de unos baños con varios pasan a cabina.
## 6: cada habitación guarda el suelo que cubrió su obra, casilla a casilla.
## La IA de clientes, barrio y personal (vínculos, recuerdos de oídas, rasgos, necesidades,
## momentos y relaciones) no sube la versión: lo que falte en una partida antigua se crea
## al cargar (vínculos nuevos, rasgos fijos por el nombre de cada empleado, sin roces).
## 7: el turno conserva el ambiente, el lavado, las dietas y el historial de compras.
## 8: cobertura por casilla, cierres de obra y salas con cuartos interiores.
const VERSION := 8


## La partida en un diccionario guardable (solo tipos básicos de Godot).
static func serialize(sim: RestaurantSim, clock_minutes: float) -> Dictionary:
	var layout := sim.layout
	var dirty_tables: Array[int] = []
	for t in layout.tables:
		if t.dirty:
			dirty_tables.append(t.uid)
	var staff: Array[Dictionary] = []
	for s in sim.staff:
		staff.append({ "id": s.id, "nombre": s.nombre, "puesto": s.puesto, "rol": s.rol, "velocidad": s.velocidad,
				"trato": s.trato, "habilidad": s.habilidad, "salario_dia": s.salario_dia, "moral": s.moral })
		staff[-1].merge(StaffLife.serialize_member(s))
	var neighbors: Array[Dictionary] = []
	if sim.population != null:
		for n in sim.population.neighbors:
			var trait_ids: Array[String] = []
			for t in n.traits:
				trait_ids.append(t["id"])
			neighbors.append({ "id": n.id, "nombre": n.nombre, "perfil": n.profile["id"], "rasgos": trait_ids,
					"presupuesto": n.budget, "favoritos": n.favorites.duplicate(), "opinion": n.opinion, "dieta": n.diet,
					"visitas": n.visits, "ultima_satisfaccion": n.last_satisfaction,
					"ultima_visita": n.last_visit_day, "recuerdos": n.memories.duplicate(),
					"de_oidas": n.hearsay.duplicate(), "salida": n.outing_day })
	var stock := sim.inventory.stock.duplicate()
	var pantry := sim.pantry.serialize()
	var prepared := sim.prepared.serialize()
	sim.prepared.return_pending(stock, pantry["lotes"], prepared["hechos"])
	return {
		"version": VERSION,
		"barrio": sim.barrio.get("id", ""),
		"local": sim.property_local.get("id", ""),
		"reloj": clock_minutes,
		"minutos": sim.minutes,
		"azar": sim.rng.state,
		"plano": {
			"tamano": layout.size,
			"puerta": layout.reception_cell.y,
			"habitaciones": layout.rooms.duplicate(true),
			"muebles": layout.furniture.duplicate(true),
			"suelos": layout.floors.duplicate(),
			"paredes": layout.walls.duplicate(true),
			"cobertura": layout.coverage.duplicate(),
			"cierres_obra": layout.surface_edges.duplicate(true),
			"puerta_entrada": layout.entrance_door,
			"siguiente_mueble": layout._next_uid,
			"siguiente_habitacion": layout._next_room_id,
			"mesas_sucias": dirty_tables,
		},
		"fachada": sim.facade.serialize(),
		"caja": { "dinero": sim.finances.money, "ingresos": sim.finances.income.duplicate(),
				"gastos": sim.finances.expenses.duplicate() },
		"historial": sim.history.duplicate(true),
		"ambiente_local": sim.conditions.serialize(),
		"costes_fijos": sim.fixed_costs.duplicate(),
		"local_comprado": sim.property_local.duplicate(true),
		"reputacion": sim.reputation,
		"carta": sim.menu.duplicate(),
		"existencias": stock,
		"despensa": pantry,
		"vajilla": sim.dishware.serialize(),
		"proveedores": sim.suppliers.serialize(),
		"platos_hechos": prepared,
		"stock_objetivo": sim.stock_targets.duplicate(),
		"stock_fijado": sim.fixed_stock_targets.duplicate(),
		"prevision": sim.forecast.serialize(),
		"raciones": sim.portions,
		"pedido_automatico": sim.automatic_orders,
		"pedido_hecho": sim.order_placed,
		"horario": sim.schedule.days.duplicate(true),
		"licencia": sim.license.duplicate(true),
		"normativa": { "quejas_ruido": sim.noise_strikes, "ultima_queja": sim._last_noise_day,
				"ruido": sim._noise, "avisos_inspeccion": sim._inspection_warnings.duplicate(),
				"inspeccion": sim._inspection_minute },
		"suciedad": { "barra": sim.bar_dirty, "banos": sim.wc_dirt.duplicate(), "manchas": sim.stains.keys() },
		"personal": staff,
		"siguiente_empleado": sim._next_staff_id,
		"relaciones_personal": sim.staff_life.relations.serialize(),
		"candidatos": sim.candidates.duplicate(true),
		"gestor": { "energia": sim.manager.energy, "cubre": sim.manager.covering, "cubre_despues": sim.manager.covering_after, "trato": sim.manager.trato,
				"habilidad": sim.manager.habilidad, "velocidad": sim.manager.velocidad },
		"vecinos": neighbors,
		"vinculos": sim.population.ties.serialize() if sim.population != null else [],
		"hoy": sim.day_stats.duplicate(true),
		"siguiente_grupo": sim._next_group_id,
	}


## El restaurante montado (sin local comprado) tiene un plano fijo, con sus puestos y su cocina.
## Si ha cambiado desde que se guardó la partida, se usa el que tenía entonces: sus muebles
## están colocados para él.
static func _with_saved_plan(data: Dictionary, size: Vector2i) -> Dictionary:
	if data.has("local_comprado") or RestaurantLayout.v2i(data["start"]["local"]["tamano"]) == size:
		return data
	for plan in data.get("planos_antiguos", []):
		if RestaurantLayout.v2i(plan["tamano"]) == size:
			var with_plan := data.duplicate()
			with_plan["start"] = data["start"].duplicate()
			with_plan["start"]["local"] = plan
			return with_plan
	return data


## Rehace la simulación guardada. data: lo que da GameData.sim_data(barrio, local) para esa
## partida (catálogos, recetas, barrio...); state: lo que devolvió serialize().
static func restore(data: Dictionary, state: Dictionary) -> RestaurantSim:
	var sim := RestaurantSim.new(_with_saved_plan(data, state["plano"]["tamano"]), float(state["minutos"]))
	sim.rng.state = int(state["azar"])

	# El local: si se amplió, el plano base es más grande; luego, todo lo construido.
	var plan: Dictionary = state["plano"]
	var size: Vector2i = plan["tamano"]
	# La puerta de la calle puede estar en otra fila (partidas antiguas: la de siempre).
	var door := int(plan.get("puerta", -1))
	if sim.layout.open_plan and (size != sim.layout.size or (door >= 0 and door != sim.layout.reception_cell.y)):
		var old := sim.layout
		var finishes := { "suelos": old.floor_catalog, "paredes": old.wall_catalog,
				"habitaciones": old.room_types, "colecciones": old.collections }
		sim.layout = RestaurantLayout.new(LocalFactory.build(size.x - LocalFactory.BACK_WIDTH, size.y, door), old.catalog, finishes)
	var layout := sim.layout
	layout.rooms.assign(plan["habitaciones"].duplicate(true))
	layout.furniture.assign(plan["muebles"].duplicate(true))
	layout.floors = plan["suelos"].duplicate()
	layout.coverage = plan.get("cobertura", {}).duplicate()
	layout.surface_edges = plan.get("cierres_obra", {}).duplicate(true)
	if int(state.get("version", 1)) < 2:
		# Partida de antes de las paredes finas: se pasan al borde entre casillas.
		WallMigration.from_v1(layout, plan["paredes"], plan.get("tabiques", {}))
	else:
		layout.walls = plan["paredes"].duplicate(true)
	if int(state.get("version", 1)) < 3 and LotPlan.is_lot(layout):
		for e in LotPlan.missing_walls(layout):
			layout.walls[e] = WallPlan.segment("pared", RestaurantLayout.RAW_WALL)
	if int(state.get("version", 1)) < 4 and LotPlan.is_lot(layout):
		# Antes la entrada de un solar era un hueco de tres casillas; ahora es una puerta de una:
		# si el edificio ya estaba cerrado, se tapian los dos tramos de al lado.
		var row := layout.reception_cell.y
		var sides: Array[Vector2i] = [WallPlan.front_edge(row - 1), WallPlan.front_edge(row + 1)]
		var missing := LotPlan.missing_walls(layout)
		if missing.all(func(e: Vector2i) -> bool: return sides.has(e) or LotPlan.is_entrance(layout, e)):
			for e in missing:
				if sides.has(e):
					layout.walls[e] = WallPlan.segment("pared", RestaurantLayout.RAW_WALL)
	if int(state.get("version", 1)) < 5:
		Bathrooms.enclose_old_toilets(layout)
	if int(state.get("version", 1)) < 6:
		_restore_old_room_floors(layout)
	layout.entrance_door = plan.get("puerta_entrada", "")
	layout._next_uid = int(plan["siguiente_mueble"])
	layout._next_room_id = int(plan["siguiente_habitacion"])
	# La cocina de cuatro fuegos antes solo aumentaba la capacidad. Los
	# aparatos antiguos sin hueco delante conservan esa función hasta moverlos.
	var old_stoves: Array[int] = []
	for f in layout.furniture:
		if f["tipo"] == "fogon_4" and not f.has("auxiliar"):
			f["auxiliar"] = true
			old_stoves.append(f["uid"])
	layout._rebuild()
	for uid in old_stoves:
		var stove := layout.furniture_by_uid(uid)
		if layout.placement_problem("fogon_4", stove["celda"], stove["rot"], uid) == "":
			layout.move_furniture(uid, stove["celda"], stove["rot"])
	for t in layout.tables:
		t.dirty = t.uid in plan["mesas_sucias"]

	# Partidas de antes de poder elegir la fachada: traían el toldo y el cartel de serie.
	if state.has("fachada"):
		sim.facade.restore(state["fachada"])
	else:
		sim.facade.set_ready_made()

	var cash: Dictionary = state["caja"]
	sim.finances.money = float(cash["dinero"])
	sim.finances.income = cash["ingresos"].duplicate()
	sim.finances.expenses = cash["gastos"].duplicate()
	sim.history.assign(state["historial"].duplicate(true))
	sim.fixed_costs = state["costes_fijos"].duplicate()
	sim.property_local = state["local_comprado"].duplicate(true)
	sim.reputation = float(state["reputacion"])
	sim.menu = state["carta"].duplicate()
	sim.inventory.stock = state["existencias"].duplicate()
	# En las partidas de antes de los proveedores no hay nada de esto: se empieza de cero.
	sim.pantry.restore(state.get("despensa", {}))
	sim.dishware.restore(state.get("vajilla", {}))
	sim.suppliers.restore(state.get("proveedores", {}))
	sim.prepared.restore(state.get("platos_hechos", {}))
	sim.stock_targets = state["stock_objetivo"].duplicate()
	sim.forecast.restore(state.get("prevision", {}))
	sim.portions = int(state["raciones"])
	if state.has("stock_fijado"):
		sim.fixed_stock_targets = state["stock_fijado"].duplicate()
	else:
		# En partidas antiguas solo podemos reconocer los ajustes que se
		# apartaban de lo sugerido por la carta al guardar.
		var suggested := sim._menu_targets()
		for id in suggested:
			if sim.stock_targets.has(id) and not is_equal_approx(sim.stock_targets[id], suggested[id]):
				sim.fixed_stock_targets[id] = sim.stock_targets[id]
	sim.automatic_orders = bool(state["pedido_automatico"])
	sim.order_placed = bool(state["pedido_hecho"])
	sim.schedule.days.assign(state["horario"].duplicate(true))
	sim._apply_today_schedule()
	sim.license = state["licencia"].duplicate(true)

	var rules: Dictionary = state["normativa"]
	sim.noise_strikes = int(rules["quejas_ruido"])
	sim._last_noise_day = int(rules["ultima_queja"])
	sim._noise = float(rules["ruido"])
	sim._inspection_warnings = rules["avisos_inspeccion"].duplicate()
	sim._inspection_minute = float(rules["inspeccion"])

	var dirt: Dictionary = state["suciedad"]
	sim.bar_dirty = int(dirt["barra"])
	sim.wc_dirt = dirt["banos"].duplicate()
	sim.stains.clear()
	for cell in dirt["manchas"]:
		if sim.layout.reachable_floor(cell):
			sim.stains[cell] = null

	sim.staff.clear()
	for d in state["personal"]:
		var s := StaffMember.new(d, int(d["id"]), layout.waiter_homes[0])
		s.moral = float(d["moral"])
		sim.staff_life.restore_member(s, d)
		sim.staff.append(s)
	sim.staff_life.relations = StaffRelations.restore(state.get("relaciones_personal", {}))
	sim._next_staff_id = int(state["siguiente_empleado"])
	sim.candidates.assign(state["candidatos"].duplicate(true))
	sim.assign_homes(true)

	var boss: Dictionary = state["gestor"]
	sim.manager = Manager.new(layout.manager_home)
	sim.manager.energy = float(boss["energia"])
	sim.manager.covering = String(boss["cubre"])
	sim.manager.covering_after = String(boss.get("cubre_despues", ""))
	sim.manager.trato = float(boss["trato"])
	sim.manager.habilidad = float(boss["habilidad"])
	sim.manager.velocidad = float(boss["velocidad"])

	if sim.population != null:
		var profiles := sim.population.profiles
		var traits := sim.population.traits
		sim.population.neighbors.clear()
		for d in state["vecinos"]:
			var n := Neighbor.new()
			n.id = int(d["id"])
			n.nombre = d["nombre"]
			n.profile = profiles.get(d["perfil"], {})
			for trait_id in d["rasgos"]:
				if traits.has(trait_id):
					n.traits.append(traits[trait_id])
			n.budget = float(d["presupuesto"])
			n.favorites.assign(d["favoritos"])
			n.diet = d.get("dieta", "")
			n.opinion = float(d["opinion"])
			n.visits = int(d["visitas"])
			n.last_satisfaction = float(d["ultima_satisfaccion"])
			n.last_visit_day = int(d["ultima_visita"])
			n.memories.assign(d["recuerdos"])
			n.hearsay.assign(d.get("de_oidas", []))
			n.outing_day = int(d.get("salida", -100))
			sim.population.neighbors.append(n)
		if state.has("vinculos"):
			sim.population.ties.restore(state["vinculos"], sim.population.neighbors)
		else:
			sim.population.regenerate_ties()

	sim._reset_day_stats()  # Por si la partida es de antes de que se apuntase algún dato.
	sim.day_stats.merge(state["hoy"].duplicate(true), true)
	sim.conditions.restore(state.get("ambiente_local", {}))
	sim._next_group_id = int(state["siguiente_grupo"])
	if sim.competition != null:
		sim._update_market(true)
	return sim


## Las partidas antiguas solo guardaban el acabado puesto por la obra. Si falta
## suelo o parte del perímetro, suponemos que se construyó sobre hierba.
## En un edificio terminado conservamos la solera para no impedir que abra.
static func _restore_old_room_floors(layout: RestaurantLayout) -> void:
	var grass := layout.floor_catalog.has(LotPlan.GRASS) and not LotPlan.missing(layout).is_empty()
	for room in layout.rooms:
		var previous := {}
		var standard: String = layout.room_types.get(room["tipo"], {}).get("suelo", "")
		var rect: Rect2i = room["rect"]
		for x in range(rect.position.x, rect.end.x):
			for y in range(rect.position.y, rect.end.y):
				var c := Vector2i(x, y)
				var current: String = layout.floors.get(c, "")
				var own: String = room["suelo_obra"].get(c, "") if room.has("suelo_obra") else standard
				# Las zonas libres no anotaban la solera que ponían sobre el césped.
				if current == "" or (current != own and not (grass and current == LotPlan.SLAB)):
					continue
				var base := LotPlan.GRASS if grass else layout.base_floor(c)
				if base != "" and base != current:
					previous[c] = base
		room["suelo_anterior"] = previous
		room.erase("suelo_obra")


## La partida en bytes para el archivo, y al revés ({} si no es una partida que se pueda
## cargar). Formato binario de Godot: guarda los números exactos (el de texto redondea
## decimales y la partida cargada no sería idéntica).
static func to_bytes(state: Dictionary) -> PackedByteArray:
	return var_to_bytes(state)


static func from_bytes(bytes: PackedByteArray) -> Dictionary:
	if bytes.size() < 8:
		return {}
	var parsed = bytes_to_var(bytes)
	if not parsed is Dictionary or not parsed.has("version") or int(parsed["version"]) > VERSION:
		return {}
	return parsed


## Lo que enseña el botón «Continuar» de la portada: {dia, hora, dinero}.
## Nombre de la partida para la lista de guardados: el local y el barrio
## («Local pequeño · Barrio alternativo»).
static func game_name(sim: RestaurantSim) -> String:
	var local_name: String = sim.property_local.get("nombre", "Restaurante")
	return "%s · %s" % [local_name, sim.barrio.get("nombre", "")]


static func summary(state: Dictionary) -> Dictionary:
	var minutes := float(state.get("reloj", 0.0))
	return {
		"dia": int(minutes) / RestaurantSim.MINUTES_PER_DAY + 1,
		"hora": "%02d:%02d" % [(int(minutes) % RestaurantSim.MINUTES_PER_DAY) / 60, int(minutes) % 60],
		"dinero": float(state.get("caja", {}).get("dinero", 0.0)),
		"barrio": String(state.get("barrio", "")),
	}
