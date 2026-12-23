class_name KitchenSection
extends RefCounted
## Sección «Cocina» del ordenador: el inventario de platos (cuántos hay hechos, cuántos se están
## haciendo y cuántos faltan), lo que se quiere tener adelantado y quién está cocinando qué.
## Usa las piezas (tarjetas, filas...) de ComputerScreen.

## Columnas del inventario de platos: título y ancho.
const COLUMNS := [["Plato", 300], ["Hechos", 160], ["En marcha", 130], ["Por cocinar", 140], ["Quieres tener", 220], ["", 0]]

var ui: ComputerScreen


func _init(screen: ComputerScreen) -> void:
	ui = screen


func build() -> void:
	var sim := Game.sim
	if sim.menu.is_empty():
		ui._card("Prepara la carta del bar" if ui.at_bar() else "Aún no hay nada que cocinar", "", "chef")
		ui._line("Elige la carta y pide el género para ver aquí cuántas raciones puedes servir.", 22, ComputerScreen.WARN)
		ui._row().add_child(ui._button("Ir a la carta", "primario", ui._show.bind("carta"), Vector2(240, 60)))
		DishwareSection.build(ui)
		return
	if ui.at_bar():
		_bar_card()
		DishwareSection.build(ui)
		if not sim.layout.bar_stove() and not sim.layout.kitchen_works():
			ui._card("¿Quieres cocinar tapas?", "Coloca un fogoncillo en la barra para hacer tortilla, croquetas y bravas.", "chef")
			ui._card_action("Ver equipo", "hammer", ui._go_build.bind("equipo"))
			return
	_dishes_card()
	if not ui.at_bar():
		DishwareSection.build(ui)
	_kitchen_card()
	if not ui.at_bar():
		_fresh_card()


## Con el panel abierto, las cifras se actualizan al tomar cada comanda.
## Dos recetas pueden compartir ingredientes, por eso no se suman sus raciones.
func _bar_card() -> void:
	var sim := Game.sim
	var orders := sim.customers.orders
	var drinks: Array[String] = []
	var snacks: Array[String] = []
	for id in sim.menu:
		if orders.poured(id):
			drinks.append(id)
		elif orders.bar_snack(id):
			snacks.append(id)
	ui._card("Existencias de barra", "Las bebidas y tapas frías se cuentan según el género disponible. De las calientes solo se cuentan las raciones ya hechas.", "cloche")
	ui._card_action("Reponer género", "cart", ui._show.bind("pedidos"))
	var columns := ui._row(36)
	_stock_column(columns, "Bebidas", drinks)
	_stock_column(columns, "Tapas y raciones", snacks)
	var waiting := floori(sim.inventory.amount("bebidas"))
	if waiting > 0 or sim.stock_targets.get("bebidas", 0) > 0:
		var ready := mini(waiting, sim.dishware.clean("vasos"))
		ui._line("Bebidas de espera · %d en stock · %d con vaso disponible" % [waiting, ready], 19, ComputerScreen.DIM if ready > 0 else ComputerScreen.WARN)


func _stock_column(parent: Container, title: String, ids: Array[String]) -> void:
	var column := GridContainer.new()
	column.columns = 3
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("v_separation", 6)
	parent.add_child(column)
	var name := ui._label(title, 21, ComputerScreen.ACCENT, false)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(name)
	for text in ["Listas", "Salidas hoy"]:
		var heading := ui._fixed_label(text, 17, ComputerScreen.DIM, 108)
		heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		column.add_child(heading)
	if ids.is_empty():
		column.add_child(ui._label("Sin opciones en la carta", 19, ComputerScreen.MUTED))
		return
	var sim := Game.sim
	for id in ids:
		column.add_child(ui._label(sim.recipes[id]["nombre"], 21, ComputerScreen.TEXT))
		var left := sim.customers.orders.display_portions(id)
		var available := ui._label(str(left), 22, ComputerScreen.GOOD if left > 0 else ComputerScreen.WARN, false)
		available.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		column.add_child(available)
		var sold := ui._label(str(sim.day_stats["platos"].get(id, 0)), 21, ComputerScreen.MUTED, false)
		sold.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		column.add_child(sold)


# --- Inventario de platos ---------------------------------------------------------------------

func _dishes_card() -> void:
	var sim := Game.sim
	var made := sim.prepared
	# También lo ya hecho de un plato que se ha quitado de la carta.
	var ids: Array = sim.menu.keys().filter(func(id: String): return made.can_prepare(id))
	for id in made.ready:
		if not ids.has(id):
			ids.append(id)
	if ui.at_bar() and ids.is_empty():
		ui._card("Tandas de tapas", "Añade tortilla, croquetas o bravas a la carta para preparar tandas.", "chef")
		ui._card_action("Ver carta", "cloche", ui._show.bind("carta"))
		return
	var title := "Vitrina · %d de %d raciones" if ui.at_bar() else "Platos hechos · %d de %d raciones en la nevera"
	ui._card(title % [made.total(), made.capacity()],
			"Elige cuántas raciones quieres tener listas. Cuando baje la reserva y no queden comandas, se preparará otra tanda.", "cloche")
	if ids.is_empty():
		ui._line("Ningún plato de tu carta se puede dejar hecho: se cocinan todos al momento.", 22, ComputerScreen.MUTED)
		return
	if made.capacity() <= 0:
		ui._line("Necesitas una nevera industrial para guardar platos hechos.", 22, ComputerScreen.WARN)
		ui._row().add_child(ui._button("Comprar una nevera", "primario", ui._go_build.bind("cocina"), Vector2(300, 56)))
	else:
		ui._card_action("Sugerir cantidades", "target", func():
			made.apply_suggestions()
			ui._notify("Cantidades puestas según lo que se vende.")
			ui._show("cocina"))
	var head := ui._row()
	for col in COLUMNS:
		head.add_child(ui._fixed_label(col[0], 18, ComputerScreen.FAINT, col[1]))
	for id in ids:
		_dish_row(id)


func _dish_row(id: String) -> void:
	var sim := Game.sim
	var made := sim.prepared
	var recipe: Dictionary = sim.recipes[id]
	var batch := made.batch_data(id)
	var on_menu: bool = sim.menu.has(id)
	var row := ui._row()
	row.add_child(_cell(recipe["nombre"], "tandas de %d · dura %s" % [int(batch["raciones"]), _days(int(batch["dura_dias"]))], COLUMNS[0][1], ComputerScreen.TEXT))

	var count := made.count(id)
	var days := made.days_left(id)
	var note := ""
	if count > 0:
		note = "se tira esta noche" if days == 1 else "aguanta %s" % _days(days)
	row.add_child(_cell(str(count), note, COLUMNS[1][1], ComputerScreen.GOOD if count > 0 else ComputerScreen.FAINT,
			ComputerScreen.WARN if days == 1 else ComputerScreen.DIM))

	var cooking := made.cooking(id)
	var ordered := made.ordered(id)
	row.add_child(_cell(str(cooking) if cooking > 0 else "—", "%d en comanda" % ordered if ordered > 0 else "", COLUMNS[2][1],
			ComputerScreen.BLUE if cooking > 0 else ComputerScreen.FAINT))

	if not on_menu:
		row.add_child(ui._fixed_label("ya no está en la carta", 20, ComputerScreen.FAINT, 300))
		return
	var pending := made.pending(id)
	var portions := made.portions_in_stock(id)
	note = ""
	if portions <= 0:
		note = "sin ingredientes"
	elif pending > portions:
		note = "hay para %d" % portions
	row.add_child(_cell(str(pending) if pending > 0 else "—", note, COLUMNS[3][1],
			ComputerScreen.WARN if pending > 0 else ComputerScreen.FAINT, ComputerScreen.WARN))

	var target := int(made.targets.get(id, 0))
	# Los botones mueven media tanda cada vez: suficientemente fino y con pocos toques.
	var step := maxi(1, roundi(float(batch["raciones"]) / 2.0))
	row.add_child(ui._stepper(str(target) if target > 0 else "nada", COLUMNS[4][1],
			func():
				made.set_target(id, target - step)
				ui._show("cocina"),
			func():
				made.set_target(id, target + step)
				ui._show("cocina"), made.capacity() > 0))

	var missing := sim.kitchen.missing_for(id)
	if not missing.is_empty():
		row.add_child(ui._chip("Falta " + ", ".join(missing), ComputerScreen.WARN))
	elif made.requests.has(id):
		row.add_child(ui._button("Anular tanda", "plano", func():
			made.cancel_request(id)
			ui._show("cocina"), Vector2(210, 52), 20))
	else:
		row.add_child(ui._button("Cocinar una tanda", "secundario", func():
			var problem := made.request_batch(id)
			if problem == "":
				ui._notify("Tanda de %s encargada: %s." % [String(recipe["nombre"]).to_lower(),
						"la harán en cuanto haya un fuego libre" if someone_cooks() else "falta alguien que cocine"],
						ComputerScreen.GOOD if someone_cooks() else ComputerScreen.WARN)
			else:
				ui._notify(problem, ComputerScreen.WARN)
			ui._show("cocina"), Vector2(210, 52), 20))


## Dato grande con una nota pequeña debajo, de ancho fijo.
func _cell(text: String, note: String, width: float, color: Color, note_color: Color = ComputerScreen.DIM) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(width, 0)
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.add_theme_constant_override("separation", 0)
	box.add_child(ui._label(text, 23, color, false))
	if note != "":
		box.add_child(ui._label(note, 16, note_color, false))
	return box


static func _days(n: int) -> String:
	return "1 día" if n == 1 else "%d días" % n


# --- Quién cocina y qué se hace al momento ------------------------------------------------------

## ¿Hay alguien en la cocina? (un cocinero, o tú si estás pendiente de ella)
static func someone_cooks() -> bool:
	return not Game.sim.cooks().is_empty() or Game.sim.manager.covering in ["cocina", "todo"]


func _kitchen_card() -> void:
	var sim := Game.sim
	if ui.at_bar():
		ui._card("Quién cocina", "Elige Hacer de todo para cocinar y atender a los clientes. Si alguien más atiende, puedes dedicarte a cocinar.", "chef")
	else:
		ui._card("Ahora en la cocina", "Primero salen las comandas. Cuando no quedan pedidos pendientes, se adelantan platos.", "chef")
	if not someone_cooks():
		var row := ui._row()
		var info := ui._label("Nadie está cocinando. Contrata a un cocinero o ponte tú.", 22, ComputerScreen.WARN)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		if ui.at_bar():
			row.add_child(ui._button("Hacer de todo", "secundario", func():
				ui.close()
				sim.set_manager_covering("todo"), Vector2(220, 60)))
		row.add_child(ui._button("Ponerme a cocinar", "primario", func():
			ui.close()
			sim.set_manager_covering("cocina"), Vector2(280, 60)))
	for c in sim.cooks():
		_cook_row(c.nombre, c.tickets, "Descansando" if c.is_resting() else "Sin nada al fuego")
	var mine: Array = sim.manager.tickets.duplicate()
	if sim.manager.task.has("tanda"):
		mine.append(sim.manager.task["tanda"])
	if not mine.is_empty() or sim.manager.covering in ["cocina", "todo"]:
		_cook_row("Tú", mine, "Pendiente de la cocina")
	var waiting := sim.kitchen_queue.size()
	if waiting > 0:
		ui._line("Platos en cola · %d" % waiting, 20, ComputerScreen.WARN if sim.kitchen.is_swamped() else ComputerScreen.DIM)


func _cook_row(who: String, tickets: Array, idle: String) -> void:
	var row: HBoxContainer = ui._sub_panel().get_child(0)
	row.add_child(UiStyle.icon_rect("chef", ComputerScreen.ACCENT, 30))
	row.add_child(ui._fixed_label(who, 22, ComputerScreen.TEXT, 240))
	var parts: PackedStringArray = []
	for t in tickets:
		var dish: String = Game.sim.recipes[t["receta"]]["nombre"]
		if t.has("tanda"):
			parts.append("%d × %s para guardar" % [int(t["tanda"]), dish])
		else:
			parts.append(dish + (" (acabar)" if t.get("hecho", false) else ""))
	var text := ui._label(", ".join(parts) if not parts.is_empty() else idle, 20, ComputerScreen.MUTED if not parts.is_empty() else ComputerScreen.FAINT)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text)


## Lo que no se puede adelantar: cuántas raciones salen con lo que hay en la despensa.
func _fresh_card() -> void:
	var sim := Game.sim
	var ids: Array = sim.menu.keys().filter(func(id: String): return not sim.prepared.can_prepare(id))
	if ids.is_empty():
		return
	ui._card("Al momento", "Estos se hacen cuando los piden: solo necesitas tener el género.", "clock")
	for id in ids:
		var row := ui._row()
		row.add_child(ui._fixed_label(sim.recipes[id]["nombre"], 22, ComputerScreen.TEXT, 460))
		var portions := sim.prepared.portions_in_stock(id)
		row.add_child(ui._fixed_label("hay para %d" % portions if portions > 0 else "sin ingredientes", 20,
				ComputerScreen.MUTED if portions > 0 else ComputerScreen.WARN, 240))
		var ordered := sim.prepared.ordered(id)
		if ordered > 0:
			row.add_child(ui._chip("%d en comanda" % ordered, ComputerScreen.BLUE))
