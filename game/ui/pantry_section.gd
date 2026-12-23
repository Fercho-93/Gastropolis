class_name PantrySection
extends RefCounted
## Sección «Despensa» del ordenador: a quién se compra y cuánto cuesta el pedido, las cajas por
## guardar, lo que cabe en la nevera y en el almacén, y el inventario de todos los productos con
## lo que les queda antes de estropearse. Usa las piezas (tarjetas, filas...) de ComputerScreen.

## Columnas del inventario: título y ancho.
const COLUMNS := [["Producto", 260], ["Tienes", 240], ["Caduca", 170], ["Quieres tener", 240], ["Objetivo", 142], ["Precio", 0]]
const KIND_NAMES := { "frio": "En frío", "seco": "En seco" }

var ui: ComputerScreen
## Reparto que tiene abierta la lista de proveedores ("" = ninguno).
var _open_category := ""
var _forecast_details := false


func _init(screen: ComputerScreen) -> void:
	ui = screen


func build() -> void:
	_order_card()
	if not Game.sim.pantry.boxes.is_empty():
		_boxes_card()
	_forecast_card()
	_storage_card()
	_portions_card()
	_inventory_card()


# --- El pedido ----------------------------------------------------------------------------

func _order_card() -> void:
	var sim := Game.sim
	ui._card("Pedido a los proveedores", "Elige a quién compras cada cosa: cambia el precio, la calidad de los platos y si cumplen.", "cart")
	var quote := sim.suppliers.quote(sim.suppliers.needed())
	if sim.ordering_automatic():
		var text := "Los pedidos llegan solos cada día a las %02d:00." % RestaurantSim.RESTOCK_HOUR
		if sim.purchase_discount() > 0.0:
			text += " Tu gente de Compras consigue un %d %% de descuento." % roundi(sim.purchase_discount() * 100.0)
		ui._line(text, 22, ComputerScreen.GOOD)
	else:
		_order_row(quote)
	for category in sim.suppliers.categories():
		_category_row(category, quote["repartos"].get(category["id"], {}))
	if not sim.ordering_automatic():
		ui._line("Con alguien en Compras (en Personal) los pedidos se hacen solos y salen más baratos.", 18, ComputerScreen.FAINT)


func _order_row(quote: Dictionary) -> void:
	var sim := Game.sim
	var row := ui._row()
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(info)
	var total := roundi(quote["total"])
	var shipping := "" if quote["portes"] < 0.01 else " (con %d € de portes)" % roundi(quote["portes"])
	if sim.order_placed:
		info.add_child(ui._label("Pedido hecho: llega %s." % sim.next_delivery_text(), 24, ComputerScreen.GOOD))
		info.add_child(ui._label("Pagarás unos %d € al recibirlo%s." % [total, shipping], 20, ComputerScreen.DIM))
		row.add_child(ui._button("Anular el pedido", "plano", func():
			sim.cancel_order()
			ui._notify("Pedido anulado.", ComputerScreen.MUTED)
			ui._show("pedidos"), Vector2(260, 64)))
	elif sim.menu.is_empty():
		info.add_child(ui._label("Primero haz la carta: sin platos no hay nada que pedir.", 24, ComputerScreen.WARN))
		row.add_child(ui._button("Ir a la carta", "secundario", ui._show.bind("carta"), Vector2(240, 64)))
	elif quote["total"] < 0.5:
		info.add_child(ui._label("Tienes todo el género que necesitas.", 24, ComputerScreen.GOOD))
	else:
		var short := sim.needs_order()
		info.add_child(ui._label("Te falta género." if short else "Puedes pedir para reponer.", 24, ComputerScreen.WARN if short else ComputerScreen.MUTED))
		info.add_child(ui._label("Si pides ahora, llega %s%s. Si no pides, no llega nada." % [sim.next_delivery_text(), shipping], 20, ComputerScreen.DIM))
		row.add_child(ui._button("Hacer el pedido · %d €" % total, "primario", ui._place_order, Vector2(340, 64), 24))


## Un reparto: quién lo trae, cómo es su género y lo que suma en este pedido.
func _category_row(category: Dictionary, part: Dictionary) -> void:
	var who := Game.sim.suppliers.supplier(category["id"])
	var row: HBoxContainer = ui._sub_panel().get_child(0)
	row.add_child(UiStyle.icon_rect(category["icono"], ComputerScreen.ACCENT, 34))
	row.add_child(_two_lines(category["nombre"], "%s · %s" % [who["nombre"], _traits(who)]))
	var cost := float(part.get("genero", 0.0))
	var amount := _two_lines("%d €" % roundi(cost) if cost >= 0.5 else "nada que pedir", "")
	amount.size_flags_horizontal = Control.SIZE_SHRINK_END
	if float(part.get("portes", 0.0)) > 0.0:
		amount.add_child(ui._label("+%d € de portes: no llega a %d €" % [roundi(part["portes"]), roundi(part["minimo"])], 17, ComputerScreen.WARN, false))
	row.add_child(amount)
	var opened: bool = _open_category == category["id"]
	row.add_child(ui._button("Cerrar" if opened else "Cambiar", "plano" if opened else "secundario", func():
		_open_category = "" if opened else String(category["id"])
		ui._show("pedidos"), Vector2(140, 52), 20))
	if opened:
		for s in category["proveedores"]:
			_supplier_row(category, s, s["id"] == who["id"])


func _supplier_row(category: Dictionary, s: Dictionary, current: bool) -> void:
	var row := ui._row()
	var indent := Control.new()
	indent.custom_minimum_size = Vector2(48, 0)
	row.add_child(indent)
	row.add_child(_two_lines(s["nombre"], "%s %s." % [s["descripcion"], _upper(_traits(s))]))
	if current:
		row.add_child(ui._chip("Le compras a este", ComputerScreen.GOOD))
		return
	row.add_child(ui._button("Elegir", "primario", func():
		Game.sim.suppliers.set_supplier(category["id"], s["id"])
		_open_category = ""
		ui._notify("%s: ahora le compras a %s." % [category["nombre"], s["nombre"]])
		ui._show("pedidos"), Vector2(140, 52), 20))


## «un 18 % más barato · platos algo peores · a veces falta género · mínimo 40 €»
static func _traits(s: Dictionary) -> String:
	var parts: PackedStringArray = []
	var price := roundi((float(s["precio"]) - 1.0) * 100.0)
	parts.append("precio normal" if price == 0 else ("un %d %% más %s" % [absi(price), "barato" if price < 0 else "caro"]))
	var quality := float(s["calidad"])
	if absf(quality) >= 0.5:
		parts.append("calidad %s%d" % ["+" if quality > 0.0 else "−", absi(roundi(quality))])
	if float(s["fiabilidad"]) < 1.0:
		parts.append("cumple el %d %% de las veces" % roundi(float(s["fiabilidad"]) * 100.0))
	if float(s["pedido_minimo"]) > 0.0:
		parts.append("pedido mínimo %d €" % roundi(s["pedido_minimo"]))
	return " · ".join(parts)


static func _upper(text: String) -> String:
	return text.left(1).to_upper() + text.substr(1)


## Nombre y, debajo, una nota más pequeña.
func _two_lines(title: String, note: String) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.add_theme_constant_override("separation", 0)
	box.add_child(ui._label(title, 22, ComputerScreen.TEXT, false))
	if note != "":
		box.add_child(ui._label(note, 17, ComputerScreen.DIM))
	return box


## Se compara el pedido completo, incluidos los portes y los objetivos fijos.
## Consultar o aplicar una previsión no encarga género a los proveedores.
func _forecast_card() -> void:
	var sim := Game.sim
	var plan := sim.forecast.preview()
	var active := not sim.forecast.previous.is_empty()
	var weekday: String = Calendar.WEEKDAYS[Calendar.weekday(plan.dia)]
	var title := "Previsión del %s" % weekday
	if plan.cerrado and not active:
		ui._card(title, "Ese día el local está cerrado según el planificador.", "calendar")
		return
	if plan.muestras == 0 and not active:
		ui._card(title, "Al terminar tu primer servicio verás una propuesta de compra basada en lo que has servido.", "chart")
		return
	var days := "%d %s" % [plan.muestras, "servicio" if plan.muestras == 1 else "servicios"]
	var note := "Basada en %s del mismo día de la semana." % days
	if not plan.mismo_dia:
		note = "Aún sin datos del %s. Usamos el único servicio registrado." % weekday if plan.muestras == 1 \
				else "Aún sin datos del %s. Usamos la media de %s." % [weekday, days]
	ui._card(title, note, "chart")
	if active:
		ui._card_action("Quitar previsión", "close", _toggle_forecast.bind(true))
	elif not plan.cambios.is_empty():
		ui._card_action("Aplicar al próximo reparto", "check", _toggle_forecast.bind(false))
	if plan.muestras > 0:
		var stats := ui._row(14)
		stats.add_child(ui._chip("Venta media · %s €" % ComputerScreen._euros(plan.ventas / plan.muestras), ComputerScreen.GOOD))
		stats.add_child(ui._chip("Merma media · %s €" % ComputerScreen._euros(plan.merma / plan.muestras), ComputerScreen.WARN))
		stats.add_child(ui._chip("Sin servir por falta de género · %d en total" % plan.faltas, ComputerScreen.DIM))
	var row := ui._row()
	if active:
		var message := "Ya se aplica al reparto de %s. Después vuelve el cálculo de la carta." % sim.next_delivery_text()
		if sim.order_cost() < 0.5:
			message = "Con las existencias actuales ya tienes todo lo necesario."
		elif not sim.ordering_automatic() and not sim.order_placed:
			message = "Para recibirlo %s, pulsa «Hacer el pedido» arriba." % sim.next_delivery_text()
		row.add_child(_two_lines("Previsión aplicada · %s €" % ComputerScreen._euros(sim.order_cost()), message))
	elif plan.cambios.is_empty():
		row.add_child(_two_lines("Sin cambios", "Los objetivos actuales ya coinciden o están fijados."))
	else:
		var message := "Solo cambia las cantidades del próximo reparto. Se respetan los objetivos fijados."
		if sim.order_placed:
			message = "Cambiará las cantidades del pedido pendiente, salvo los productos fijados."
		row.add_child(_two_lines("Pedido actual · %s €     Con previsión · %s €" % [ComputerScreen._euros(sim.order_cost()),
				ComputerScreen._euros(plan.coste)], message))
	if plan.consumo.is_empty():
		return
	row.add_child(ui._button("Ocultar cálculo" if _forecast_details else "Ver cálculo", "secundario", func():
		_forecast_details = not _forecast_details
		ui._show("pedidos"), Vector2(206, 56), 20))
	if _forecast_details:
		_forecast_rows(plan, active)


func _toggle_forecast(active: bool) -> void:
	var sim := Game.sim
	if active:
		sim.forecast.reset()
		ui._notify("Se recuperan las cantidades anteriores.")
	elif sim.forecast.apply():
		var pending := not sim.ordering_automatic() and not sim.order_placed and sim.order_cost() >= 0.5
		ui._notify("Previsión aplicada. Falta hacer el pedido." if pending else "Previsión aplicada al próximo reparto.")
	ui._show("pedidos")


func _forecast_rows(plan: Dictionary, active: bool) -> void:
	var sim := Game.sim
	var targets: Dictionary = sim.stock_targets if active else plan.objetivos
	var order: Dictionary = sim.suppliers.needed() if active else plan.pedido
	ui._line("Sumamos a la media lo que faltó si sabemos qué plato era. El margen sube si varía la demanda y baja con la merma. Restamos las raciones que seguirán frescas, redondeamos el objetivo y pedimos solo lo que falta.", 18, ComputerScreen.DIM)
	var heading := ui._row()
	for col in [["Producto", 320], ["Servido", 135], ["Sin servir", 145], ["Merma", 125], ["Tienes", 135], ["Objetivo", 140], ["A pedir", 155]]:
		heading.add_child(ui._fixed_label(col[0], 18, ComputerScreen.FAINT, col[1]))
	for id in plan.consumo:
		var row := ui._row()
		var ing: Dictionary = sim.ingredients[id]
		row.add_child(ui._fixed_label("%s (%s)" % [ing.nombre, ing.unidad], 20, ComputerScreen.TEXT, 320))
		row.add_child(ui._fixed_label(ComputerScreen._amount(plan.consumo[id]), 20, ComputerScreen.DIM, 135))
		row.add_child(ui._fixed_label(ComputerScreen._amount(plan.sin_servir[id]), 20, ComputerScreen.DIM, 145))
		row.add_child(ui._fixed_label(ComputerScreen._amount(plan.desecho.get(id, 0.0)), 20, ComputerScreen.DIM, 125))
		row.add_child(ui._fixed_label(ComputerScreen._amount(sim.inventory.amount(id)), 20, ComputerScreen.DIM, 135))
		row.add_child(ui._fixed_label(ComputerScreen._amount(targets.get(id, 0.0)), 20, ComputerScreen.TEXT, 140))
		row.add_child(ui._fixed_label(ComputerScreen._amount(order.get(id, 0.0)), 20, ComputerScreen.ACCENT, 155))
		if sim.fixed_stock_targets.has(id):
			row.add_child(ui._chip("Fijo", ComputerScreen.MUTED))


# --- Guardar --------------------------------------------------------------------------------

func _boxes_card() -> void:
	var sim := Game.sim
	var cold := sim.pantry.boxes.filter(func(b: Dictionary): return b["frio"]).size()
	ui._card("Pedido por guardar: %d caja(s) en la entrada" % sim.pantry.boxes.size(),
			"El género ya se puede usar, pero estorba en la entrada%s." % (" y lo fresco pierde un día si se queda al calor" if cold > 0 else ""), "box")
	var row := ui._row()
	var busy := sim.pantry.boxes.filter(func(b: Dictionary): return b["quien"] != null).size()
	var text := "%d de frío y %d de seco." % [cold, sim.pantry.boxes.size() - cold]
	if busy > 0:
		text += " Ya las están guardando."
	var info := ui._label(text, 22, ComputerScreen.MUTED)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(info)
	row.add_child(ui._button("Guardarlo yo", "primario", ui._store_boxes, Vector2(240, 60)))


func _storage_card() -> void:
	var sim := Game.sim
	if ui.at_bar():
		ui._card("Almacenamiento del bar", "Cada tramo de barra añade nevera, armario y espacio de vitrina. Las cifras incluyen todas las reservas del local.", "layers")
	else:
		ui._card("Sitio para guardar", "Lo que no cabe se tira al cerrar. La nevera guarda género fresco y platos hechos. Las estanterías guardan lo seco.", "layers")
	ui._card_action("Ampliar", "hammer", ui._go_build.bind("equipo" if ui.at_bar() else "cocina"))
	var row := ui._row(30)
	_gauge(row, "Nevera", sim.pantry.used("frio"), sim.pantry.capacity("frio"), "kg/l")
	_gauge(row, "Armario" if ui.at_bar() else "Almacén seco", sim.pantry.used("seco"), sim.pantry.capacity("seco"), "kg")
	_gauge(row, "Vitrina" if ui.at_bar() else "Platos hechos", sim.prepared.total(), sim.prepared.capacity(), "raciones")
	for kind in KIND_NAMES:
		if sim.pantry.used_when_full(kind) > sim.pantry.capacity(kind) + 0.5:
			ui._line("%s: lo que quieres tener (%d kg) no cabe (%d kg). Compra menos o amplía." % [KIND_NAMES[kind],
					ceili(sim.pantry.used_when_full(kind)), floori(sim.pantry.capacity(kind))], 20, ComputerScreen.WARN)


func _gauge(parent: Container, title: String, used: float, capacity: float, unit: String) -> void:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(box)
	box.add_child(ui._label(title, 22, ComputerScreen.TEXT, false))
	var ratio := used / maxf(capacity, 0.001)
	var color := ComputerScreen.BAD if ratio > 1.0 else (ComputerScreen.WARN if ratio > 0.85 else ComputerScreen.GOOD)
	var bar := ui._bar(used, maxf(capacity, 0.001), color, 0)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(bar)
	box.add_child(ui._label("%d de %d %s" % [roundi(used), roundi(capacity), unit], 18, ComputerScreen.DIM, false))


# --- Cuánto comprar e inventario ---------------------------------------------------------------

func _portions_card() -> void:
	var sim := Game.sim
	ui._card("Cuánto compras", "Las cantidades cambian con la carta y las raciones. Pulsa «Fijar» o ajusta con − y + para mantener una cantidad. «Usar carta» recupera el cálculo automático.", "coins")
	var row := ui._row()
	row.add_child(ui._fixed_label("Raciones por plato", 24, ComputerScreen.TEXT, 320))
	row.add_child(ui._stepper("%d raciones" % sim.portions, 260,
			func():
				sim.set_portions(sim.portions - 5)
				ui._show("pedidos"),
			func():
				sim.set_portions(sim.portions + 5)
				ui._show("pedidos"), not sim.menu.is_empty()))


## Todo lo que hay o se compra: también lo que ha sobrado de platos que ya no están en la carta.
func _inventory_card() -> void:
	var sim := Game.sim
	ui._card("Inventario", "Todos tus productos: lo que tienes ahora, lo que aguanta y lo que quieres tener después de cada pedido.", "box")
	var ids: Array = sim.stock_targets.keys()
	for id in sim.inventory.stock:
		if not ids.has(id) and sim.inventory.amount(id) > 0.001:
			ids.append(id)
	if ids.is_empty():
		ui._line("Aún no hay nada: añade platos en «Carta y precios» y aquí saldrán los productos que necesitas.", 22, ComputerScreen.WARN)
		return
	var head := ui._row()
	for col in COLUMNS:
		head.add_child(ui._fixed_label(col[0], 18, ComputerScreen.FAINT, col[1]))
	for kind in KIND_NAMES:
		var mine := ids.filter(func(id: String): return sim.pantry.storage_kind(id) == kind)
		if mine.is_empty():
			continue
		ui._line(KIND_NAMES[kind], 19, ComputerScreen.ACCENT)
		for id in mine:
			_stock_row(id)


func _stock_row(id: String) -> void:
	var sim := Game.sim
	var ing: Dictionary = sim.ingredients[id]
	var bought := sim.stock_targets.has(id)
	var target := float(sim.stock_targets.get(id, 0.0))
	var have := sim.inventory.amount(id)
	var low := target > 0.0 and have < 0.4 * target
	var row := ui._row()
	var name := VBoxContainer.new()
	name.custom_minimum_size = Vector2(COLUMNS[0][1], 0)
	name.add_theme_constant_override("separation", 0)
	name.add_child(ui._label(ing["nombre"], 22, ComputerScreen.TEXT, false))
	var users := sim.dishes_using(id)
	var note := ui._label(("para: " + ", ".join(users)) if not users.is_empty() else ("para quien espera mesa" if id == "bebidas" else "ya no lo usa ningún plato"), 16, ComputerScreen.FAINT, false)
	note.clip_text = true
	note.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name.add_child(note)
	row.add_child(name)
	var have_box := HBoxContainer.new()
	have_box.custom_minimum_size = Vector2(COLUMNS[1][1], 0)
	have_box.add_child(ui._bar(have, maxf(maxf(target, have), 0.001), ComputerScreen.WARN if low else ComputerScreen.GOOD, 110))
	have_box.add_child(ui._fixed_label("%s %s" % [ComputerScreen._amount(have), ing["unidad"]], 22, ComputerScreen.WARN if low else ComputerScreen.MUTED, 110))
	row.add_child(have_box)
	var days := sim.pantry.days_left(id)
	var color := ComputerScreen.DIM
	var text := "—"
	if days == 1:
		text = "esta noche"
		color = ComputerScreen.BAD
	elif days > 60:
		text = "no caduca pronto"
	elif days > 1:
		text = "en %d días" % days
		color = ComputerScreen.WARN if days == 2 else ComputerScreen.DIM
	row.add_child(ui._fixed_label(text, 20, color, COLUMNS[2][1]))
	if bought:
		var step := sim.stock_step(id)
		if target >= 4.0 * step:
			step *= 2.0
		row.add_child(ui._stepper("%s %s" % [ComputerScreen._amount(target), ing["unidad"]], COLUMNS[3][1],
				func():
					sim.set_stock_target(id, target - step)
					ui._show("pedidos"),
				func():
					sim.set_stock_target(id, target + step)
					ui._show("pedidos")))
	else:
		row.add_child(ui._fixed_label("ya no se compra", 20, ComputerScreen.FAINT, COLUMNS[3][1]))
	if bought and id != "bebidas":
		var fixed := sim.fixed_stock_targets.has(id)
		row.add_child(ui._button("Usar carta" if fixed else "Fijar", "secundario" if fixed else "plano", func():
			if fixed:
				sim.reset_stock_target(id)
			else:
				sim.set_stock_target(id, target)
			ui._show("pedidos"), Vector2(COLUMNS[4][1], 52), 19))
	else:
		row.add_child(ui._fixed_label("Fijo" if bought else "—", 18, ComputerScreen.DIM, COLUMNS[4][1]))
	row.add_child(ui._fixed_label("%s €/%s" % [ComputerScreen._euros(sim.suppliers.price_of(id)), ing["unidad"]], 18, ComputerScreen.DIM, 0))
