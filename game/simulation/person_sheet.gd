class_name PersonSheet
extends RefCounted
## La "ficha" de una persona al estilo de los Sims: lo que necesita ahora mismo (barras),
## cómo es (perfil y rasgos), qué le gusta y qué recuerda del restaurante.
## Lógica pura: devuelve un diccionario que la interfaz solo tiene que dibujar.
##   { perfil, resumen, necesidades: [[nombre, 0-1, detalle]], rasgos: [[nombre, descripción]],
##     gustos: [nombres], opinion: texto, recuerdos: [frases],
##     momentos: ["+12 Plato buenísimo"] (lo que le ha pasado y cuánto le pesa en el ánimo o
##     la moral) y accion: lo que hace ahora }


static func build(target: Dictionary, sim: RestaurantSim) -> Dictionary:
	var e = target.get("entity")
	if e is Manager:
		return _manager(e)
	if e is StaffMember:
		return _staff(e, sim)
	if e is CustomerGroup:
		return _customer(e, target.get("member", 0), sim)
	return {}


static func _manager(m: Manager) -> Dictionary:
	return {
		"perfil": "Gestor del restaurante",
		"resumen": "Gestor · Eres tú. Puedes atender, limpiar, hablar con la gente y gestionar desde el ordenador.",
		"necesidades": [
			["Energía", m.energy / 100.0, "Un café la recupera" if m.energy < 60.0 else "Con fuerzas"],
			["Trato", m.effective_trato() / 100.0, "Cansado, atiende peor" if m.exhausted() else "Atiende con buena cara"],
		],
		"rasgos": [], "gustos": [], "opinion": "", "recuerdos": [],
	}


static func _staff(s: StaffMember, sim: RestaurantSim) -> Dictionary:
	var role := "Personal de %s" % s.rol_name().to_lower()
	var needs := [["Ánimo", s.moral / 100.0, s.moral_word().capitalize()]]
	for id in s.needs.values:
		var v := s.needs.value(id)
		needs.append([s.needs.label(id), v / 100.0, _staff_need_detail(id, v)])
	# Los rasgos ocultos no se ven al contratar (solo una pista), pero trabajando se le notan.
	var traits := []
	for t in s.traits:
		traits.append([t.get("nombre", t.get("id", "")), t.get("descripcion", "")])
	var stats := "Rapidez %d · Trato %d" % [roundi(s.velocidad), roundi(s.effective_trato())]
	if s.puesto == StaffMember.ROLE_COOK:
		stats = "Rapidez %d · Cocina %d" % [roundi(s.velocidad), roundi(s.effective_skill())]
	var moments: Array[String] = []
	if sim != null:
		moments = s.moments.describe(sim.minutes, 4)
	return {
		"perfil": role,
		"resumen": "%s · %s · %s · Sueldo %d €/día" % [role, s.describe_task(), stats, int(s.salario_dia)],
		"necesidades": needs,
		"rasgos": traits, "gustos": [],
		"opinion": _staff_relations_text(s, sim),
		"recuerdos": [],
		"momentos": moments,
	}


static func _staff_need_detail(id: String, v: float) -> String:
	if v >= 60.0:
		return "Bien"
	if v >= 30.0:
		return "Empieza a notarlo"
	match id:
		"energia":
			return "Agotado: necesita descansar"
		"hambre":
			return "Necesita comer"
		"sed":
			return "Necesita beber"
		"vejiga":
			return "Necesita ir al baño"
		"social":
			return "Necesita hablar con alguien"
	return "Lo necesita"


## Con quién se lleva mejor y peor del equipo (solo si se nota).
static func _staff_relations_text(s: StaffMember, sim: RestaurantSim) -> String:
	if sim == null or sim.staff_life == null:
		return ""
	var parts: Array[String] = []
	var rel := sim.staff_life.relations
	var best := rel.extreme(s, sim.staff)
	if not best.is_empty() and float(best[1]) >= 10.0:
		parts.append("%s con %s" % [StaffRelations.describe(best[1]), best[0].nombre])
	var worst := rel.extreme(s, sim.staff, true)
	if not worst.is_empty() and float(worst[1]) <= -10.0:
		parts.append("%s con %s" % [StaffRelations.describe(worst[1]), worst[0].nombre])
	return "Equipo: " + "; ".join(parts) if not parts.is_empty() else ""


static func _customer(g: CustomerGroup, member: int, sim: RestaurantSim) -> Dictionary:
	sim.customers.ai.ensure(g)
	var mind := g.mind_of(member)
	var needs := [
		["Ánimo", g.mood(), _mood_detail(g.mood())],
		["Paciencia", _patience(g), _patience_detail(g)],
	]
	if mind != null:
		# Sus necesidades de verdad (las que mueven lo que hace), en el orden de siempre.
		for id in CustomerAI.NEED_ORDER:
			if mind.needs.has(id):
				var v := mind.needs.value(id) / 100.0
				needs.append([mind.needs.label(id), v, _need_detail(id, v)])
	else:
		needs.append(["Hambre", _hunger(g), _hunger_detail(g)])
	needs.append(["Entorno", _surroundings(g, sim), _surroundings_detail(g, sim)])
	# Lo que le ha pasado en la visita (suyo y de todo el grupo): «+12 Plato buenísimo».
	var moments: Array[String] = []
	if mind != null:
		moments.append_array(mind.moments.describe(sim.minutes, 4))
	moments.append_array(g.moments.describe(sim.minutes, 6 - moments.size()))
	var doing := ""
	if mind != null:
		doing = sim.customers.ai.activity_name(mind)
	if doing == "":
		doing = CustomerGroup.STATE_NAMES[g.state]
	var company := _company(g, sim)
	if member == g.child_member:
		var kid := g.child_name if g.child_name != "" else "Niño/a"
		return {
			"perfil": "Niño/a",
			"resumen": "%s · %s · Viene con su familia. Si se aburre, se levanta a jugar." % [kid, doing],
			"necesidades": needs, "rasgos": [], "gustos": [], "opinion": "", "recuerdos": [],
			"momentos": moments, "accion": doing,
		}
	var who := g.person(member)
	if who == null:
		return {
			"perfil": "Cliente",
			"resumen": "Cliente de paso · grupo de %d · %s" % [g.size, doing],
			"necesidades": needs, "rasgos": [], "gustos": [], "opinion": "", "recuerdos": [],
			"momentos": moments, "accion": doing,
		}
	var traits := []
	for t in who.traits:
		traits.append([t["nombre"], t["descripcion"]])
	var likes := []
	for recipe_id in who.favorites:
		if sim.customers.orders.compatible(recipe_id, who):
			likes.append(sim.recipes[recipe_id]["nombre"])
	var visits := "Primera vez aquí" if who.visits == 0 else "Ha venido %d %s" % [who.visits, "vez" if who.visits == 1 else "veces"]
	if who.de_paso:
		visits = "No es del barrio: está de paso"
	var opinion := _opinion_text(who)
	if who.visits == 0 and not who.hearsay.is_empty():
		opinion += " · Le han contado: «%s»" % who.hearsay[0]
	return {
		"perfil": who.profile["nombre"],
		"dieta": sim.customers.orders.person_options(mind),
		"resumen": "%s%s · Suele gastar unos %d € · %s · %s" % [who.nombre, company, roundi(who.budget), visits, doing],
		"necesidades": needs,
		"rasgos": traits,
		"gustos": likes,
		"opinion": opinion,
		"recuerdos": who.memories.slice(0, 2),
		"momentos": moments,
		"accion": doing,
	}


## Con quién viene (pareja, familia, amigos...), si el barrio lo sabe: " (con su familia)".
static func _company(g: CustomerGroup, sim: RestaurantSim) -> String:
	if g.tie_id < 0 or sim.population == null:
		return ""
	var tie: Dictionary = sim.population.ties.get_tie(g.tie_id)
	var kind: String = tie.get("tipo", "")
	if not SocialTies.TYPE_NAMES.has(kind):
		return ""
	return " (%s)" % SocialTies.TYPE_NAMES[kind].to_lower()


## Frase corta para una necesidad según lo llena que esté (1 = cubierta, 0 = urgente).
static func _need_detail(id: String, v: float) -> String:
	const TEXTS := {
		"hambre": ["¡Muerto de hambre!", "Tiene hambre", "Con apetito", "Saciado"],
		"sed": ["¡Muerto de sed!", "Tiene sed", "Le apetece beber", "Sin sed"],
		"vejiga": ["¡No aguanta más!", "Tiene que ir al baño", "Pronto irá al baño", "Bien"],
		"comodidad": ["¡Muy incómodo!", "Incómodo", "Algo incómodo", "A gusto"],
		"social": ["Se siente solo", "Le apetece charlar", "Charla a gusto", "Muy a gusto con los suyos"],
		"diversion": ["¡Se aburre muchísimo!", "Aburrido", "Algo aburrido", "Entretenido"],
	}
	var texts: Array = TEXTS.get(id, ["Mal", "Regular", "Bien", "Muy bien"])
	if v < 0.15:
		return texts[0]
	if v < 0.4:
		return texts[1]
	if v < 0.7:
		return texts[2]
	return texts[3]


## Paciencia que le queda en la espera actual (1 = toda; 0 = a punto de irse).
static func _patience(g: CustomerGroup) -> float:
	if not CustomerGroup.PATIENCE.has(g.state):
		return 1.0
	return clampf(1.0 - g.state_time / (2.0 * g.patience_limit()), 0.0, 1.0)


static func _patience_detail(g: CustomerGroup) -> String:
	if not CustomerGroup.PATIENCE.has(g.state):
		return "No está esperando"
	var p := _patience(g)
	if p > 0.6:
		return "Espera tranquilo"
	return "Se le acaba la paciencia" if p > 0.3 else "¡A punto de irse!"


## Lo que le queda de hambre (barra llena = saciado, como en los Sims).
static func _hunger(g: CustomerGroup) -> float:
	match g.state:
		CustomerGroup.State.COMIENDO:
			var total := maxf(1.0, g.eat_time_left + g.state_time)
			return lerpf(0.3, 1.0, clampf(g.state_time / total, 0.0, 1.0))
		CustomerGroup.State.ESPERANDO_CUENTA, CustomerGroup.State.SALIENDO, CustomerGroup.State.FUERA:
			return 1.0 if not g.dishes.is_empty() else 0.25
	return clampf(0.3 - g.state_time / 120.0, 0.1, 0.3)


static func _hunger_detail(g: CustomerGroup) -> String:
	match g.state:
		CustomerGroup.State.COMIENDO:
			return "Comiendo"
		CustomerGroup.State.ESPERANDO_CUENTA, CustomerGroup.State.SALIENDO:
			return "Satisfecho" if not g.dishes.is_empty() else "Se va con hambre"
	return "Tiene hambre"


## Cómo percibe el local (ambiente y limpieza, según lo que le importe a cada uno).
static func _surroundings(g: CustomerGroup, sim: RestaurantSim) -> float:
	var ambience := sim.ambience_score(g)
	var clean := 100.0 - (100.0 - sim.cleanliness()) * g.factor("limpieza")
	return clampf((ambience + clean) / 200.0, 0.0, 1.0)


static func _surroundings_detail(g: CustomerGroup, sim: RestaurantSim) -> String:
	var clean := 100.0 - (100.0 - sim.cleanliness()) * g.factor("limpieza")
	if clean < 55.0:
		return "Le molesta la suciedad"
	if g.complained or g.has_trait("ruidoso"):
		return "Mucho ruido"
	return "Se está a gusto" if _surroundings(g, sim) > 0.6 else "El local no le dice mucho"


static func _mood_detail(mood: float) -> String:
	if mood >= 0.85:
		return "Encantado"
	if mood >= 0.65:
		return "Contento"
	return "Impaciente" if mood >= 0.4 else "Enfadado"


static func _opinion_text(who: Neighbor) -> String:
	if who.visits == 0:
		return "Aún no conoce el sitio"
	if who.is_regular():
		return "Cliente habitual: le encanta el sitio"
	if who.opinion >= 0.65:
		return "Le gusta el sitio"
	if who.opinion >= 0.45:
		return "No tiene una opinión clara"
	return "No le convence el sitio"
