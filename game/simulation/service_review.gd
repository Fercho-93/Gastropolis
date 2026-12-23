class_name ServiceReview
extends RefCounted
## Foto del plano confirmado y la carta. No compra, cambia turnos ni hace reservas.

var table_seats := 0
var counter_seats := 0
var largest := 0
var available := 0
var menu_size := 0
var longest_walk := -1
var far_table := 0
var route: Array[Vector2i] = []
var source := ""
var rows: Array[Dictionary] = []
var required := 0


func _init(sim: RestaurantSim) -> void:
	var layout := sim.layout
	var orders := sim.customers.orders
	menu_size = sim.menu.size()
	for table in layout.tables:
		table_seats += table.capacity()
		largest = maxi(largest, table.capacity())
	if menu_size == 0 or orders.bar_service(true):
		counter_seats = layout.counter_seats().size()
		largest = maxi(largest, layout.counter_seating.largest)
	_opening(sim)
	required = rows.size()
	if menu_size > 0:
		_supplies(sim)
		_team(sim)
		_walks(sim)
		var diets := orders.diet_summary()
		if diets != "":
			_add("Opciones para los clientes", diets + ". Revisa los filtros de Carta.")
		if sim.dishware.blocked():
			_add("Falta vajilla limpia", "Asigna a alguien a lavar o compra más piezas en el panel de cocina.")
	sim.dishware.stations()
	if not sim.dishware.inaccessible.is_empty():
		_add("Acceso al lavado", "Deja sitio para trabajar junto a " + ", ".join(sim.dishware.inaccessible) + ".", "equipo" if sim.uses_bar_setup() else "cocina")
	_comfort(sim.conditions)
	if not RoomReview.pending(sim).is_empty():
		_add("Revisa las habitaciones", "Comprueba los huecos de los muros y el acceso a cada aparato.", "habitaciones")
	if sim.bar_dirty >= RestaurantSim.BAR_MAX_DIRT:
		_add("Limpia el mostrador", "Asigna a alguien a la barra o encárgate de la limpieza.")
	if sim.bathroom_capacity() == 0 and table_seats + counter_seats > 0:
		var toilets := layout.rooms_of("aseos")
		if toilets.any(func(room): return layout.room_ready(room)):
			_add("Los baños necesitan limpieza", "Asigna a alguien a limpiar antes de recibir clientes.")
		else:
			_add("Comodidad de los clientes", "Un baño con inodoro y lavabo evita que se marchen antes de tiempo.", "habitaciones")


func _add(title: String, detail: String, tab := "") -> void:
	rows.append({ "titulo": title, "detalle": detail, "tab": tab })


func _comfort(env: RoomConditions) -> void:
	var places := env.places()
	if places.is_empty():
		return
	var frame := env.frame(true)
	var noise := ""
	var temperature := ""
	for key in places:
		var issues := env.warnings(env.sense(frame, places[key]))
		if noise == "" and issues.contains("ruido"):
			noise = key
		if temperature == "" and (issues.contains("frío") or issues.contains("calor")):
			temperature = key
	if noise != "":
		_add("Ruido con el local lleno", noise + " · Separa las máquinas, baja la música o coloca un biombo.", "ruido")
	if temperature != "":
		_add("Temperatura con el local lleno", temperature + " · Revisa la extracción, el sol o la calefacción.", "temperatura")


func _opening(sim: RestaurantSim) -> void:
	var building := LotPlan.missing(sim.layout)
	if not building.is_empty():
		_add("Termina el local", "Falta " + " y ".join(building) + ".", "tabiques")
	if menu_size == 0:
		if not sim.layout.objects.has("ordenador") and not sim.pantry.plan()["barra"]:
			_add("Elige el tipo de servicio", "Coloca una barra para gestionar las tapas o un ordenador para preparar la carta del restaurante.", "equipo")
		else:
			_add("Prepara la carta", "Al salir de construcción, elige al menos una bebida o un plato en Carta.")
		return
	var lacks := sim.missing_essentials().filter(func(s): return not building.has(s))
	if lacks.has("una mesa"):
		_add("Falta una mesa", "Esta carta requiere una mesa con sillas. Los taburetes sirven para esperar.", "mesas")
		lacks.erase("una mesa")
	if not lacks.is_empty():
		var bar := sim.uses_bar_setup()
		_add("Completa la barra" if bar else "Completa el restaurante",
				"Falta " + ", ".join(lacks) + ".", "equipo" if bar else "habitaciones")


func _supplies(sim: RestaurantSim) -> void:
	var equipment: Array[String] = []
	var missing: Array[String] = []
	for id in sim.menu:
		var needs := sim.kitchen.missing_for(id)
		if not needs.is_empty():
			for name in needs:
				if not equipment.has(name):
					equipment.append(name)
		elif sim.customers.orders.available(id):
			available += 1
		elif sim.prepared.count(id) == 0 and not sim.inventory.can_make(sim.recipes[id]):
			missing.append(sim.recipes[id]["nombre"])
	if not equipment.is_empty() and not equipment.has("cocina") and not equipment.has("fogoncillo de barra"):
		_add("Equipo para la carta", "Necesitas " + ", ".join(equipment) + " para preparar todos los platos.", "cocina")
	if not missing.is_empty():
		var more := " y %d más" % (missing.size() - 3) if missing.size() > 3 else ""
		var action := "El pedido llega %s." % sim.next_delivery_text() if sim.order_placed else "Revisa Pedidos al salir de construcción."
		_add("Falta género", "Sin existencias de %s%s. %s" % [", ".join(missing.slice(0, 3)), more, action])
	for kind in ["frio", "seco"]:
		var extra := sim.pantry.used_when_full(kind) - sim.pantry.capacity(kind)
		if extra > 0.001:
			var store := "frigorífico" if kind == "frio" else "almacén seco"
			var tab := "cocina" if kind == "frio" and sim.layout.kitchen_works() else "equipo"
			_add("El pedido no cabe", "El objetivo supera el espacio del %s. Baja las cantidades en Pedidos o añade capacidad." % store, tab)


func _team(sim: RestaurantSim) -> void:
	if sim.manager.covering not in ["sala", "todo"] and not sim.staff.any(func(w): return sim._allowed_for(w).has("servir")):
		_add("Sin servicio de sala", "Cubre tú la sala o asigna a alguien para tomar comandas, servir y cobrar.")
	if sim.cooks().is_empty() and sim.manager.covering not in ["cocina", "todo"] \
			and sim.menu.keys().any(func(id): return not sim.customers.orders.direct(id)):
		_add("Nadie cocina al momento", "Cubre la cocina o asigna un cocinero. Las tapas ya preparadas se pueden servir desde la vitrina.")


## Camino más corto desde cada punto de salida hasta cada mesa, con los
## muros y muebles del plano, sin contar a personas en movimiento.
func _walks(sim: RestaurantSim) -> void:
	var layout := sim.layout
	var posts := layout.bar_posts()
	var bar := false
	var kitchen := false
	var orders := sim.customers.orders
	for id in sim.menu:
		var display := sim.prepared.count(id) > 0 and orders.from_display({ "receta": id, "hecho": true })
		if not posts.is_empty() and (not layout.kitchen_works() or orders.direct(id) or display):
			bar = true
		elif layout.kitchen_works():
			kitchen = true
	for table in layout.tables:
		if bar:
			var start := sim.staff_ai.bar_handoff(table.service_cell, posts)
			_route(layout.find_path(start, table.service_cell), table, "la barra")
		if kitchen:
			var path := layout.find_path(layout.pass_cell, table.service_cell)
			if bar and not path.is_empty():
				var start := sim.staff_ai.bar_handoff(layout.pass_cell, posts)
				var first := layout.find_path(start, layout.pass_cell)
				first.pop_back()
				first.append_array(path)
				_route(first, table, "la barra, pasando por el pase,")
			else:
				_route(path, table, "el pase")
	if longest_walk >= 0:
		_add("Recorrido previsto más largo", "Desde %s hasta la mesa %d hay %d pasos sin contar a las personas en movimiento." % [source, far_table, longest_walk], "recorrido")


func _route(path: Array[Vector2i], table: RestaurantLayout.Table, from: String) -> void:
	if path.size() - 1 > longest_walk:
		longest_walk = path.size() - 1
		route = path
		far_table = table.id + 1
		source = from
