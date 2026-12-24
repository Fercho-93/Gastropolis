class_name DebugActions
extends RefCounted
## Atajos del menú de pruebas: cambian el estado de la simulación para llegar enseguida a la
## situación que se quiere probar (dinero, clientes, inspecciones...). Lógica pura, sin
## pantalla, para poder probarla en game/tests. Solo se usa en las versiones de prueba.

## Raciones de cada plato de la carta que deja la despensa llena.
const FULL_PANTRY_PORTIONS := 40


## Suma (o resta) dinero a la caja sin que cuente como ingreso ni gasto del día.
static func add_money(sim: RestaurantSim, amount: float) -> void:
	sim.finances.money += amount


static func set_money(sim: RestaurantSim, amount: float) -> void:
	sim.finances.money = amount


## Reputación de 0 a 1.
static func set_reputation(sim: RestaurantSim, value: float) -> void:
	sim.reputation = clampf(value, 0.0, 1.0)


static func rest_manager(sim: RestaurantSim) -> void:
	sim.manager.energy = 100.0


## Deja en la despensa ingredientes para FULL_PANTRY_PORTIONS raciones de cada plato de la
## carta (y bebidas), sin cobrarlos.
static func fill_pantry(sim: RestaurantSim) -> void:
	var needed := { "bebidas": float(FULL_PANTRY_PORTIONS) * 4.0 }
	for recipe_id in sim.menu:
		var parts: Dictionary = sim.recipes[recipe_id]["ingredientes"]
		for ingredient_id in parts:
			needed[ingredient_id] = float(needed.get(ingredient_id, 0.0)) + float(parts[ingredient_id]) * FULL_PANTRY_PORTIONS
	for ingredient_id in needed:
		if sim.ingredients.has(ingredient_id):
			sim.inventory.stock[ingredient_id] = maxf(sim.inventory.amount(ingredient_id), needed[ingredient_id])


## Monta (gratis) un local recién comprado: despacho, almacén, cocina equipada y mesas, pero
## sin carta, sin género y sin personal: para seguir la comida desde el principio.
static func new_kitchen(sim: RestaurantSim) -> String:
	sim.free_build = true
	LotBuilder.raise_building(sim)
	var w := sim.layout.size.x
	var h := sim.layout.size.y
	var problems: Array[String] = [
		sim.create_room("despacho", Vector2i(w - 3, h - 2), Vector2i(w - 1, h - 1), { "equipo": true }),
		sim.create_room("almacen", Vector2i(w - 3, h - 4), Vector2i(w - 1, h - 3), { "equipo": true }),
		sim.create_room("cocina", Vector2i(w - 3, 0), Vector2i(w - 1, h - 5), { "equipo": true, "suelo": true }),
	]
	for cell in sim.layout.kitchen_buildable.keys():
		if sim.buy_furniture("nevera", cell, 0) == "":
			break
	for y in range(1, h - 1, 2):
		for x in range(1, w - 4, 3):
			sim.buy_furniture("mesa_4", Vector2i(x, y), 0)
	sim.free_build = false
	problems = problems.filter(func(p: String): return p != "")
	return "Local montado: falta elegir la carta y comprar" if problems.is_empty() else ", ".join(problems)


## Un bar pequeño donde todos comen y beben en los cuatro taburetes.
static func counter_bar(sim: RestaurantSim) -> String:
	var layout := sim.layout
	sim.free_build = true
	var problems: Array[String] = [LotBuilder.raise_building(sim)]
	layout.set_floor(layout.floors.keys(), "tarima")
	problems.append(RoomPresets.place(sim, "barra", Vector2i(1, 0)))
	problems.append(sim.buy_furniture("fogoncillo_bar", Vector2i(2, 0), 3))
	for e in layout.walls:
		layout.walls[e]["estilo"] = "lino"
	for x in range(1, 6):
		layout.walls[WallPlan.back_edge(x)]["estilo"] = "vidriado"
	layout.walls[WallPlan.back_edge(3)]["adorno"] = "estante_plantas"
	for item in [["barril_vino", 0, 0], ["olivo", 7, 0], ["olivo", 7, 6]]:
		problems.append(sim.buy_furniture(item[0], Vector2i(item[1], item[2]), 0))
	sim.notify_layout_changed()
	sim.free_build = false
	sim.use_bar_menu()
	sim.inventory.restock_to(sim.stock_targets, sim.ingredients)
	sim.refresh_candidates()
	for role in ["barra", "cocina"]:
		var error := sim.hire(0)
		problems.append(sim.set_role(sim.staff.back(), role) if error == "" else error)
	sim.assign_homes(true)
	sim.manager.mover = Mover.new(layout.manager_home)
	sim.set_manager_covering("")
	problems.append_array(sim.missing_essentials())
	return ", ".join(problems.filter(func(p): return p != ""))


## Bar de tapas sin despensa. La segunda variante añade un cocinero que
## prepara tandas en la propia barra, sin cuarto de cocina ni pase.
static func tapas_bar(sim: RestaurantSim, hot := false) -> String:
	var layout := sim.layout
	var problems: Array[String] = []
	sim.free_build = true
	LotBuilder.raise_building(sim)
	layout.set_floor(layout.floors.keys(), "tarima")
	for room in [
		["barra", 5, 0, 0], ["despacho", 14, 0, 0],
		["patio", 0, 0, 0], ["patio", 0, 3, 0], ["patio", 0, 6, 0],
		["banos_mujeres", 13, 3, 1], ["banos_hombres", 13, 8, 1],
		["mirador", 7, 9, 2], ["altas", 5, 4, 0],
	]:
		var error := RoomPresets.place(sim, room[0], Vector2i(room[1], room[2]), room[3])
		if error != "":
			problems.append("%s (%s)" % [room[0], error])
	for item in [
		["mesa_alta_4", 10, 5], ["mesa_alta_4", 4, 10], ["mesa_alta_2", 9, 7],
		["olivo", 0, 9], ["barril_vino", 4, 0], ["barril_vino", 4, 1],
		["colgante_mimbre", 10, 5], ["colgante_mimbre", 4, 10],
		["banco_espera", 1, 12], ["estacion_camareros", 10, 2],
	]:
		var error := sim.buy_furniture(item[0], Vector2i(item[1], item[2]), 0)
		if error != "":
			problems.append("%s (%s)" % [item[0], error])
	if hot:
		var error := sim.buy_furniture("fogoncillo_bar", Vector2i(6, 0), 3)
		if error != "":
			problems.append(error)
	_dress_tapas_bar(sim)
	sim.free_build = false
	sim.use_bar_menu()
	sim.set_portions(FULL_PANTRY_PORTIONS)
	sim.stock_targets["bebidas"] = FULL_PANTRY_PORTIONS
	sim.inventory.restock_to(sim.stock_targets, sim.ingredients)
	sim.refresh_candidates()
	for i in 3:
		sim.hire(0)
	sim.set_role(sim.staff.back(), "barra")
	if hot:
		sim.hire(0)
		var error := sim.set_role(sim.staff.back(), "cocina")
		if error != "":
			problems.append(error)
	sim.assign_homes(true)
	sim.manager.mover = Mover.new(layout.manager_home)
	sim.set_manager_covering("")
	problems.append_array(sim.missing_essentials())
	return ", ".join(problems)


## El mosaico marca la entrada. La pared esmaltada y los apliques señalan la barra.
static func _dress_tapas_bar(sim: RestaurantSim) -> void:
	var layout := sim.layout
	for e in layout.walls:
		layout.walls[e]["estilo"] = "lino"
	for x in range(5, 10):
		layout.walls[WallPlan.back_edge(x)]["estilo"] = "vidriado"
	for x in [5, 9]:
		layout.walls[WallPlan.back_edge(x)]["adorno"] = "aplique"
	layout.walls[WallPlan.back_edge(7)]["adorno"] = "estante_plantas"
	var tiles: Array[Vector2i] = []
	for x in 3:
		for y in range(9, 13):
			tiles.append(Vector2i(x, y))
	layout.set_floor(tiles, "hidraulico")
	for item in layout.furniture:
		if item["tipo"] in ["sombrilla", "mesa_terraza_2"] and item["celda"].x < 4:
			item["variante"] = ["mar", "coral", "mar"][item["celda"].y / 3]
	for part in ["toldo_azul", "cartel_madera", "macetas_geranios", "guirnalda"]:
		sim.set_facade(sim.facade.catalog[part]["parte"], part)
	sim.notify_layout_changed()


## Pone (gratis) una de cada habitación hecha en un local vacío, para verlas todas juntas, y
## deja el despacho estropeado para probar «Revisar habitaciones».
static func all_rooms(sim: RestaurantSim) -> String:
	sim.free_build = true
	LotBuilder.raise_building(sim)
	var origin := Vector2i(2, 1)
	var row := 0
	var missing: Array[String] = []
	for preset in RoomPresets.catalog():
		var size := RoomPresets.size_of(preset)
		if origin.x + size.x > sim.layout.size.x:
			# Un pasillo entre filas deja sitio para la cuarta fila de terrazas.
			origin = Vector2i(2, origin.y + row + 1)
			row = 0
		var problem := RoomPresets.place(sim, preset["id"], origin)
		if problem != "":
			missing.append("%s (%s)" % [preset["nombre"], problem])
			continue
		origin.x += size.x + 2
		row = maxi(row, size.y)
	sim.free_build = false
	var spoiled := spoil_office(sim)
	return "Habitaciones hechas puestas. %s" % spoiled if missing.is_empty() else "No caben: %s" % ", ".join(missing)


## Estropea un despacho como salían antes: el ordenador contra la pared con la silla fuera, un
## hueco en ese tramo y ninguna puerta.
static func spoil_office(sim: RestaurantSim) -> String:
	var layout := sim.layout
	for room in layout.rooms_of("despacho"):
		var rect: Rect2i = room["rect"]
		var desks := layout.furniture_in(room, "ordenador")
		if desks.is_empty():
			continue
		var desk := desks[0]
		var old_cell: Vector2i = desk["celda"]
		var old_rot: int = desk["rot"]
		var before := layout.walls.duplicate(true)
		for e in RoomDoor.existing(layout, rect):
			WallPlan.build(layout, [e], "tapiar")
		for e in RoomDoor.around(rect):
			if WallPlan.is_shell(layout, e):
				continue
			var cell := RoomDoor.inner_cell(rect, e)
			for rot in 4:
				if RoomReview.use_cell(layout, "ordenador", cell, rot) != RoomDoor.outer_cell(rect, e):
					continue
				# Reproduce un plano antiguo que la colocación actual ya no
				# permite dibujar. La silla de fuera debe seguir siendo accesible.
				var chair := RoomDoor.outer_cell(rect, e)
				if not layout.buildable.has(chair) or sim.people_cells().has(chair) or sim.people_cells().has(cell):
					continue
				if not layout.can_stand(chair) or layout._use_spots(desk["uid"]).has(chair):
					continue
				var wall: Dictionary = layout.walls.get(e, {})
				layout.walls.erase(e)
				layout.move_furniture(desk["uid"], cell, rot)
				if layout.furniture_problem() == "":
					sim.notify_layout_changed()
					return "Despacho estropeado: Construir → Habitaciones → Revisar"
				if not wall.is_empty():
					layout.walls[e] = wall
				layout.move_furniture(desk["uid"], old_cell, old_rot)
		layout.walls = before
		layout._rebuild()
	return "No hay ningún despacho que estropear"


## Trae ahora mismo un pedido de los proveedores, con sus cajas por guardar.
static func delivery(sim: RestaurantSim) -> String:
	if sim.menu.is_empty():
		return "Primero elige algún plato en la carta"
	# Si la despensa ya está a tope no habría nada que pedir: se gasta la mitad.
	if sim.suppliers.needed().is_empty():
		for ingredient_id in sim.inventory.stock:
			sim.inventory.stock[ingredient_id] *= 0.5
	sim.suppliers.deliver(true)
	return "Pedido en la entrada: %d caja(s) por guardar" % sim.pantry.boxes.size()


## Llena la nevera de platos hechos (y pone las cantidades sugeridas para que los repongan).
static func ready_dishes(sim: RestaurantSim) -> String:
	if sim.prepared.capacity() <= 0:
		return "Hace falta una nevera industrial"
	sim.prepared.apply_suggestions()
	for recipe_id in sim.prepared.targets:
		var missing: int = sim.prepared.targets[recipe_id] - sim.prepared.count(recipe_id)
		if missing > 0:
			sim.prepared.add(recipe_id, missing, 70.0)
	return "%d platos hechos en la nevera (caben %d)" % [sim.prepared.total(), sim.prepared.capacity()]


## Lo que hay de fresco en la despensa pasa a durar solo hasta esta noche: avisos y merma.
static func expiring_goods(sim: RestaurantSim) -> String:
	sim.pantry.age_fresh_goods()
	return "Productos que se estropean esta noche: %d" % sim.pantry.expiring_tonight().size()


## Hace llegar ya un grupo de clientes: vecinos de verdad si la partida tiene barrio.
## kind: "" (normal), "critico" o "cumple". Devuelve el grupo.
static func spawn_group(sim: RestaurantSim, size: int, kind: String = "") -> CustomerGroup:
	if kind == "critico":
		size = 1
	elif kind == "cumple":
		size = maxi(size, 3)
	var people: Array = []
	if sim.population != null:
		sim._update_market(true)
		people = sim.population.pick_group(size, sim.day(), sim.rng, sim.market["vecinos"]["accept"])
		if people.size() != size:
			people = sim.population.visitor_group(size, sim.rng, sim.market["de_paso"]["accept"])
		if people.size() != size:
			people = []
	sim._add_group(size, people)
	var g: CustomerGroup = sim.groups.back()
	match kind:
		"critico":
			g.is_critic = true
			sim.announcement.emit("Ha llegado un cliente solo que lo apunta todo…", sim.layout.spawn_cell)
		"cumple":
			g.birthday = true
	return g


## Pasa un inspector ahora mismo.
static func inspect_now(sim: RestaurantSim) -> void:
	sim._inspect()


## Datos por dentro para el panel de pruebas.
static func stats(sim: RestaurantSim) -> Array[String]:
	var queue := 0
	for g in sim.groups:
		if g.table == null:
			queue += 1
	var lines: Array[String] = []
	lines.append("Dinero: %.0f € · reputación %.0f %% · estrellas %.1f" % [sim.finances.money, sim.reputation * 100.0, sim.average_stars()])
	lines.append("Clientes dentro: %d · grupos sin asiento: %d · cocina pendiente: %d" % [sim.customers_inside(), queue, sim.kitchen_queue.size()])
	lines.append("Limpieza: %.0f %% · manchas: %d · energía del gestor: %.0f %%" % [sim.cleanliness(), sim.stains.size(), sim.manager.energy])
	lines.append("Hoy: %d grupos servidos, %d perdidos" % [int(sim.day_stats.get("grupos_servidos", 0)), int(sim.day_stats.get("grupos_perdidos", 0))])
	return lines


# --- Barrio vivo ------------------------------------------------------------------------

## Llega ya un grupo de vecinos de los que salen a esta hora, con su vínculo si lo tienen
## (pareja, familia con su niño, pandilla, compañeros). null si no sale nadie.
static func spawn_tie_group(sim: RestaurantSim, size: int = 3) -> CustomerGroup:
	if sim.population == null:
		return null
	sim._update_market(true)
	var outing := sim.population.form_group(size, sim.day(), sim.hour(), sim.rng)
	if outing["personas"].is_empty():
		return null
	sim._add_group(outing["personas"].size(), outing["personas"], outing)
	return sim.groups.back()


## Corre ya el boca a boca de las visitas de hoy (normalmente, al cerrar el día).
static func word_of_mouth_now(sim: RestaurantSim) -> String:
	if sim.population == null:
		return "Esta partida no tiene barrio"
	var s := WordOfMouth.spread(sim.population, sim.day(), sim.rng)
	return "Boca a boca: %d visitas contadas a %d allegados (%d opinan mejor, %d peor)" % [s["contadas"], s["oyentes"], s["mejor"], s["peor"]]


## Alguien que pasa por la calle entra ya (si está abierto).
static func walk_in_now(sim: RestaurantSim) -> String:
	if sim.street == null:
		return "Esta partida no tiene barrio"
	for i in 20:
		var people := sim.street.passersby(sim.population, sim.day(), sim.hour())
		if not people.is_empty():
			return "Entra %s, que pasaba por la calle" % people[0].nombre if sim.walk_in(people) else "Está cerrado: no entra nadie"
	return "No pasa ningún vecino ahora"


## Resumen de los vínculos del barrio y del último grupo con vínculo que hay en la sala.
static func ties_summary(sim: RestaurantSim) -> String:
	if sim.population == null:
		return "Esta partida no tiene barrio"
	var kinds := sim.population.ties.count_by_type()
	var parts: Array[String] = []
	for k in kinds:
		parts.append("%s %d" % [SocialTies.TYPE_NAMES.get(k, k), kinds[k]])
	var text := "Vínculos: " + ", ".join(parts)
	var shown := 0
	for g in sim.groups:
		if g.tie_id >= 0 and shown < 3:
			shown += 1
			var names: Array[String] = []
			for p in g.people:
				if p != null:
					names.append(p.first_name())
			if g.child_name != "":
				names.append(g.child_name + " (niño/a)")
			text += "\n%s en la sala: %s" % [SocialTies.TYPE_NAMES.get(sim.population.ties.get_tie(g.tie_id)["tipo"], ""), ", ".join(names)]
	return text


# --- IA de los clientes ----------------------------------------------------------------------

## Ver encima de cada cliente qué hace y sus tres mejores opciones (UtilityAI.ranking).
static var show_customer_ai := false


static func toggle_customer_ai(sim: RestaurantSim) -> bool:
	show_customer_ai = not show_customer_ai
	sim.customers.ai.keep_ranking = show_customer_ai
	return show_customer_ai


## Sienta un grupo en cada mesa libre, ya en `state` (de sobremesa o comiendo), como si
## hubieran llegado hace rato. Devuelve cuántos grupos ha sentado.
static func fill_tables(sim: RestaurantSim, state: CustomerGroup.State) -> int:
	var count := 0
	for t in sim.layout.tables:
		if t.group != null or t.dirty or t.seats.size() < 2:
			continue
		var g := spawn_group(sim, mini(t.seats.size(), 2 + sim.rng.randi() % 3))
		g.table = t
		t.group = g
		g.comfort = t.comfort
		for i in g.size:
			g.members[i] = Mover.new(t.seats[i])
		sim.customers.ai.ensure(g)
		g.door_checked = true
		g.served_any = true
		g.rounds_done = ["comida"]
		g.round = "comida"
		g.meal_quality_sum = 75.0 * g.size
		g.meal_quality_count = g.size
		g.bill = 14.0 * g.size
		g.fair_bill = g.bill
		for mind in g.minds:
			mind.needs.set_value("hambre", 85.0)
		if state == CustomerGroup.State.SOBREMESA:
			g.sobremesa_left = sim.rng.randf_range(20.0, 40.0)
			g.wants_another_round = sim.rng.randf() < 0.3
		else:
			for mind in g.minds:
				mind.eat_left = sim.rng.randf_range(15.0, 30.0)
				mind.eat_kind = "plato"
				mind.eat_rate = 1.0
		g.set_state(state)
		count += 1
	return count


## Situación «sobremesa de domingo»: todas las mesas de charla tras comer y alguien
## esperando mesa (los educados acortan la sobremesa al ver la cola).
static func sunday_sobremesa(sim: RestaurantSim) -> String:
	var n := fill_tables(sim, CustomerGroup.State.SOBREMESA)
	spawn_group(sim, 2)
	spawn_group(sim, 4)
	return "%d mesas de sobremesa y dos grupos esperando" % n


## Situación «cola que asusta»: mesas llenas comiendo y grupos que llegan sin parar; desde la
## puerta, muchos se dan la vuelta («Mucha cola»).
static func scary_queue(sim: RestaurantSim) -> String:
	var n := fill_tables(sim, CustomerGroup.State.COMIENDO)
	for i in 6:
		spawn_group(sim, 2 + i % 3)
	return "%d mesas llenas y seis grupos llegando" % n


# --- Personal (fases 4 y 5 de la IA) -------------------------------------------------------

## Todo el personal, agotado y con hambre y sed: para ver descansos, bostezos y «Zzz».
static func tire_staff(sim: RestaurantSim) -> String:
	for s in sim.staff:
		s.needs.set_value("energia", 12.0)
		s.needs.set_value("hambre", 30.0)
		s.needs.set_value("sed", 25.0)
		s.needs.set_value("social", 40.0)
		s.refresh_speed()
	return "Personal agotado: irán a descansar en cuanto haya calma"


## Dos empleados que no se soportan (uno conflictivo) y discuten ya, delante de todos.
static func staff_feud(sim: RestaurantSim) -> String:
	if sim.staff.size() < 2:
		return "Hace falta al menos dos empleados"
	var a: StaffMember = sim.staff[0]
	var b: StaffMember = sim.staff[1]
	if not a.has_trait("conflictivo"):
		var ids := a.trait_ids()
		ids.append("conflictivo")
		a.set_traits(ids, sim.staff_traits)
	sim.staff_life.relations.set_value(a.id, b.id, -55.0)
	sim.staff_life.start_fight(a, b)
	return "%s y %s no se soportan: habla con uno para mediar" % [a.nombre, b.nombre]


## Lo que cada empleado está haciendo y sus tres mejores opciones (con puntos).
static func staff_decisions(sim: RestaurantSim) -> String:
	return "\n".join(sim.staff_life.decision_lines())


## Enseña (o quita) en el bocadillo de cada empleado la opción que acaba de elegir.
static func toggle_staff_debug() -> String:
	StaffAI.debug_show = not StaffAI.debug_show
	return "Decisiones del personal en bocadillos: %s" % ("sí" if StaffAI.debug_show else "no")


## Lanza un suceso para ver su efecto visual (y oír su sonido) sin esperar a que ocurra de
## verdad: en la cocina los de cocina y donde está el gestor los demás.
static func fx_event(sim: RestaurantSim, kind: String) -> String:
	var in_kitchen := kind in ["plato_listo", "plato_quemado"]
	var cell: Vector2i = sim.manager_cook_cell() if in_kitchen else sim.manager.mover.last_cell
	sim.service_event.emit(kind, cell)
	return "Suceso «%s» en la casilla %d, %d" % [kind, cell.x, cell.y]


## Monta en un local vacío la «Cocina completa», la despensa, el despacho y unas mesas, con toda
## la carta, camareros y ningún cocinero: cocina el gestor. Devuelve lo que falte, o "".
static func open_new_kitchen(sim: RestaurantSim) -> String:
	var layout := sim.layout
	sim.free_build = true
	LotBuilder.raise_building(sim)
	for id in ["cocina_completa", "despensa", "despacho"]:
		var done := false
		for y in layout.size.y:
			for x in range(layout.size.x - 1, -1, -1):
				if not done and RoomPresets.place(sim, id, Vector2i(x, y)) == "":
					done = true
	var tables := 0
	for y in range(1, layout.size.y - 1, 3):
		for x in range(1, layout.size.x - 1, 3):
			if tables < 5 and sim.buy_furniture("mesa_4", Vector2i(x, y), 0) == "":
				tables += 1
	sim.free_build = false
	sim.assign_homes(true)
	sim.manager.mover = Mover.new(layout.manager_home)
	sim.refresh_candidates()
	for i in 2:
		if sim.staff_count("sala") < sim.staff_capacity("sala"):
			sim.hire(0)
	cook_yourself(sim)
	return ", ".join(layout.missing_essentials())


## Se va toda la cocina y se queda el gestor a los fogones, con todas las recetas en la carta y
## la despensa llena: para ver cómo cocina cada plato.
static func cook_yourself(sim: RestaurantSim) -> String:
	for c in sim.cooks():
		sim.fire(c)
	for id in sim.recipes:
		if not sim.menu.has(id):
			sim.add_dish(id)
	sim.inventory.restock_to(sim.stock_targets, sim.ingredients)
	sim.manager.energy = 100.0
	sim.set_manager_covering("cocina")
	return "Sin cocineros: ahora cocinas tú"


## Todos los sucesos con efecto a la vez: para ver que el límite de efectos a la vez aguanta.
static func fx_storm(sim: RestaurantSim) -> String:
	for kind in ["plato_listo", "plato_quemado", "plato_caido", "cobro", "tarta"]:
		for i in 6:
			fx_event(sim, kind)
	return "30 sucesos de golpe (se lanzan como mucho los que permite el límite)"


## Pone de golpe (gratis) un suelo en el comedor y unos estilos de pared alternados en todas
## las paredes: para ver los acabados (textura, relieve y brillo) sin ir pintando tramo a
## tramo. Se hace todo y se avisa una sola vez (cada aviso rehace las paredes).
static func showcase_finishes(sim: RestaurantSim, floor_id: String, wall_styles: Array) -> String:
	var layout := sim.layout
	var start: Vector2i = layout.tables[0].cell if not layout.tables.is_empty() else (layout.buildable.keys()[0] if not layout.buildable.is_empty() else Vector2i.ZERO)
	var cells: Array = layout.zone_floor_cells(start)
	var floor_changes := layout.floor_changes(cells, floor_id)
	if not floor_changes.is_empty():
		layout.set_floor(floor_changes, floor_id)
	var walls := 0
	var n := 0
	for key in layout.walls.keys():
		if layout.walls[key]["tipo"] == "puerta":
			continue
		var style: String = wall_styles[n % wall_styles.size()]
		n += 1
		if layout.wall_problem(key, "estilo", style) == "":
			layout.set_wall_part(key, "estilo", style)
			walls += 1
	sim.finishes_changed.emit()
	return "Suelo «%s» en %d casillas y %d tramos de pared (%s)" % [floor_id, floor_changes.size(), walls, ", ".join(wall_styles)]
