class_name Conversation
extends RefCounted
## Lo que se dicen el gestor y la gente del local. Las frases salen del estado real de la
## simulación y algunas opciones tienen efectos: calmar a un cliente, invitarle a algo,
## animar o meter prisa a un empleado...

const CUSTOMER_NAMES := ["Carmen", "Javier", "Lucía", "Manuel", "Elena", "Pablo", "Rosa",
	"Andrés", "Marta", "Diego", "Isabel", "Sergio", "Nuria", "Raúl", "Pilar", "Óscar"]

## Lo que cuesta invitar a un postre o a una ronda.
const TREAT_COST := 4.5
## Cuánto sube el ánimo (0-1) cada cosa que hace el gestor. Ahora son momentos de la visita
## (data/clientes_ia.json: gestor_disculpa, gestor_invita, gestor_atento...), que valen lo
## mismo (40 puntos de momento = todo el ánimo); estas constantes quedan como referencia.
const APOLOGY_MOOD := 0.15
const APOLOGY_PATIENCE := 6.0
const TREAT_MOOD := 0.3
const CHAT_MOOD := 0.05
const PRAISE_MORAL := 10.0
const RUSH_MORAL := 12.0
const RUSH_MINUTES := 60.0
## Lo que dice un empleado cuando una necesidad le aprieta.
const NEED_COMPLAINTS := {
	"energia": "Estoy reventado, necesito un descanso.",
	"hambre": "No he comido nada en todo el turno.",
	"sed": "Me muero de sed.",
	"vejiga": "Tengo que ir al baño ya.",
	"social": "Hoy no he hablado con nadie.",
}


static func speaker_name(target: Dictionary) -> String:
	var e = target["entity"]
	if e is Manager:
		return "Tú (gestor)"
	if e is StaffMember:
		return "%s · %s" % [e.nombre, e.rol_name().to_lower()]
	if e is CustomerGroup:
		var who := customer_name(e, target["member"])
		return who + (" · cliente" if e.size == 1 else " · cliente, grupo de %d" % e.size)
	return ""


static func customer_name(g: CustomerGroup, member: int) -> String:
	if member == 0 and g.regular_name != "":
		return g.regular_name
	if member == g.child_member:
		return ["Lucas", "Martina", "Hugo", "Vera"][g.id % 4] + " (niño)"
	var who := g.person(member)
	if who != null:
		return who.nombre.get_slice(" ", 0)
	return CUSTOMER_NAMES[(g.id * 5 + member * 3) % CUSTOMER_NAMES.size()]


## Opciones disponibles ahora mismo: [{id, texto}].
static func options(target: Dictionary, sim: RestaurantSim) -> Array:
	var e = target["entity"]
	var list := []
	if e is Manager:
		if e.energy < 90.0:
			list.append({ "id": "cafe", "texto": "Ir a tomar un café", "trabajo": true })
		if e.covering != "todo":
			list.append({ "id": "cubrir_todo", "texto": "Encargarme de todo (cocinar, atender y limpiar)", "trabajo": true })
		if e.covering != "cocina":
			list.append({ "id": "cubrir_cocina", "texto": "Ponerme a cocinar", "trabajo": true })
		if e.covering != "almacen" and not sim.pantry.boxes.is_empty():
			list.append({ "id": "cubrir_almacen", "texto": "Guardar el pedido que ha llegado", "trabajo": true })
		if e.covering != "sala":
			list.append({ "id": "cubrir_sala", "texto": "Ponerme a atender a los clientes", "trabajo": true })
		if e.covering != "limpieza":
			list.append({ "id": "cubrir_limpieza", "texto": "Ponerme a limpiar", "trabajo": true })
		if e.covering != "":
			list.append({ "id": "dejar", "texto": "Dejar lo que estoy haciendo", "trabajo": true })
		list.append({ "id": "adios", "texto": "Nada por ahora" })
		return list
	if e is StaffMember:
		list.append({ "id": "trabajo", "texto": "¿Cómo va el trabajo?" })
		list.append({ "id": "como_estas", "texto": "¿Cómo estás?" })
		list.append({ "id": "felicitar", "texto": "¡Buen trabajo!" })
		list.append({ "id": "prisa", "texto": "Hay que ir más rápido" })
		if not e.is_resting() and (e.needs.value("energia") < 60.0 or e.moral < 50.0):
			list.append({ "id": "descanso", "texto": "Tómate un descanso" })
		var rival: StaffMember = sim.staff_life.conflict_with(e)
		if rival != null:
			list.append({ "id": "mediar", "texto": "¿Qué pasa con %s?" % rival.nombre })
		list.append({ "id": "adios", "texto": "Sigue así" })
		return list
	var g: CustomerGroup = e
	# El gestor puede hacer él mismo el trabajo de un camarero con este grupo (aunque un
	# camarero ya fuera a hacerlo: entonces se encarga el gestor y el camarero queda libre).
	if sim.manager_can_take_over(g):
		var arriving := g.state == CustomerGroup.State.LLEGANDO or g.state == CustomerGroup.State.EN_COLA
		if arriving:
			var place := sim.free_table_for(g)
			if place != null:
				var greeting := "Hay sitio en la barra, por aquí" if place.counter else "Acompáñenme, tienen mesa"
				list.append({ "id": "acomodar", "texto": greeting, "trabajo": true })
			elif sim.dirty_table_for(g) != null:
				list.append({ "id": "preparar_mesa", "texto": "Les preparo una mesa enseguida", "trabajo": true })
			elif not g.talked.has("sin_mesa"):
				list.append({ "id": "sin_mesa", "texto": "En cuanto haya sitio, les aviso" })
		elif g.state == CustomerGroup.State.ESPERANDO_PEDIR:
			list.append({ "id": "pedido", "texto": "Les tomo nota yo", "trabajo": true })
		elif g.is_food_ready():
			list.append({ "id": "servir", "texto": "Les sirvo yo", "trabajo": true })
		elif g.state == CustomerGroup.State.ESPERANDO_CUENTA:
			list.append({ "id": "cobrar", "texto": "Les cobro yo", "trabajo": true })
	list.append({ "id": "que_tal", "texto": "¿Qué tal todo?" })
	var waiting := CustomerGroup.PATIENCE.has(g.state)
	if waiting and g.mood() < 0.9 and not g.talked.has("disculpa"):
		list.append({ "id": "disculpa", "texto": "Disculpen la espera" })
	var at_table := g.at_table() and g.state != CustomerGroup.State.ESPERANDO_PEDIR and g.state != CustomerGroup.State.PAGANDO
	if at_table and g.birthday and not g.talked.has("tarta") and sim.customers.orders.can_invite(g, true):
		list.append({ "id": "tarta", "texto": "¡Felicidades! Tarta invitada (%.0f €)" % RestaurantSim.CAKE_COST })
	if at_table and not g.talked.has("invitar") and sim.customers.orders.can_invite(g):
		list.append({ "id": "invitar", "texto": "Les invito al postre (%.2f €)" % TREAT_COST })
	if g.state == CustomerGroup.State.SALIENDO and g.left_angry and not g.talked.has("compensar"):
		list.append({ "id": "compensar", "texto": "Lo siento mucho, la próxima vez invita la casa" })
	elif not g.dishes.is_empty() or g.state == CustomerGroup.State.SALIENDO:
		list.append({ "id": "mejorar", "texto": "¿Qué podríamos mejorar?" })
	else:
		list.append({ "id": "precios", "texto": "¿Qué le parecen los precios?" })
	list.append({ "id": "adios", "texto": "Que disfruten" })
	return list


## Lo primero que dice la persona al acercarse el gestor.
static func opening(target: Dictionary, sim: RestaurantSim) -> String:
	var e = target["entity"]
	if e is Manager:
		var tired := "" if e.energy >= 70.0 else " (Estoy %s.)" % e.energy_word()
		match e.covering:
			"sala":
				return "Estoy atendiendo a los clientes. ¿Sigo o hago otra cosa?" + tired
			"limpieza":
				return "Estoy limpiando el local. ¿Sigo o hago otra cosa?" + tired
			"cocina":
				return "Estoy pendiente de los fogones. ¿Sigo o hago otra cosa?" + tired
			"almacen":
				return "Estoy guardando el pedido. ¿Sigo o hago otra cosa?" + tired
			"todo":
				return "Me encargo de todo. ¿Sigo o hago otra cosa?" + tired
		return "¿Qué hago ahora?" + tired
	if e is StaffMember:
		var mood_hint := "" if e.moral >= 40.0 else " (Se le ve cansado.)"
		if e.puesto == StaffMember.ROLE_COOK:
			return ("¿Sí, jefe? Aquí, entre fogones." if e.tickets.is_empty() else "¡Dígame, jefe! Tengo %d plato(s) al fuego." % e.tickets.size()) + mood_hint
		return ("¿Sí, jefe? Estoy libre." if e.task.is_empty() and e.personal.is_empty() else "¡Dígame, jefe! Estaba %s." % e.describe_task().to_lower()) + mood_hint
	var g: CustomerGroup = e
	var mood := g.mood()
	if g.regular_name != "" and g.state != CustomerGroup.State.SALIENDO and not g.talked.has("saludo"):
		return "¡Hombre, jefe! Aquí estamos otra vez, como siempre."
	if g.is_critic and g.state in [CustomerGroup.State.ESPERANDO_COMIDA, CustomerGroup.State.COMIENDO]:
		return "Mmm… Nada, nada. Solo tomaba unas notas."
	if g.birthday and g.state in [CustomerGroup.State.ESPERANDO_PEDIR, CustomerGroup.State.ESPERANDO_COMIDA, CustomerGroup.State.COMIENDO]:
		return "¡Hoy celebramos un cumpleaños!"
	var doing := _doing_line(g, sim, target["member"])
	if doing != "":
		return doing
	match g.state:
		CustomerGroup.State.LLEGANDO, CustomerGroup.State.EN_COLA:
			if sim.has_counter_service():
				return "Buenas, ¿hay sitio para tomar algo?" if mood > 0.5 else "¡Llevamos un buen rato esperando sitio!"
			return "Hola. ¿Queda mucho para que haya mesa?" if mood > 0.5 else "¡Llevamos un buen rato esperando mesa!"
		CustomerGroup.State.YENDO_A_MESA:
			return "¡Hola! Vamos a sentarnos."
		CustomerGroup.State.ESPERANDO_PEDIR:
			return "Buenas. Cuando puedan, nos toman nota." if mood > 0.5 else "¿Nos va a tomar nota alguien o qué?"
		CustomerGroup.State.ESPERANDO_COMIDA:
			if mood > 0.7:
				return "¡Qué bien huele! ¿Falta mucho para la comida?"
			return "La comida está tardando, ¿eh?" if mood > 0.4 else "Esto es una vergüenza, ¡no llega la comida!"
		CustomerGroup.State.COMIENDO:
			return _food_opinion(g, sim, target["member"])
		CustomerGroup.State.ESPERANDO_CUENTA:
			return "¿Nos puede traer la cuenta, por favor?" if mood > 0.4 else "¡Que alguien nos cobre de una vez!"
		CustomerGroup.State.SOBREMESA:
			return "Aquí, de charla. Se está muy a gusto." if mood > 0.6 else "Ya casi nos vamos."
		CustomerGroup.State.PAGANDO:
			return "Un momento, que estamos haciendo cuentas…" if g.pay_left > 1.0 else "Ya pagamos, gracias."
		CustomerGroup.State.SALIENDO:
			if g.left_angry:
				return "No pienso volver. %s." % g.leave_reason
			return "¡Muchas gracias, volveremos!" if g.satisfaction >= 70.0 else "Adiós."
	return "Hola."


## Elige una opción: aplica su efecto y devuelve la respuesta de la persona.
static func choose(target: Dictionary, option_id: String, sim: RestaurantSim) -> String:
	var e = target["entity"]
	if e is Manager:
		match option_id:
			"cafe":
				sim.order_manager_use("cafetera")
				return "Un cafecito y como nuevo."
			"cubrir_todo":
				sim.set_manager_covering("todo")
				return "¡A currar! Yo me encargo de todo."
			"cubrir_cocina":
				sim.set_manager_covering("cocina")
				return "A los fogones."
			"cubrir_sala":
				sim.set_manager_covering("sala")
				return "Voy a atender a los clientes."
			"cubrir_almacen":
				sim.set_manager_covering("almacen")
				return "Cada cosa a su sitio: lo fresco, a la nevera."
			"cubrir_limpieza":
				sim.set_manager_covering("limpieza")
				return "A dejar el local reluciente."
			"dejar":
				sim.set_manager_covering("")
				return "Vale, lo dejo."
		return "Sigo a lo mío."
	if e is StaffMember:
		return _staff_choice(e, option_id, sim)
	var g: CustomerGroup = e
	if option_id in ["invitar", "tarta"] and not sim.customers.orders.can_invite(g, option_id == "tarta"):
		return "Gracias, pero no todos podemos tomar ese postre."
	if option_id == "preparar_mesa":
		var table := sim.dirty_table_for(g)
		sim.customers.moment(g, "gestor_atento")
		g.patience_bonus += 4.0
		sim.order_manager_take_over(g)
		sim.order_manager_clean_table(table)
		return "Gracias, esperamos aquí."
	if option_id == "sin_mesa":
		g.talked["sin_mesa"] = true
		g.patience_bonus += APOLOGY_PATIENCE
		sim.customers.moment(g, "gestor_atento")
		return "De acuerdo, esperamos un poco."
	if option_id in ["acomodar", "pedido", "servir", "cobrar"]:
		sim.order_manager_take_over(g)
		sim.order_manager_task({ "tipo": option_id, "grupo": g })
		match option_id:
			"acomodar":
				return "¡Estupendo, gracias!"
			"pedido":
				return "Perfecto, ahora le decimos."
			"servir":
				return "¡Muchas gracias!"
		return "Muy bien, gracias."
	var first_time := not g.talked.has(option_id)
	g.talked[option_id] = true
	match option_id:
		"que_tal":
			if first_time:
				# A un habitual le alegra mucho que el jefe le salude.
				# A los sociables les encanta charlar.
				sim.customers.moment(g, "gestor_saluda", -1, (3.0 if g.regular_name != "" else 1.0) * g.factor("charla"))
				if g.regular_name != "":
					g.talked["saludo"] = true
					return "¡Siempre da gusto venir aquí, jefe!"
			if g.served_any or g.state == CustomerGroup.State.COMIENDO:
				return _food_opinion(g, sim, target["member"])
			var mood := g.mood()
			if mood > 0.7:
				return "Muy bien, el sitio es agradable. Gracias por preguntar."
			return "Bueno… la espera se está haciendo larga." if mood > 0.4 else "Mal. Estamos pensando en irnos."
		"disculpa":
			sim.customers.moment(g, "gestor_disculpa")
			g.patience_bonus += APOLOGY_PATIENCE
			return "Bueno, se agradece. Esperaremos un poco más."
		"invitar":
			# A un goloso, que le inviten al postre le alegra el día.
			sim.customers.moment(g, "gestor_invita", -1, minf(g.factor("postre"), 1.6))
			g.comp_value += TREAT_COST
			sim.finances.spend("invitaciones", TREAT_COST)
			sim.day_stats["invitaciones"] += TREAT_COST
			return "¡Vaya, qué detalle! Muchas gracias."
		"tarta":
			sim.customers.moment(g, "tarta")
			# Aviso para lo visual (confeti) y el sonido: en la mesa de quien cumple años.
			sim.service_event.emit("tarta", g.members[0].last_cell if not g.members.is_empty() else sim.layout.spawn_cell)
			sim.finances.spend("invitaciones", RestaurantSim.CAKE_COST)
			sim.day_stats["invitaciones"] += RestaurantSim.CAKE_COST
			return "¡Qué ilusión! ¡Muchísimas gracias!"
		"compensar":
			# Un cliente que se iba enfadado no se va tan mal: la reputación sufre menos.
			sim.reputation = minf(1.0, sim.reputation + 0.01)
			sim.finances.spend("invitaciones", TREAT_COST)
			sim.day_stats["invitaciones"] += TREAT_COST
			return "Bueno… le tomo la palabra. Quizá volvamos."
		"mejorar":
			if first_time:
				sim.customers.moment(g, "gestor_atento")
			return worst_aspect(g, sim)
		"precios":
			return "La carta parece %s." % _price_word(sim)
		"adios":
			return "¡Gracias!" if g.mood() > 0.4 else "Ya…"
	return ""


static func _staff_choice(s: StaffMember, option_id: String, sim: RestaurantSim) -> String:
	match option_id:
		"trabajo":
			return _work_report(s, sim)
		"como_estas":
			return _how_are_you(s, sim)
		"felicitar":
			# Felicitar seguido pierde efecto: cuenta entero si ha pasado al menos una hora.
			var gain := sim.staff_life.praise(s, PRAISE_MORAL)
			return "¡Gracias, jefe! Así da gusto." if gain >= PRAISE_MORAL else "Gracias… ya me lo había dicho."
		"prisa":
			sim.staff_life.rush(s, RUSH_MINUTES, RUSH_MORAL)
			return "Vale, vale… voy más rápido." if s.moral >= 40.0 else "¡Más rápido no puedo, jefe!"
		"descanso":
			sim.staff_life.send_to_break(s)
			return "¡Gracias, jefe! Me tomo un café y vuelvo como nuevo."
		"mediar":
			var other := sim.staff_life.mediate(s)
			if other == "":
				return "Nada, jefe, ya está todo bien."
			return "Tiene razón, jefe. Hablaré con %s y lo arreglamos." % other
		"adios":
			return "¡A mandar!"
	return ""


## Cómo está, contado por él: su ánimo, lo que más le pesa (una necesidad o algo que le ha
## pasado) y, si lo hay, lo bueno.
static func _how_are_you(s: StaffMember, sim: RestaurantSim) -> String:
	var line := "Estoy %s, jefe." % s.moral_word()
	var need := s.needs.most_urgent()
	var bad := s.moments.strongest(sim.minutes, -1)
	var good := s.moments.strongest(sim.minutes, 1)
	if need != "" and s.needs.value(need) < 35.0:
		line += " " + NEED_COMPLAINTS.get(need, "Necesito un respiro.")
	elif not bad.is_empty():
		line += " %s…" % bad["texto"]
	elif sim.minutes < s.rushed_until:
		line += " Voy a tope, como me pidió."
	if not good.is_empty() and s.moral >= 50.0:
		line += " Eso sí: %s." % String(good["texto"]).to_lower()
	return line


## Lo peor de la experiencia del cliente hasta ahora, dicho por él.
static func worst_aspect(g: CustomerGroup, sim: RestaurantSim) -> String:
	var aspects := {}
	var food := sim.customers.meal_quality(g)
	if food >= 0.0:
		aspects["comida"] = food
	var current := 0.0
	if CustomerGroup.PATIENCE.has(g.state):
		current = maxf(0.0, g.state_time - g.patience_limit()) / g.patience_limit()
	aspects["tiempo"] = clampf(100.0 - (g.wait_penalty + current) * 50.0, 0.0, 100.0)
	if not g.service_scores.is_empty():
		var service := 0.0
		for v in g.service_scores:
			service += v
		aspects["trato"] = service / g.service_scores.size()
	aspects["ambiente"] = sim.ambience_score(g)
	aspects["limpieza"] = sim.cleanliness()
	if g.bill > 0.0:
		aspects["precio"] = Satisfaction.value_for_money(g.bill, g.fair_bill)
	var worst := "tiempo"
	for k in aspects:
		if aspects[k] < aspects[worst]:
			worst = k
	if aspects[worst] >= 75.0:
		return "Sinceramente, nada. Está todo muy bien."
	match worst:
		"comida":
			return "La comida podría estar mejor hecha."
		"tiempo":
			return "Las esperas. Se tarda mucho en todo."
		"trato":
			return "El servicio, la verdad, un poco seco."
		"ambiente":
			return "El local es algo soso. Le falta ambiente."
		"limpieza":
			return "La limpieza deja que desear."
		"precio":
			return "Para lo que es, es caro."
	return "Nada en especial."


static func _food_opinion(g: CustomerGroup, sim: RestaurantSim, member: int) -> String:
	var quality := sim.customers.meal_quality(g)
	var mind := g.mind_of(member)
	if mind != null and mind.marks.has("sin_opcion"):
		return "No encontré nada en la carta para mi dieta."
	var dish := mind.main_dish if mind != null else ""
	if mind == null and not g.dishes.is_empty():
		dish = g.dishes[member % g.dishes.size()]
	if quality < 0.0 or dish == "":
		return "Aún no hemos comido."
	var name: String = sim.recipes[dish]["nombre"].to_lower()
	if quality >= 75.0:
		return "¡Riquísimo, de verdad! Gran elección: %s." % name
	if quality >= 50.0:
		return "Está correcto, sin más. He pedido %s." % name
	return "Pues… lo mío (%s) deja bastante que desear." % name


## Si está haciendo algo concreto (mirando el móvil, haciendo fotos, aguantándose las ganas
## de ir al baño...), lo dice; si no, "".
static func _doing_line(g: CustomerGroup, sim: RestaurantSim, member: int) -> String:
	var mind := g.mind_of(member)
	if mind == null:
		return ""
	if mind.needs.has("vejiga") and mind.needs.value("vejiga") < 20.0 and g.wc_state == "":
		return "Perdone, ¿los baños?"
	var act := mind.activity if sim.customers.ai.activity_name(mind) != "" else ""
	match act:
		"movil", "jugar_movil":
			return "¿Eh? Perdone, estaba mirando el móvil."
		"foto_plato":
			return "¡Un momento, que le hago una foto al plato!"
		"mirar_reloj":
			return "Vaya ratito llevamos ya…"
		"brindar":
			return "¡Estábamos brindando! ¿Se une?"
		"corretear", "llorar":
			return "¡Me aburro!"
	return ""


static func _work_report(s: StaffMember, sim: RestaurantSim) -> String:
	if s.puesto == StaffMember.ROLE_COOK:
		var pending := sim.kitchen_queue.size()
		var ahead := sim.prepared.cooking()
		if pending == 0 and ahead > 0:
			return "Bien. Aprovecho la calma para adelantar: %d raciones en marcha." % ahead
		if pending == 0 and s.tickets.is_empty():
			return "Tranquilo. La cocina está al día."
		if pending <= 3:
			return "Bien. Hay %d plato(s) esperando, vamos sacándolos." % pending
		return "¡Estamos desbordados! Hay %d platos en cola." % pending
	var waiting := 0
	for g in sim.groups:
		if g.state == CustomerGroup.State.ESPERANDO_PEDIR or g.state == CustomerGroup.State.ESPERANDO_CUENTA or g.is_food_ready():
			waiting += 1
	if waiting == 0:
		return "Todo tranquilo. Ya he atendido a todos."
	if waiting == 1:
		return "Bien. Me queda un grupo por atender."
	if waiting == 2:
		return "Bien. Me quedan dos grupos por atender."
	return "¡No damos abasto! Hay %d grupos esperando." % waiting


## Cómo de cara ve un cliente la carta en general.
static func _price_word(sim: RestaurantSim) -> String:
	var ratio := 0.0
	for recipe_id in sim.menu:
		ratio += sim.menu[recipe_id] / float(sim.recipes[recipe_id]["precio_sugerido"])
	ratio /= maxf(1.0, float(sim.menu.size()))
	if ratio < 0.95:
		return "barata"
	return "razonable" if ratio <= 1.1 else "cara"
