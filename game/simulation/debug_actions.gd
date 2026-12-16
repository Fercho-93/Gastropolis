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
	lines.append("Clientes dentro: %d · grupos sin mesa: %d · cocina pendiente: %d" % [sim.customers_inside(), queue, sim.kitchen_queue.size()])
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
