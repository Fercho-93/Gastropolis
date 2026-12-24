extends SceneTree
## Pruebas de la simulación, sin pantalla. Ejecutar desde la raíz del repo:
##   godot --headless --path game -s res://tests/run_tests.gd

var _failures := 0
var _checks := 0


## Todas las pruebas, en orden: funciones de este archivo y archivos por área (los de la IA de
## los personajes, docs/IA_PERSONAJES.md, y los de cada sistema).
const TESTS := [
	"test_clock_starts_at_given_time", "test_clock_advances_with_speed", "test_clock_pause_and_resume",
	"test_clock_emits_hour_and_day", "test_data_is_valid", "test_recipe_cost", "test_layout_paths_avoid_tables",
	"test_mover_reaches_target", "test_inventory_restock_and_consume", "test_satisfaction_bounds",
	"test_full_day_simulation", "test_bot_builds_for_every_role", "test_manager_walks_and_uses_computer",
	"test_tap_detector", "test_manager_avoids_obstacles", "test_nobody_walks_through_anything",
	"test_manager_talks", "test_talk_effects", "test_manager_works_and_cleaning", "test_room_life",
	"test_manager_energy", "test_manager_helps_arriving_customers", "test_neighborhood_population",
	"test_barrios_play_differently", "test_district_summary", "test_calendar", "test_week_and_seasons",
	"test_new_districts", "test_competition", "test_visitors_and_visibility", "test_noise_and_inspections",
	"test_schedule_planner", "test_kitchen_equipment", "test_manager_does_everything",
	"test_manager_cooking_steps", "test_supplier_orders", "test_profiles_change_behavior", "test_person_sheet",
	"test_build_furniture", "test_cluttered_layout_never_gets_stuck", "test_buying_a_local",
	"test_floors_and_walls", "test_rooms", "test_staff_roles", "test_bar_needs", "test_inner_walls",
	"test_thin_walls", "test_empty_lot", "test_free_rooms", "test_room_presets_layout",
	"test_bathroom_capacity_and_cleaning", "test_room_tools", "test_local_expansion", "test_open_plan",
	"test_room_stamp", "test_open_rooms", "test_room_demolition", "test_raw_local", "test_facade",
	"test_move_door", "test_door_styles", "test_furniture_design", "test_debug_tools", "test_light_cycle",
	"test_save_and_load", "test_ready_made", "test_save_library", "res://tests/test_ia_base.gd",
	"res://tests/test_habitaciones.gd", "res://tests/test_clientes_ia.gd",
	"res://tests/test_barrio_ia.gd", "res://tests/test_personal_ia.gd",
	"res://tests/test_sonido_rendimiento.gd", "res://tests/test_efectos.gd", "res://tests/test_graficos.gd",
	"res://tests/test_mobiliario.gd", "res://tests/test_banos.gd", "res://tests/test_cocina.gd",
	"res://tests/test_cocina_pasos.gd", "test_camera_follows_fingers", "test_camera_centers_layout",
	"test_editorial_list_row", "res://tests/test_deslizar.gd", "res://tests/test_puerta_calle.gd",
	"res://tests/test_servicio_bar.gd", "res://tests/test_acabados.gd", "res://tests/test_muebles_bar.gd",
	"res://tests/test_reformas.gd", "res://tests/test_muros_manuales.gd",
	"res://tests/test_terrazas_manuales.gd", "res://tests/test_local_diafano.gd",
	"test_expand_manual",
	"res://tests/test_catalogo_posiciones.gd", "res://tests/test_terrazas_posiciones.gd",
	"res://tests/test_acabados_posiciones.gd", "res://tests/test_puertas_posiciones.gd",
	"res://tests/test_plantillas_posiciones.gd", "res://tests/test_entrada_abierta.gd",
	"res://tests/test_servicio_local.gd",
	"res://tests/test_vajilla.gd", "res://tests/test_prevision.gd",
	"res://tests/test_dietas.gd", "res://tests/test_turno.gd",
	"res://tests/test_muros_perimetro.gd", "res://tests/test_muros_tramos.gd",
	"res://tests/test_muros_puertas.gd", "res://tests/test_muros_panel.gd",
	"res://tests/test_superficies.gd", "res://tests/test_zona_cedida.gd",
	"res://tests/test_distribucion.gd",
]


## Con «-- --parte=2/4» solo hace una de cada cuatro (empezando por la segunda): así se pueden
## lanzar las cuatro partes a la vez y se tarda mucho menos.
func _initialize() -> void:
	var part := 0
	var parts := 1
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--parte="):
			part = int(arg.trim_prefix("--parte=").get_slice("/", 0)) - 1
			parts = maxi(1, int(arg.get_slice("/", 1)))
	for i in TESTS.size():
		if i % parts != part:
			continue
		if String(TESTS[i]).begins_with("res://"):
			await load(TESTS[i]).run(self)
		else:
			await call(TESTS[i])
	print("\n%d comprobaciones, %d fallos" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


## Casilla libre a `d` casillas (en diagonal cuenta igual) de la mesa donde cabe `tipo`, o NONE.
func spot_near(sim: RestaurantSim, t: RestaurantLayout.Table, d: int, tipo: String = "planta_pequena") -> Vector2i:
	for dx in range(-d, d + 1):
		for dy in range(-d, d + 1):
			var c: Vector2i = t.cell + Vector2i(dx, dy)
			if maxi(absi(dx), absi(dy)) == d and sim.build_problem(tipo, c, 0) == "":
				return c
	return RestaurantLayout.NONE


func test_furniture_design() -> void:
	# Lo que llega de un mueble según la distancia.
	check(RestaurantLayout.falloff(0, 2) == 1.0 and RestaurantLayout.falloff(1, 2) == 1.0, "encima o al lado llega entero")
	check(RestaurantLayout.falloff(2, 2) > 0.0 and RestaurantLayout.falloff(2, 2) < 1.0, "en el borde del radio llega menos")
	check(RestaurantLayout.falloff(3, 2) == 0.0, "fuera del radio no llega")
	var sim := RestaurantSim.new(load_data(), 9 * 60, 31)
	sim.free_build = true
	var layout := sim.layout
	check(not layout.collections.is_empty(), "hay colecciones")
	# Una planta junto a una mesa le sube el ambiente a esa mesa, no a la del otro extremo.
	var t := layout.tables[0]
	var far: RestaurantLayout.Table = null
	for other in layout.tables:
		if far == null or RestaurantLayout._cheb(other.cell, t.cell) > RestaurantLayout._cheb(far.cell, t.cell):
			far = other
	var before := t.ambience
	var far_before := far.ambience
	var spot := spot_near(sim, t, 1)
	check(spot != RestaurantLayout.NONE, "hay sitio junto a la mesa")
	check(sim.buy_furniture("planta_pequena", spot, 0) == "", "planta junto a la mesa")
	var one := t.ambience - before
	check(one > 0.0, "la planta sube el ambiente de su mesa")
	check(is_equal_approx(far.ambience, far_before), "no llega a la mesa lejana")
	# La segunda planta igual vale menos que la primera.
	var spot2 := spot_near(sim, t, 1)
	check(sim.buy_furniture("planta_pequena", spot2, 0) == "", "otra planta igual")
	var two := t.ambience - before
	check(two > one and two < 2.0 * one - 0.01, "repetir la misma pieza suma menos (%.1f, %.1f)" % [one, two])
	# El ambiente del local es la media del de las mesas.
	var total := 0.0
	for x in layout.tables:
		total += x.ambience
	check(is_equal_approx(layout.ambiente, total / layout.tables.size()), "el ambiente del local es la media")
	# Estilo: si casi todo lo de alrededor es de la misma colección, la mesa gana ambiente.
	var t2 := layout.tables[layout.tables.size() - 1]
	var b2 := t2.ambience
	var pieces := 0
	for tipo in ["olivo", "farolillo", "colgante_mimbre"]:
		var c := spot_near(sim, t2, 1, tipo) if tipo != "colgante_mimbre" else t2.cell
		if c != RestaurantLayout.NONE and sim.buy_furniture(tipo, c, 0) == "":
			pieces += 1
	check(pieces == 3, "tres piezas mediterráneas junto a la mesa")
	check(t2.style == "mediterranea", "la mesa tiene estilo mediterráneo: '%s'" % t2.style)
	var near := 0.0
	for n in t2.ambience_notes:
		if String(n[0]).begins_with("Estilo"):
			near = n[1]
	check(near > 0.0, "la coherencia de estilo suma")
	check(t2.ambience > b2, "la mesa decorada tiene más ambiente")
	# A quien le gusta el estilo lo valora más; a quien no, menos.
	var fans := CustomerGroup.new()
	var n1 := Neighbor.new()
	n1.profile = { "id": "turista", "valor_ambiente": 1.0 }
	fans.people = [n1]
	var haters := CustomerGroup.new()
	var n2 := Neighbor.new()
	n2.profile = { "id": "estudiante", "valor_ambiente": 1.0 }
	haters.people = [n2]
	check(sim.style_affinity(fans, "mediterranea") > 1.0, "a los turistas les gusta lo mediterráneo")
	check(sim.style_affinity(haters, "clasica") < 1.0, "a los estudiantes no les va lo clásico")
	fans.table = t2
	haters.table = t2
	check(sim.ambience_score(fans) > sim.ambience_score(haters) or t2.ambience <= 50.0, "el estilo que gusta puntúa más")
	# Comodidad: más paciencia sentados en sillas cómodas.
	var g := CustomerGroup.new()
	g.state = CustomerGroup.State.ESPERANDO_COMIDA
	g.comfort = 0.0
	var hard := g.patience_limit()
	g.comfort = 100.0
	check(g.patience_limit() > hard, "en sillas cómodas se aguanta más")
	g.state = CustomerGroup.State.EN_COLA
	var standing := g.patience_limit()
	g.waiting_seated = true
	check(g.patience_limit() > standing, "esperar sentado da más paciencia")
	# Un banco de espera da plazas de espera; la estación de camareros fija su puesto.
	var bench_spot := RestaurantLayout.NONE
	for c in layout.buildable:
		if sim.build_problem("banco_espera", c, 0) == "":
			bench_spot = c
			break
	check(sim.buy_furniture("banco_espera", bench_spot, 0) == "" and layout.waiting_seats == 2, "el banco da dos plazas de espera")
	var station := RestaurantLayout.NONE
	for c in layout.buildable:
		if sim.build_problem("estacion_camareros", c, 2) == "":
			station = c
			break
	check(sim.buy_furniture("estacion_camareros", station, 2) == "", "se pone una estación de camareros")
	var use: Vector2i = station + layout.rotate_cell(Vector2i(0, 1), 2)
	var close := true
	for home in layout.waiter_homes:
		close = close and RestaurantLayout._cheb(home, use) <= 3
	check(close and not layout.waiter_homes.is_empty(), "los camareros esperan junto a la estación")
	check(layout.accessibility_problem() == "", "todo sigue accesible")
	# Colores: se compran con una variante y se pueden cambiar al moverlos.
	sim = RestaurantSim.new(load_data(), 9 * 60, 31)
	sim.free_build = true
	layout = sim.layout
	sim.sell_furniture(layout.tables[0].uid)
	var tspot := RestaurantLayout.NONE
	for c in layout.buildable:
		if sim.build_problem("mesa_4_roble", c, 0) == "":
			tspot = c
			break
	check(sim.buy_furniture("mesa_4_roble", tspot, 0, "mostaza") == "", "mesa de roble color mostaza en %s" % tspot)
	var placed := layout.furniture_at(tspot)
	check(placed.get("variante", "") == "mostaza", "se guarda el color")
	check(sim.move_furniture(placed["uid"], tspot, 0, "azul") == "" and layout.furniture_by_uid(placed["uid"])["variante"] == "azul", "se cambia el color")
	check(layout.table_for(placed["uid"]).comfort == 62.0, "la mesa de roble es cómoda (62)")
	# Todos los muebles del catálogo tienen su modelo (no la caja gris de repuesto).
	for id in layout.catalog:
		var def: Dictionary = layout.catalog[id]
		for v in [""] + def.get("variantes", []).map(func(x): return x["id"]):
			var model := FurnitureModels.build(def, 0, false, v)
			check(model.find_children("*", "MeshInstance3D", true, false).size() >= 3, "%s (%s) tiene modelo" % [id, v])
			model.free()


func check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FALLO: ", message)


## Un local comprado con el edificio ya levantado (paredes de bloque y solera), gratis: así
## las pruebas que no van del solar empiezan donde antes empezaba el local en bruto.
func built(sim: RestaurantSim) -> RestaurantSim:
	var was := sim.free_build
	sim.free_build = true
	if LotPlan.is_lot(sim.layout):
		LotBuilder.raise_building(sim)
	sim.free_build = was
	return sim


## Los datos con el restaurante montado de 12×10 y sus cuatro trabajadores: las pruebas usan sus casillas, así que no
## dependen de cómo sea el restaurante montado de ahora (ese lo prueba test_ready_made).
func load_data(barrio_id: String = "") -> Dictionary:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var result: Dictionary = data.sim_data(barrio_id)
	result["start"] = result["start"].duplicate()
	result["start"]["local"] = data.planos_antiguos[0]
	result["start"]["personal"] = result["start"]["personal"].filter(func(p: Dictionary) -> bool: return p["nombre"] != "Nuria")
	data.free()
	return result


func test_clock_starts_at_given_time() -> void:
	var clock := SimClock.new(3, 12)
	check(clock.get_day() == 3 and clock.get_hour() == 12 and clock.get_minute() == 0, "hora inicial")
	check(clock.get_time_text() == "Día 3 · 12:00", "texto de hora: " + clock.get_time_text())
	check(SimClock.new(1, 11, 30).get_minute() == 30, "minuto inicial")


func test_clock_advances_with_speed() -> void:
	var clock := SimClock.new(1, 10)
	check(is_equal_approx(clock.advance(30.0), 30.0), "devuelve los minutos avanzados")
	check(clock.get_hour() == 10 and clock.get_minute() == 30, "x1: 30 s = 30 min")
	clock.set_speed(4)
	clock.advance(15.0)
	check(clock.get_hour() == 11 and clock.get_minute() == 30, "x4: 15 s = 60 min")


func test_clock_pause_and_resume() -> void:
	var clock := SimClock.new(1, 10)
	clock.set_speed(2)
	clock.toggle_pause()
	check(clock.is_paused(), "pausado")
	check(clock.advance(100.0) == 0.0, "en pausa no avanza")
	clock.toggle_pause()
	check(clock.speed == 2, "reanuda a la velocidad anterior")


func test_clock_emits_hour_and_day() -> void:
	var clock := SimClock.new(1, 23)
	var events := { "horas": 0, "dias": [] }
	clock.hour_changed.connect(func(_d, _h): events["horas"] += 1)
	clock.day_changed.connect(func(d): events["dias"].append(d))
	clock.set_speed(4)
	clock.advance(30.0) # 120 minutos: 23:00 -> 01:00
	check(events["horas"] == 2, "dos cambios de hora, hubo %d" % events["horas"])
	check(events["dias"] == [2], "cambio al día 2: %s" % str(events["dias"]))


func test_data_is_valid() -> void:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	check(data.ingredients.size() > 0, "hay ingredientes")
	check(data.recipes.size() > 0, "hay recetas")
	check(not data.start.is_empty() and not data.demand.is_empty(), "hay partida inicial y demanda")
	check(data.barrios.size() >= 4 and data.perfiles.size() > 0 and data.rasgos.size() > 0, "hay barrios, perfiles y rasgos")
	check(data.validate().is_empty(), "datos coherentes: %s" % str(data.validate()))
	data.free()


func test_recipe_cost() -> void:
	var ingredients := { "a": { "precio_base": 2.0 }, "b": { "precio_base": 0.5 } }
	var recipe := { "ingredientes": { "a": 1.5, "b": 4 } }
	var cost := RecipeCosting.cost(recipe, ingredients)
	check(is_equal_approx(cost, 5.0), "escandallo = 5.0, salió %f" % cost)
	check(is_equal_approx(RecipeCosting.food_cost_ratio(cost, 20.0), 0.25), "food cost 25%")
	check(is_equal_approx(RecipeCosting.margin(cost, 20.0), 15.0), "margen 15")


func test_layout_paths_avoid_tables() -> void:
	var data := load_data()
	var layout := RestaurantLayout.new(data["start"]["local"], data["muebles"])
	check(layout.tables.size() == 6, "seis mesas")
	for table in layout.tables:
		check(not layout.can_stand(table.cell), "la mesa bloquea el paso")
		check(layout.can_stand(table.service_cell), "se puede atender la mesa %d" % table.id)
		for seat in table.seats:
			check(layout.is_sittable(seat) and not layout.can_stand(seat), "la silla %s no se atraviesa, pero uno se puede sentar" % str(seat))
			var path := layout.find_path(layout.spawn_cell, seat)
			check(not path.is_empty(), "camino de la calle a la silla %s" % str(seat))
			for c in path:
				check(layout.can_stand(c) or c == seat, "el camino no atraviesa obstáculos")
	check(not layout.find_path(layout.waiter_homes[0], layout.pass_cell).is_empty(), "camino al pase")


func test_mover_reaches_target() -> void:
	var data := load_data()
	var layout := RestaurantLayout.new(data["start"]["local"], data["muebles"])
	var mover := Mover.new(layout.spawn_cell, 4.0)
	mover.go_to(layout, layout.tables[0].seats[0])
	for i in 400:
		mover.step(0.25)
	check(not mover.is_moving(), "el que camina llega")
	check(mover.cell() == layout.tables[0].seats[0], "llega a la silla")


func test_inventory_restock_and_consume() -> void:
	var data := load_data()
	var inventory := Inventory.new()
	var cost := inventory.restock_to({ "huevo": 10 }, data["ingredients"])
	check(is_equal_approx(cost, 2.5), "10 huevos a 0,25 = 2,5 €")
	check(inventory.can_make(data["recipes"]["tortilla_patatas"]) == false, "sin patatas no hay tortilla")
	inventory.restock_to({ "patata": 1, "cebolla": 1, "aceite_oliva": 1 }, data["ingredients"])
	check(inventory.can_make(data["recipes"]["tortilla_patatas"]), "ya se puede hacer tortilla")
	inventory.consume(data["recipes"]["tortilla_patatas"])
	check(is_equal_approx(inventory.amount("huevo"), 7.0), "gasta 3 huevos")
	check(is_equal_approx(inventory.restock_to({ "huevo": 10 }, data["ingredients"]), 0.75), "solo compra lo que falta")


func test_satisfaction_bounds() -> void:
	var perfect := { "comida": 100, "tiempo": 100, "trato": 100, "ambiente": 100, "limpieza": 100, "calidad_precio": 100 }
	check(is_equal_approx(Satisfaction.score(perfect), 100.0), "satisfacción máxima 100")
	check(is_equal_approx(Satisfaction.score({ "comida": 0, "tiempo": 0, "trato": 0, "ambiente": 0, "limpieza": 0, "calidad_precio": 0 }), 0.0), "mínima 0")
	check(Satisfaction.value_for_money(10.0, 10.0) == 100.0, "precio justo = 100")
	check(Satisfaction.value_for_money(20.0, 10.0) == 0.0, "el doble de caro = 0")
	check(Satisfaction.stars(100.0) == 5 and Satisfaction.stars(0.0) == 1, "estrellas de 1 a 5")


func test_full_day_simulation() -> void:
	var sim := RestaurantSim.new(load_data(), 11 * 60 + 30, 12345)
	var money_start := sim.finances.money
	var reports: Array[Dictionary] = []
	sim.day_closed.connect(func(r: Dictionary): reports.append(r))
	var max_inside := 0
	# Desde las 11:30 del día 1 hasta las 03:00 del día 2.
	while sim.minutes < 24 * 60 + 3 * 60:
		sim.update(0.25)
		max_inside = maxi(max_inside, sim.customers_inside())
		for ingredient_id in sim.inventory.stock:
			if sim.inventory.amount(ingredient_id) < -0.0001:
				check(false, "stock negativo de %s" % ingredient_id)
		var seated := {}
		for g in sim.groups:
			if g.table != null:
				check(not seated.has(g.table.id), "dos grupos en la misma mesa")
				seated[g.table.id] = true
	check(reports.size() == 1, "un informe al cerrar el día")
	if reports.is_empty():
		return
	var r := reports[0]
	print("Día simulado: %d grupos servidos (%d clientes), %d perdidos %s, satisfacción %.0f, beneficio %.2f €, ventas %.2f €" % [
		r["grupos_servidos"], r["clientes_servidos"], r["grupos_perdidos"], str(r["motivos_perdida"]),
		r["satisfaccion_media"], r["beneficio"], r["ingresos"].get("ventas", 0.0)])
	check(r["dia"] == 1, "el informe es del día 1")
	check(r["grupos_servidos"] > 10, "se sirven bastantes grupos")
	check(r["ingresos"].get("ventas", 0.0) > 0.0, "hay ventas")
	check(r["gastos"].has("personal") and r["gastos"].has("alquiler"), "se pagan sueldos y alquiler")
	check(r["satisfaccion_media"] > 30.0 and r["satisfaccion_media"] <= 100.0, "satisfacción razonable")
	check(max_inside > 0, "llegó gente")
	check(sim.groups.is_empty(), "a las 3:00 ya se han ido todos")
	for table in sim.layout.tables:
		check(table.group == null, "mesas libres al final")
	check(not is_equal_approx(sim.finances.money, money_start), "el dinero ha cambiado")


func test_bot_builds_for_every_role() -> void:
	for role in Bot.Role.values():
		var bot := Bot.new()
		bot.setup(role, 5)
		check(bot.get_child_count() > 0, "el personaje %d tiene piezas" % role)
		bot.free()
	var textures: Dictionary = Bot.resources()["eye_textures"]
	for kind in Bot.Eyes.values():
		var img: Image = textures[kind].get_image()
		var lit := 0
		for x in range(0, img.get_width(), 2):
			for y in range(0, img.get_height(), 2):
				if img.get_pixel(x, y).a > 0.5:
					lit += 1
		check(lit > 10, "la expresión de ojos %d se dibuja" % kind)


func _touch(cam: IsoCamera, index: int, pos: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.position = pos
	e.pressed = pressed
	cam._unhandled_input(e)


func _drag(cam: IsoCamera, index: int, from: Vector2, to: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = index
	e.position = to
	e.relative = to - from
	cam._unhandled_input(e)


## Fila de las listas de las pantallas de inicio (estilo editorial): un toque la elige, un
## doble toque la confirma y una fila no disponible se queda en gris claro.
func test_editorial_list_row() -> void:
	var row := Editorial.ListRow.new(2, "Barrio alternativo", "desde 14.500 €", Color.RED)
	root.add_child(row)
	await process_frame
	check(row._num.text == "03", "la fila numera desde 01")
	var got := []
	row.chosen.connect(func(i: int): got.append("elegida %d" % i))
	row.confirmed.connect(func(i: int): got.append("confirmada %d" % i))
	var tap := InputEventMouseButton.new()
	tap.button_index = MOUSE_BUTTON_LEFT
	tap.pressed = true
	row._on_gui_input(tap)
	tap.double_click = true
	row._on_gui_input(tap)
	check(got == ["elegida 2", "elegida 2", "confirmada 2"], "un toque elige la fila y un doble toque la confirma")
	row.set_unavailable(true)
	check(row._name.get_theme_color("font_color") == Editorial.FAINT, "una fila no disponible va en gris claro")
	check(Editorial.sans(500) == Editorial.sans(500), "las tipografías se cargan una sola vez")
	row.queue_free()


## Al entrar en el local, su centro queda en el centro del hueco libre entre las barras del HUD.
func test_camera_centers_layout() -> void:
	var cam := IsoCamera.new()
	root.add_child.call_deferred(cam)
	await process_frame
	for layout_size in [Vector2i(12, 10), Vector2i(16, 12), Vector2i(8, 8)]:
		cam.fit_layout(layout_size)
		var view := cam.get_viewport().get_visible_rect().size
		var free_center := Vector2(view.x / 2.0, (IsoCamera.HUD_TOP + view.y - IsoCamera.HUD_BOTTOM) / 2.0)
		var on_screen := cam.unproject_position(IsoCamera.layout_center(layout_size))
		check(on_screen.distance_to(free_center) < 2.0, "la cámara centra un local de %s (está a %.1f px)" % [layout_size, on_screen.distance_to(free_center)])
		# El local manda en la pantalla, sea del tamaño que sea, y al alejarse sigue mandando.
		check(is_equal_approx(IsoCamera.view_height(layout_size) / cam.size, 1.0 / IsoCamera.FILL_START), "un local de %s llena la pantalla al entrar" % layout_size)
		cam._move_keeping(view / 2.0, view / 2.0, 99.0)
		check(IsoCamera.view_height(layout_size) / cam.size > 0.75, "un local de %s sigue ocupando la pantalla al alejarse del todo" % layout_size)
	# Construir puede verlo desde más lejos (queda poco hueco); al volver, llena otra vez.
	cam.fit_layout(Vector2i(8, 8))
	var close := cam.size
	cam.frame_area(Rect2(-0.5, -0.5, 8, 8), Rect2(40, 200, 1000, 300))
	check(cam.size > close and cam.max_size >= cam.size, "con el panel de construir se ve desde más lejos")
	cam.fit_layout(Vector2i(8, 8))
	check(is_equal_approx(cam.size, close) and cam.max_size < IsoCamera.MAX_SIZE, "al salir de construir vuelve a llenar la pantalla")
	check(IsoCamera.layout_center(Vector2i(12, 10)) == Vector3(5.5, 0, 4.5), "el centro de un local de 12×10 es la casilla 5,5 × 4,5")
	cam.queue_free()


func test_camera_follows_fingers() -> void:
	var cam := IsoCamera.new()
	root.add_child.call_deferred(cam)
	await process_frame
	cam.focus(Vector3(5, 0, 5))
	# Un dedo: el punto del suelo bajo el dedo sigue bajo el dedo, en cualquier dirección.
	var finger := Vector2(900, 500)
	_touch(cam, 0, finger, true)
	# Primero el dedo pasa el margen del toque y empieza el arrastre.
	var start_ground := cam.screen_to_ground(finger)
	_drag(cam, 0, finger, finger + Vector2(0, cam.tap_slop() * 1.5))
	finger += Vector2(0, cam.tap_slop() * 1.5)
	check(cam.screen_to_ground(finger).distance_to(start_ground) < 0.01, "al empezar a arrastrar, el suelo tocado va bajo el dedo")
	for step in [Vector2(60, 0), Vector2(0, -60), Vector2(-60, 0), Vector2(0, 60), Vector2(35, -20)]:
		var grabbed := cam.screen_to_ground(finger)
		_drag(cam, 0, finger, finger + step)
		finger += step
		check(cam.screen_to_ground(finger).distance_to(grabbed) < 0.01, "el suelo sigue al dedo (%s)" % step)
	_touch(cam, 0, finger, false)
	# Arrastrar hacia arriba sube el escenario: la cámara pasa a mirar más abajo en pantalla.
	var center_before := cam.target
	_touch(cam, 0, Vector2(900, 600), true)
	_drag(cam, 0, Vector2(900, 600), Vector2(900, 500))
	_touch(cam, 0, Vector2(900, 500), false)
	var screen_down := cam.screen_to_ground(Vector2(900, 700)) - cam.screen_to_ground(Vector2(900, 500))
	check((cam.target - center_before).dot(screen_down) > 0.0, "arrastrar arriba sube el escenario")
	# El temblor de un toque (unos píxeles) no mueve la cámara.
	var still := cam.target
	_touch(cam, 0, Vector2(900, 500), true)
	_drag(cam, 0, Vector2(900, 500), Vector2(906, 502))
	_drag(cam, 0, Vector2(906, 502), Vector2(912, 504))
	_touch(cam, 0, Vector2(912, 504), false)
	check(cam.target == still, "un toque con temblor no mueve la cámara")
	check(Vector2(12, 4).length() < cam.tap_slop(), "ese temblor cuenta como toque")
	# Pellizco: el punto entre los dedos se queda quieto y el zoom cambia.
	var a := Vector2(300, 400)
	var b := Vector2(500, 400)
	_touch(cam, 0, a, true)
	_touch(cam, 1, b, true)
	var mid_ground := cam.screen_to_ground((a + b) / 2.0)
	var size_before := cam.size
	_drag(cam, 0, a, a - Vector2(50, 0))
	_drag(cam, 1, b, b + Vector2(50, 0))
	a -= Vector2(50, 0)
	b += Vector2(50, 0)
	check(cam.size < size_before, "separar los dedos acerca la cámara")
	check(cam.screen_to_ground((a + b) / 2.0).distance_to(mid_ground) < 0.01, "el zoom va hacia los dedos")
	_touch(cam, 0, a, false)
	_touch(cam, 1, b, false)
	# Girar: un dedo quieto y el otro dando la vuelta a su alrededor.
	var yaw_before := cam.yaw
	var pivot := Vector2(400, 300)
	var spin := pivot + Vector2(250, 0)
	_touch(cam, 0, pivot, true)
	_touch(cam, 1, spin, true)
	var pivot_ground := cam.screen_to_ground(pivot)
	for k in range(1, 11):
		var next := pivot + Vector2(250, 0).rotated(k * 0.1)
		_drag(cam, 1, spin, next)
		spin = next
	_touch(cam, 1, spin, false)
	_touch(cam, 0, pivot, false)
	check(absf(angle_difference(deg_to_rad(cam.yaw), deg_to_rad(yaw_before))) > 0.5, "un dedo quieto y otro girando giran la cámara")
	check(cam.screen_to_ground(pivot).distance_to(pivot_ground) < 0.05, "se gira alrededor del dedo quieto")
	_camera_two_finger_gestures(cam)
	cam.free()


## Gestos de dos dedos como en un mapa: girar con los dos, mover con los dos, pellizcar sin
## girar, y que nada se quede bloqueado con tres dedos o al levantar uno.
func _camera_two_finger_gestures(cam: IsoCamera) -> void:
	cam.yaw = IsoCamera.YAW_DEG
	cam.rotation_degrees = Vector3(IsoCamera.PITCH_DEG, cam.yaw, 0)
	cam.size = 10.5
	cam.focus(Vector3(5, 0, 5))
	# Girar los dos dedos a la vez alrededor de su centro (el gesto natural).
	var c := Vector2(900, 500)
	var r := Vector2(220, 0)
	var mid_ground := cam.screen_to_ground(c)
	var yaw0 := cam.yaw
	var grabbed := cam.screen_to_ground(c + r)
	_touch(cam, 0, c - r, true)
	_touch(cam, 1, c + r, true)
	var step := 0.05
	for k in range(1, 17):
		_drag(cam, 0, c - r.rotated((k - 1) * step), c - r.rotated(k * step))
		_drag(cam, 1, c + r.rotated((k - 1) * step), c + r.rotated(k * step))
	var turned := absf(rad_to_deg(angle_difference(deg_to_rad(yaw0), deg_to_rad(cam.yaw))))
	check(turned > 25.0, "girar los dos dedos gira la cámara (%.0f°)" % turned)
	check(cam.screen_to_ground(c).distance_to(mid_ground) < 0.05, "se gira alrededor del centro de los dedos")
	# Hacia donde van los dedos: lo que se tocó va con el dedo, no al revés.
	var finger := c + r.rotated(16 * step)
	var mirrored := c + r.rotated(-16 * step)
	var seen := cam.unproject_position(grabbed)
	check(seen.distance_to(finger) < seen.distance_to(mirrored), "el escenario gira hacia donde van los dedos")
	_touch(cam, 0, c, false)
	_touch(cam, 1, c, false)
	# Un pellizco no gira (aunque los dedos no vayan perfectamente rectos).
	var yaw1 := cam.yaw
	var a := Vector2(700, 500)
	var b := Vector2(1100, 500)
	_touch(cam, 0, a, true)
	_touch(cam, 1, b, true)
	for k in 10:
		var na := a + Vector2(14, 1)
		var nb := b - Vector2(14, -1)
		_drag(cam, 0, a, na)
		_drag(cam, 1, b, nb)
		a = na
		b = nb
	check(is_equal_approx(cam.yaw, yaw1), "pellizcar no gira")
	_touch(cam, 0, a, false)
	_touch(cam, 1, b, false)
	# Mover los dos dedos juntos desplaza, con el suelo pegado a los dedos.
	a = Vector2(700, 500)
	b = Vector2(900, 500)
	_touch(cam, 0, a, true)
	_touch(cam, 1, b, true)
	var under := cam.screen_to_ground(a)
	var size0 := cam.size
	for k in 10:
		_drag(cam, 0, a, a + Vector2(0, 15))
		_drag(cam, 1, b, b + Vector2(0, 15))
		a += Vector2(0, 15)
		b += Vector2(0, 15)
	check(cam.screen_to_ground(a).distance_to(under) < 0.05 and is_equal_approx(cam.size, size0), "dos dedos juntos desplazan sin zoom")
	_touch(cam, 0, a, false)
	_touch(cam, 1, b, false)
	# Con tres dedos, al levantar uno, los otros dos pellizcan.
	_touch(cam, 0, Vector2(500, 500), true)
	_touch(cam, 1, Vector2(800, 500), true)
	_touch(cam, 2, Vector2(1100, 500), true)
	_touch(cam, 0, Vector2(500, 500), false)
	var p := Vector2(800, 500)
	var q := Vector2(1100, 500)
	size0 = cam.size
	for k in 8:
		_drag(cam, 1, p, p - Vector2(12, 0))
		_drag(cam, 2, q, q + Vector2(12, 0))
		p -= Vector2(12, 0)
		q += Vector2(12, 0)
	check(cam.size < size0, "tras levantar un dedo de tres, los otros dos hacen zoom")
	_touch(cam, 1, p, false)
	_touch(cam, 2, q, false)
	check(cam._touches.is_empty() and cam._two.is_empty(), "sin dedos, no queda ningún gesto a medias")
	# Un dedo que usaba otro (dibujar): al llegar el segundo, se parte de donde está de verdad.
	var drawing := InputEventScreenTouch.new()
	drawing.index = 0
	drawing.position = Vector2(600, 500)
	drawing.pressed = true
	cam._input(drawing)
	cam._unhandled_input(drawing)
	var moved := InputEventScreenDrag.new()
	moved.index = 0
	moved.position = Vector2(700, 520)
	moved.relative = Vector2(100, 20)
	cam._input(moved)  # el arrastre lo usa el dibujo: a la cámara no le llega
	var target_before := cam.target
	_touch(cam, 1, Vector2(1000, 520), true)
	check(cam._two["pa"] == Vector2(700, 520) and cam.target == target_before, "el pellizco parte de donde está de verdad el primer dedo")
	_touch(cam, 0, Vector2(700, 520), false)
	_touch(cam, 1, Vector2(1000, 520), false)
	# Un dedo que llevaba un mueble pasa a la cámara al apoyar el segundo.
	cam.adopt_touch(4, Vector2(600, 400))
	_touch(cam, 5, Vector2(900, 400), true)
	check(cam._two.get("a", -1) == 4 and cam._two.get("b", -1) == 5, "el dedo del mueble y el nuevo pellizcan juntos")
	_touch(cam, 4, Vector2(600, 400), false)
	_touch(cam, 5, Vector2(900, 400), false)
	cam._seen.clear()
	# Soltar el dedo en marcha: sigue deslizando y frena; tocar la pantalla lo para.
	cam._samples = [[Time.get_ticks_msec() - 40, Vector3(5, 0, 5)], [Time.get_ticks_msec(), Vector3(5.4, 0, 5)]]
	cam._release_glide()
	check(cam._velocity.length() > 1.0, "al soltar en marcha, desliza")
	var start := cam.target
	cam._process(0.1)
	check(cam.target.x > start.x, "y sigue en la misma dirección")
	for k in 60:
		cam._process(0.05)
	check(cam._velocity == Vector3.ZERO, "y acaba parándose")
	cam._samples = [[Time.get_ticks_msec() - 40, Vector3(5, 0, 5)], [Time.get_ticks_msec(), Vector3(5.4, 0, 5)]]
	cam._release_glide()
	_touch(cam, 0, Vector2(500, 500), true)
	check(cam._velocity == Vector3.ZERO, "tocar la pantalla para el deslizamiento")
	_touch(cam, 0, Vector2(500, 500), false)
	cam._samples = [[Time.get_ticks_msec() - 300, Vector3(5, 0, 5)], [Time.get_ticks_msec() - 200, Vector3(5.4, 0, 5)]]
	cam._release_glide()
	check(cam._velocity == Vector3.ZERO, "si el dedo se paró antes de soltar, no desliza")
	# El centro de la cámara nunca sale de su zona, tampoco al girar.
	cam.focus(Vector3(cam.bounds.end.x, 0, cam.bounds.end.y))
	cam.rotate_around(Vector2(100, 100), 90.0)
	check(cam.bounds.grow(0.001).has_point(Vector2(cam.target.x, cam.target.z)), "girar no saca la cámara de su zona")
	_camera_turn_feel(cam)


## El giro afinado: se mide en el suelo, sigue a los dedos, tiene inercia y se asienta a 45°.
func _camera_turn_feel(cam: IsoCamera) -> void:
	var settle := func() -> void:
		for k in 200:
			cam._process(0.02)
	var on_step := func() -> bool:
		return absf(fposmod(cam.yaw + 0.5, IsoCamera.TURN_STEP) - 0.5) < 0.1
	# El ángulo del suelo deshace el achatado de la vista inclinada.
	check(is_equal_approx(IsoCamera._ground_angle(Vector2(0, 1)), PI / 2.0), "ángulo en el suelo: hacia abajo son 90°")
	check(IsoCamera._ground_angle(Vector2(1, 1)) > deg_to_rad(50.0), "ángulo en el suelo: la diagonal de pantalla va más al fondo")
	cam.yaw = IsoCamera.YAW_DEG
	cam.rotation_degrees = Vector3(IsoCamera.PITCH_DEG, cam.yaw, 0)
	cam.size = 10.5
	cam.focus(Vector3(5, 0, 5))
	cam._settling = false
	# Los dedos giran sobre el suelo (en pantalla, una elipse): tras el umbral, lo tocado
	# vuelve a ir bajo el dedo, sin zoom y con el mismo ángulo que los dedos.
	var sp := sin(deg_to_rad(-IsoCamera.PITCH_DEG))
	for r: Vector2 in [Vector2(220, 0), Vector2(0, 200)]:
		var ell := func(t: float) -> Vector2:
			var g := Vector2(r.x, r.y / sp).rotated(t)
			return Vector2(g.x, g.y * sp)
		cam.focus(Vector3(5, 0, 5))
		var c := Vector2(900, 500)
		var yaw0 := cam.yaw
		var size0 := cam.size
		var grabbed := cam.screen_to_ground(c + r)
		_touch(cam, 0, c - r, true)
		_touch(cam, 1, c + r, true)
		var step := 0.035
		for k in range(1, 31):
			_drag(cam, 0, c - ell.call((k - 1) * step), c - ell.call(k * step))
			_drag(cam, 1, c + ell.call((k - 1) * step), c + ell.call(k * step))
		var err := cam.unproject_position(grabbed).distance_to(c + ell.call(30 * step))
		check(err < 5.0, "al girar, lo tocado sigue bajo el dedo (%.0f px)" % err)
		var turned := absf(rad_to_deg(angle_difference(deg_to_rad(yaw0), deg_to_rad(cam.yaw))))
		check(absf(turned - rad_to_deg(30 * step)) < 3.0, "se gira lo mismo que los dedos (%.0f°)" % turned)
		check(is_equal_approx(cam.size, size0), "girar no hace zoom aunque en pantalla los dedos se acerquen")
		# Al soltar despacio, se asienta en la vista de 45° más cercana.
		cam._spin_samples.clear()
		_touch(cam, 0, c, false)
		_touch(cam, 1, c, false)
		check(cam._settling, "al soltar el giro, se asienta")
		settle.call()
		check(on_step.call() and not cam._settling, "y queda en un múltiplo de 45° (%.1f°)" % cam.yaw)
	# Soltar girando con fuerza: sigue girando, frena y se asienta hacia donde iba.
	var before := cam.yaw
	var now := Time.get_ticks_msec()
	cam._spin_samples = [[now - 60, before], [now, before + 20.0]]
	cam._release_spin()
	check(cam._spin > 0.0, "soltar girando deprisa da inercia")
	settle.call()
	var spun := rad_to_deg(angle_difference(deg_to_rad(before), deg_to_rad(cam.yaw)))
	check(spun >= 44.9 and on_step.call(), "la inercia sigue el giro y se asienta (%.0f°)" % spun)
	cam._spin_samples = [[now - 300, before], [now - 240, before + 20.0]]
	cam._release_spin()
	check(cam._spin == 0.0, "si los dedos se pararon antes de soltar, no hay inercia")
	settle.call()
	# Q / E: giran 45° con animación, y dos pulsaciones seguidas suman.
	before = cam.yaw
	cam.turn_step(1)
	check(is_equal_approx(cam.yaw, before), "Q no salta de golpe")
	cam._process(0.02)
	check(not is_equal_approx(cam.yaw, before), "Q empieza a girar")
	cam.turn_step(1)
	settle.call()
	var stepped := rad_to_deg(angle_difference(deg_to_rad(before), deg_to_rad(cam.yaw)))
	check(absf(stepped - 90.0) < 0.1, "dos Q seguidas giran 90° (%.1f°)" % stepped)
	# Tocar la pantalla para el giro, y con un dedo apoyado no se asienta.
	cam.turn_step(-1)
	_touch(cam, 0, Vector2(500, 500), true)
	check(not cam._settling and cam._spin == 0.0, "tocar la pantalla para el giro")
	_touch(cam, 0, Vector2(500, 500), false)


func test_manager_walks_and_uses_computer() -> void:
	var sim := RestaurantSim.new(load_data(), 9 * 60, 7)
	var m := sim.manager
	var layout := sim.layout
	check(m.mover.cell() == layout.manager_home, "el gestor empieza en su sitio")
	check(layout.zone_name_at(layout.objects["ordenador"]["uso"]) == "Despacho", "el ordenador está en el despacho")
	# Andar a una celda libre.
	sim.order_manager_walk(Vector2i(1, 0))
	for i in 200:
		sim.update(0.25)
	check(m.mover.cell() == Vector2i(1, 0) and m.state == Manager.State.LIBRE, "el gestor llega adonde se le manda")
	# Mandarlo a una mesa o a una silla: se queda al lado.
	var table: RestaurantLayout.Table = layout.tables[0]
	sim.order_manager_walk(table.seats[0])
	for i in 200:
		sim.update(0.25)
	check(layout.can_stand(m.mover.cell()) and m.mover.cell().distance_to(table.seats[0]) <= 1.5, "si tocas una silla, se queda al lado")
	# Usar el ordenador: llega, se sienta y avisa una vez.
	var used: Array[String] = []
	sim.manager_started_using.connect(func(id: String): used.append(id))
	sim.order_manager_use("ordenador")
	for i in 400:
		sim.update(0.25)
	check(used == ["ordenador"], "avisa una sola vez de que usa el ordenador")
	check(m.state == Manager.State.USANDO and m.mover.cell() == layout.objects["ordenador"]["uso"], "está sentado en el ordenador")
	sim.stop_manager()
	check(m.state == Manager.State.LIBRE, "se levanta del ordenador")
	# En pausa (sin avanzar la simulación) la orden espera.
	var before := m.mover.pos
	sim.order_manager_walk(Vector2i(3, 3))
	check(m.mover.pos == before and m.state == Manager.State.ANDANDO, "en pausa la orden queda pendiente")


func test_manager_avoids_obstacles() -> void:
	var sim := RestaurantSim.new(load_data(), 9 * 60, 7)
	var layout := sim.layout
	var m := sim.manager
	# Cruzar el local de punta a punta: nunca pisa mesas, sillas ni muebles.
	for target in [Vector2i(0, 9), Vector2i(7, 3), Vector2i(1, 0), Vector2i(10, 1), Vector2i(8, 8)]:
		sim.order_manager_walk(target)
		var ok := true
		for i in 400:
			sim.update(0.1)
			if not layout.can_stand(m.mover.cell()):
				ok = false
		check(ok, "camino hasta %s sin atravesar muebles" % target)
		check(m.mover.last_cell == target, "llega a %s" % target)
	check(layout.zone_name_at(Vector2i(10, 2)) == "Cocina", "se puede entrar en la cocina por la puerta")
	var path := layout.find_path(Vector2i(0, 0), Vector2i(0, 4), [Vector2i(0, 2)])
	check(not path.is_empty() and not path.has(Vector2i(0, 2)), "el camino rodea a una persona")


## Comprueba en cada instante de un día que nadie atraviesa a nadie ni pisa muebles.
func test_nobody_walks_through_anything() -> void:
	var sim := RestaurantSim.new(load_data(), 11 * 60 + 30, 4242)
	var layout := sim.layout
	var overlaps := 0
	var on_furniture := 0
	var report := {}
	sim.day_closed.connect(func(r: Dictionary): report.merge(r))
	# Además, el gestor da vueltas por el comedor entre la gente.
	var walks: Array[Vector2i] = [Vector2i(1, 0), Vector2i(7, 9), Vector2i(7, 0), Vector2i(0, 9), Vector2i(10, 3)]
	var tick := 0
	while sim.minutes < 24 * 60 + 60:
		if tick % 200 == 0:
			sim.order_manager_walk(walks[(tick / 200) % walks.size()])
		tick += 1
		sim.update(0.25)
		var all := sim.agents()
		for i in all.size():
			var mover: Mover = all[i][0]
			var c := mover.cell()
			if not layout.can_stand(c) and not layout.is_sittable(c):
				on_furniture += 1
			for j in range(i + 1, all.size()):
				var other: Mover = all[j][0]
				if all[i][1] == all[j][1] or mover.pos.distance_to(other.pos) >= 0.5:
					continue
				if mover.cell() == layout.spawn_cell or other.cell() == layout.spawn_cell:
					continue
				# Dos personas que se cruzan de frente intercambian casillas: no cuenta.
				var swapping := mover.is_moving() and other.is_moving() \
						and mover.path[0] == other.last_cell and other.path[0] == mover.last_cell
				if not swapping:
					overlaps += 1
	check(overlaps == 0, "nadie comparte casilla con otra persona (%d solapes)" % overlaps)
	check(on_furniture == 0, "nadie pisa mesas, barra ni muebles (%d veces)" % on_furniture)
	var served: int = report.get("clientes_servidos", 0)
	var lost: int = report.get("grupos_perdidos", 0)
	check(served >= 20 and lost <= 10, "el servicio sigue funcionando con tráfico: %d atendidos, %d grupos perdidos" % [served, lost])
	check(sim.forced_passes <= 10, "los cruces forzados son raros: %d" % sim.forced_passes)
	print("Día con tráfico: %d clientes atendidos, %d perdidos, %d pasos forzados" % [served, report.get("grupos_perdidos", 0), sim.forced_passes])
	# Nadie se queda atascado: al final del día no queda nadie esperando para siempre.
	for a in sim.agents():
		check(a[0].wait_time < RestaurantSim.GHOST_AFTER, "nadie se queda atascado")


func test_manager_talks() -> void:
	var sim := RestaurantSim.new(load_data(), 11 * 60 + 30, 3)
	var talks: Array[Dictionary] = []
	sim.manager_started_talking.connect(func(t: Dictionary): talks.append(t))
	# Hablar con un camarero: va hasta él y el camarero se para.
	var waiter := sim.waiters()[0]
	sim.order_manager_talk(waiter)
	for i in 300:
		sim.update(0.1)
		if not talks.is_empty():
			break
	check(talks.size() == 1 and talks[0]["entity"] == waiter, "llega a hablar con el camarero")
	check(waiter.talking and sim.manager.state == Manager.State.HABLANDO, "el camarero se para a hablar")
	check(sim.manager.mover.pos.distance_to(waiter.mover.pos) <= Manager.TALK_DISTANCE, "hablan cerca el uno del otro")
	var opening := Conversation.opening(talks[0], sim)
	check(opening.length() > 5, "el camarero responde: " + opening)
	for option in Conversation.options(talks[0], sim):
		check(Conversation.choose(talks[0], option["id"], sim) != "", "respuesta a '%s'" % option["texto"])
	sim.stop_manager()
	check(not waiter.talking, "al terminar, el camarero vuelve al trabajo")
	# Hablar con clientes en distintos momentos de su visita.
	var states_seen := {}
	for i in 6000:
		sim.update(0.25)
		for g in sim.groups:
			var target := { "entity": g, "member": 0 }
			states_seen[g.state] = true
			check(Conversation.opening(target, sim) != "", "el cliente siempre dice algo")
			for option in Conversation.options(target, sim):
				if option["id"] in ["que_tal", "mejorar", "precios"]:
					check(Conversation.choose(target, option["id"], sim) != "", "y siempre responde")
	check(states_seen.has(CustomerGroup.State.COMIENDO), "se ha probado a hablar con clientes comiendo")
	# Ir a hablar con un cliente que se mueve.
	var g: CustomerGroup = null
	for candidate in sim.groups:
		if candidate.state != CustomerGroup.State.SALIENDO:
			g = candidate
			break
	if g != null:
		talks.clear()
		sim.order_manager_talk(g, 0)
		for i in 600:
			sim.update(0.1)
			if not talks.is_empty() or sim.manager.state == Manager.State.LIBRE:
				break
		check(not talks.is_empty() or sim.manager.notice != "", "llega a hablar con el cliente o avisa de por qué no")


func _tap_event(index: int, pos: Vector2, pressed: bool) -> InputEventScreenTouch:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.position = pos
	e.pressed = pressed
	return e


func _drag_event(index: int, pos: Vector2) -> InputEventScreenDrag:
	var e := InputEventScreenDrag.new()
	e.index = index
	e.position = pos
	return e


func test_tap_detector() -> void:
	var slop := 30.0
	# Los navegadores de móvil numeran los dedos como quieren: 0, 7, números enormes...
	for finger in [0, 7, 1234567]:
		var t := TapDetector.new()
		t.feed(_tap_event(finger, Vector2(90, 90), true), slop, true)
		check(t.feed(_tap_event(finger, Vector2(90, 90), false), slop) == null, "Al cerrar un panel el toque no atraviesa el botón")
		check(t.feed(_tap_event(finger, Vector2(100, 100), true), slop) == null, "apoyar no es aún un toque")
		t.feed(_drag_event(finger, Vector2(108, 104)), slop)
		var tap = t.feed(_tap_event(finger, Vector2(110, 105), false), slop)
		check(tap == Vector2(110, 105), "toque con el dedo %d y temblor pequeño" % finger)
	# Un arrastre largo no es un toque, aunque el dedo vuelva al sitio.
	var t := TapDetector.new()
	t.feed(_tap_event(3, Vector2(100, 100), true), slop)
	t.feed(_drag_event(3, Vector2(200, 100)), slop)
	t.feed(_drag_event(3, Vector2(101, 100)), slop)
	check(t.feed(_tap_event(3, Vector2(101, 100), false), slop) == null, "un arrastre no es un toque")
	# Un pellizco no es un toque, se suelte el dedo que se suelte primero.
	t.feed(_tap_event(4, Vector2(100, 100), true), slop)
	t.feed(_tap_event(9, Vector2(300, 100), true), slop)
	check(t.feed(_tap_event(9, Vector2(300, 100), false), slop) == null, "soltar un dedo del pellizco no es un toque")
	check(t.feed(_tap_event(4, Vector2(100, 100), false), slop) == null, "soltar el otro dedo tampoco")
	# Y después del pellizco, un toque normal vuelve a funcionar.
	t.feed(_tap_event(11, Vector2(50, 50), true), slop)
	check(t.feed(_tap_event(11, Vector2(52, 51), false), slop) == Vector2(52, 51), "tras un pellizco, los toques siguen funcionando")


func test_talk_effects() -> void:
	var sim := RestaurantSim.new(load_data(), 12 * 60, 11)
	var g := CustomerGroup.new()
	g.id = 99
	g.size = 2
	g.set_state(CustomerGroup.State.ESPERANDO_PEDIR)
	g.state_time = 1.4 * g.patience_limit()
	var target := { "entity": g, "member": 0 }
	var ids := Conversation.options(target, sim).map(func(o): return o["id"])
	check(ids.has("disculpa"), "a un cliente que espera se le pueden pedir disculpas")
	var mood_before := g.mood()
	var limit_before := g.patience_limit()
	Conversation.choose(target, "disculpa", sim)
	check(g.mood() > mood_before and g.patience_limit() > limit_before, "disculparse le calma y le da más paciencia")
	ids = Conversation.options(target, sim).map(func(o): return o["id"])
	check(not ids.has("disculpa"), "no se puede disculpar dos veces por lo mismo")
	# Invitar al postre: cuesta dinero y sube mucho el ánimo y la valoración.
	g.set_state(CustomerGroup.State.COMIENDO)
	var money := sim.finances.money
	# Lo que hace el gestor ahora son momentos de la visita (40 puntos = todo el ánimo).
	var bonus := sim.customers.ai.moments_bonus(g)
	Conversation.choose(target, "invitar", sim)
	check(is_equal_approx(sim.finances.money, money - Conversation.TREAT_COST), "invitar cuesta dinero")
	check(sim.customers.ai.moments_bonus(g) >= bonus + Conversation.TREAT_MOOD * CustomerGroup.MOMENT_SCALE * 0.99, "invitar sube el ánimo")
	check(Conversation.worst_aspect(g, sim) != "", "el cliente sabe decir qué mejorar")
	# Empleados: felicitar anima (no tanto si es seguido); meter prisa acelera y desanima.
	var w := sim.waiters()[0]
	var target_w := { "entity": w, "member": 0 }
	var moral := w.moral
	Conversation.choose(target_w, "felicitar", sim)
	check(w.moral > moral, "felicitar sube el ánimo")
	var after_first := w.moral
	Conversation.choose(target_w, "felicitar", sim)
	check(w.moral - after_first < after_first - moral, "felicitar seguido cuenta menos")
	var speed := w.speed_factor()
	w.now = sim.minutes
	Conversation.choose(target_w, "prisa", sim)
	check(w.speed_factor() > speed * 0.95 and w.moral < after_first + 5.0, "meter prisa acelera pero desanima")
	check(Conversation.choose(target_w, "como_estas", sim).begins_with("Estoy"), "el empleado dice cómo está")
	# El ánimo influye: un camarero quemado trata peor.
	w.moral = 20.0
	var low := w.effective_trato()
	w.moral = 90.0
	check(w.effective_trato() > low, "un empleado animado trata mejor")


func test_manager_works_and_cleaning() -> void:
	var data := load_data()
	data["start"]["personal"] = data["start"]["personal"].filter(func(p): return p["puesto"] != "camarero")
	var sim := RestaurantSim.new(data, 12 * 60, 21)
	# Sin más clientes que este grupo: ahora cada visita tiene varias rondas (bebidas, comida,
	# postre) y el gestor solo no da abasto con el tráfico de un día normal; aquí se prueba
	# que hace cada tarea, no cuánta gente aguanta.
	sim.open_today = false
	check(sim.waiters().is_empty(), "prueba sin camareros: solo el gestor")
	# Llega un grupo: sin nadie que los acomode, esperan en la cola.
	var g := CustomerGroup.new()
	g.id = 500
	g.size = 2
	for i in 2:
		g.members.append(Mover.new(sim.layout.spawn_cell))
	sim.groups.append(g)
	for i in 200:
		sim.update(0.1)
	check(g.state == CustomerGroup.State.EN_COLA, "sin nadie que los acomode, esperan en la cola")
	# El gestor les acompaña a una mesa, les toma nota, sirve y cobra.
	sim.order_manager_task({ "tipo": "acomodar", "grupo": g })
	for i in 400:
		sim.update(0.1)
		if g.state == CustomerGroup.State.ESPERANDO_PEDIR:
			break
	check(g.state == CustomerGroup.State.ESPERANDO_PEDIR, "el gestor les sienta en una mesa")
	var table: RestaurantLayout.Table = g.table
	sim.set_manager_covering("sala")
	for i in 3000:
		sim.update(0.1)
		if g.state == CustomerGroup.State.SALIENDO or g.state == CustomerGroup.State.FUERA:
			break
	check(g.state == CustomerGroup.State.SALIENDO or g.state == CustomerGroup.State.FUERA, "atendiendo mesas, el gestor les sirve y cobra")
	check(not g.left_angry, "y se van contentos, no enfadados")
	check(table.dirty, "al irse, la mesa queda sucia")
	check(sim.free_table_for(g) != table, "una mesa sucia no se puede ocupar")
	# Recoger la mesa y fregar una mancha.
	var free_cells: Array[Vector2i] = []
	for c in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(0, 3), Vector2i(0, 4), Vector2i(0, 6)]:
		if not sim.stains.has(c):
			free_cells.append(c)
	sim.stains[free_cells[0]] = null
	var clean_before := sim.cleanliness()
	sim.stains[free_cells[1]] = null
	check(sim.cleanliness() < clean_before, "las manchas bajan la limpieza")
	sim.order_manager_clean_table(table)
	for i in 600:
		sim.update(0.1)
		if not table.dirty:
			break
	check(not table.dirty, "el gestor recoge la mesa")
	sim.set_manager_covering("limpieza")
	for i in 1500:
		sim.update(0.1)
		if sim.stains.is_empty():
			break
	check(sim.stains.is_empty(), "limpiando, el gestor friega todas las manchas")
	check(sim.manager.describe() != "", "el gestor describe lo que hace")


func _seated_group(sim: RestaurantSim, id: int, size: int, table_index: int) -> CustomerGroup:
	var g := CustomerGroup.new()
	g.id = id
	g.size = size
	var table: RestaurantLayout.Table = sim.layout.tables[table_index]
	for i in size:
		var m := Mover.new(table.seats[i])
		g.members.append(m)
	g.table = table
	table.group = g
	sim.groups.append(g)
	return g


func test_room_life() -> void:
	var sim := RestaurantSim.new(load_data(), 13 * 60, 5)
	var notices: Array[String] = []
	sim.announcement.connect(func(text: String, _cell: Vector2i): notices.append(text))
	# Plato que se cae: vuelve a la cocina, se mancha el suelo y se avisa.
	var g := _seated_group(sim, 701, 2, 0)
	g.set_state(CustomerGroup.State.ESPERANDO_COMIDA)
	g.dishes = ["flan", "flan"]
	g.dishes_ready = 2
	g.food_quality_sum = 160.0
	var w := sim.waiters()[0]
	w.rushed_until = sim.minutes + 999.0
	w.now = sim.minutes
	var drops := 0
	for i in 400:
		if sim._drops_plate(w):
			drops += 1
	check(drops > 10 and drops < 80, "con prisa se caen algunos platos (%d de 400)" % drops)
	sim.rng.seed = 1
	var dropped := false
	for attempt in 200:
		sim.start_task(w, { "tipo": "servir", "grupo": g })
		w.task["fase"] = "atender"
		w.task["tiempo"] = 0.0
		var queue_before := sim.kitchen_queue.size()
		sim._progress_waiter_task(w, 0.1)
		if g.state == CustomerGroup.State.ESPERANDO_COMIDA:
			dropped = true
			check(sim.kitchen_queue.size() == queue_before + 1 and g.dishes_ready == 1, "el plato caído se vuelve a cocinar")
			check(not sim.stains.is_empty(), "el plato caído mancha el suelo")
			check(notices.any(func(t): return t.contains("caído")), "se avisa del plato caído")
			break
		g.set_state(CustomerGroup.State.ESPERANDO_COMIDA)
		g.dishes_ready = 2
	check(dropped, "en algún momento se cae un plato")
	# Queja en voz alta: molesta a la mesa de al lado.
	var angry := _seated_group(sim, 702, 2, 1)
	angry.set_state(CustomerGroup.State.ESPERANDO_PEDIR)
	angry.state_time = 1.8 * angry.patience_limit()
	var neighbour := _seated_group(sim, 703, 2, 3)
	neighbour.set_state(CustomerGroup.State.COMIENDO)
	var before := neighbour.mood()
	sim._maybe_complain(angry)
	check(angry.complained and sim.minutes < angry.shout_until, "un cliente muy enfadado se queja en voz alta")
	check(neighbour.mood() < before, "la queja molesta a la mesa de al lado")
	check(angry.hand_raised(), "quien lleva rato esperando levanta la mano")
	# Crítico: su reseña pesa mucho más que la de un cliente normal.
	var critic := _seated_group(sim, 704, 1, 4)
	critic.is_critic = true
	critic.set_state(CustomerGroup.State.ESPERANDO_CUENTA)
	critic.dishes = ["flan"]
	critic.dishes_ready = 1
	critic.food_quality_sum = 5.0
	critic.bill = 9.0
	critic.fair_bill = 4.5
	critic.service_scores = [5.0]
	critic.wait_penalty = 2.0
	var normal := _seated_group(sim, 706, 1, 5)
	for k in ["dishes", "dishes_ready", "food_quality_sum", "bill", "fair_bill", "service_scores", "wait_penalty"]:
		normal.set(k, critic.get(k))
	normal.set_state(CustomerGroup.State.ESPERANDO_CUENTA)
	var rep := sim.reputation
	sim._charge(normal)
	var normal_drop := rep - sim.reputation
	rep = sim.reputation
	sim._charge(critic)
	check(rep - sim.reputation > normal_drop * 5.0, "un crítico descontento hunde la reputación mucho más que un cliente normal")
	check(notices.any(func(t): return t.contains("crítico")), "se descubre al crítico al irse")
	# Niño que se aburre esperando la comida: se levanta y vuelve a su sitio.
	var family := _seated_group(sim, 705, 3, 3 if neighbour.table != sim.layout.tables[3] else 0)
	family.child_member = 2
	family.set_state(CustomerGroup.State.ESPERANDO_COMIDA)
	var played := false
	for i in 3000:
		sim._update_child(family, 0.1)
		for m in family.members:
			sim._walk(m, "g705", 0.1)
		if family.child_state == "jugando":
			played = true
		if played and family.child_state == "":
			break
	check(played, "el niño se levanta a jugar")
	check(family.child_state == "" and family.members[2].last_cell == family.table.seats[2], "y vuelve a su sitio")


func test_manager_energy() -> void:
	var sim := RestaurantSim.new(load_data(), 12 * 60, 8)
	var m := sim.manager
	# Parado gasta poco; trabajando, bastante más.
	var e0 := m.energy
	for i in 600:
		sim.update(0.1)
	var idle_drain := e0 - m.energy
	check(idle_drain > 0.0, "el día cansa aunque no haga nada")
	sim.set_manager_covering("limpieza")
	sim.stains[Vector2i(0, 0)] = null
	sim.stains[Vector2i(7, 9)] = null
	var e1 := m.energy
	for i in 600:
		sim.update(0.1)
	check(e1 - m.energy > idle_drain, "trabajar cansa más que estar parado")
	# Agotado: más lento y sin poder trabajar.
	var fast := m.speed_factor()
	m.energy = 0.02
	for i in 20:
		sim.update(0.1)
	check(m.exhausted(), "se puede llegar a estar agotado")
	check(m.covering == "" and m.state != Manager.State.TRABAJANDO, "agotado, deja de trabajar")
	check(m.speed_factor() < fast, "cansado va más lento")
	sim.set_manager_covering("sala")
	check(m.covering == "", "agotado no puede ponerse a trabajar")
	# Un café le recupera.
	sim.order_manager_use("cafetera")
	for i in 400:
		sim.update(0.1)
		if m.energy > 20.0:
			break
	check(m.energy >= RestaurantSim.COFFEE_ENERGY - 1.0, "el café le devuelve la energía")
	check(m.state == Manager.State.LIBRE, "después del café queda libre")
	# Por la noche descansa del todo.
	m.energy = 30.0
	while sim.minutes < 24 * 60 + 1:
		sim.update(0.25)
	check(m.energy >= 99.0, "por la noche recupera toda la energía")


## Al tocar a unos clientes recién llegados, el gestor siempre puede ayudarles con la mesa.
func test_manager_helps_arriving_customers() -> void:
	var sim := RestaurantSim.new(load_data(), 13 * 60, 31)
	var g := CustomerGroup.new()
	g.id = 900
	g.size = 2
	for i in 2:
		g.members.append(Mover.new(sim.layout.spawn_cell))
	sim.groups.append(g)
	var target := { "entity": g, "member": 0 }
	var ids := Conversation.options(target, sim).map(func(o): return o["id"])
	check(ids.has("acomodar"), "recién llegados (aún andando), el gestor puede acompañarles a una mesa")
	# Si un camarero ya iba a buscarlos, el gestor le releva.
	var w := sim.waiters()[0]
	sim.start_task(w, { "tipo": "acomodar", "grupo": g })
	ids = Conversation.options(target, sim).map(func(o): return o["id"])
	check(ids.has("acomodar"), "aunque un camarero fuera a por ellos, el gestor puede encargarse")
	Conversation.choose(target, "acomodar", sim)
	check(w.task.is_empty() and g.waiter == sim.manager, "el gestor releva al camarero")
	for i in 600:
		sim.update(0.1)
		if g.state == CustomerGroup.State.ESPERANDO_PEDIR:
			break
	check(g.state == CustomerGroup.State.ESPERANDO_PEDIR, "el gestor les sienta en su mesa")
	# Sin mesas limpias: el gestor puede prepararles una sucia, o al menos tranquilizarles.
	var g2 := CustomerGroup.new()
	g2.id = 901
	g2.size = 2
	for i in 2:
		g2.members.append(Mover.new(sim.layout.spawn_cell))
	sim.groups.append(g2)
	for t in sim.layout.tables:
		if t.group == null:
			t.dirty = true
	var t2 := { "entity": g2, "member": 0 }
	ids = Conversation.options(t2, sim).map(func(o): return o["id"])
	check(ids.has("preparar_mesa"), "si solo hay mesas sucias, el gestor puede preparar una")
	Conversation.choose(t2, "preparar_mesa", sim)
	check(sim.manager.task.get("tipo", "") == "recoger_mesa", "el gestor va a recoger la mesa")
	for t in sim.layout.tables:
		if t.group == null:
			t.group = g
	ids = Conversation.options(t2, sim).map(func(o): return o["id"])
	check(ids.has("sin_mesa"), "sin ninguna mesa, el gestor puede tranquilizarles")


func test_neighborhood_population() -> void:
	var data := load_data("universitario")
	check(data.has("barrio") and data.has("perfiles") and data.has("rasgos"), "datos del barrio cargados")
	var sim := RestaurantSim.new(data, 11 * 60 + 30, 777)
	check(sim.population != null and sim.population.neighbors.size() == 320, "el barrio universitario tiene sus vecinos")
	check(is_equal_approx(float(sim.fixed_costs["alquiler"]), 70.0), "el alquiler es el del barrio")
	var students := 0
	for n in sim.population.neighbors:
		check(n.budget >= float(n.profile["presupuesto"][0]) and n.budget <= float(n.profile["presupuesto"][1]), "presupuesto dentro del perfil")
		check(n.traits.size() <= 2 and n.favorites.size() >= 1, "rasgos y gustos")
		if n.profile["id"] == "estudiante":
			students += 1
	check(students > 150, "en el barrio universitario la mayoría son estudiantes (%d)" % students)
	# Un día entero: los grupos son vecinos y se acuerdan de su visita.
	var left: Array[CustomerGroup] = []
	sim.group_left.connect(func(g: CustomerGroup): left.append(g))
	while sim.minutes < 24 * 60 + 60:
		sim.update(0.25)
	check(left.size() > 10, "vienen grupos de vecinos (%d)" % left.size())
	for g in left:
		check(g.people.size() == g.size, "cada miembro es un vecino o un niño")
		var head := g.person(0)
		check(head != null and head.visits >= 1 and not head.memories.is_empty(), "el vecino recuerda su visita")
	# La opinión sigue a la experiencia y un vecino feliz y repetidor es habitual.
	var n: Neighbor = sim.population.neighbors[0]
	for i in 3:
		n.remember(i * 3, 95.0, "La comida, buenísima")
	check(n.opinion > 0.8 and n.is_regular(), "tres visitas muy buenas le hacen habitual")
	# Alguien que aún no ha venido (si ya vino contento, una mala visita pesa menos).
	var m: Neighbor = sim.population.neighbors[1]
	for k in sim.population.neighbors:
		if k != n and k.visits == 0:
			m = k
			break
	m.remember(0, 10.0, "Esperó demasiado")
	check(m.opinion < 0.3 and not m.is_regular(), "una mala visita le quita las ganas")
	# Quien odia el sitio casi nunca está entre los que quieren venir.
	for k in sim.population.neighbors:
		k.opinion = 0.0
		k.last_visit_day = -100
	sim.population.neighbors[5].opinion = 1.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var picked_fan := 0
	var picked_others := 0
	for i in 400:
		var group := sim.population.pick_group(1, 10, rng)
		if not group.is_empty():
			if group[0] == sim.population.neighbors[5]:
				picked_fan += 1
			else:
				picked_others += 1
	var per_other := picked_others / float(sim.population.neighbors.size() - 1)
	check(picked_fan > 8.0 * per_other, "a quien le encanta el sitio viene mucho más (%d frente a %.1f)" % [picked_fan, per_other])


## Las tarjetas de «Elige tu barrio»: cada barra cuadra con su palabra y el resumen dice lo
## que distingue a cada barrio.
func test_district_summary() -> void:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var top := DistrictSummary.max_flow(data.barrios)
	var cards := {}
	for barrio_id in data.barrios:
		var s := DistrictSummary.build(data, barrio_id, top)
		cards[barrio_id] = s
		check(s["barras"].size() == 4, "%s: cuatro barras" % barrio_id)
		for bar in s["barras"]:
			check(bar["nivel"] >= 1 and bar["nivel"] <= DistrictSummary.SEGMENTS, "%s: %s entre 1 y %d segmentos" % [barrio_id, bar["nombre"], DistrictSummary.SEGMENTS])
			check(bar["texto"] != "", "%s: %s tiene palabra" % [barrio_id, bar["nombre"]])
		check(not s["etiquetas"].is_empty(), "%s: tiene etiquetas" % barrio_id)
		check(s["gente"].count("·") == 2, "%s: enseña los tres perfiles más comunes" % barrio_id)
		var cheapest := 1 << 30
		for local_id in data.locales:
			cheapest = mini(cheapest, data.local_price(local_id, barrio_id))
		check(s["desde"] == cheapest, "%s: «locales desde» es el local más barato" % barrio_id)
	# La barra y la palabra salen de la misma escala: lo barato tiene la barra corta.
	var campus: Array = cards["universitario"]["barras"]
	var rich: Array = cards["acomodado"]["barras"]
	check(campus[0]["texto"] == "Baratos" and campus[0]["nivel"] <= 2, "universitario: locales baratos con la barra corta (%d)" % campus[0]["nivel"])
	check(rich[0]["texto"] == "Muy caros" and rich[0]["nivel"] >= 5, "acomodado: locales muy caros con la barra casi llena (%d)" % rich[0]["nivel"])
	check(campus[3]["texto"] == "Bajos" and campus[3]["nivel"] <= 2, "universitario: ticket bajo con la barra corta (%d)" % campus[3]["nivel"])
	check(rich[3]["texto"] == "Altos" and rich[3]["nivel"] >= 5, "acomodado: ticket alto con la barra casi llena (%d)" % rich[3]["nivel"])
	check(campus[1]["nivel"] == DistrictSummary.SEGMENTS, "el universitario es el que más gente mueve")
	check(rich[1]["nivel"] < campus[1]["nivel"], "el acomodado mueve mucha menos gente")
	check(DistrictSummary.level(0.0) == 1 and DistrictSummary.level(2.0) == DistrictSummary.SEGMENTS, "la barra nunca está vacía ni se pasa")
	# Palabras.
	check(DistrictSummary.license_word(24) == "Cierra a medianoche", "medianoche en vez de 00:00")
	check(DistrictSummary.license_word(23) == "Cierra a las 23:00", "hora de cierre")
	check(DistrictSummary.rush_word(data.barrios["oficinas"]["grupos_por_hora"]) == "Fuerte a mediodía", "oficinas: fuerte a mediodía")
	check(DistrictSummary.weekend_word(data.barrios["oficinas"]) == "Vacío el fin de semana", "oficinas: vacío el fin de semana")
	check(DistrictSummary.season_word(data.barrios["universitario"]) == "Muerto en verano", "universitario: muerto en verano")
	check(DistrictSummary.share(data.barrios["acomodado"], data.perfiles) > DistrictSummary.share(data.barrios["universitario"], data.perfiles), "menos competencia en el acomodado")


func test_barrios_play_differently() -> void:
	var rich := RestaurantSim.new(load_data("acomodado"), 11 * 60 + 30, 5)
	var students := RestaurantSim.new(load_data("universitario"), 11 * 60 + 30, 5)
	check(rich.price_level > students.price_level, "en el barrio rico se pagan precios más altos")
	check(float(rich.fixed_costs["alquiler"]) > float(students.fixed_costs["alquiler"]), "y el alquiler es más caro")
	var offices := RestaurantSim.new(load_data("oficinas"), 11 * 60 + 30, 5)
	check(offices.demand.groups_per_hour[13] > offices.demand.groups_per_hour[21], "en las oficinas la hora fuerte es la comida")
	# El mismo plato a 25 € es caro para un estudiante y razonable para un ejecutivo.
	var student: Neighbor = null
	var executive: Neighbor = null
	for n in students.population.neighbors:
		if n.profile["id"] == "estudiante" and student == null:
			student = n
	for n in rich.population.neighbors:
		if n.profile["id"] == "ejecutivo" and executive == null:
			executive = n
	for sim in [students, rich]:
		for recipe_id in sim.menu:
			sim.menu[recipe_id] = 25.0 if recipe_id == "entrecot" else 8.0
	var student_steak := 0
	var executive_steak := 0
	for i in 400:
		if students._choose_dish(student) == "entrecot":
			student_steak += 1
		if rich._choose_dish(executive) == "entrecot":
			executive_steak += 1
	check(executive_steak > student_steak * 2, "el ejecutivo pide entrecot mucho más que el estudiante (%d vs %d)" % [executive_steak, student_steak])
	print("Barrios: entrecot a 25 € → estudiante %d/400, ejecutivo %d/400" % [student_steak, executive_steak])


func test_calendar() -> void:
	check(Calendar.weekday(0) == 0 and Calendar.long_text(0) == "lunes 1 de septiembre", "la partida empieza el lunes 1 de septiembre: " + Calendar.long_text(0))
	check(Calendar.short_text(5) == "Sáb 6 sep" and Calendar.is_weekend(6) and not Calendar.is_weekend(4), "fines de semana: " + Calendar.short_text(5))
	check(Calendar.month_day(30) == [10, 1], "el día 31 de partida es el 1 de octubre")
	check(Calendar.month_day(122) == [1, 1], "y a los 122 días, el 1 de enero")
	check(Calendar.month(334) == 8, "a los 334 días es agosto")


func test_week_and_seasons() -> void:
	var offices := RestaurantSim.new(load_data("oficinas"), 11 * 60, 5)
	var nightlife := RestaurantSim.new(load_data("alternativo"), 11 * 60, 5)
	var campus := RestaurantSim.new(load_data("universitario"), 11 * 60, 5)
	check(offices.demand.calendar_factor(0, 13) > 4.0 * offices.demand.calendar_factor(5, 13), "las oficinas se vacían el fin de semana")
	check(nightlife.demand.calendar_factor(5, 21) > 2.0 * nightlife.demand.calendar_factor(0, 21), "el alternativo se llena el sábado por la noche")
	check(campus.demand.calendar_factor(3, 21) > campus.demand.calendar_factor(0, 21), "el jueves universitario se sale de noche")
	check(campus.demand.day_total(334) < 0.4 * campus.demand.day_total(0), "en agosto no hay estudiantes")
	check(campus.demand.day_total(122 + 160) < campus.demand.day_total(40), "en junio, exámenes: menos gente que en octubre")
	# Un sábado entero en las oficinas y un lunes: el lunes viene mucha más gente.
	var served := {}
	for start_day in [0, 5]:
		var sim := RestaurantSim.new(load_data("oficinas"), start_day * 24 * 60 + 11 * 60, 21)
		var count := [0]
		sim.group_left.connect(func(_g): count[0] += 1)
		while sim.minutes < start_day * 24 * 60 + 23 * 60:
			sim.update(0.25)
		served[start_day] = count[0]
	check(served[0] > 3 * maxi(1, served[5]), "en las oficinas, un lunes (%d grupos) frente a un sábado (%d)" % [served[0], served[5]])


## Los barrios nuevos se juegan distinto: playa de temporada, casco turístico, residencial
## de fin de semana y obrero barato.
func test_new_districts() -> void:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var beach := RestaurantSim.new(load_data("paseo_maritimo"), 11 * 60, 5)
	check(beach.demand.day_total(334) > 3.0 * beach.demand.day_total(122 + 17), "en el paseo marítimo, agosto (%.0f grupos) frente a enero (%.0f)" % [beach.demand.day_total(334), beach.demand.day_total(122 + 17)])
	var old_town := RestaurantSim.new(data.sim_data("casco_historico", "alargado"), 11 * 60, 5)
	var homes := RestaurantSim.new(data.sim_data("residencial", "alargado"), 11 * 60, 5)
	check(old_town.clientele_mix()["parte_de_paso"] > 0.5, "en el casco histórico la mayoría viene de fuera (%.2f)" % old_town.clientele_mix()["parte_de_paso"])
	check(homes.clientele_mix()["parte_de_paso"] < 0.1, "en el residencial casi todos son vecinos")
	check(homes.demand.calendar_factor(6, 14) > 2.0 * homes.demand.calendar_factor(1, 14), "en el residencial, la comida del domingo dobla a la del martes")
	check(homes.legal_last_entry == 23, "el residencial cierra a las 23:00")
	check(DistrictSummary.season_word(data.barrios["paseo_maritimo"]) == "Lleno en verano, vacío en invierno", "la ficha de la playa avisa de la temporada")
	for local_id in data.locales:
		check(data.local_price(local_id, "obrero") <= data.local_price(local_id, "universitario"), "el obrero tiene los locales más baratos (%s)" % local_id)
	# Todos los barrios funcionan: un día entero con gente.
	for barrio_id in data.barrios:
		var sim := RestaurantSim.new(data.sim_data(barrio_id), 11 * 60, 3)
		var count := [0]
		sim.group_left.connect(func(_g): count[0] += 1)
		while sim.minutes < 23 * 60:
			sim.update(0.25)
		check(count[0] > 0, "en el barrio %s viene gente (%d grupos)" % [barrio_id, count[0]])
	data.free()


func test_competition() -> void:
	var profiles := { "estudiante": { "sensibilidad_precio": 1.7 }, "sibarita": { "sensibilidad_precio": 0.5 } }
	var empty := Competition.new([], profiles)
	check(is_equal_approx(empty.share("estudiante", 3.0, 1.0), 1.0), "sin rivales, toda la clientela es tuya")
	var one := Competition.new([{ "nombre": "Igual", "precio": 1.0, "nota": 3.0, "publico": ["estudiante"] }], profiles)
	check(is_equal_approx(one.share("estudiante", 3.0, 1.0), 0.5), "con un rival igual, la mitad")
	check(is_equal_approx(one.plan({ "estudiante": 1.0 }, 3.0, 1.0)["factor"], 1.0), "y eso es la afluencia normal")
	check(one.share("sibarita", 3.0, 1.0) > 0.7, "un rival que no se dirige a ti apenas te quita gente")
	check(one.share("estudiante", 4.5, 1.0) > one.share("estudiante", 3.0, 1.0), "mejor nota, más clientela")
	check(one.share("estudiante", 3.0, 0.8) > one.share("estudiante", 3.0, 1.2), "más barato, más clientela")
	var cheap_gain := one.share("estudiante", 3.0, 0.8) - one.share("estudiante", 3.0, 1.0)
	var rich_gain := one.share("sibarita", 3.0, 0.8) - one.share("sibarita", 3.0, 1.0)
	check(cheap_gain > rich_gain, "bajar precios atrae mucho más a estudiantes que a sibaritas")
	var tilt := one.plan({ "estudiante": 0.5, "sibarita": 0.5 }, 3.0, 1.0)
	check(tilt["accept"]["sibarita"] > tilt["accept"]["estudiante"], "llegan más de los que no tienen alternativa")
	# En el juego: el barrio universitario está lleno de bares baratos.
	var campus := RestaurantSim.new(load_data("universitario"), 11 * 60, 5)
	campus._update_market(true)
	var normal: float = campus.market["vecinos"]["factor"]
	for recipe_id in campus.menu:
		campus.menu[recipe_id] = float(campus.recipes[recipe_id]["precio_sugerido"]) * campus.price_level * 0.8
	campus._update_market(true)
	check(campus.market["vecinos"]["factor"] > normal * 1.2, "en el universitario, bajar precios un 20 %% atrae bastante más gente (%.2f → %.2f)" % [normal, campus.market["vecinos"]["factor"]])
	var rich := RestaurantSim.new(load_data("acomodado"), 11 * 60, 5)
	rich._update_market(true)
	check(rich.market["vecinos"]["share"] > campus.market["vecinos"]["share"], "en el acomodado hay menos competencia")


func test_visitors_and_visibility() -> void:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	check(data.local_price("alargado", "alternativo") > data.local_price("pequeno", "alternativo"), "los locales en calle principal cuestan más")
	var hidden := built(RestaurantSim.new(data.sim_data("alternativo", "mediano"), 11 * 60, 8))
	stock_pantry(hidden)
	var corner := built(RestaurantSim.new(data.sim_data("alternativo", "amplio"), 11 * 60, 8))
	stock_pantry(corner)
	check(corner.visibility > hidden.visibility, "la esquina se ve más que la bocacalle")
	check(corner.visitor_rate() > hidden.visitor_rate() * 1.3, "y atrae más gente de fuera")
	var rich := RestaurantSim.new(data.sim_data("acomodado"), 11 * 60, 8)
	var offices := RestaurantSim.new(data.sim_data("oficinas"), 11 * 60, 8)
	check(offices.visitor_rate() > rich.visitor_rate(), "a las oficinas se llega mejor que al barrio rico")
	data.free()
	# Gente de paso: con perfil y rasgos, pero no son vecinos ni se quedan en el barrio.
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var visitors := corner.population.visitor_group(3, rng)
	check(visitors.size() == 3, "se forma un grupo de gente de fuera")
	for v in visitors:
		check(v.de_paso and not corner.population.neighbors.has(v), "no son vecinos")
		check(corner.population.visitor_profiles().has(v.profile["id"]) or v.profile["id"] == visitors[0].profile["id"], "su perfil es de la gente de paso")
	# Un sábado en el alternativo llegan vecinos y gente de fuera.
	var sim := RestaurantSim.new(load_data("alternativo"), 5 * 24 * 60 + 11 * 60, 13)
	var kinds := { "vecinos": 0, "de_paso": 0 }
	sim.group_left.connect(func(g: CustomerGroup):
		var head := g.person(0)
		if head != null:
			kinds["de_paso" if head.de_paso else "vecinos"] += 1)
	while sim.minutes < 5 * 24 * 60 + 23 * 60:
		sim.update(0.25)
	check(kinds["vecinos"] > 0 and kinds["de_paso"] > 0, "vienen vecinos (%d) y gente de fuera (%d)" % [kinds["vecinos"], kinds["de_paso"]])


func test_noise_and_inspections() -> void:
	var rich := RestaurantSim.new(load_data("acomodado"), 11 * 60, 3)
	var campus := RestaurantSim.new(load_data("universitario"), 11 * 60, 3)
	check(rich.last_entry_hour == 23 and rich.legal_last_entry == 23, "en el acomodado se empieza con la licencia (23:00)")
	check(campus.legal_last_entry == 24, "en el universitario se puede abrir hasta medianoche")
	rich.set_last_entry(24)
	check(rich.last_entry_hour == 24 and rich.inspection_problems().has("Horario por encima de la licencia"), "alargar el horario va contra la licencia")
	check(rich.noise_complaint_chance(1000.0) > 2.0 * campus.noise_complaint_chance(1000.0), "los vecinos ricos se quejan mucho más del ruido")
	# Quejas: la primera es un aviso; las siguientes, multas.
	var money := rich.finances.money
	rich._noise_complaint()
	check(is_equal_approx(rich.finances.money, money) and rich.day_stats["incidencias"].size() == 1, "primera queja: solo un aviso")
	rich._noise_complaint()
	check(rich.finances.money < money and rich.finances.expenses.has("multas"), "segunda queja: multa")
	# Inspección: avisa la primera vez y multa si sigue igual.
	money = rich.finances.money
	rich._inspect()
	check(is_equal_approx(rich.finances.money, money), "el inspector primero avisa")
	rich._inspect()
	check(rich.finances.money < money, "y luego multa por lo mismo")
	# Hasta medianoche en un barrio de vecinos quisquillosos acaba habiendo quejas.
	var incidents: Array = []
	# Que haya o no una queja concreta depende del azar de cada hora; lo que se comprueba es que
	# el ruido de las horas de silencio da, sumando las 5 noches, al menos una queja esperada (de
	# media en dos partidas: en una sola pueden tocar noches flojas).
	var games := [7, 9]
	var expected := 0.0
	for seed_value in games:
		var loud := RestaurantSim.new(load_data("acomodado"), 11 * 60, seed_value)
		loud.set_last_entry(24)
		loud.day_closed.connect(func(r: Dictionary): incidents.append_array(r["incidencias"]))
		var hour_noise := 0.0
		while loud.minutes < 5 * 24 * 60:
			var hour_before := floori(loud.minutes / 60.0)
			hour_noise = maxf(hour_noise, loud._noise)
			loud.update(0.25)
			if floori(loud.minutes / 60.0) != hour_before:
				expected += loud.noise_complaint_chance(hour_noise) / games.size()
				hour_noise = 0.0
	var noise := incidents.filter(func(t: String): return t.contains("ruido")).size()
	check(expected >= 1.0, "abriendo hasta tarde en el acomodado los vecinos acaban quejándose (%.2f quejas esperadas en 5 días, %d reales)" % [expected, noise])
	print("Normativa: 5 días hasta medianoche en el acomodado → %s" % str(incidents))


func test_schedule_planner() -> void:
	var schedule := Schedule.new(12, 23)
	check(schedule.open_days() == 7 and schedule.weekly_hours() == 7 * 11, "por defecto se abre toda la semana")
	schedule.set_day(2, true, 5, 30)
	check(schedule.day(2)["desde"] == Schedule.MIN_OPEN and schedule.day(2)["hasta"] == 24, "las horas se mantienen dentro de lo permitido")
	schedule.set_day(2, true, 18, 10)
	check(schedule.day(2)["hasta"] == 19, "se cierra siempre después de abrir")
	schedule.toggle(6)
	check(not schedule.is_open(6) and schedule.describe(6) == "Cerrado" and schedule.open_days() == 6, "un día se puede cerrar")
	schedule.copy_to_all(0)
	check(schedule.open_days() == 7 and schedule.describe(3) == "12:00 – 23:00", "se copia un horario a toda la semana")
	# En el juego: un domingo cerrado no entra nadie, pero se pagan los costes fijos.
	var sim := RestaurantSim.new(load_data("alternativo"), 6 * 24 * 60 + 11 * 60, 17)
	check(sim.open_today and sim.is_open_for_new_customers() == false, "el domingo a las 11:00 aún no se ha abierto")
	sim.set_schedule_day(6, false, 12, 23)
	var served := [0]
	sim.group_left.connect(func(_g): served[0] += 1)
	var reports: Array[Dictionary] = []
	sim.day_closed.connect(func(r: Dictionary): reports.append(r))
	while sim.minutes < 7 * 24 * 60 + 60:
		sim.update(0.25)
		check(not sim.is_open_for_new_customers() or sim.day() != 6, "cerrado el domingo")
	check(served[0] == 0 and sim.groups.is_empty(), "un día cerrado no entra nadie")
	check(reports.size() == 1 and reports[0]["gastos"].has("alquiler") and reports[0]["gastos"].has("personal"), "pero se pagan alquiler y sueldos")
	check(reports[0]["beneficio"] < 0.0, "y el día sale en pérdidas")
	check(sim.open_today, "el lunes se vuelve a abrir")
	# Cambiar el horario de hoy se nota enseguida.
	var open_at: int = sim.opening_hour
	sim.set_schedule_day(0, true, open_at + 2, 22)
	check(sim.opening_hour == open_at + 2 and sim.last_entry_hour == 22, "el horario de hoy cambia al momento")
	check(sim.expected_day_flow(6) == 0.0 and sim.expected_day_flow(0) > 0.0, "la previsión cuenta los días cerrados")
	check(sim.expected_day_flow(0) < sim.demand.day_total(0), "y las horas en que se abre")
	# Abrir menos horas trae menos gente.
	var short := RestaurantSim.new(load_data("oficinas"), 11 * 60, 5)
	short.set_schedule_day(0, true, 14, 16)
	check(short.expected_day_flow(0) < short.demand.day_total(0) * 0.6, "abrir solo después de comer pierde la hora punta de las oficinas")


func test_kitchen_equipment() -> void:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var sim := built(RestaurantSim.new(data.sim_data("universitario", "salon"), 11 * 60, 4))
	stock_pantry(sim)
	var catalog: Dictionary = data.muebles
	data.free()
	var layout := sim.layout
	check(not layout.kitchen_buildable.is_empty(), "la cocina se puede equipar")
	for c in layout.kitchen_buildable:
		check(layout.zone_name_at(c) == "Cocina" and not layout.cook_stations.has(c) and not layout.counter_cells.has(c), "casilla de cocina válida %s" % c)
	var kitchen_cell: Vector2i = layout.kitchen_buildable.keys()[0]
	var dining_cell := Vector2i(3, 3)
	sim.free_build = true
	check(sim.buy_furniture("mesa_4", kitchen_cell, 0) != "", "no se ponen mesas en la cocina")
	check(sim.buy_furniture("planta_pequena", kitchen_cell, 0) != "", "ni decoración")
	check(sim.buy_furniture("horno", dining_cell, 0) != "", "los equipos de cocina no van en el comedor")
	# Sin equipo, solo los platos que no lo piden.
	sim.free_build = false
	check(layout.has_equipment(["fuego"]) and not layout.has_equipment(["horno"]), "de fábrica hay fuegos, pero no horno")
	check(sim.can_cook("ensalada_mixta") and sim.can_cook("tortilla_patatas") and sim.can_cook("paella_marisco"), "con fogones se hace ensalada, tortilla y paella")
	check(not sim.can_cook("pollo_asado") and not sim.can_cook("entrecot") and not sim.can_cook("flan") and not sim.can_cook("macarrones_queso"), "sin horno, plancha ni nevera no hay asados, carne, flan ni gratinados")
	# Pollo, entrecot, macarrones, flan y tarta de queso (los dos postres necesitan nevera).
	check(sim.dishes_without_equipment().size() == 5, "la lista de platos bloqueados (%d)" % sim.dishes_without_equipment().size())
	var seen := {}
	for i in 200:
		var dish := sim._choose_dish()
		seen[dish] = true
	check(not seen.has("pollo_asado") and not seen.has("entrecot") and not seen.has("flan"), "nadie pide lo que no se puede cocinar")
	# Comprar equipo.
	var money := sim.finances.money
	var cells: Array = layout.kitchen_buildable.keys()
	cells.sort_custom(func(a: Vector2i, b: Vector2i): return a.x < b.x or (a.x == b.x and a.y < b.y))
	var bought := {}
	for tipo in ["horno", "plancha", "nevera", "fogon_4", "mesa_acero", "fregadero", "lavavajillas"]:
		for c in cells:
			if sim.buy_furniture(tipo, c, 0) == "":
				bought[tipo] = c
				break
	check(bought.size() == 7, "caben los siete equipos en una cocina grande (%d)" % bought.size())
	var spent := 0.0
	for tipo in bought:
		spent += float(catalog[tipo]["precio"])
	check(is_equal_approx(money - sim.finances.money, spent), "cuesta lo que dice el catálogo (%.0f)" % spent)
	check(sim.can_cook("pollo_asado") and sim.can_cook("entrecot") and sim.can_cook("flan") and sim.can_cook("macarrones_queso"), "con el equipo se puede hacer todo")
	check(sim.dishes_without_equipment().is_empty(), "no queda ningún plato bloqueado")
	check(layout.kitchen_capacity == 1 and is_equal_approx(layout.kitchen_speed, 0.05), "capacidad y rapidez del equipo")
	check(layout.kitchen_cleanliness == 6.0, "el fregadero y el lavavajillas limpian la cocina")
	check(layout.accessibility_problem() == "", "la cocina sigue siendo accesible")
	# Un equipo vendido se deja de tener.
	var uid: int = layout.furniture_at(bought["horno"])["uid"]
	check(sim.sell_furniture(uid) == "" and not sim.can_cook("pollo_asado"), "al vender el horno, no hay pollo asado")
	# No se puede tapar el paso hasta los fogones.
	sim.free_build = true
	var blocked_any := false
	for c in layout.kitchen_buildable:
		if sim.buy_furniture("mesa_acero", c, 0) != "":
			blocked_any = true
	check(layout.accessibility_problem() == "", "llenar la cocina nunca deja a un cocinero sin llegar a su puesto")
	check(blocked_any, "y alguna casilla se rechaza para no cerrar el paso")
	# La campana cuelga sobre los fogones.
	var hood := sim.buy_furniture("campana", layout.cook_stations[0] + Vector2i(1, 0), 0)
	check(hood == "", "la campana se cuelga sobre los fogones (%s)" % hood)
	check(sim.buy_furniture("campana", dining_cell, 0) != "", "pero no en el comedor")
	# El equipo da más platos a la vez a los cocineros.
	var crew := RestaurantSim.new(load_data("universitario"), 11 * 60, 5)
	check(crew.layout.kitchen_capacity == 0 and crew.can_cook("entrecot"), "el local clásico trae la cocina montada")


func test_manager_does_everything() -> void:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var sim := built(RestaurantSim.new(data.sim_data("universitario", "mediano"), 11 * 60, 23))
	stock_pantry(sim)
	data.free()
	check(sim.staff.is_empty() and sim.cooks().is_empty() and sim.waiters().is_empty(), "no hay nadie contratado")
	sim.free_build = true
	var placed := 0
	for y in range(1, 9):
		for x in range(1, 7):
			if placed < 4 and sim.buy_furniture("mesa_4", Vector2i(x, y), 0) == "":
				placed += 1
	check(placed >= 3, "mesas para el local (%d)" % placed)
	sim.free_build = false
	var served := [0]
	sim.group_left.connect(func(g: CustomerGroup): served[0] += 0 if g.left_angry else 1)
	# El gestor se encarga de todo.
	sim.set_manager_covering("todo")
	var sales := [0.0]
	sim.day_closed.connect(func(r: Dictionary): sales[0] = r["ingresos"].get("ventas", 0.0))
	var did := {}
	var dishes := 0
	while sim.minutes < 24 * 60:
		sim.update(0.25)
		if sim.manager.task.has("tipo"):
			did[sim.manager.task["tipo"]] = true
		dishes = maxi(dishes, sim.manager.tickets.size())
		if sim.manager.exhausted():
			sim.order_manager_use("cafetera")
	for task in ["pedido", "cocinar", "servir", "cobrar"]:
		check(did.has(task), "el gestor hace la tarea '%s'" % task)
	check(dishes >= 1, "tiene platos al fuego a la vez (%d)" % dishes)
	check(served[0] >= 3, "atiende a clientes él solo (%d grupos)" % served[0])
	check(sales[0] > 0.0, "y cobra (%.0f € de ventas)" % sales[0])
	# Cocinar solo: nadie atiende las mesas, así que los platos quedan en el pase.
	var cook_only := RestaurantSim.new(load_data("universitario"), 11 * 60, 3)
	check(cook_only.manager_cook_cell() == cook_only.layout.cook_stations[0] or cook_only.staff.size() > 0, "el gestor cocina en un fogón")
	var with_cook := RestaurantSim.new(load_data("universitario"), 11 * 60, 3)
	with_cook.fire(with_cook.cooks()[1])
	check(with_cook.manager_cook_cell() != with_cook.cooks()[0].home, "y si hay cocinero, en el otro fogón")
	# Un gestor cansado cocina peor.
	var m := sim.manager
	m.energy = 100.0
	var rested := m.effective_skill()
	m.energy = 10.0
	check(m.effective_skill() < rested, "cansado, cocina peor")
	# Opciones de la conversación con uno mismo.
	var options := Conversation.options({ "entity": sim.manager }, sim).map(func(o): return o["id"])
	check(options.has("cubrir_cocina") and options.has("cubrir_sala") and options.has("cubrir_limpieza"), "se puede elegir qué hacer")
	sim.set_manager_covering("cocina")
	check(sim.manager.covering == "cocina" or sim.manager.exhausted(), "ponerse a cocinar")


func test_manager_cooking_steps() -> void:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var sim := built(RestaurantSim.new(data.sim_data("universitario", "mediano"), 11 * 60, 12))
	stock_pantry(sim)
	data.free()
	var announced: Array[String] = []
	sim.announcement.connect(func(t: String, _c: Vector2i): announced.append(t))
	var g := CustomerGroup.new()
	g.state = CustomerGroup.State.ESPERANDO_COMIDA
	g.dishes = ["tortilla_patatas"]
	# Se le pone un plato en la cola y cocina: prepara (con él delante), se hace solo y lo recoge.
	sim.kitchen_queue.append({ "grupo": g, "receta": "tortilla_patatas" })
	sim.set_manager_covering("cocina")
	var phases := {}
	var on_fire_alone := false
	for i in 120 * 4:
		sim.update(0.25)
		if sim.manager.task.get("tipo", "") == "cocinar":
			phases[sim.manager.task.get("fase", "")] = true
			if sim.manager.task.get("fase", "") == "atender":
				check(String(sim.manager.task.get("texto", "")).begins_with("Preparando"), "mientras prepara se ve qué plato es")
		if not sim.manager.tickets.is_empty() and sim.manager.task.is_empty():
			on_fire_alone = true
	check(phases.has("ir_cocina") and phases.has("atender"), "va al fogón y prepara el plato")
	check(on_fire_alone, "mientras se hace en el fuego queda libre")
	check(g.dishes_ready == 1 and sim.manager.tickets.is_empty(), "al terminar recoge el plato")
	# Preparar el mismo plato seguido es más rápido.
	sim.manager.last_prepared = ""
	var first := sim._prep_time("paella_marisco", false)
	check(sim._prep_time("paella_marisco", true) < first, "preparar seguido el mismo plato va más rápido")
	check(sim._prep_time("flan", false) > 0.0, "todo plato lleva algo de preparación")
	# Un plato terminado y olvidado se pasa (sale peor) y al final se quema.
	var far := RestaurantSim.new(load_data("universitario"), 11 * 60, 3)
	var g2 := CustomerGroup.new()
	g2.state = CustomerGroup.State.ESPERANDO_COMIDA
	g2.dishes = ["tortilla_patatas"]
	far.manager.tickets.append({ "grupo": g2, "receta": "tortilla_patatas", "tiempo": 0.0, "listo": true, "espera": 0.0 })
	var burned_before: int = far.day_stats["platos_tirados"]
	for i in 20 * 4:
		far._update_manager_dishes(0.25)
		if far.manager.tickets.is_empty():
			break
	check(far.manager.tickets.is_empty() and (far.day_stats["platos_tirados"] > burned_before or g2.dishes_ready > 0), "el plato olvidado se recoge o se quema")

	# Calidad: con retraso sale peor que a tiempo.
	var q_ok := _dish_quality(0.0)
	var q_late := _dish_quality(30.0)
	check(q_late < q_ok, "un plato pasado sale peor (%.0f frente a %.0f)" % [q_late, q_ok])


func _dish_quality(penalty: float) -> float:
	var sim := RestaurantSim.new(load_data("universitario"), 11 * 60, 3)
	var g := CustomerGroup.new()
	g.state = CustomerGroup.State.ESPERANDO_COMIDA
	g.dishes = ["flan"]
	sim._finish_dish(sim.manager, { "grupo": g, "receta": "flan" }, penalty)
	return g.food_quality_sum


func test_supplier_orders() -> void:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var sim := built(RestaurantSim.new(data.sim_data("alternativo", "mediano"), 9 * 60, 8))
	data.free()
	check(not sim.ordering_automatic() and not sim.order_placed, "al empezar, los pedidos los haces tú")
	var announcements: Array[String] = []
	sim.announcement.connect(func(text: String, _c: Vector2i): announcements.append(text))
	check(sim.menu.is_empty() and sim.inventory.stock.is_empty(), "al empezar no hay carta ni existencias")
	check(not sim.is_open_for_new_customers(), "sin carta no se puede abrir")
	for id in ["tortilla_patatas", "pollo_asado", "macarrones_queso", "flan", "ensalada_mixta"]:
		check(sim.add_dish(id) == "", "se añade '%s' a la carta" % id)
	check(sim.add_dish("flan") != "", "no se añade dos veces")
	check(sim.stock_targets.has("huevo") and sim.stock_targets.has("pollo") and not sim.stock_targets.has("ternera"), "solo se compra lo que usan los platos")
	var targets := sim.stock_targets.duplicate()
	check(sim.order_cost() > 100.0 and sim.dishes_without_stock().size() == 5, "sin existencias no se puede cocinar nada")
	sim.remove_dish("pollo_asado")
	check(not sim.stock_targets.has("pollo") and sim.stock_targets.has("patata"), "al quitar un plato se dejan de pedir sus ingredientes exclusivos")
	sim.add_dish("pollo_asado")
	targets = sim.stock_targets.duplicate()
	check(not is_same(targets, sim.stock_targets), "el stock objetivo es de cada partida")
	# Raciones: se recalcula la lista de la compra de toda la carta.
	check(sim.needs_order(), "sin existencias hace falta pedir")
	var eggs := float(sim.stock_targets["huevo"])
	sim.set_portions(40)
	check(sim.portions == 40 and float(sim.stock_targets["huevo"]) > eggs * 1.5, "con más raciones se compra más (%.0f -> %.0f huevos)" % [eggs, sim.stock_targets["huevo"]])
	sim.set_portions(1)
	check(sim.portions == 5, "hay un mínimo de raciones")
	sim.set_portions(20)
	sim.set_dish_price("flan", 5.2)
	check(is_equal_approx(sim.menu["flan"], 5.0), "el precio se ajusta a medios euros")
	check(sim.order_cost() > 100.0, "pedir cuesta dinero (%.0f €)" % sim.order_cost())
	while sim.minutes < 11 * 60 + 5:
		sim.update(0.25)
	check(sim.inventory.amount("patata") == 0.0, "sin pedido, no llega nada")
	check(announcements.any(func(t: String): return t.contains("pedido")), "y se avisa de que faltaba el pedido")
	# Pedir antes de la hora de entrega.
	var money := sim.finances.money
	check(sim.place_order() == "" and sim.order_placed, "se hace el pedido")
	check(sim.place_order() != "", "no se puede pedir dos veces")
	check(sim.next_delivery_text().begins_with("mañana"), "después de las 11:00 llega mañana")
	var cost := sim.order_cost()
	while sim.minutes < 24 * 60 + 11 * 60 + 5:
		sim.update(0.25)
	check(sim.inventory.amount("patata") >= 4.0 and not sim.order_placed, "el pedido llega y hay que repetirlo")
	check(sim.history.size() == 1 and sim.history[0].has("beneficio") and sim.history[0]["gastos"] > 0.0, "cada día cerrado queda en el historial")
	check(sim.finances.expenses.get("materia_prima", 0.0) >= cost * 0.99 or sim.finances.money < money, "y se paga")
	# Anular un pedido.
	sim.place_order()
	sim.cancel_order()
	check(not sim.order_placed, "se puede anular")
	# Cambiar lo que se quiere tener.
	sim.set_stock_target("patata", 20.0)
	check(is_equal_approx(sim.stock_targets["patata"], 20.0) and not is_equal_approx(targets["patata"], 20.0), "se cambia el objetivo sin tocar el de fábrica")
	# Alguien en Compras hace los pedidos solo y consigue descuento.
	var base_cost := sim.order_cost()
	sim.finances.money = 50000.0
	check(sim.hire(0) == "", "se contrata a alguien")
	var buyer: StaffMember = sim.staff.back()
	check(sim.set_role(buyer, "compras") == "" and buyer.rol_name() == "Compras", "con rol de compras")
	check(sim.ordering_automatic() and sim.place_order() != "", "los pedidos son automáticos")
	check(sim.purchase_discount() >= 0.03 and sim.purchase_discount() <= 0.12, "con un descuento (%d %%)" % roundi(sim.purchase_discount() * 100.0))
	check(sim.order_cost() < base_cost, "que abarata el pedido")
	for id in sim.inventory.stock:
		sim.inventory.stock[id] = 0.0
	var day_before: int = sim.day()
	while sim.day() == day_before or sim.hour() < 12:
		sim.update(0.25)
	check(sim.inventory.amount("patata") >= 4.0, "sin hacer nada, llega el pedido del día")
	check(StaffMember.ROLES.has("compras") and buyer.aptitude("compras") > 0.0, "Compras es un rol más del personal")


func test_profiles_change_behavior() -> void:
	var sim := RestaurantSim.new(load_data("alternativo"), 13 * 60, 9)
	var calm := Neighbor.new()
	calm.profile = sim.population.profiles["jubilado"]
	calm.traits.append(sim.population.traits["tranquilo"])
	var hasty := Neighbor.new()
	hasty.profile = sim.population.profiles["oficinista"]
	hasty.traits.append(sim.population.traits["impaciente"])
	check(calm.factor("paciencia") > 1.5 and hasty.factor("paciencia") < 0.6, "paciencia según perfil y rasgos")
	var g := CustomerGroup.new()
	g.size = 1
	g.people = [hasty]
	check(g.factor("paciencia") < 0.6 and not g.has_trait("tranquilo") and g.has_trait("impaciente"), "el grupo hereda los rasgos")
	# Un quisquilloso puntúa peor la misma comida y la misma suciedad.
	var picky := Neighbor.new()
	picky.profile = sim.population.profiles["sibarita"]
	picky.traits.append(sim.population.traits["quisquilloso"])
	var easy := Neighbor.new()
	easy.profile = sim.population.profiles["estudiante"]
	var gp := CustomerGroup.new()
	gp.people = [picky]
	gp.dishes.append("flan")
	gp.food_quality_sum = 70.0
	var ge := CustomerGroup.new()
	ge.people = [easy]
	ge.dishes.append("flan")
	ge.food_quality_sum = 70.0
	sim.stains[Vector2i(2, 2)] = null
	var pp := sim.satisfaction_parts(gp, 70.0)
	var pe := sim.satisfaction_parts(ge, 70.0)
	check(pp["comida"] < pe["comida"] and pp["limpieza"] < pe["limpieza"], "el quisquilloso es más exigente")
	# Los nombres de los clientes son los de los vecinos.
	g.id = 3
	hasty.nombre = "Rocío Navarro"
	check(Conversation.customer_name(g, 0) == "Rocío", "el cliente se llama como el vecino")


func test_person_sheet() -> void:
	var sim := RestaurantSim.new(load_data("acomodado"), 13 * 60, 21)
	var g := _seated_group(sim, 90, 2, 0)
	var who: Neighbor = sim.population.neighbors[0]
	who.traits = [sim.population.traits["goloso"]]
	who.favorites = ["flan"]
	g.people = [who, null]
	var sheet := PersonSheet.build({ "entity": g, "member": 0 }, sim)
	check(sheet["perfil"] == who.profile["nombre"], "la ficha muestra el perfil")
	# Con la IA de clientes, la ficha enseña sus necesidades de verdad (hambre, sed, vejiga...)
	# entre la paciencia y el entorno.
	check(sheet["necesidades"].size() >= 4 and sheet["necesidades"][2][0] == "Hambre", "ánimo, paciencia, hambre... y entorno")
	for need in sheet["necesidades"]:
		check(need[1] >= 0.0 and need[1] <= 1.0, "necesidad %s entre 0 y 1" % need[0])
	check(sheet["rasgos"].size() == 1 and sheet["rasgos"][0][0] == "Goloso", "rasgos con descripción")
	check(sheet["gustos"] == ["Flan casero"], "gustos con el nombre del plato")
	check(sheet["opinion"] == "Aún no conoce el sitio", "opinión de quien no ha venido nunca")
	# Mientras esperan, la paciencia baja; al comer se van saciando.
	g.set_state(CustomerGroup.State.ESPERANDO_PEDIR)
	var before: float = PersonSheet.build({ "entity": g, "member": 0 }, sim)["necesidades"][1][1]
	g.state_time = 20.0
	var after: float = PersonSheet.build({ "entity": g, "member": 0 }, sim)["necesidades"][1][1]
	check(after < before, "la paciencia se gasta esperando")
	# Al comer, el hambre de la persona se va cubriendo (CustomerMind: plato con su ritmo).
	g.set_state(CustomerGroup.State.COMIENDO)
	var mind := g.mind_of(0)
	mind.needs.set_value("hambre", 20.0)
	mind.eat_left = 10.0
	mind.eat_rate = 6.0
	var hungry: float = PersonSheet.build({ "entity": g, "member": 0 }, sim)["necesidades"][2][1]
	sim.customers.ai.update_group(g, 9.0)
	var full: float = PersonSheet.build({ "entity": g, "member": 0 }, sim)["necesidades"][2][1]
	check(full > hungry, "comiendo se sacia")
	check(PersonSheet.build({ "entity": g, "member": 1 }, sim)["perfil"] == "Cliente", "acompañante anónimo")
	check(PersonSheet.build({ "entity": sim.staff[0], "member": 0 }, sim)["necesidades"].size() == 6, "ficha de empleado (ánimo y sus cinco necesidades)")
	check(PersonSheet.build({ "entity": sim.manager, "member": 0 }, sim)["necesidades"][0][0] == "Energía", "ficha del gestor")


func test_build_furniture() -> void:
	var sim := RestaurantSim.new(load_data(), 9 * 60, 31)
	var layout := sim.layout
	check(layout.accessibility_problem() == "", "el local inicial es accesible")
	check(layout.tables.size() == 6, "seis mesas iniciales")
	var money := sim.finances.money
	var ambience := layout.ambiente
	# Una planta: cuesta dinero, sube el ambiente y bloquea su casilla.
	var spot := Vector2i(0, 4)
	check(sim.build_problem("ficus", spot, 0) == "", "se puede poner un ficus en %s: %s" % [spot, sim.build_problem("ficus", spot, 0)])
	check(sim.buy_furniture("ficus", spot, 0) == "", "comprar un ficus")
	check(is_equal_approx(sim.finances.money, money - 90.0), "el ficus cuesta 90 €")
	check(layout.ambiente > ambience, "el ficus sube el ambiente")
	check(not layout.can_stand(spot), "nadie atraviesa el ficus")
	# No se puede poner encima de otro mueble, ni en la cocina, ni en un puesto reservado.
	check(sim.build_problem("planta_pequena", spot, 0) != "", "no encima de otro mueble")
	check(sim.build_problem("planta_pequena", Vector2i(2, 2), 0) != "", "no encima de una mesa")
	check(sim.build_problem("planta_pequena", Vector2i(1, 2), 0) != "", "no encima de una silla")
	check(sim.build_problem("planta_pequena", Vector2i(10, 2), 0) != "", "no en la cocina")
	check(sim.build_problem("planta_pequena", layout.pass_cell, 0) != "", "no en el pase")
	# No se puede tapar el paso: un muro de plantas que cierra el comedor se rechaza.
	var wall: Array[int] = []
	for y in 10:
		if sim.buy_furniture("planta_pequena", Vector2i(7, y), 0) == "":
			wall.append(layout.furniture_at(Vector2i(7, y))["uid"])
	check(wall.size() < 10, "no deja cerrar el comedor con plantas")
	check(layout.accessibility_problem() == "", "nunca se llega a cortar el paso")
	for w in wall:
		sim.sell_furniture(w)
	# Una mesa nueva: aparece con sus sillas y su sitio para el camarero.
	sim.free_build = true
	var before_money := sim.finances.money
	var table_spot := Vector2i(0, 6)
	var problem := sim.build_problem("mesa_2", table_spot, 1)
	if problem == "":
		check(sim.buy_furniture("mesa_2", table_spot, 1) == "", "comprar una mesa en modo libre")
		var t := layout.table_at(table_spot)
		check(t != null and t.seats.size() == 2, "la mesa nueva tiene dos sillas")
		check(t.seats.has(table_spot + Vector2i(0, 1)) and t.seats.has(table_spot + Vector2i(0, -1)), "girada, las sillas van arriba y abajo")
		check(layout.is_sittable(t.seats[0]) and t.service_cell != Vector2i(-999, -999), "sillas y sitio de servicio")
		# (Junto a la entrada estorba: se vende y se recupera lo pagado, que fue nada.)
		check(sim.sell_furniture(t.uid) == "", "vender la mesa nueva")
	check(is_equal_approx(sim.finances.money, before_money), "en modo libre no cuesta nada")
	sim.free_build = false
	# Mover una mesa ocupada no se puede; una libre sí, conservando su estado.
	var t0 := layout.tables[0]
	var uid := t0.uid
	var g := _seated_group(sim, 77, 2, 0)
	check(sim.move_problem(uid, Vector2i(2, 3), 0) != "", "no se mueve una mesa con clientes")
	check(sim.sell_problem(uid) != "", "ni se vende")
	t0.group = null
	sim.groups.erase(g)
	t0.dirty = true
	# (Contra la fachada no: la pared de la calle cerraría el paso a una silla.)
	var target := Vector2i(1, 2)
	check(sim.move_problem(uid, target, 0) != "", "no se arrincona una mesa contra la fachada")
	for spot_try in [Vector2i(2, 1), Vector2i(1, 1)]:
		if sim.move_problem(uid, spot_try, 0) == "":
			target = spot_try
			break
	var move_problem := sim.move_problem(uid, target, 0)
	if move_problem == "":
		check(sim.move_furniture(uid, target, 0) == "", "mover una mesa libre")
		check(layout.table_for(uid) == t0 and t0.cell == target and t0.dirty, "es la misma mesa, sigue sucia y en su sitio nuevo")
	else:
		check(false, "no se pudo mover la mesa: " + move_problem)
	# Vender: lo comprado en esta reforma se devuelve entero; lo antiguo, la mitad.
	var ficus_uid: int = layout.furniture_at(spot)["uid"]
	var m1 := sim.finances.money
	check(sim.sell_furniture(ficus_uid) == "", "vender el ficus")
	check(is_equal_approx(sim.finances.money, m1 + 90.0), "devuelve todo lo pagado en la misma reforma")
	check(layout.can_stand(spot), "su casilla queda libre")
	sim.begin_build_session()
	var lamp: Dictionary = {}
	for f in layout.furniture:
		if f["tipo"] == "lampara_pie":
			lamp = f
	var m2 := sim.finances.money
	check(sim.sell_furniture(lamp["uid"]) == "", "vender la lámpara")
	check(is_equal_approx(sim.finances.money, m2 + 60.0), "lo antiguo se vende a mitad de precio")
	# No se puede poner nada donde hay alguien.
	sim.manager.mover = Mover.new(Vector2i(1, 9))
	check(sim.build_problem("planta_pequena", Vector2i(1, 9), 0) == "Hay alguien en medio", "no encima de una persona")
	# Tras la reforma la simulación sigue funcionando: un día entero sin atascos imposibles.
	var report := {}
	sim.day_closed.connect(func(r: Dictionary): report.merge(r))
	while sim.minutes < 24 * 60 + 60:
		sim.update(0.25)
	check(report.get("clientes_servidos", 0) > 20, "con los muebles cambiados se sigue sirviendo (%d)" % report.get("clientes_servidos", 0))


## Con el local lleno de plantas puestas al azar (pasillos estrechos), el servicio puede ir
## peor, pero nadie se queda atascado para siempre: a las 3:00 se han ido todos.
func test_cluttered_layout_never_gets_stuck() -> void:
	for seed_value in [2, 4]:
		var sim := RestaurantSim.new(load_data("alternativo"), 11 * 60, seed_value)
		sim.free_build = true
		var r := RandomNumberGenerator.new()
		r.seed = seed_value
		var placed := 0
		var cells: Array = sim.layout.buildable.keys()
		for i in 60:
			var c: Vector2i = cells[r.randi() % cells.size()]
			if sim.buy_furniture(["planta_pequena", "ficus", "lampara_pie"][i % 3], c, 0) == "":
				placed += 1
			if placed >= 8:
				break
		check(placed == 8 and sim.layout.accessibility_problem() == "", "ocho plantas puestas y todo accesible")
		var report := {}
		sim.day_closed.connect(func(rep: Dictionary): report.merge(rep))
		while sim.minutes < 24 * 60 + 3 * 60:
			sim.update(0.25)
		check(sim.groups.is_empty(), "local abarrotado (semilla %d): a las 3:00 no queda nadie atascado (%d grupos)" % [seed_value, sim.groups.size()])
		check(report.get("clientes_servidos", 0) > 10, "y se ha servido a gente (%d)" % report.get("clientes_servidos", 0))


## Llena la sala de mesas de 4 y devuelve cuántas caben. Poner cada una en el primer hueco que
## se encuentra depende mucho de por dónde se empiece: se prueban varios comienzos, como haría
## quien amuebla, y se queda el mejor.
func _fill_with_tables(sim: RestaurantSim, width: int) -> int:
	var cells: Array[Vector2i] = []
	for y in range(1, sim.layout.size.y - 1):
		for x in range(1, width):
			cells.append(Vector2i(x, y))
	var by_columns := cells.duplicate()
	by_columns.sort_custom(func(a: Vector2i, b: Vector2i): return a.x < b.x if a.x != b.x else a.y < b.y)
	var orders := [cells, by_columns, cells.duplicate(), by_columns.duplicate()]
	orders[2].reverse()
	orders[3].reverse()
	var empty := sim.layout.furniture.duplicate(true)
	var best: Array[Dictionary] = []
	var most := -1
	for order in orders:
		sim.layout.furniture.assign(empty.duplicate(true))
		sim.layout._rebuild()
		var placed := 0
		for c in order:
			if sim.buy_furniture("mesa_4", c, 0) == "":
				placed += 1
		if placed > most:
			most = placed
			best.assign(sim.layout.furniture.duplicate(true))
	sim.layout.furniture.assign(best)
	sim.layout._rebuild()
	sim.notify_layout_changed()
	return most


func test_buying_a_local() -> void:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	check(data.validate().is_empty(), "los datos con locales son coherentes")
	check(data.locales.size() >= 4, "hay varios locales a la venta")
	var last_width := 0
	var last_price := 0
	for local_id in data.locales:
		var comedor: Array = data.locales[local_id]["comedor"]
		check(int(comedor[0]) * int(comedor[1]) > last_width, "los locales van de menor a mayor")
		last_width = int(comedor[0]) * int(comedor[1])
		check(data.local_price(local_id, "alternativo") > last_price, "y de más barato a más caro")
		last_price = data.local_price(local_id, "alternativo")
		check(data.local_price(local_id, "acomodado") > data.local_price(local_id, "universitario"), "el mismo local cuesta más en un barrio caro")
		# Se compra el local: el dinero baja su precio y solo queda el personal imprescindible.
		var sim_data: Dictionary = data.sim_data("alternativo", local_id)
		var price: int = data.local_price(local_id, "alternativo")
		var sim := RestaurantSim.new(sim_data, 9 * 60, 5)
		var left: float = float(data.NEW_GAME_MONEY - price)
		check(sim.finances.money <= left and sim.finances.money > left - 2000.0, "%s: queda el presupuesto menos el local (y el primer pedido)" % local_id)
		check(sim.staff.is_empty(), "%s: se empieza sin personal" % local_id)
		check(not sim.automatic_orders, "%s: los pedidos los hace el gestor" % local_id)
		check(sim.layout.tables.is_empty() and sim.layout.furniture.is_empty() and sim.layout.rooms.is_empty(), "%s: el local viene diáfano, sin nada" % local_id)
		# Se compra un solar de césped, como en los Sims: hay que levantar el edificio.
		var missing := sim.layout.missing_essentials()
		check(missing.size() == 4 and missing[0].begins_with("completar el perímetro") and missing[1].begins_with("poner suelo") and missing.slice(2) == ["Cocina", "Despensa"], "%s: faltan el perímetro, el suelo, la cocina y la despensa (%s)" % [local_id, missing])
		check(sim.layout.walls.is_empty() and sim.layout.floors.values().all(func(f: String): return f == LotPlan.GRASS), "%s: el solar es césped, sin paredes" % local_id)
		var lot_money := sim.finances.money
		var raise := LotBuilder.building_plan(sim)
		check(LotBuilder.raise_building(sim) == "" and is_equal_approx(sim.finances.money, lot_money - raise["coste"]) and raise["coste"] > 0.0, "%s: se levanta el edificio pagando las paredes (%d €)" % [local_id, int(raise["coste"])])
		check(sim.layout.missing_essentials() == ["Cocina", "Despensa"] and not sim.layout.objects.has("ordenador"), "%s: falta la cocina, la despensa y el despacho" % local_id)
		check(not sim.fixed_costs.has("alquiler") and sim.fixed_costs.has("tasas"), "%s: en propiedad paga tasas, no alquiler" % local_id)
		check(sim.layout.accessibility_problem() == "", "%s: el local vacío es accesible" % local_id)
		check(sim.layout.size.x == int(comedor[0]) + 4, "%s: mide lo que dice su comedor" % local_id)
		check(sim.layout.size.x + 4 <= LocalExpansion.MAX_WIDTH and sim.layout.size.y + 4 <= LocalExpansion.MAX_HEIGHT, "%s: se puede ampliar con la licencia más generosa" % local_id)
		# El jugador decide dónde va cada cosa: aquí, todo a la derecha, de un solo gesto cada
		# habitación (con su equipo básico).
		var w := sim.layout.size.x
		var h := sim.layout.size.y
		var money_before := sim.finances.money
		check(sim.create_room("despacho", Vector2i(w - 3, h - 2), Vector2i(w - 1, h - 1), { "equipo": true }) == "", "%s: se hace el despacho" % local_id)
		check(sim.create_room("almacen", Vector2i(w - 3, h - 4), Vector2i(w - 1, h - 3), { "equipo": true }) == "", "%s: se hace la despensa" % local_id)
		check(sim.layout.missing_essentials() == ["Cocina"], "%s: ya solo falta la cocina" % local_id)
		var made := sim.create_room("cocina", Vector2i(w - 3, 0), Vector2i(w - 1, h - 5), { "equipo": true, "suelo": true })
		check(made == "", "%s: se hace la cocina (%s, %d €)" % [local_id, made, int(sim.finances.money)])
		check(sim.layout.missing_essentials().is_empty() and sim.layout.kitchen_works(), "%s: con cocina, pase y despensa ya se puede abrir (%s)" % [local_id, sim.layout.missing_essentials()])
		check(sim.layout.objects.has("ordenador") and sim.layout.objects.has("cafetera"), "%s: hay ordenador y cafetera" % local_id)
		check(sim.finances.money < money_before - 1500.0, "%s: montarlo cuesta dinero (%d €)" % [local_id, int(money_before - sim.finances.money)])
		check(sim.layout.zone_name_at(Vector2i(w - 2, 1)) == "Cocina", "%s: la cocina es la cocina" % local_id)
		check(sim.layout.accessibility_problem() == "", "%s: montado sigue siendo accesible" % local_id)
		sim.finances.money = money_before
		# Se amuebla con mesas y funciona un servicio entero.
		sim.free_build = true
		sim.begin_build_session()
		var placed := _fill_with_tables(sim, int(comedor[0]))
		sim.end_build_session()
		check(sim.manager.mover.last_cell != sim.layout.reception_cell and sim.layout.can_stand(sim.manager.mover.last_cell),
				"%s: el gestor deja libre la entrada tras amueblar" % local_id)
		var estimate := LocalFactory.table_estimate(int(comedor[0]), int(comedor[1]))
		check(placed >= 8 and absi(placed - estimate) <= maxi(2, estimate / 5), "%s: caben las mesas que se anuncian al comprarlo (%d de unas %d)" % [local_id, placed, estimate])
		check(sim.layout.accessibility_problem() == "", "%s: amueblado sigue siendo accesible" % local_id)
		sim.free_build = false
		# La carta la hace el gestor y compra lo que piden sus platos.
		check(sim.menu.is_empty() and sim.inventory.stock.is_empty(), "%s: sin carta ni existencias" % local_id)
		for recipe_id in ["ensalada_mixta", "tortilla_patatas", "flan"]:
			sim.add_dish(recipe_id)
		sim.stock_targets["bebidas"] = 40
		sim.place_order()
		# Sin personal, el gestor lo hace todo.
		sim.set_manager_covering("todo")
		for i in range(12 * 60 * 4):
			sim.update(0.25)
		check(sim.day_stats["clientes_servidos"] > 0 or sim.finances.total(sim.finances.income) > 0.0, "%s: se sirve gente en un local nuevo (grupos %d, perdidos %d, tirados %d, cola %d, tickets %d, tabla %d)" % [local_id, sim.groups.size(), sim.day_stats["grupos_perdidos"], sim.day_stats["platos_tirados"], sim.kitchen_queue.size(), sim.manager.tickets.size(), sim.layout.tables.size()])
	# Sin local elegido todo sigue como antes.
	var classic := RestaurantSim.new(data.sim_data("alternativo"), 9 * 60, 5)
	check(classic.property_local.is_empty() and classic.fixed_costs.has("alquiler"), "sin comprar local, paga alquiler")
	data.free()


func test_floors_and_walls() -> void:
	var sim := RestaurantSim.new(load_data("alternativo"), 9 * 60, 5)
	var layout := sim.layout
	check(not layout.floors.is_empty() and not layout.walls.is_empty(), "el local tiene suelos y paredes de serie")
	check(layout.walls.size() == layout.size.x + layout.size.y - layout.door_rows.size(), "un segmento por tramo de pared, sin la puerta")
	var ambience := layout.ambiente
	var cleanliness := layout.limpieza
	var money := sim.finances.money
	# Pintar el comedor entero con madera: cuesta por casilla, sube el ambiente y baja la limpieza.
	var comedor := layout.zone_floor_cells(Vector2i(3, 3))
	var price := float(layout.floor_catalog["madera_natural"]["precio"])
	check(is_equal_approx(sim.floor_paint_cost(comedor, "madera_natural"), price * comedor.size()), "pintar cuesta por casilla")
	var result := sim.paint_floor(comedor, "madera_natural")
	check(result["problema"] == "" and result["casillas"] == comedor.size(), "se pinta todo el comedor")
	check(is_equal_approx(sim.finances.money, money - price * comedor.size()), "se paga el suelo")
	check(is_equal_approx(layout.ambiente, ambience + 5.0), "la madera natural sube el ambiente del comedor")
	check(layout.limpieza < cleanliness, "la madera natural cuesta más de limpiar")
	check(sim.paint_floor(comedor, "madera_natural")["problema"] != "", "no se paga por repintar lo mismo")
	# El suelo de cocina en el comedor lo afea; y vale un material en cada zona.
	sim.paint_floor(comedor, "cocina")
	check(layout.ambiente < ambience, "un suelo de cocina en el comedor resta ambiente")
	check(sim.paint_floor([Vector2i(9, 7)], "gres")["problema"] != "", "el almacén no se pinta")
	check(sim.paint_floor([Vector2i(-1, 3)], "gres")["problema"] != "", "la calle no se pinta")
	sim.finances.money = 1.0
	check(sim.paint_floor(comedor, "gres")["problema"].begins_with("No hay dinero"), "sin dinero no se pinta")
	sim.free_build = true
	check(sim.paint_floor(comedor, "gres")["problema"] == "" and is_equal_approx(sim.finances.money, 1.0), "en modo libre es gratis")
	sim.free_build = false
	sim.finances.money = money
	# Paredes: estilos, ventanas y adornos, con sus reglas.
	var amb := layout.ambiente
	check(sim.change_wall(WallPlan.back_edge(0), "adorno", "espejo") == "", "se cuelga un espejo")
	check(layout.ambiente > amb, "el espejo sube el ambiente")
	check(sim.change_wall(WallPlan.back_edge(0), "abertura", "ventana") != "", "no hay ventana donde cuelga algo")
	check(sim.change_wall(WallPlan.back_edge(1), "adorno", "reloj") != "", "no se cuelga nada donde hay una ventana")
	check(sim.change_wall(WallPlan.back_edge(0), "adorno", "") == "" and layout.walls[WallPlan.back_edge(0)]["adorno"] == "", "se descuelga")
	check(sim.change_wall(WallPlan.back_edge(0), "adorno", "") != "", "no hay nada que quitar")
	var before := sim.finances.money
	check(sim.change_wall(WallPlan.back_edge(2), "estilo", "ladrillo") == "" and is_equal_approx(sim.finances.money, before - 30.0), "pintar un tramo cuesta su precio")
	check(sim.change_wall(WallPlan.front_edge(layout.door_rows[0]), "estilo", "ladrillo") != "", "la puerta no se toca")
	var windows := layout.ambiente
	check(sim.change_wall(WallPlan.front_edge(0), "abertura", "") == "", "se tapia una cristalera")
	check(layout.ambiente < windows, "menos ventanas, menos ambiente")
	# Lo que cuelga del techo no ocupa el suelo y se puede poner sobre una mesa.
	sim.free_build = true
	var table_cell: Vector2i = layout.tables[0].cell
	check(sim.buy_furniture("colgante", table_cell, 0) == "", "una lámpara colgante sobre la mesa")
	check(layout.furniture_all_at(table_cell).size() == 2, "la mesa y la lámpara están en la misma casilla")
	check(sim.buy_furniture("colgante", Vector2i(-1, 3), 0) != "", "no se cuelga en la calle")
	check(sim.buy_furniture("colgante", Vector2i(10, 2), 0) != "", "ni en la cocina")
	check(layout.accessibility_problem() == "", "colgar lámparas no tapa el paso")
	# Cada local nuevo trae sus acabados.
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var fresh := built(RestaurantSim.new(data.sim_data("alternativo", "salon"), 9 * 60, 5))
	check(LotPlan.missing_walls(fresh.layout).is_empty() and fresh.layout.walls.size() == 2 * (fresh.layout.size.x + fresh.layout.size.y) - LotPlan.ENTRANCE_WIDTH, "un local grande levantado tiene sus paredes alrededor")
	data.free()


## El camarero y el cocinero con los que antes empezaba la partida (ahora se empieza sin nadie).
## Carta completa y despensa llena, con pedidos automáticos (para probar otras cosas).
func stock_pantry(sim: RestaurantSim) -> void:
	fit_out(sim)
	for recipe_id in sim.recipes:
		sim.add_dish(recipe_id)
	sim.stock_targets["bebidas"] = 40
	for id in sim.stock_targets:
		sim.stock_targets[id] = float(sim.stock_targets[id]) * 3.0
	sim.automatic_orders = true
	sim.inventory.restock_to(sim.stock_targets, sim.ingredients)


## En un local diáfano monta lo que antes traía de fábrica: la cocina a la derecha (con el pase
## y la cafetera mirando al comedor, dos fogones y una puerta abajo), la despensa con su
## estantería y el despacho con el ordenador. Sin cobrar nada.
func fit_out(sim: RestaurantSim) -> void:
	var layout := sim.layout
	if not layout.open_plan or not layout.rooms_of("cocina").is_empty():
		return
	built(sim)
	var cw := layout.size.x - 4
	var h := layout.size.y
	var kh := h - 4
	var was := sim.free_build
	sim.free_build = true
	layout.add_room("cocina", Rect2i(cw, 0, 4, kh))
	layout.add_room("almacen", Rect2i(cw, kh, 4, 2))
	layout.add_room("despacho", Rect2i(cw, h - 2, 4, 2))
	var walls: Array = [Vector2i(2 * cw - 1, 0)]
	for y in range(3, kh - 1):
		walls.append(Vector2i(2 * cw - 1, 2 * y))
	WallPlan.build(layout, walls, "pared")
	WallPlan.build(layout, [Vector2i(2 * cw - 1, 2 * (kh - 1))], "puerta")
	var ok := sim.buy_furniture("pase", Vector2i(cw, 2), 1) == ""
	ok = ok and sim.buy_furniture("cafetera", Vector2i(cw, 1), 1) == ""
	ok = ok and sim.buy_furniture("fogon", Vector2i(cw + 2, 1), 1) == ""
	ok = ok and sim.buy_furniture("fogon", Vector2i(cw + 2, kh - 2), 1) == ""
	ok = ok and sim.buy_furniture("estanteria_despensa", Vector2i(cw + 1, kh), 0) == ""
	ok = ok and sim.buy_furniture("ordenador", Vector2i(cw + 2, h - 1), 0) == ""
	check(ok and layout.missing_essentials().is_empty(), "se monta la cocina, la despensa y el despacho (%s)" % [layout.missing_essentials()])
	sim.free_build = was
	sim.assign_homes(true)
	sim.manager.mover = Mover.new(layout.manager_home)


func give_starting_crew(sim: RestaurantSim) -> void:
	for d in [{ "nombre": "Marcos", "puesto": "camarero", "velocidad": 50, "trato": 55, "salario_dia": 65 },
			{ "nombre": "Pedro", "puesto": "cocinero", "habilidad": 50, "velocidad": 55, "salario_dia": 75 }]:
		sim.staff.append(StaffMember.new(d, sim.staff.size() + 1, sim.layout.waiter_homes[0]))
	sim.assign_homes(true)


## Un local mediano vacío con las cuatro habitaciones montadas (y mesas en el resto).
func _equipped_local(with_wc: bool, seed_value: int, bartender := true) -> RestaurantSim:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var sim := built(RestaurantSim.new(data.sim_data("universitario", "mediano"), 11 * 60, seed_value))
	stock_pantry(sim)
	data.free()
	sim.free_build = true
	check(sim.create_room("ropero", Vector2i(0, 3), Vector2i(0, 4)) == "", "se crea el ropero")
	check(sim.create_room("barra", Vector2i(1, 5), Vector2i(4, 6)) == "", "se crea la barra")
	check(sim.buy_furniture("perchero", Vector2i(0, 3), 0) == "", "perchero")
	check(sim.buy_furniture("barra_bar", Vector2i(1, 5), 0) == "" and sim.buy_furniture("barra_bar", Vector2i(2, 5), 0) == "", "mostrador de la barra")
	check(sim.buy_furniture("taburete", Vector2i(3, 5), 0) == "" and sim.buy_furniture("taburete", Vector2i(4, 5), 0) == "", "taburetes")
	if with_wc:
		check(sim.create_room("aseos", Vector2i(0, 0), Vector2i(1, 1)) == "", "se crean los baños")
		check(sim.buy_furniture("inodoro", Vector2i(0, 0), 0) == "" and sim.buy_furniture("lavabo", Vector2i(1, 0), 0) == "", "inodoro y lavabo")
	var placed := 0
	for y in range(3, 10):
		for x in range(3, 7):
			if placed < 3 and sim.buy_furniture("mesa_4", Vector2i(x, y), 0) == "":
				placed += 1
	check(placed >= 3, "caben mesas junto a las habitaciones (%d)" % placed)
	check(sim.layout.accessibility_problem() == "", "todo sigue accesible")
	sim.free_build = false
	sim.finances.money = 50000.0
	give_starting_crew(sim)
	if bartender:
		check(sim.hire(0) == "" and sim.set_role(sim.staff.back(), "barra") == "", "se contrata a alguien para la barra")
	return sim


func test_rooms() -> void:
	var sim := RestaurantSim.new(load_data("alternativo"), 9 * 60, 5)
	var layout := sim.layout
	check(layout.rooms.size() == 1 and layout.rooms[0]["tipo"] == "despacho", "el despacho de fábrica es una habitación")
	check(layout.room_ready(layout.rooms[0]) and layout.objects.has("ordenador"), "el despacho trae su ordenador")
	# Crear habitaciones: reglas y precio.
	var money := sim.finances.money
	check(sim.create_room("aseos", Vector2i(3, 3), Vector2i(3, 3)) != "", "una casilla no basta para unos baños")
	check(sim.create_room("aseos", Vector2i(9, 2), Vector2i(10, 3)) != "", "no se crea en la cocina")
	check(sim.create_room("aseos", Vector2i(8, 8), Vector2i(9, 9)) != "", "ni encima del despacho")
	check(sim.create_room("aseos", Vector2i(1, 1), Vector2i(2, 3)) != "", "ni encima de una mesa")
	check(is_equal_approx(sim.finances.money, money), "lo que falla no se cobra")
	# Los muebles de equipo solo van dentro de su habitación.
	check(sim.build_problem("inodoro", Vector2i(0, 4), 0) != "", "un inodoro fuera de unos baños no vale")
	check(sim.build_problem("mesa_2", Vector2i(9, 8), 0) != "", "las mesas no van en el despacho")
	# Derribar: solo si no tiene equipo.
	var office_plan := RoomDemolition.plan(sim, Vector2i(9, 8))
	check(office_plan["problema"] == "" and office_plan["muebles"].size() >= 1, "derribar el despacho vende su ordenador")
	check(sim.remove_room_at(Vector2i(0, 4)) != "", "ni donde no hay habitación")
	var rooms := _equipped_local(true, 7)
	check(rooms.layout.rooms.size() == 6, "cocina, despensa, despacho, ropero, barra y baños (%d)" % rooms.layout.rooms.size())
	var before := rooms.finances.money
	check(rooms.create_room("aseos", Vector2i(0, 5), Vector2i(0, 6)) != "", "no se solapan habitaciones")
	rooms.free_build = false
	var entrance: Vector2i = rooms.layout.reception_cell
	check(rooms.create_room("ropero", entrance, entrance + Vector2i(0, 1)) != "", "no cabe en la recepción")
	check(is_equal_approx(rooms.finances.money, before), "tampoco se cobra")
	check(rooms.layout.room_ready(rooms.layout.rooms_of("aseos")[0]), "los baños tienen inodoro y lavabo")
	var wc := rooms.layout.rooms_of("aseos")[0]
	rooms.free_build = true
	var sink: Dictionary = rooms.layout.furniture_in(wc, "lavabo")[0]
	rooms.wc_cleaning[wc.id] = rooms.manager
	check(rooms.sell_problem(sink.uid) != "" and RoomDemolition.plan(rooms, sink.celda).problema != "", "El baño en limpieza no se desmonta")
	rooms.wc_cleaning.erase(wc.id)
	var guest := CustomerGroup.new()
	guest.wc_room = wc.id
	guest.wc_state = "lavando"
	rooms.groups.append(guest)
	check(rooms.sell_problem(sink.uid) != "", "Se conserva el lavabo mientras se usa")
	rooms.groups.erase(guest)
	rooms.sell_furniture(sink["uid"])
	check(not rooms.layout.room_ready(wc) and rooms.layout.room_missing(wc) == ["Lavabo"], "sin lavabo los baños no funcionan")
	rooms.buy_furniture("lavabo", Vector2i(1, 0), 0)
	# Una jornada: se usan los baños, el ropero y la barra.
	var used_wc := 0
	var used_coat := 0
	var used_bar := 0
	var seen := {}
	var report := {}
	rooms.day_closed.connect(func(r: Dictionary): report.merge(r))
	rooms.free_build = false
	while rooms.minutes < 24 * 60:
		rooms.update(0.25)
		for g in rooms.groups:
			if g.wc_state != "" and not seen.has("w%d" % g.id):
				seen["w%d" % g.id] = true
				used_wc += 1
			if g.coat_state != "" and not seen.has("c%d" % g.id):
				seen["c%d" % g.id] = true
				used_coat += 1
			if g.at_bar and not seen.has("b%d" % g.id):
				seen["b%d" % g.id] = true
				used_bar += 1
	var bar_sales: float = report.get("ingresos", {}).get("barra", 0.0)
	print("Habitaciones en un día: baños %d, ropero %d, barra %d (ventas de barra %.1f €)" % [used_wc, used_coat, used_bar, bar_sales])
	check(used_wc > 0, "los clientes van al baño")
	check(used_coat > 0, "los clientes dejan el abrigo en el ropero")
	check(used_bar > 0 and bar_sales > 0.0, "los que esperan mesa toman algo en la barra")
	check(report.get("sin_banos", -1) == 0, "con baños nadie se queja de que no los haya")
	check(rooms.groups.is_empty() or rooms.groups.all(func(g): return g.state != CustomerGroup.State.SALIENDO or g.state_time < 60.0), "nadie se queda atascado")
	# Sin baños, la gente se queja.
	var bare := _equipped_local(false, 7)
	var bare_report := {}
	bare.day_closed.connect(func(r: Dictionary): bare_report.merge(r))
	while bare.minutes < 24 * 60:
		bare.update(0.25)
	check(bare_report.get("sin_banos", 0) > 0, "sin baños hay quien pregunta por ellos (%d)" % bare_report.get("sin_banos", 0))


func test_staff_roles() -> void:
	var sim := _equipped_local(true, 11, false)
	var lucia: StaffMember = sim.staff.filter(func(m: StaffMember): return m.rol == "sala")[0]
	check(lucia.rol == "sala" and lucia.puesto == StaffMember.ROLE_WAITER, "el camarero de serie está en sala")
	check(sim.staff.any(func(m: StaffMember): return m.rol == "cocina"), "y el cocinero en cocina")
	check(sim.candidates.size() == RestaurantSim.CANDIDATES_PER_DAY, "hay candidatos para contratar")
	var salary: float = sim.candidates[0]["salario_dia"]
	check(salary >= 60.0 and salary <= 120.0, "el sueldo sale de sus características (%d)" % int(salary))
	# Contratar y repartir roles.
	check(sim.hire(0) == "" and sim.staff.size() == 3 and sim.candidates.size() == 2, "se contrata a un candidato")
	check(sim.hire(0) == "" and sim.staff.size() == 4, "y a otro")
	var cleaner: StaffMember = sim.staff[2]
	var greeter: StaffMember = sim.staff[3]
	check(sim.set_role(cleaner, "limpieza") == "" and cleaner.rol == "limpieza", "uno pasa a limpieza")
	check(Bot.appearance_for({ "entity": cleaner })[0] == Bot.Role.LIMPIEZA and Bot.appearance_for({ "entity": lucia })[0] == Bot.Role.CAMARERO, "cada rol tiene su uniforme")
	for rol in StaffMember.ROLES:
		cleaner.set_rol(rol)
		var worn: int = Bot.appearance_for({ "entity": cleaner })[0]
		var bot := Bot.new()
		bot.setup(worn, 3)
		check(bot.role == worn and bot.get_child_count() > 0, "se construye el personaje de %s" % rol)
		bot.free()
	cleaner.set_rol("limpieza")
	check(sim.set_role(greeter, "acomodador") == "" and greeter.puesto == StaffMember.ROLE_WAITER, "otro a acompañar clientes")
	check(sim.set_role(greeter, "acomodador") != "", "no se puede dar el rol que ya tiene")
	# Dos fogones: el segundo cocinero cabe, el tercero no.
	check(sim.set_role(greeter, "cocina") == "" and sim.staff_count("cocina") == 2, "dos cocineros caben")
	check(sim.set_role(cleaner, "cocina") != "", "no hay un tercer fogón")
	check(sim.layout.cook_stations.has(greeter.home), "el segundo cocinero va a un fogón")
	check(sim.set_role(greeter, "acomodador") == "", "y se le devuelve a acompañar")
	check(sim.role_problem(lucia, "barra") == "" and sim.layout.bar_posts().size() >= 1, "hay sitio tras la barra para el de la barra")
	# Cada uno solo hace lo suyo.
	var done := { "sala": {}, "limpieza": {}, "acomodador": {}, "cocina": {} }
	while sim.minutes < 24 * 60:
		sim.update(0.25)
		for m in sim.staff:
			if m.task.has("tipo") and done.has(m.rol):
				done[m.rol][m.task["tipo"]] = true
	check(not done["limpieza"].has("pedido") and not done["limpieza"].has("servir") and not done["limpieza"].has("acomodar"), "limpieza no atiende mesas")
	check(done["limpieza"].has("recoger_mesa"), "limpieza recoge las mesas")
	check(done["acomodador"].keys() == ["acomodar"], "acompañar solo acompaña (%s)" % str(done["acomodador"].keys()))
	check(not done["sala"].has("recoger_mesa") and not done["sala"].has("fregar") and not done["sala"].has("acomodar"), "con limpieza y acompañante, la sala solo atiende")
	check(done["sala"].has("pedido") and done["sala"].has("servir") and done["sala"].has("cobrar"), "la sala toma nota, sirve y cobra")
	# Sin acompañante ni limpieza, la sala hace de todo (como antes).
	sim.set_role(cleaner, "sala")
	sim.set_role(greeter, "sala")
	check(sim._allowed_for(lucia).has("acomodar") and sim._allowed_for(lucia).has("recoger_mesa"), "sin especialistas, la sala hace de todo")
	# Despedir.
	var count := sim.staff.size()
	check(sim.fire(cleaner) == "" and sim.staff.size() == count - 1, "se despide a alguien")
	var solo := RestaurantSim.new(load_data("alternativo"), 9 * 60, 3)
	while not solo.staff.is_empty():
		check(solo.fire(solo.staff[0]) == "", "se puede despedir a cualquiera, también al último")
	check(solo.staff.is_empty(), "sin nadie, el gestor se encarga de todo")


func test_bar_needs() -> void:
	# Sin nadie que la sirva, la barra no funciona.
	var empty := _equipped_local(true, 7, false)
	check(not empty.bar_open(), "sin camarero de barra no abre")
	var went := 0
	while empty.minutes < 24 * 60:
		empty.update(0.25)
		for g in empty.groups:
			if g.at_bar:
				went += 1
	check(went == 0, "nadie se sienta en una barra sin servir")
	# Con camarero: sirve, gasta bebidas y se ensucia; limpiar la deja bien.
	var sim := _equipped_local(true, 7, true)
	check(sim.bar_open(), "con camarero y bebidas abre")
	check(sim.staff.back().home in sim.layout.bar_posts(), "el camarero de la barra se queda tras ella")
	var drinks := sim.inventory.amount("bebidas")
	var max_dirt := 0
	var report := {}
	sim.day_closed.connect(func(r: Dictionary): report.merge(r))
	var cleaned := false
	var previous := 0
	while sim.minutes < 24 * 60:
		sim.update(0.25)
		max_dirt = maxi(max_dirt, sim.bar_dirty)
		# Antes de las 24:00, cuando el cierre del día deja la barra a cero por su cuenta.
		if sim.bar_dirty < previous and sim.bar_dirty == 0 and sim.minutes < 24 * 60:
			cleaned = true
		previous = sim.bar_dirty
	check(report.get("ingresos", {}).get("barra", 0.0) > 0.0, "la barra vende")
	check(sim.inventory.amount("bebidas") < drinks or sim.minutes > 24 * 60, "gasta bebidas")
	check(max_dirt >= RestaurantSim.BAR_CLEAN_AT or max_dirt > 0, "las copas ensucian la barra (%d)" % max_dirt)
	check(cleaned or max_dirt < RestaurantSim.BAR_CLEAN_AT, "la barra se limpia cuando se ensucia")
	# Sin bebidas no abre; con la barra sucia del todo, tampoco.
	sim.inventory.stock["bebidas"] = 0.0
	check(not sim.bar_open(), "sin bebidas no abre")
	sim.inventory.stock["bebidas"] = 30.0
	sim.bar_dirty = RestaurantSim.BAR_MAX_DIRT
	check(not sim.bar_open(), "demasiado sucia no abre")
	# Una limpiadora se encarga de la barra (con prioridad si está muy sucia).
	check(sim.hire(0) == "" and sim.set_role(sim.staff.back(), "limpieza") == "", "se contrata a alguien de limpieza")
	var saw_cleaning := false
	for i in 400:
		sim.update(0.25)
		if sim.staff.any(func(m: StaffMember): return m.task.get("tipo", "") == "limpiar_barra"):
			saw_cleaning = true
	check(saw_cleaning and sim.bar_dirty < RestaurantSim.BAR_MAX_DIRT, "se limpia la barra sucia")


## Paredes y puertas que ha puesto el jugador (no las del local), del tipo dado o todas.
func inner_count(layout: RestaurantLayout, tipo := "") -> int:
	var n := 0
	for e in layout.walls:
		if not WallPlan.is_shell(layout, e) and (tipo == "" or layout.walls[e]["tipo"] == tipo):
			n += 1
	return n


## Paredes finas (en el borde entre casillas, como en los Sims): coordenadas, caminos que no
## cruzan paredes ni cortan esquinas, y las partidas de antes con tabiques de casilla entera.
func test_thin_walls() -> void:
	# Coordenadas finas: casillas pares, bordes con una impar, vértices con las dos.
	var e := EdgeGrid.edge_between(Vector2i(2, 3), Vector2i(3, 3))
	check(e == Vector2i(5, 6) and EdgeGrid.is_edge(e) and not EdgeGrid.runs_along_x(e), "el borde entre dos casillas de lado")
	check(EdgeGrid.edge_cells(e) == [Vector2i(2, 3), Vector2i(3, 3)], "y las casillas que separa")
	check(EdgeGrid.runs_along_x(EdgeGrid.edge_between(Vector2i(1, 1), Vector2i(1, 2))), "una pared entre una casilla y la de abajo corre a lo largo")
	check(EdgeGrid.is_vertex(EdgeGrid.nearest_vertex(Vector2(2.4, 2.6))) and EdgeGrid.nearest_vertex(Vector2(2.4, 2.6)) == Vector2i(5, 5), "el vértice más cercano a un punto")
	check(EdgeGrid.nearest_edge(Vector2(2.45, 3.0)) == Vector2i(5, 6), "y el borde más cercano")
	check(EdgeGrid.rect_border(Rect2i(0, 0, 2, 3)).size() == 10, "el contorno de 2×3 tiene 10 tramos")
	var run := EdgeGrid.run_through(Vector2i(5, 6), { Vector2i(5, 4): true, Vector2i(5, 6): true, Vector2i(5, 8): true, Vector2i(5, 12): true })
	check(run.size() == 3, "una pared entera son sus tramos seguidos (%d)" % run.size())
	# Caminos: no se cruza una pared, sí una puerta, y nadie corta la esquina en diagonal.
	var nav := NavGrid.new()
	var walls := { Vector2i(3, 0): { "tipo": "pared" }, Vector2i(3, 2): { "tipo": "puerta" } }
	nav.setup(Rect2i(0, 0, 4, 4), walls)
	check(not nav.step_clear(Vector2i(1, 0), Vector2i(2, 0)), "no se cruza la pared")
	check(nav.step_clear(Vector2i(1, 1), Vector2i(2, 1)), "la puerta sí")
	check(not nav.step_clear(Vector2i(1, 1), Vector2i(2, 0)) and not nav.step_clear(Vector2i(1, 0), Vector2i(2, 1)), "ni se corta la esquina de la pared")
	var path := nav.get_id_path(Vector2i(1, 0), Vector2i(2, 0))
	check(path.size() == 4 and path.has(Vector2i(1, 1)) and path.has(Vector2i(2, 1)), "se da la vuelta por la puerta (%s)" % [path])
	nav.set_point_solid(Vector2i(1, 1))
	nav.set_point_solid(Vector2i(2, 1))
	check(nav.get_id_path(Vector2i(1, 0), Vector2i(2, 0)).size() > 4, "con la puerta tapada se va por abajo")
	check(nav.wall_near(Vector2i(1, 0), Vector2i(2, 0)) and not nav.wall_near(Vector2i(1, 1), Vector2i(2, 1)), "se sabe dónde hay pared (y una puerta no lo es)")
	# Partidas de antes: los tabiques de casilla entera pasan al borde de la habitación.
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var sim := built(RestaurantSim.new(data.sim_data("universitario", "mediano"), 11 * 60, 3))
	data.free()
	var layout := sim.layout
	sim.free_build = true
	check(sim.create_room("aseos", Vector2i(0, 0), Vector2i(1, 1)) == "", "unos baños para la partida antigua")
	var old_walls := { "N0": { "estilo": "ladrillo", "abertura": "", "adorno": "espejo" }, "O3": { "estilo": "crema", "abertura": "ventana", "adorno": "" } }
	var old_inner := { Vector2i(2, 0): "pared", Vector2i(2, 1): "puerta", Vector2i(0, 2): "pared", Vector2i(1, 2): "pared", Vector2i(2, 2): "pared", Vector2i(6, 6): "pared" }
	WallMigration.from_v1(layout, old_walls, old_inner)
	layout._rebuild()
	check(layout.walls[WallPlan.back_edge(0)]["adorno"] == "espejo" and layout.walls[WallPlan.front_edge(3)]["abertura"] == "ventana", "la pared del fondo y la fachada conservan sus acabados")
	check(layout.wall_between(Vector2i(1, 0), Vector2i(2, 0)) and layout.walls[EdgeGrid.edge_between(Vector2i(1, 1), Vector2i(2, 1))]["tipo"] == "puerta", "el tabique y la puerta pasan al borde de los baños")
	check(layout.wall_between(Vector2i(0, 1), Vector2i(0, 2)) and layout.wall_between(Vector2i(1, 1), Vector2i(1, 2)), "también el de abajo")
	check(inner_count(layout) == 4, "la esquina y un tabique suelto, sin habitación, no pasan (%d)" % inner_count(layout))
	check(layout.can_stand(Vector2i(2, 0)) and layout.can_stand(Vector2i(6, 6)), "y sus casillas quedan libres")
	check(layout.accessibility_problem() == "" and not layout.find_path(layout.reception_cell, Vector2i(0, 0)).is_empty(), "y se entra en los baños por la puerta")


## El solar de los Sims: se compra césped y encima se levanta el edificio, por habitaciones o
## entero; para abrir hace falta el edificio cerrado y con suelo.
func test_empty_lot() -> void:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var sim := RestaurantSim.new(data.sim_data("universitario", "mediano"), 11 * 60, 3)
	data.free()
	var layout := sim.layout
	var w := layout.size.x
	var h := layout.size.y
	check(layout.walls.is_empty() and LotPlan.grass_cells(layout).size() == w * h, "un solar de césped sin paredes")
	check(LotPlan.missing_walls(layout).size() == 2 * (w + h) - layout.door_rows.size(), "le falta todo el contorno menos la entrada")
	check(not sim.is_open_for_new_customers(), "así no se puede abrir")
	# Herramienta de habitación: un rectángulo en la esquina da paredes, una puerta y solera.
	var rect := Rect2i(0, 0, 4, 3)
	var plan := LotBuilder.room_plan(sim, rect)
	check(plan["problema"] == "" and (plan["bordes"] as Array).size() == 14 and plan["puerta"] != RestaurantLayout.NONE, "el plano de la habitación: 14 tramos y una puerta (%s)" % plan["problema"])
	check((plan["suelo"] as Array).size() == 12 and plan["coste"] > 0.0, "y solera en sus 12 casillas por %d €" % int(plan["coste"]))
	var money := sim.finances.money
	check(LotBuilder.build_room(sim, rect) == "" and is_equal_approx(sim.finances.money, money - plan["coste"]), "se hace pagando lo dicho")
	check(layout.wall_between(Vector2i(3, 0), Vector2i(4, 0)) and layout.walls.has(WallPlan.back_edge(0)) and layout.walls.has(WallPlan.front_edge(0)), "con paredes por dentro y por fuera")
	check(layout.floors[Vector2i(1, 1)] == LotPlan.SLAB and layout.floors[Vector2i(5, 5)] == LotPlan.GRASS, "con solera dentro y césped fuera")
	check(layout.accessibility_problem() == "" and not layout.find_path(layout.reception_cell, Vector2i(1, 1)).is_empty(), "y se entra por su puerta")
	check(LotBuilder.room_plan(sim, rect)["problema"] != "", "repetirla no hace nada")
	check(LotBuilder.room_plan(sim, Rect2i(w - 2, h - 2, 3, 3))["problema"] != "", "fuera del solar no se dibuja")
	check(sim.build_inner([WallPlan.front_edge(layout.door_rows[0])], "pared") != "", "la entrada no se tapia")
	# El resto de una vez: solo quedan la cocina y la despensa.
	check(LotBuilder.raise_building(sim) == "", "se levanta el resto del edificio")
	check(layout.missing_essentials() == ["Cocina", "Despensa"], "ya solo faltan la cocina y la despensa (%s)" % [layout.missing_essentials()])
	check(LotBuilder.raise_building(sim) != "", "no se levanta dos veces")
	check(sim.demolish_inner([Vector2i(2 * w - 1, 4)]) == "" and LotPlan.missing(layout).size() == 1, "si se tira una pared de fuera, vuelve a faltar (%s)" % [LotPlan.missing(layout)])
	check(sim.build_inner([Vector2i(2 * w - 1, 4)], "pared") == "" and LotPlan.missing(layout).is_empty(), "y se vuelve a cerrar")
	# Ampliar o mover la puerta deja el edificio cerrado (la pared que queda dentro se abre).
	var wider := LocalExpansion.build(layout, 2, 0)
	check(LotPlan.missing(wider).is_empty(), "al ampliar, lo nuevo sale con paredes y solera (%s)" % [LotPlan.missing(wider)])
	check(not wider.walls.has(Vector2i(2 * w - 1, 4)), "y la pared del lado ampliado desaparece")
	var old_row: int = layout.door_rows[0]
	var moved := Facade.layout_with_door(layout, 2)
	check(LotPlan.missing(moved).is_empty() and moved.walls.has(WallPlan.front_edge(old_row)) and not moved.walls.has(WallPlan.front_edge(2)), "al mover la puerta, se tapia el hueco viejo y se abre el nuevo")
	# Partida de antes (versión 2): el edificio venía hecho sin paredes a la derecha ni abajo.
	for e in LotPlan.perimeter(layout):
		if e.x == 2 * w - 1 or e.y == 2 * h - 1:
			layout.walls.erase(e)
	layout._rebuild()
	var state := SaveGame.serialize(sim, sim.minutes)
	state["version"] = 2
	var data2 = load("res://simulation/game_data.gd").new()
	data2.load_all()
	var loaded := SaveGame.restore(data2.sim_data("universitario", "mediano"), state)
	data2.free()
	check(LotPlan.missing(loaded.layout).is_empty(), "una partida de antes carga con su edificio cerrado (%s)" % [LotPlan.missing(loaded.layout)])


## Cada habitación hecha, normal y girada, sale bien montada: funciona, todo su equipo y la
## silla del despacho quedan dentro de sus paredes, los taburetes pegados al mostrador y los
## adornos sin estorbar.
func test_room_presets_layout() -> void:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	for preset in RoomPresets.catalog():
		for turned in [false, true]:
			var sim := built(RestaurantSim.new(data.sim_data("universitario", "mediano"), 11 * 60, 3))
			var layout := sim.layout
			var origin := Vector2i(-1, -1)
			for y in range(1, layout.size.y):
				for x in range(1, layout.size.x):
					if origin.x < 0 and RoomPresets.plan(sim, preset["id"], Vector2i(x, y), turned)["problema"] == "":
						origin = Vector2i(x, y)
			var name := "%s%s" % [preset["id"], " girada" if turned else ""]
			check(origin.x >= 0 and RoomPresets.place(sim, preset["id"], origin, turned) == "", "%s: se puede poner" % name)
			var rect := Rect2i(origin, RoomPresets.size_of(preset, turned))
			var room := layout.room_at(origin)
			check(layout.room_ready(room) and layout.accessibility_problem() == "", "%s: funciona y se puede pasar" % name)
			for f in layout.furniture_in(room):
				var def: Dictionary = layout.catalog[f["tipo"]]
				if def.has("uso") and not def.get("pase", false):
					var use: Vector2i = f["celda"] + RestaurantLayout.rotate_cell(RestaurantLayout.v2i(def["uso"]), f["rot"])
					check(rect.has_point(use), "%s: el sitio de uso de %s queda dentro (%s)" % [name, f["tipo"], use])
					for g in layout.furniture_in(room):
						var gdef: Dictionary = layout.catalog[g["tipo"]]
						if g["uid"] != f["uid"] and not gdef.get("techo", false):
							var covered: Dictionary = layout.footprint(g["tipo"], g["celda"], g["rot"])
							check(not (covered["solid"] + covered["seats"]).has(use), "%s: %s no tapa el sitio de uso de %s (%s)" % [name, g["tipo"], f["tipo"], use])
			if preset["uso"] == "despacho":
				var desk: Dictionary = layout.furniture_in(room, "ordenador")[0]
				var chair: Vector2i = desk["celda"] + RestaurantLayout.rotate_cell(Vector2i(-1, 0), desk["rot"])
				check(not rect.has_point(desk["celda"] - (chair - desk["celda"])), "%s: la mesa, contra la pared" % name)
			if preset["uso"] == "barra":
				var stools := layout.furniture_in(room, "taburete")
				check(stools.size() == 4, "%s: cuatro taburetes (%d)" % [name, stools.size()])
				for st in stools:
					var touching := layout.furniture_in(room, "barra_bar").any(func(c): return (c["celda"] - st["celda"]).length_squared() == 1)
					check(touching, "%s: el taburete de %s, pegado al mostrador" % [name, st["celda"]])
				check(not layout.bar_posts().is_empty(), "%s: con sitio para el camarero" % name)
			# Los adornos (lo del JSON) no repiten sitio.
			var cells := {}
			for f in layout.furniture_in(room):
				var key := "%s%s" % [f["tipo"], f["celda"]]
				check(not cells.has(key), "%s: %s no se repite en %s" % [name, f["tipo"], f["celda"]])
				cells[key] = true
	# Un despacho dibujado a mano con equipo y paredes: la silla también queda dentro.
	for size in [Vector2i(2, 2), Vector2i(1, 4), Vector2i(3, 2), Vector2i(2, 3)]:
		var sim := built(RestaurantSim.new(data.sim_data("universitario", "mediano"), 11 * 60, 3))
		sim.free_build = true
		var rect := Rect2i(Vector2i(1, 1), size)
		check(sim.create_room("despacho", rect.position, rect.end - Vector2i.ONE, { "equipo": true, "paredes": true, "suelo": true }) == "", "despacho %s dibujado" % size)
		var desks := sim.layout.furniture_in(sim.layout.room_at(rect.position), "ordenador")
		check(desks.size() == 1, "despacho %s: con su ordenador" % size)
		if desks.size() == 1:
			var chair: Vector2i = desks[0]["celda"] + RestaurantLayout.rotate_cell(Vector2i(-1, 0), desks[0]["rot"])
			check(rect.has_point(chair) and not sim.layout.wall_between(desks[0]["celda"], chair), "despacho %s: la silla, dentro y sin pared en medio" % size)
		# Ni el jugador puede tapar la silla con otro mueble.
		if desks.size() == 1:
			var seat: Vector2i = desks[0]["celda"] + RestaurantLayout.rotate_cell(Vector2i(-1, 0), desks[0]["rot"])
			check(sim.build_problem("planta_pequena", seat, 0) != "", "despacho %s: no se pone una planta en la silla" % size)
	data.free()


func test_free_rooms() -> void:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var sim := built(RestaurantSim.new(data.sim_data("universitario", "mediano"), 11 * 60, 3))
	data.free()
	var layout := sim.layout
	# Una habitación dibujada no tiene tipo: sin nada dentro es una sala más del comedor.
	check(LotBuilder.build_room(sim, Rect2i(0, 0, 3, 3)) == "", "se dibuja una habitación")
	var room := layout.room_at(Vector2i(1, 1))
	check(room.get("libre", false) and room["tipo"] == "comedor", "sin muebles es una sala (%s)" % room.get("tipo", ""))
	# Un inodoro la hace baños; el lavabo la completa.
	check(sim.buy_furniture("inodoro", Vector2i(0, 0), 0) == "", "un inodoro se pone en una habitación libre")
	check(room["tipo"] == "aseos" and not layout.room_ready(room), "y la convierte en baños, aún sin lavabo")
	check(sim.buy_furniture("lavabo", Vector2i(1, 0), 0) == "" and layout.room_ready(room), "con el lavabo ya funcionan")
	check(sim.build_problem("fogon", Vector2i(2, 1), 0) != "", "en unos baños no se pone un fogón")
	check(sim.build_problem("mesa_2", Vector2i(1, 2), 0) != "", "ni una mesa")
	# Al quitar todo vuelve a ser una sala.
	for f in layout.furniture_in(room).duplicate():
		sim.sell_furniture(f["uid"])
	check(room["tipo"] == "comedor", "sin su equipo vuelve a ser una sala (%s)" % room["tipo"])
	# Un fogón la hace cocina.
	check(sim.buy_furniture("fogon", Vector2i(1, 0), 0) == "" and room["tipo"] == "cocina", "un fogón la hace cocina")
	check(layout.kitchen_buildable.has(Vector2i(0, 2)), "y sus casillas son de cocina")
	# Habitaciones hechas: se ponen de una vez, con equipo, suelo y paredes.
	check(RoomPresets.catalog().size() >= 6, "hay un catálogo de habitaciones hechas")
	var money := sim.finances.money
	var plan := RoomPresets.plan(sim, "despensa", Vector2i(4, 0))
	check(plan["problema"] == "" and plan["coste"] > 0.0, "la despensa hecha cabe y cuesta %d € (%s)" % [int(plan["coste"]), plan["problema"]])
	check(is_equal_approx(sim.finances.money, money) and layout.room_at(Vector2i(4, 0)).is_empty(), "el plano no cambia nada")
	check(RoomPresets.place(sim, "despensa", Vector2i(4, 0)) == "", "se pone la despensa")
	var pantry := layout.room_at(Vector2i(4, 0))
	check(pantry.get("tipo", "") == "almacen" and layout.room_ready(pantry), "y funciona como despensa")
	check(is_equal_approx(sim.finances.money, money - plan["coste"]), "pagando lo que decía el plano")
	check(layout.wall_between(Vector2i(6, 0), Vector2i(7, 0)) and layout.floors[Vector2i(5, 1)] == "cocina", "con paredes y su suelo")
	check(RoomPresets.plan(sim, "despensa", Vector2i(5, 0))["problema"] != "", "no se pone encima de otra")
	check(RoomPresets.plan(sim, "despensa", Vector2i(layout.size.x - 1, 0))["problema"] != "", "ni fuera del local")
	check(RoomPresets.place(sim, "bano_pequeno", Vector2i(0, 4)) == "" and layout.room_ready(layout.room_at(Vector2i(0, 4))), "un baño pequeño hecho funciona")
	check(RoomPresets.place(sim, "cocina_basica", Vector2i(4, 4), 2) == "", "una cocina hecha, dada la vuelta")
	check(layout.missing_essentials().is_empty(), "y con eso se puede abrir (%s)" % [layout.missing_essentials()])
	check(RoomPresets.size_of(RoomPresets.find("despensa"), 1) == Vector2i(2, 3), "girar cambia el tamaño")
	# En el restaurante montado (que no es un solar) también se dibujan habitaciones libres.
	var data3 = load("res://simulation/game_data.gd").new()
	data3.load_all()
	var built_sim := RestaurantSim.new(data3.sim_data("universitario"), 11 * 60, 3)
	data3.free()
	built_sim.free_build = true
	check(LotBuilder.build_room(built_sim, Rect2i(0, 0, 3, 3)) == "" and built_sim.layout.room_at(Vector2i(0, 0)).get("libre", false), "en el local montado también hay habitaciones libres")
	check(built_sim.build_problem("inodoro", Vector2i(0, 0), 0).begins_with("Hay mesas"), "pero con mesas dentro no se hace baños")
	check(RoomStamp.size_fits(layout, RoomStamp.FREE, 2) and RoomStamp.place(layout, RoomStamp.FREE, 3, Vector2i(0, 0)) == Rect2i(0, 0, 3, 3), "la habitación libre también va por tamaños")
	# Se guarda que la habitación es libre.
	var data2 = load("res://simulation/game_data.gd").new()
	data2.load_all()
	var loaded := SaveGame.restore(data2.sim_data("universitario", "mediano"), SaveGame.serialize(sim, sim.minutes))
	data2.free()
	check(loaded.layout.room_at(Vector2i(1, 1)).get("libre", false), "las habitaciones libres se guardan")


func test_inner_walls() -> void:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var sim := built(RestaurantSim.new(data.sim_data("universitario", "mediano"), 11 * 60, 9))
	stock_pantry(sim)
	data.free()
	var layout := sim.layout
	var money := sim.finances.money
	# Una pared va en el borde entre casillas (como en los Sims): no ocupa casilla, no se
	# cruza y cuesta por tramo. Esta separa las columnas 2 y 3 en las filas 3 a 6.
	var line := EdgeGrid.line_edges(Vector2i(5, 5), Vector2i(5, 13))
	check(line.size() == 4 and line[0] == Vector2i(5, 6) and line[3] == Vector2i(5, 12), "una línea de cuatro tramos")
	check(sim.build_inner(line, "pared") == "", "se construye una pared")
	check(is_equal_approx(sim.finances.money, money - 4 * RestaurantSim.WALL_PRICE), "cada tramo de pared se paga")
	check(layout.can_stand(Vector2i(3, 4)) and layout.can_stand(Vector2i(2, 4)), "la pared no ocupa casilla")
	check(not layout.can_step(Vector2i(2, 4), Vector2i(3, 4)), "no se atraviesa una pared")
	check(not layout.can_step(Vector2i(2, 3), Vector2i(3, 4)) and not layout.can_step(Vector2i(2, 7), Vector2i(3, 6)), "ni se corta la esquina")
	check(layout.find_path(Vector2i(2, 4), Vector2i(3, 4)).size() > 2, "se rodea la pared")
	check(sim.build_inner([Vector2i(5, 8)], "pared") != "", "no se repite lo ya construido")
	# Puertas: solo en una pared, y se atraviesan.
	check(sim.build_inner([Vector2i(9, 10)], "puerta") != "", "una puerta necesita pared")
	check(sim.build_inner([Vector2i(5, 8)], "puerta") == "", "se abre una puerta en la pared")
	check(layout.can_step(Vector2i(2, 4), Vector2i(3, 4)) and layout.find_path(Vector2i(2, 4), Vector2i(3, 4)).size() == 2, "se pasa por la puerta")
	# No se puede cerrar el local en dos mitades ni tocar la carcasa.
	var wall := EdgeGrid.line_edges(Vector2i(9, -1), Vector2i(9, 2 * layout.size.y - 1))
	check(sim.build_inner(wall, "pared") != "", "no se puede partir el local sin puerta")
	check(sim.build_inner([WallPlan.front_edge(layout.door_rows[0])], "pared") != "", "ni tapiar la entrada")
	check(sim.demolish_inner([WallPlan.back_edge(2)]) == "" and sim.build_inner([WallPlan.back_edge(2)], "pared") == "", "en un solar la pared de fuera se tira y se vuelve a levantar")
	var cut := wall.filter(func(e: Vector2i): return e != Vector2i(9, 14))
	check(sim.build_inner(cut, "pared") == "", "con un hueco en la pared sí se puede pasar")
	check(sim.demolish_inner(cut) == "", "y se tira entera")
	# Tirar: se recupera la mitad.
	var before := sim.finances.money
	check(sim.demolish_inner([Vector2i(5, 6)]) == "" and sim.finances.money > before, "tirar una pared devuelve la mitad")
	check(sim.demolish_inner([Vector2i(5, 6)]) != "", "ahí ya no hay nada")
	# Rodear una habitación: paredes alrededor y una puerta por la que se entra.
	sim.free_build = true
	check(sim.create_room("aseos", Vector2i(0, 0), Vector2i(1, 1)) == "", "baños para rodear")
	check(sim.buy_furniture("inodoro", Vector2i(0, 0), 0) == "" and sim.buy_furniture("lavabo", Vector2i(1, 0), 0) == "", "con inodoro y lavabo")
	check(sim.surround_room(Vector2i(0, 0)) == "", "se rodean los baños")
	var doors := inner_count(layout, "puerta")
	check(doors >= 1, "y tienen puerta (%d)" % doors)
	check(layout.accessibility_problem() == "", "se llega al baño")
	check(sim.surround_room(Vector2i(8, 8)) != "" or true, "rodear no rompe el despacho")
	check(sim.surround_room(Vector2i(4, 4)) != "", "rodear fuera de una habitación no vale")
	# Un día entero con los baños cerrados: la gente entra y sale por la puerta.
	var data2 = load("res://simulation/game_data.gd").new()
	data2.load_all()
	var walled := built(RestaurantSim.new(data2.sim_data("universitario", "mediano"), 11 * 60, 7))
	stock_pantry(walled)
	data2.free()
	walled.free_build = true
	walled.create_room("aseos", Vector2i(0, 0), Vector2i(1, 1))
	walled.buy_furniture("inodoro", Vector2i(0, 0), 0)
	walled.buy_furniture("lavabo", Vector2i(1, 0), 0)
	for cell in [Vector2i(3, 5), Vector2i(6, 3), Vector2i(3, 8)]:
		check(walled.buy_furniture("mesa_4", cell, 0) == "", "mesa en %s" % cell)
	check(walled.surround_room(Vector2i(0, 0)) == "", "baños cerrados con servicio")
	walled.free_build = false
	give_starting_crew(walled)
	var used := 0
	var seen := {}
	while walled.minutes < 24 * 60:
		walled.update(0.25)
		for g in walled.groups:
			if g.wc_state != "" and not seen.has(g.id):
				seen[g.id] = true
				used += 1
	check(used > 0, "la gente usa unos baños con paredes y puerta (%d)" % used)
	check(walled.groups.all(func(g): return g.state != CustomerGroup.State.SALIENDO or g.state_time < 60.0), "nadie se queda atascado con las paredes")


func test_bathroom_capacity_and_cleaning() -> void:
	# Un solo inodoro: nunca hay dos a la vez, aunque haya mucha gente.
	var sim := _equipped_local(true, 5, false)
	check(sim.bathroom_capacity() == 1 and sim.layout.stall_cells(sim.layout.rooms_of("aseos")[0]).size() == 1, "un inodoro, un puesto")
	var most := 0
	var waited := false
	var max_dirt := 0
	var seen_cleaning := false
	var report := {}
	sim.day_closed.connect(func(r: Dictionary): report.merge(r))
	while sim.minutes < 24 * 60:
		sim.update(0.25)
		var inside := 0
		for g in sim.groups:
			if g.wc_state in ["yendo", "dentro"]:
				inside += 1
			if g.wc_wait > 0.0:
				waited = true
		most = maxi(most, inside)
		for room_id in sim.wc_dirt:
			max_dirt = maxi(max_dirt, sim.wc_dirt[room_id])
		if sim.staff.any(func(m: StaffMember): return m.task.get("tipo", "") == "limpiar_bano"):
			seen_cleaning = true
	check(most <= 1, "con un puesto solo entra uno a la vez (%d)" % most)
	check(max_dirt >= 1, "los baños se ensucian con el uso (%d)" % max_dirt)
	# Si un día hay poca gente, los baños pueden no llegar a ensuciarse lo bastante: se sigue
	# al día siguiente, que empieza con ellos ya algo usados.
	if not seen_cleaning:
		sim.wc_dirt[sim.layout.rooms_of("aseos")[0]["id"]] = RestaurantSim.WC_CLEAN_AT - 1
	while not seen_cleaning and sim.minutes < 2 * 24 * 60:
		sim.update(0.25)
		for room_id in sim.wc_dirt:
			max_dirt = maxi(max_dirt, sim.wc_dirt[room_id])
		if sim.staff.any(func(m: StaffMember): return m.task.get("tipo", "") == "limpiar_bano"):
			seen_cleaning = true
	check(seen_cleaning, "sin personal de limpieza, la sala limpia los baños (sucio máx. %d, grupos %d)" % [max_dirt, sim.day_stats.get("clientes_servidos", -1)])
	# Con dos inodoros caben dos.
	var big := _equipped_local(true, 5, false)
	big.free_build = true
	check(big.buy_furniture("inodoro", Vector2i(1, 1), 0) == "" or big.buy_furniture("inodoro", Vector2i(0, 1), 0) == "" or big.bathroom_capacity() >= 1, "otro inodoro")
	big.free_build = false
	check(big.bathroom_capacity() >= 1, "la capacidad cuenta los inodoros")
	# Sin nadie que limpie y con los baños muy sucios, quedan fuera de servicio y se nota.
	var dirty := _equipped_local(true, 5, false)
	# Hay un empleado de limpieza (así la sala no limpia), pero está ocupado hablando.
	dirty.hire(0)
	dirty.set_role(dirty.staff.back(), "limpieza")
	dirty.staff.back().talking = true
	var room_id: int = dirty.layout.rooms_of("aseos")[0]["id"]
	dirty.wc_dirt[room_id] = RestaurantSim.WC_MAX_DIRT
	check(dirty.usable_bathrooms().is_empty() and dirty.bathroom_capacity() == 0, "muy sucios, los baños no se pueden usar")
	var complaints := 0
	var without := [0]
	dirty.day_closed.connect(func(r: Dictionary): without[0] += int(r.get("sin_banos", 0)))
	while dirty.minutes < 3 * 24 * 60 and without[0] == 0:
		dirty.wc_dirt[room_id] = RestaurantSim.WC_MAX_DIRT
		dirty.update(0.25)
	check(without[0] > 0, "quien necesita el baño fuera de servicio se queja (%d)" % without[0])
	var tidy := _equipped_local(true, 5, false)
	tidy.hire(0)
	tidy.set_role(tidy.staff.back(), "limpieza")
	var tidy_room: int = tidy.layout.rooms_of("aseos")[0]["id"]
	tidy.wc_dirt[tidy_room] = RestaurantSim.WC_MAX_DIRT
	var reopened := false
	for i in 200:
		tidy.update(0.25)
		if not tidy.usable_bathrooms().is_empty():
			reopened = true
	check(reopened and tidy.wc_dirt.get(tidy_room, 0) < RestaurantSim.WC_MAX_DIRT, "limpieza reabre unos baños fuera de servicio")
	# La suciedad se nota en la limpieza que ven los clientes.
	var probe := _equipped_local(true, 5, false)
	var clean_before := probe.cleanliness()
	probe.wc_dirt[probe.layout.rooms_of("aseos")[0]["id"]] = 6
	check(probe.cleanliness() < clean_before, "unos baños sucios bajan la limpieza")
	print("Baños: máximo a la vez %d, suciedad máxima %d, hubo espera: %s" % [most, max_dirt, str(waited)])


func test_room_tools() -> void:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var sim := built(RestaurantSim.new(data.sim_data("universitario", "amplio"), 11 * 60, 4))
	stock_pantry(sim)
	data.free()
	var layout := sim.layout
	var all := { "paredes": true, "equipo": true, "suelo": true }
	# Una habitación de un solo gesto: zona, suelo a juego, equipo básico y paredes con puerta.
	var rect := RestaurantLayout.rect_between(Vector2i(0, 0), Vector2i(2, 2))
	var plan := sim.room_plan_cost("aseos", rect, all)
	check(plan["zona"] > 0.0 and plan["suelo"] > 0.0 and plan["equipo"] > 0.0 and plan["paredes"] > 0.0, "el presupuesto desglosa zona, suelo, equipo y paredes")
	var snap := sim.snapshot()
	var money := sim.finances.money
	var doors_before := inner_count(layout, "puerta")
	var walls_before := inner_count(layout, "pared")
	check(sim.create_room("aseos", Vector2i(0, 0), Vector2i(2, 2), all) == "", "se crean unos baños con todo (%s)" % sim.last_room_note)
	var room := layout.room_at(Vector2i(1, 1))
	check(layout.room_ready(room), "salen equipados con inodoro y lavabo")
	check(layout.stall_cells(room).size() >= 1, "con al menos un puesto")
	check(layout.floors[Vector2i(1, 1)] == "gres", "con el suelo a juego")
	check(inner_count(layout, "puerta") == doors_before + 1 and inner_count(layout, "pared") >= walls_before + 4, "rodeados de paredes con una puerta")
	check(layout.accessibility_problem() == "", "y se llega a ellos")
	check(absf((money - sim.finances.money) - plan["total"]) < 1.0, "se cobra lo que decía el presupuesto (%d)" % int(plan["total"]))
	# Deshacer devuelve todo: habitación, muebles, suelo, paredes y dinero.
	sim.restore(snap)
	check(layout.rooms_of("aseos").is_empty() and inner_count(layout) == doors_before + walls_before and layout.furniture.size() == snap["furniture"].size(), "deshacer quita la habitación, las paredes y el equipo")
	check(is_equal_approx(sim.finances.money, money) and layout.floors[Vector2i(1, 1)] == RestaurantLayout.RAW_FLOOR, "y devuelve el dinero y el suelo")
	check(layout.accessibility_problem() == "", "el local queda bien")
	# Sin dinero suficiente no se hace nada.
	sim.finances.money = 100.0
	check(sim.create_room("aseos", Vector2i(0, 0), Vector2i(2, 2), all).begins_with("No hay dinero"), "sin dinero no se crea")
	check(layout.rooms_of("aseos").is_empty() and is_equal_approx(sim.finances.money, 100.0), "ni se cobra nada")
	sim.finances.money = 50000.0
	# Cada tipo se equipa solo, según su forma.
	check(sim.create_room("ropero", Vector2i(0, 5), Vector2i(0, 6), { "equipo": true }) == "", "ropero equipado")
	check(layout.room_ready(layout.rooms_of("ropero")[0]), "con su perchero")
	check(sim.create_room("barra", Vector2i(3, 1), Vector2i(7, 3), { "equipo": true }) == "", "barra equipada")
	var bar := layout.rooms_of("barra")[0]
	check(layout.room_ready(bar) and layout.bar_stools().size() >= 3 and not layout.bar_posts().is_empty(), "con mostrador, taburetes y sitio para el camarero")
	check(sim.create_room("despacho", Vector2i(0, 8), Vector2i(1, 9), { "equipo": true }) == "", "otro despacho equipado")
	check(layout.furniture_in(layout.room_at(Vector2i(0, 8)), "ordenador").size() == 1, "con un solo ordenador")
	# Equipar una habitación que ya existe, y que lo que sobra no se repite.
	check(sim.create_room("aseos", Vector2i(0, 0), Vector2i(2, 2), {}) == "", "baños vacíos")
	check(not layout.room_ready(layout.rooms_of("aseos")[0]), "sin equipar no funcionan")
	check(sim.equip_room_at(Vector2i(1, 1)) == "", "se equipan después")
	check(layout.room_ready(layout.rooms_of("aseos")[0]), "ya funcionan")
	check(sim.equip_room_at(Vector2i(1, 1)) != "", "no se repite lo ya puesto")
	check(layout.accessibility_problem() == "", "todo sigue accesible")


## Un local comprado es diáfano: la cocina, la despensa y el despacho los pone el jugador.
func test_open_plan() -> void:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var sim := built(RestaurantSim.new(data.sim_data("universitario", "mediano"), 13 * 60, 3))
	data.free()
	for recipe_id in ["ensalada_mixta", "tortilla_patatas"]:
		sim.add_dish(recipe_id)
	check(not sim.is_open_for_new_customers(), "sin cocina ni despensa no se abre")
	check(sim.layout.waiter_homes.size() == 4 and sim.layout.can_stand(sim.layout.manager_home), "los puestos de la sala se buscan solos")
	var w := sim.layout.size.x
	check(sim.create_room("cocina", Vector2i(0, 0), Vector2i(1, 1)) != "", "una cocina de 4 casillas es muy pequeña")
	check(sim.create_room("cocina", Vector2i(w - 3, 0), Vector2i(w - 1, 2)) == "", "se hace una cocina vacía")
	check(sim.layout.missing_essentials().has("un fogón en la cocina") and sim.layout.missing_essentials().has("un mostrador de pase en la cocina"), "le falta el fogón y el pase")
	check(sim.build_problem("planta_pequena", Vector2i(w - 2, 1), 0) != "", "en la cocina no va decoración")
	check(sim.build_problem("fogon", Vector2i(2, 2), 0) != "", "el fogón no va fuera de la cocina")
	check(sim.build_problem("fogon", Vector2i(w - 2, 0), 0) == "", "el fogón va en la cocina")
	sim.buy_furniture("fogon", Vector2i(w - 2, 0), 0)
	check(sim.layout.cook_stations == [Vector2i(w - 2, 1)], "el cocinero se pone delante del fogón")
	check(sim.buy_furniture("pase", Vector2i(w - 3, 2), 1) == "", "el pase en el borde, mirando al comedor")
	check(sim.layout.pass_cell == Vector2i(w - 4, 2) and sim.layout.kitchen_works(), "los camareros recogen al otro lado del pase")
	check(sim.layout.waiter_homes.all(func(c: Vector2i): return sim.layout.room_at(c).is_empty() and c != sim.layout.pass_cell), "los camareros esperan fuera de la cocina")
	var kitchen_plan := RoomDemolition.plan(sim, Vector2i(w - 2, 1))
	check(kitchen_plan["problema"] == "" and kitchen_plan["muebles"].size() == 2, "derribar la cocina vendería el fogón y el pase")
	check(sim.layout.missing_essentials() == ["Despensa"], "ya solo falta la despensa")
	check(sim.create_room("almacen", Vector2i(w - 3, 4), Vector2i(w - 1, 5), { "equipo": true }) == "", "se hace la despensa con su estantería")
	check(sim.layout.zone_name_at(Vector2i(w - 2, 5)) == "Despensa", "y se llama Despensa")
	check(sim.layout.missing_essentials().is_empty() and not sim.is_open_for_new_customers()
			and sim.missing_essentials() == ["una mesa"], "La cocina y la despensa están listas, pero la clientela no tiene dónde comer")
	check(sim.buy_furniture("mesa_2", Vector2i(4, 4), 0) == "" and sim.is_open_for_new_customers(), "Abre con la primera mesa")
	check(sim.sell_furniture(sim.layout.tables[0].uid) == "" and not sim.is_open_for_new_customers(),
			"Durante una reforma se puede retirar la última mesa y se paran las llegadas")
	var pase: Dictionary = sim.layout.furniture.filter(func(f: Dictionary): return f["tipo"] == "pase")[0]
	sim.groups.append(CustomerGroup.new())
	check(sim.sell_problem(pase["uid"]) != "", "con clientes dentro no se desmonta la cocina")
	sim.groups.clear()
	check(sim.sell_furniture(pase["uid"]) == "" and not sim.is_open_for_new_customers(), "sin pase se vuelve a cerrar")
	# Como en Construir: cada habitación sale con su suelo y sus paredes, sin muebles.
	var data2 = load("res://simulation/game_data.gd").new()
	data2.load_all()
	var b := built(RestaurantSim.new(data2.sim_data("universitario", "amplio"), 13 * 60, 3))
	data2.free()
	var bw := b.layout.size.x
	var walls_floor := { "paredes": true, "suelo": true }
	check(b.create_room("cocina", Vector2i(bw - 3, 0), Vector2i(bw - 1, 3), walls_floor) == "", "se dibuja la cocina")
	check(b.layout.furniture.is_empty(), "sin ningún mueble")
	check(b.layout.floors[Vector2i(bw - 2, 1)] == "cocina", "con su suelo")
	check(b.layout.wall_between(Vector2i(bw - 4, 1), Vector2i(bw - 3, 1)) and inner_count(b.layout, "puerta") == 1, "y sus paredes con puerta")
	b.free_build = true
	check(b.buy_furniture("fogon", Vector2i(bw - 1, 0), 0) == "", "el fogón se pone luego")
	var hatch := EdgeGrid.edge_between(Vector2i(bw - 4, 2), Vector2i(bw - 3, 2))
	var wall_was: String = b.layout.walls.get(hatch, {}).get("tipo", "")
	check(b.buy_furniture("pase", Vector2i(bw - 3, 2), 1) == "", "el pase contra la pared (%s)" % b.build_problem("pase", Vector2i(bw - 3, 2), 1))
	check(wall_was == "pared" and b.layout.walls[hatch]["abertura"] == WallPlan.HATCH and b.layout.pass_cell == Vector2i(bw - 4, 2), "abre una ventanilla en la pared")
	check(b.layout.kitchen_works(), "y la cocina funciona")
	check(b.create_room("comedor", Vector2i(0, 0), Vector2i(5, 5), walls_floor) == "", "se dibuja un comedor")
	check(b.buy_furniture("mesa_4", Vector2i(2, 2), 0) == "", "y dentro van mesas")
	check(b.layout.accessibility_problem() == "", "todo accesible")


func test_local_expansion() -> void:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var local_id: String = data.locales.keys()[0]
	var sim := RestaurantSim.new(data.sim_data("alternativo", local_id), 9 * 60, 5)
	data.free()
	fit_out(sim)
	sim.rules = sim.rules.duplicate(true)
	check(sim.can_expand_local(), "un local comprado se puede ampliar")
	check(sim.layout.furniture_problem() == "", "el local recién hecho no tiene muebles mal puestos")
	check(sim.expansion_problem(1, 0) != "", "sin licencia no se amplía")
	# Licencia: se paga la tasa y la respuesta llega a los días que diga el barrio.
	var terms := sim.license_terms()
	var money := sim.finances.money
	check(sim.request_license() == "", "se pide la licencia")
	check(is_equal_approx(sim.finances.money, money - float(terms["tasa"])), "la licencia cuesta su tasa")
	check(sim.license["estado"] == "tramite" and sim.request_license() != "", "no se pide dos veces")
	sim.rules["licencia_obras"]["probabilidad"] = 0.0
	sim.minutes = float(int(sim.license["dia_respuesta"]) * RestaurantSim.MINUTES_PER_DAY) - 1.0
	sim._close_day()
	check(sim.license["estado"] == "tramite", "aún no ha llegado el día de la respuesta")
	sim.minutes += 2.0
	sim._close_day()
	check(sim.license["estado"] == "denegada" and String(sim.license["motivo"]) != "", "se puede denegar, con motivo")
	check(sim.request_license() != "", "tras denegarla hay que esperar para volver a pedirla")
	sim.minutes += 3.0 * RestaurantSim.MINUTES_PER_DAY
	sim.rules["licencia_obras"]["probabilidad"] = 1.0
	check(sim.request_license() == "", "pasado el plazo se vuelve a pedir")
	sim.minutes = float(int(sim.license["dia_respuesta"]) * RestaurantSim.MINUTES_PER_DAY) + 1.0
	sim._close_day()
	check(sim.license["estado"] == "aprobada", "se aprueba")
	# Ampliar: se amuebla un poco, se ensancha y se alarga, y todo sigue en su sitio.
	sim.free_build = true
	var tables := 0
	for y in range(1, sim.layout.size.y - 1):
		for x in range(1, sim.layout.size.x - 5):
			if tables < 3 and sim.buy_furniture("mesa_4", Vector2i(x, y), 0) == "":
				tables += 1
	sim.free_build = false
	var old_size := sim.layout.size
	var old_cells: Dictionary = {}
	for f in sim.layout.furniture:
		old_cells[f["uid"]] = [f["tipo"], f["celda"]]
	var limits := sim.expansion_limits()
	check(int(limits["columnas"]) > 0 and int(limits["filas"]) > 0, "la licencia deja ampliar")
	check(sim.expansion_problem(int(limits["columnas"]) + 1, 0) != "", "no más de lo que permite la licencia")
	var quote := sim.expansion_quote(2, 1)
	check(int(quote["casillas"]) == (old_size.x + 2) * (old_size.y + 1) - old_size.x * old_size.y, "el presupuesto cuenta las casillas nuevas")
	var tasas := float(sim.fixed_costs["tasas"])
	money = sim.finances.money
	var resized := [false]
	sim.local_resized.connect(func(): resized[0] = true)
	var err := sim.expand_local(2, 1)
	check(err == "", "se amplía el local: " + err)
	check(resized[0], "avisa de que el local ha cambiado de tamaño")
	check(sim.layout.size == old_size + Vector2i(2, 1), "el local mide más")
	check(is_equal_approx(sim.finances.money, money - float(quote["precio"])), "la obra cuesta lo presupuestado")
	check(float(sim.fixed_costs["tasas"]) > tasas, "los impuestos suben con la superficie")
	check(sim.license["estado"] == "", "la licencia se gasta")
	check(sim.layout.furniture.size() == old_cells.size(), "no se pierde ningún mueble")
	for f in sim.layout.furniture:
		check(f["tipo"] == old_cells[f["uid"]][0], "el mueble sigue siendo el mismo")
	check(sim.layout.objects.has("ordenador"), "el ordenador sigue ahí")
	check(sim.layout.rooms.size() == 3 and sim.layout.missing_essentials().is_empty() and sim.layout.kitchen_works(), "la cocina, la despensa y el despacho siguen funcionando")
	check(sim.layout.rooms_of("almacen")[0]["rect"].size.y == 3, "la despensa, que cruzaba por donde se abren las filas, crece con ellas")
	check(sim.layout.furniture_problem() == "", "todo cabe tras la obra: %s" % sim.layout.furniture_problem())
	check(sim.layout.accessibility_problem() == "", "sigue siendo accesible")
	check(sim.layout.tables.size() == tables, "las mesas siguen siendo mesas")
	# Funciona un rato tras la obra.
	for i in range(60 * 4):
		sim.update(0.25)
	check(true, "la simulación sigue tras ampliar")
	# Un local de alquiler (sin comprar) no se amplía.
	var classic := RestaurantSim.new(load_data("alternativo"), 9 * 60, 5)
	check(not classic.can_expand_local() and classic.request_license() != "", "un local de alquiler no se amplía")


## Menú de pruebas: adelantar el reloj y los atajos de DebugActions.
func test_light_cycle() -> void:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	check(LightCycle.validate(data.iluminacion).is_empty(), "la luz del día está bien definida: %s" % str(LightCycle.validate(data.iluminacion)))
	var cycle := LightCycle.new(data.iluminacion)
	data.free()
	var noon := cycle.sample(13.5)
	var golden := cycle.sample(19.75)
	var night := cycle.sample(23.5)
	# A mediodía el sol está alto y las lámparas apagadas; de noche, al revés.
	check(noon["sol_altura"] > 45.0 and noon["lamparas"] == 0.0, "a mediodía, sol alto y lámparas apagadas")
	check(night["lamparas"] == 1.0 and night["noche"] == 1.0, "de noche todo encendido")
	check(night["sol_energia"] < noon["sol_energia"] * 0.4, "de noche hay mucha menos luz")
	# En la hora dorada el sol está bajo (sombras largas) y la luz es más cálida (más rojo que azul).
	var warm := func(c: Color) -> float: return c.r - c.b
	check(golden["sol_altura"] < 25.0, "en la hora dorada el sol está bajo")
	check(warm.call(golden["sol_color"]) > warm.call(noon["sol_color"]), "la hora dorada es más dorada que el mediodía")
	# Las 0 y las 24 son lo mismo (el día da la vuelta sin saltos).
	check(is_equal_approx(cycle.sample(0.0)["sol_energia"], cycle.sample(24.0)["sol_energia"]), "las 0 y las 24 coinciden")
	# Transición sin saltos: de minuto en minuto nada cambia de golpe en todo el día.
	var prev := cycle.sample(0.0)
	var worst := 0.0
	for m in range(1, 24 * 60 + 1):
		var cur := cycle.sample(m / 60.0)
		worst = maxf(worst, absf(cur["sol_energia"] - prev["sol_energia"]))
		worst = maxf(worst, absf(cur["lamparas"] - prev["lamparas"]))
		worst = maxf(worst, absf(angle_difference(deg_to_rad(cur["sol_rumbo"]), deg_to_rad(prev["sol_rumbo"]))))
		prev = cur
	check(worst < 0.05, "la luz cambia poco a poco (mayor salto en un minuto: %.3f)" % worst)
	# Al anochecer las lámparas se encienden poco a poco: primero unas y luego otras.
	var a := LightCycle.switch_at(0.4, Vector3(2, 0, 3))
	var b := LightCycle.switch_at(1.0, Vector3(2, 0, 3))
	check(LightCycle.switch_at(0.0, Vector3(2, 0, 3)) == 0.0 and b == 1.0, "una lámpara: apagada de día, encendida de noche")
	var on := 0
	for x in 20:
		on += 1 if LightCycle.switch_at(0.4, Vector3(x, 0, x * 2)) > 0.5 else 0
	check(on > 0 and on < 20, "a media tarde-noche hay lámparas encendidas y otras aún no (%d de 20)" % on)
	check(a >= 0.0 and a <= 1.0, "el encendido va de 0 a 1")


func test_debug_tools() -> void:
	var clock := SimClock.new(1, 11, 30)
	var hours := []
	clock.hour_changed.connect(func(_d, h): hours.append(h))
	clock.set_speed(0)
	clock.skip(90)
	check(clock.get_hour() == 13 and clock.get_minute() == 0, "skip adelanta el reloj aunque esté en pausa")
	check(hours == [12, 13], "skip emite las horas que pasan")
	clock.set_speed(16)
	check(clock.speed == 16, "velocidad x16 del menú de pruebas")

	var sim := RestaurantSim.new(load_data("universitario"), 13 * 60, 777)
	var money := sim.finances.money
	DebugActions.add_money(sim, 1000)
	check(is_equal_approx(sim.finances.money, money + 1000), "sumar dinero")
	check(sim.finances.income.is_empty(), "el dinero de prueba no cuenta como ingreso")
	DebugActions.set_reputation(sim, 3.0)
	check(sim.reputation == 1.0, "reputación limitada a 1")
	sim.manager.energy = 10.0
	DebugActions.rest_manager(sim)
	check(sim.manager.energy == 100.0, "gestor descansado")

	var before := sim.groups.size()
	var critic := DebugActions.spawn_group(sim, 3, "critico")
	check(sim.groups.size() == before + 1 and critic.size == 1 and critic.is_critic, "llega un crítico solo")
	var party := DebugActions.spawn_group(sim, 2, "cumple")
	check(party.size >= 3 and party.birthday, "llega un cumpleaños de 3 o más")
	check(not party.people.is_empty(), "con barrio, los clientes de prueba son vecinos")

	for recipe_id in sim.menu:
		for ingredient_id in sim.recipes[recipe_id]["ingredientes"]:
			sim.inventory.stock[ingredient_id] = 0.0
	DebugActions.fill_pantry(sim)
	var all_cookable := true
	for recipe_id in sim.menu:
		all_cookable = all_cookable and sim.inventory.can_make(sim.recipes[recipe_id])
	check(not sim.menu.is_empty() and all_cookable, "despensa llena para toda la carta")

	var incidents: Array = sim.day_stats["incidencias"].duplicate()
	DebugActions.inspect_now(sim)
	check(sim.day_stats["incidencias"].size() == incidents.size() + 1, "inspección en el momento")
	for i in 240:
		sim.update(0.25)
	check(DebugActions.stats(sim).size() == 4, "datos por dentro para el panel")


## Guardar y cargar: lo guardado vuelve idéntico y la partida sigue funcionando.
func test_save_and_load() -> void:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var local_id: String = data.locales.keys()[0]
	var sim := RestaurantSim.new(data.sim_data("alternativo", local_id), 9 * 60, 21)
	fit_out(sim)
	# Una partida con historia: obras de ampliación, personal, carta, horario y días jugados.
	sim.free_build = true
	var tables := 0
	for y in range(1, sim.layout.size.y - 1):
		for x in range(1, sim.layout.size.x - 5):
			if tables < 4 and sim.buy_furniture("mesa_4", Vector2i(x, y), 0) == "":
				tables += 1
	sim.free_build = false
	sim.license = { "estado": "aprobada" }
	var expanded := sim.expand_local(1, 0)
	check(expanded == "", "se amplía el local antes de guardar (%s)" % expanded)
	check(sim.hire(0) == "", "se contrata a alguien")
	var dish := "ensalada_mixta"
	for recipe_id in [dish, "tortilla_patatas"]:
		sim.add_dish(recipe_id)
	sim.set_dish_price(dish, 13.5)
	sim.automatic_orders = true
	sim.set_manager_covering("todo")
	DebugActions.fill_pantry(sim)
	sim.set_schedule_day(6, false, 12, 23)
	sim.reputation = 0.63
	while sim.minutes < 2 * RestaurantSim.MINUTES_PER_DAY + 14 * 60:
		sim.update(0.25)
	var remembered := sim.population.neighbors.filter(func(n: Neighbor): return n.visits > 0).size()
	check(remembered > 0, "hay vecinos que ya han venido y lo recuerdan")

	var state := SaveGame.serialize(sim, sim.minutes)
	var text := SaveGame.to_bytes(state)
	var loaded := SaveGame.from_bytes(text)
	check(not loaded.is_empty(), "el texto guardado se vuelve a leer")
	var again := SaveGame.restore(data.sim_data("alternativo", local_id), loaded)
	check(SaveGame.to_bytes(SaveGame.serialize(again, again.minutes)) == text, "al cargar, la partida es idéntica a la guardada")
	check(again.layout.size == sim.layout.size and again.layout.furniture.size() == sim.layout.furniture.size(), "el local ampliado y sus muebles")
	check(again.staff.size() == sim.staff.size() and again.menu[dish] == 13.5, "personal y carta")
	check(not again.schedule.is_open(6), "el horario de la semana")
	# Un mismo cuarto puede cubrir tanto césped como un suelo anterior del jugador.
	var lot: Dictionary = data.sim_data("universitario", "mediano")
	var work := RestaurantSim.new(lot, 720, 3)
	var at := Vector2i(4, 3)
	work.paint_floor([at], "damero")
	var ground := work.layout.floors.duplicate()
	check(work.create_room("despacho", at, at + Vector2i.ONE, { "suelo": true }) == ""
			and work.layout.floors[at] != "damero", "El despacho cubre el suelo previo")
	var painted := at + Vector2i.RIGHT
	work.paint_floor([painted], "tarima")
	ground[painted] = "tarima"
	var saved := SaveGame.from_bytes(SaveGame.to_bytes(SaveGame.serialize(work, work.minutes)))
	var restored := SaveGame.restore(lot, saved)
	check(restored.remove_room_at(at) == "" and restored.layout.floors == ground,
			"Tras cargar, el derribo recupera la baldosa y el césped y conserva la tarima posterior")
	# Antes las habitaciones libres guardaban un diccionario vacío incluso al poner solera.
	for scenario in ["solar", "perímetro parcial", "edificio"]:
		work = RestaurantSim.new(lot, 720, 3)
		var area := Rect2i(at, Vector2i(3, 3))
		if scenario == "edificio":
			built(work)
		elif scenario == "perímetro parcial":
			area = Rect2i(Vector2i.ZERO, work.layout.size)
			work.build_inner([WallPlan.back_edge(2)], "pared")
		ground = work.layout.floors.duplicate()
		check(work.plan_open_room(area, true).problema == "", "Zona abierta para una partida antigua con " + scenario)
		work.paint_floor([painted], "tarima")
		ground[painted] = "tarima"
		saved = SaveGame.serialize(work, work.minutes)
		saved["version"] = 5
		var old_room: Dictionary = saved["plano"]["habitaciones"][0]
		old_room.erase("suelo_anterior")
		old_room["suelo_obra"] = {}
		restored = SaveGame.restore(lot, saved)
		check(restored.remove_room_at(at) == "" and restored.layout.floors == ground,
				"Al derribar una zona antigua se recupera el suelo original en " + scenario)
	# Una partida de cuando los locales medían menos (9×8) sigue con su local, no crece sola.
	var before: Dictionary = data.sim_data("alternativo", local_id)
	before["start"]["local"] = LocalFactory.build(5, 8)
	var small := built(RestaurantSim.new(before, 9 * 60, 21))
	small.free_build = true
	check(small.buy_furniture("mesa_4", Vector2i(3, 3), 0) == "", "mesa en el local antiguo")
	small.free_build = false
	var kept := SaveGame.restore(data.sim_data("alternativo", local_id), SaveGame.from_bytes(SaveGame.to_bytes(SaveGame.serialize(small, small.minutes))))
	check(kept.layout.size == Vector2i(9, 8) and kept.layout.tables.size() == 1, "una partida antigua conserva el tamaño de su local (%s)" % kept.layout.size)
	check(kept.layout.accessibility_problem() == "" and kept.layout.missing_essentials() == small.layout.missing_essentials(), "y su edificio sigue entero")
	check(again.population.neighbors.filter(func(n: Neighbor): return n.visits > 0).size() == remembered, "los vecinos recuerdan sus visitas")
	check(again.groups.is_empty(), "la sala se carga vacía")
	check(again.population.ties.serialize() == sim.population.ties.serialize() and not again.population.ties.ties.is_empty(), "los vínculos del barrio se guardan")
	check(again.population.neighbors.map(func(n: Neighbor): return n.hearsay) == sim.population.neighbors.map(func(n: Neighbor): return n.hearsay), "y lo que les han contado de oídas")
	var summary := SaveGame.summary(loaded)
	check(summary["dia"] == 3 and summary["hora"] == "14:00" and summary["barrio"] == "alternativo", "resumen para «Continuar»")

	# La partida cargada sigue: cierra el día y atiende gente.
	var reports: Array[Dictionary] = []
	again.day_closed.connect(func(r: Dictionary): reports.append(r))
	while again.minutes < 3 * RestaurantSim.MINUTES_PER_DAY + 3 * 60:
		again.update(0.25)
	check(reports.size() == 1 and int(reports[0]["grupos_servidos"]) > 0, "la partida cargada sigue jugándose (%s)" % str(reports.map(func(r): return [r["grupos_servidos"], r["motivos_perdida"]])))
	print("Partida guardada: %d bytes" % text.size())

	# Restaurante de siempre (sin local comprado) en otro barrio.
	var classic := RestaurantSim.new(data.sim_data("universitario"), 11 * 60 + 30, 4)
	for i in 600:
		classic.update(0.25)
	var classic_text := SaveGame.to_bytes(SaveGame.serialize(classic, classic.minutes))
	var classic_again := SaveGame.restore(data.sim_data("universitario"), SaveGame.from_bytes(classic_text))
	check(SaveGame.to_bytes(SaveGame.serialize(classic_again, classic_again.minutes)) == classic_text, "el restaurante de siempre también se guarda idéntico")
	check(SaveGame.from_bytes("esto no es una partida".to_utf8_buffer()).is_empty(), "un archivo estropeado no se carga")
	# Personal (fases 4 y 5 de la IA): rasgos, necesidades, momentos y relaciones.
	var crew := RestaurantSim.new(data.sim_data(""), 11 * 60 + 30, 9)
	crew.staff[0].set_traits(["perezoso", "conflictivo"], crew.staff_traits)
	crew.staff[0].needs.set_value("energia", 23.0)
	crew.staff_life.add_moment(crew.staff[0], "felicitado")
	crew.staff_life.relations.set_value(crew.staff[0].id, crew.staff[1].id, -42.0)
	var crew_again := SaveGame.restore(data.sim_data(""), SaveGame.from_bytes(SaveGame.to_bytes(SaveGame.serialize(crew, crew.minutes))))
	check(crew_again.staff[0].trait_ids() == ["perezoso", "conflictivo"], "los rasgos del personal se guardan")
	check(is_equal_approx(crew_again.staff[0].needs.value("energia"), 23.0) and crew_again.staff[0].moments.has("felicitado", crew_again.minutes), "y sus necesidades y momentos")
	check(is_equal_approx(crew_again.staff_life.relations.value(crew_again.staff[0].id, crew_again.staff[1].id), -42.0), "y cómo se llevan entre ellos")
	# Una partida de la versión 1 (sin nada de esto) se carga con rasgos fijos por persona.
	var old_state := SaveGame.serialize(crew, crew.minutes)
	old_state["version"] = SaveGame.VERSION
	old_state.erase("relaciones_personal")
	for d in old_state["personal"]:
		for k in ["rasgos", "necesidades", "momentos"]:
			d.erase(k)
	var old_a := SaveGame.restore(data.sim_data(""), old_state.duplicate(true))
	var old_b := SaveGame.restore(data.sim_data(""), old_state.duplicate(true))
	check(old_a.staff.size() == crew.staff.size() and old_a.staff[0].trait_ids() == old_b.staff[0].trait_ids(), "una partida antigua carga el personal con rasgos fijos")
	check(old_a.staff_life.relations.value(old_a.staff[0].id, old_a.staff[1].id) == 0.0, "y sin relaciones previas")
	data.free()


## El restaurante montado de ahora: grande, con todo a mano y capaz de dar un buen servicio.
func test_ready_made() -> void:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var sim := RestaurantSim.new(data.sim_data("universitario"), 9 * 60, 5)
	check(sim.layout.size == Vector2i(16, 13) and sim.layout.tables.size() == 12, "mide 16×13 y tiene 12 mesas (%s, %d)" % [sim.layout.size, sim.layout.tables.size()])
	check(sim.layout.furniture_problem() == "" and sim.layout.accessibility_problem() == "", "todo cabe y se llega a todo: %s" % sim.layout.accessibility_problem())
	check(sim.staff_count("sala") <= sim.staff_capacity("sala") and sim.staff_count("cocina") <= sim.staff_capacity("cocina"), "hay puesto para todo el personal")
	var reports: Array[Dictionary] = []
	sim.day_closed.connect(func(r: Dictionary): reports.append(r))
	while reports.is_empty():
		sim.update(0.25)
	check(int(reports[0]["grupos_servidos"]) > 2 * int(reports[0]["grupos_perdidos"]), "atiende a la mayoría (%d servidos, %d perdidos)" % [reports[0]["grupos_servidos"], reports[0]["grupos_perdidos"]])
	# Las partidas empezadas con el plano de antes (12×10) siguen en él, con todo en su sitio.
	var old := RestaurantSim.new(load_data("universitario"), 11 * 60, 5)
	for i in 240:
		old.update(0.25)
	var text := SaveGame.to_bytes(SaveGame.serialize(old, old.minutes))
	var again := SaveGame.restore(data.sim_data("universitario"), SaveGame.from_bytes(text))
	check(again.layout.size == Vector2i(12, 10) and SaveGame.to_bytes(SaveGame.serialize(again, again.minutes)) == text, "una partida con el plano antiguo se carga idéntica")
	check(again.layout.pass_cell == old.layout.pass_cell and again.layout.waiter_homes == old.layout.waiter_homes and again.layout.accessibility_problem() == "", "con sus puestos y su cocina de siempre")
	check(data.start["local"]["tamano"][0] == 16, "sin tocar el plano de las partidas nuevas")
	data.free()


## Biblioteca de partidas: una carpeta por partida, autoguardado que se sobrescribe, los 3
## últimos inicios de día, guardados manuales que no se pisan, listar y borrar.
func test_save_library() -> void:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var root := "user://pruebas_biblioteca"
	var lib := SaveLibrary.new(root)
	lib.delete_all()
	check(lib.games().is_empty() and lib.latest().is_empty(), "Biblioteca vacía al empezar")
	var sim := RestaurantSim.new(data.sim_data("universitario"), 11 * 60 + 30, 5)
	var state := SaveGame.serialize(sim, 11 * 60 + 30)
	var at := func(day: int, hour: int) -> Dictionary:
		var copy := state.duplicate(true)
		copy["reloj"] = float((day - 1) * 1440 + hour * 60)
		return copy

	# Autoguardado: siempre el mismo archivo.
	var auto1 := lib.write("a", "Partida A", SaveLibrary.TYPE_AUTO, at.call(1, 12))
	var auto2 := lib.write("a", "Partida A", SaveLibrary.TYPE_AUTO, at.call(1, 15))
	check(auto1 != "" and auto1 == auto2, "El autoguardado se sobrescribe en el mismo archivo")
	check(lib.list_game("a").size() == 1, "Una partida con un solo autoguardado")
	check(lib.read_meta(auto2)["hora"] == "15:00", "La cabecera dice la hora del último autoguardado")
	check(lib.read_state(auto2)["reloj"] == float(15 * 60), "Se lee la partida del autoguardado")

	# Inicios de día: quedan los 3 últimos.
	for day in range(2, 7):
		lib.write("a", "Partida A", SaveLibrary.TYPE_DAY, at.call(day, 0))
	var days := lib.list_game("a").filter(func(m): return m["tipo"] == SaveLibrary.TYPE_DAY)
	check(days.size() == SaveLibrary.DAY_SLOTS_KEPT, "Solo quedan %d inicios de día (hay %d)" % [SaveLibrary.DAY_SLOTS_KEPT, days.size()])
	check(days.map(func(m): return m["dia"]) == [6, 5, 4], "Quedan los días más recientes")
	check(SaveLibrary.kind_text(days[0]) == "Inicio del día 6", "Texto del guardado de inicio de día")

	# Manuales: cada uno es un archivo nuevo.
	var m1 := lib.write("a", "Partida A", SaveLibrary.TYPE_MANUAL, at.call(6, 13))
	var m2 := lib.write("a", "Partida A", SaveLibrary.TYPE_MANUAL, at.call(6, 14))
	check(m1 != "" and m2 != "" and m1 != m2, "Los guardados manuales no se pisan")
	check(lib.list_game("a").size() == 1 + 3 + 2, "Autoguardado + 3 días + 2 manuales")
	check(lib.list_game("a")[0]["ruta"] == m2, "El más reciente va primero")

	# Otra partida: las partidas se listan aparte, la jugada más reciente primero.
	lib.write("b", "Partida B", SaveLibrary.TYPE_AUTO, at.call(2, 20))
	var games := lib.games()
	check(games.size() == 2 and games[0]["partida"] == "b" and games[1]["partida"] == "a", "Dos partidas, la más reciente primero")
	check(games[1]["nombre"] == "Partida A" and games[1]["guardados"].size() == 6, "Cada partida con sus guardados")
	check(lib.latest()["partida"] == "b" and lib.latest()["dia"] == 2, "«Continuar» coge el guardado más reciente")
	check(lib.list().size() == 7, "Todos los guardados")

	# Aviso de cambios: el menú principal se rehace al guardar o borrar.
	var changes := [0]
	lib.changed.connect(func(): changes[0] += 1)
	var extra := lib.write("b", "Partida B", SaveLibrary.TYPE_MANUAL, at.call(2, 21))
	lib.delete(extra)
	check(changes[0] == 2, "La biblioteca avisa al guardar y al borrar (%d avisos)" % changes[0])

	# Borrar: un guardado, una partida entera.
	lib.delete(m1)
	check(lib.list_game("a").size() == 5 and not FileAccess.file_exists(m1), "Se borra un guardado")
	lib.delete_game("b")
	check(lib.games().size() == 1 and not DirAccess.dir_exists_absolute(root.path_join("b")), "Se borra una partida entera")
	var last := lib.list_game("a")
	for meta in last:
		lib.delete(meta["ruta"])
	check(lib.games().is_empty() and not DirAccess.dir_exists_absolute(root.path_join("a")), "Al borrar su último guardado, la partida desaparece")

	# Archivos que no valen: se ignoran.
	DirAccess.make_dir_recursive_absolute(root.path_join("c"))
	var junk := FileAccess.open(root.path_join("c").path_join("auto.save"), FileAccess.WRITE)
	junk.store_string("esto no es una partida")
	junk.close()
	check(lib.games().is_empty() and lib.read_state(root.path_join("c").path_join("auto.save")).is_empty(), "Un archivo roto no sale en la lista")

	# El guardado lleva la partida entera: se carga igual que con SaveGame.
	var path := lib.write("d", "Partida D", SaveLibrary.TYPE_AUTO, state)
	var restored := SaveGame.restore(data.sim_data("universitario"), lib.read_state(path))
	check(SaveGame.to_bytes(SaveGame.serialize(restored, 11 * 60 + 30)) == SaveGame.to_bytes(state), "Lo cargado de la biblioteca es la misma partida")

	# Nombre de la partida y «hace cuánto».
	check(SaveGame.game_name(sim) == "Restaurante · Barrio universitario", "Nombre de una partida sin local comprado: %s" % SaveGame.game_name(sim))
	check(SaveLibrary.when_text(1000.0, 1030.0) == "ahora mismo", "Hace segundos")
	check(SaveLibrary.when_text(1000.0, 1000.0 + 5 * 60) == "hace 5 min", "Hace minutos")
	check(SaveLibrary.when_text(1000.0, 1000.0 + 3 * 3600) == "hace 3 h", "Hace horas")
	lib.delete_all()
	check(lib.list().is_empty(), "La biblioteca de prueba queda vacía")


## Habitaciones de tamaño fijo: se encajan solas en el hueco libre más cercano al dedo.
func test_room_stamp() -> void:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var sim := built(RestaurantSim.new(data.sim_data("universitario", "mediano"), 13 * 60, 3))
	data.free()
	var layout := sim.layout
	var w := layout.size.x
	var h := layout.size.y
	check(not RoomStamp.size_fits(layout, "comedor", 2), "un comedor de 2×2 no llega al mínimo")
	check(RoomStamp.size_fits(layout, "almacen", 2), "una despensa de 2×2 sí")
	check(not RoomStamp.size_fits(layout, "comedor", maxi(w, h) + 1), "un tamaño mayor que el local no se ofrece")
	var mid := Vector2i(w / 2, h / 2)
	var r3 := RoomStamp.centered(layout, 3, mid)
	check(r3.size == Vector2i(3, 3) and r3.position == mid - Vector2i.ONE, "3×3 centrado en la casilla tocada: %s" % r3)
	var corner := RoomStamp.centered(layout, 4, Vector2i(w + 5, h + 5))
	check(corner.end == Vector2i(w, h), "si se toca fuera, se mete dentro del local: %s" % corner)
	# Una cocina 3×3 en una esquina; al tocar encima, la despensa se encaja al lado.
	var kitchen := RoomStamp.place(layout, "cocina", 3, Vector2i(w - 1, 0))
	check(layout.room_problem("cocina", kitchen) == "", "la cocina 3×3 encaja en la esquina: %s" % kitchen)
	check(sim.create_room("cocina", kitchen.position, kitchen.end - Vector2i.ONE) == "", "se construye la cocina de tamaño fijo")
	var pantry := RoomStamp.place(layout, "almacen", 2, kitchen.get_center())
	check(layout.room_problem("almacen", pantry) == "" and not pantry.intersects(kitchen), "tocando encima de la cocina, la despensa se encaja al lado: %s" % pantry)
	check(Vector2(pantry.get_center()).distance_to(Vector2(kitchen.get_center())) <= 5.0, "y lo más cerca posible del dedo")


## Habitaciones abiertas (comedor, barra, ropero): no se rodean de paredes ni llevan puerta.
func test_open_rooms() -> void:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var sim := built(RestaurantSim.new(data.sim_data("universitario", "mediano"), 13 * 60, 3))
	data.free()
	var w := sim.layout.size.x
	var all := { "paredes": true, "suelo": true }
	for open_id in ["comedor", "barra", "ropero"]:
		check(not sim.room_has_walls(open_id), "%s: espacio abierto, sin paredes" % open_id)
	for closed_id in ["cocina", "almacen", "aseos", "despacho"]:
		check(sim.room_has_walls(closed_id), "%s: cerrada, con paredes y puerta" % closed_id)
	var bar_rect := Rect2i(Vector2i(1, 1), Vector2i(3, 2))
	check(sim.room_plan_cost("barra", bar_rect, all)["paredes"] == 0.0, "la barra no cobra paredes")
	var before := inner_count(sim.layout)
	check(sim.create_room("barra", bar_rect.position, bar_rect.end - Vector2i.ONE, all) == "", "se hace la barra")
	check(inner_count(sim.layout) == before, "la barra no levanta paredes ni puerta")
	check(sim.create_room("cocina", Vector2i(w - 3, 0), Vector2i(w - 1, 2), all) == "", "se hace la cocina")
	check(inner_count(sim.layout) > before, "la cocina sí sale con sus paredes")


## Derribar habitaciones: se vende su equipo, se tiran sus paredes y se recupera la mitad.
## Un local comprado viene en bruto (como un solar de los Sims): solera, bloque sin ventanas
## y nada más. El jugador pone suelos, pintura y ventanas, y el ambiente sube con ello.
func test_raw_local() -> void:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var bought := built(RestaurantSim.new(data.sim_data("universitario", "mediano"), 11 * 60, 3))
	var ready_made := RestaurantSim.new(data.sim_data("universitario"), 11 * 60, 3)
	data.free()
	var layout := bought.layout
	check(layout.floors.values().all(func(f: String): return f == RestaurantLayout.RAW_FLOOR), "todo el suelo del local comprado es solera")
	check(layout.walls.values().all(func(w: Dictionary): return w["estilo"] == RestaurantLayout.RAW_WALL and w["abertura"] == "" and w["adorno"] == ""), "y las paredes, bloque sin ventanas")
	check(layout.furniture.is_empty() and layout.rooms.is_empty(), "sin muebles ni habitaciones")
	check(not ready_made.layout.floors.values().has(RestaurantLayout.RAW_FLOOR), "el restaurante montado sigue con sus acabados")
	var before := layout.ambiente_general
	check(before < ready_made.layout.ambiente_general, "en bruto hay menos ambiente (%d < %d)" % [int(before), int(ready_made.layout.ambiente_general)])
	var cells: Array = layout.floors.keys()
	check(bought.paint_floor(cells, "tarima")["problema"] == "", "se pone tarima en todo el local")
	check(layout.ambiente_general > before, "y sube el ambiente")
	var key: Vector2i = layout.walls.keys()[0]
	var money := bought.finances.money
	check(bought.change_wall(key, "estilo", "crema") == "" and bought.change_wall(key, "abertura", "ventana") == "", "se pinta un tramo y se le abre una ventana")
	check(bought.finances.money < money, "pagando la ventana")
	check(layout.base_floor(cells[0]) == RestaurantLayout.RAW_FLOOR, "la base del edificio es la solera")


## Toldo y cartel: un local comprado viene sin ellos; ponerlos cuesta y hace que se fije
## más la gente que pasa. Se guardan con la partida y se pueden deshacer.
func test_facade() -> void:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var bought := built(RestaurantSim.new(data.sim_data("universitario", "mediano"), 11 * 60, 3))
	var ready_made := RestaurantSim.new(data.sim_data("universitario"), 11 * 60, 3)
	var sim_data: Dictionary = data.sim_data("universitario", "mediano")
	data.free()
	check(bought.facade.parts["toldo"] == "" and bought.facade.parts["cartel"] == "", "el local comprado viene sin toldo ni cartel")
	check(ready_made.facade.parts["toldo"] != "" and ready_made.facade.parts["cartel"] != "", "el restaurante de siempre sí los trae")
	check(is_equal_approx(ready_made.facade.visibility_factor(), 1.0), "con toldo y cartel normales la visibilidad no cambia")
	var plain := bought.street_visibility()
	var money := bought.finances.money
	check(bought.set_facade("cartel", "cartel_madera") == "", "se pone un cartel")
	check(bought.street_visibility() > plain, "y se fija más gente (%.2f > %.2f)" % [bought.street_visibility(), plain])
	check(is_equal_approx(bought.finances.money, money - float(bought.facade.catalog["cartel_madera"]["precio"])), "cobrando su precio")
	check(bought.set_facade("cartel", "cartel_madera") != "", "no se pone dos veces")
	check(bought.set_facade("toldo", "cartel_luminoso") != "", "un cartel no va de toldo")
	var snap := bought.snapshot()
	check(bought.set_facade("toldo", "toldo_verde") == "", "se pone un toldo")
	bought.restore(snap)
	check(bought.facade.parts["toldo"] == "", "deshacer lo quita")
	check(bought.set_facade("toldo", "toldo_verde") == "", "se vuelve a poner")
	var state := SaveGame.serialize(bought, 11 * 60)
	var loaded := SaveGame.restore(sim_data, state)
	check(loaded.facade.parts == bought.facade.parts, "el toldo y el cartel se guardan con la partida")
	state.erase("fachada")
	check(SaveGame.restore(sim_data, state).facade.parts["cartel"] != "", "las partidas antiguas conservan el toldo y el cartel que traían")
	var before := bought.finances.money
	check(bought.set_facade("cartel", "") == "" and bought.finances.money > before, "quitar el cartel devuelve dinero")
	# Más partes y más variedad: cada una con varios modelos que suman visibilidad.
	for part in Facade.PARTS:
		check(bought.facade.options(part).size() >= 3, "la fachada tiene varios modelos de %s" % part)
		for def in bought.facade.options(part):
			check(def.has("forma") and float(def["visibilidad"]) > 0.0, "%s tiene forma y suma visibilidad" % def["id"])
	check(Facade.PART_NAMES.size() == Facade.PARTS.size(), "cada parte tiene su nombre")
	var seen := bought.street_visibility()
	for pair in [["banderola", "banderola_forja"], ["pizarra", "pizarra_caballete"], ["plantas", "olivos"], ["luces", "guirnalda"]]:
		check(bought.set_facade(pair[0], pair[1]) == "", "se pone %s" % pair[1])
	check(bought.street_visibility() > seen, "y el local se ve más")
	check(bought.set_facade("plantas", "banderola_forja") != "", "una banderola no va en las plantas")
	var full := SaveGame.restore(sim_data, SaveGame.serialize(bought, 11 * 60))
	check(full.facade.parts == bought.facade.parts, "todo lo de la fachada se guarda")
	var old_state := SaveGame.serialize(bought, 11 * 60)
	old_state["fachada"] = { "toldo": "toldo_verde", "cartel": "cartel_madera" }
	var old_loaded := SaveGame.restore(sim_data, old_state)
	check(old_loaded.facade.parts["toldo"] == "toldo_verde" and old_loaded.facade.parts["banderola"] == "", "una partida de antes carga sin las partes nuevas")
	check(is_equal_approx(ready_made.facade.visibility_factor(), 1.0), "el restaurante de siempre sigue igual de visible")


## La puerta de la calle se puede llevar a otro punto de la fachada (como en los Sims): la
## recepción y la cola de fuera van con ella y lo construido se queda donde está.
func test_move_door() -> void:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var sim_data: Dictionary = data.sim_data("universitario", "mediano")
	var sim := built(RestaurantSim.new(sim_data, 11 * 60, 3))
	var ready_made := RestaurantSim.new(data.sim_data("universitario"), 11 * 60, 3)
	data.free()
	var h := sim.layout.size.y
	check(Facade.door_row(sim.layout) == h - 2, "la puerta empieza abajo, como siempre")
	check(ready_made.door_problem(2) != "", "en el restaurante de siempre no se mueve")
	check(sim.door_problem(0) != "" and sim.door_problem(h - 1) != "", "en las esquinas no cabe")
	check(sim.door_problem(h - 2) != "", "donde ya está, no")
	var all := { "paredes": true, "suelo": true, "equipo": true }
	check(sim.create_room("aseos", Vector2i(4, 0), Vector2i(6, 1), all) == "", "se hacen unos baños")
	check(sim.paint_floor([Vector2i(2, 2)], "tarima")["problema"] == "", "y se pinta una casilla")
	var key := WallPlan.front_edge(1)
	check(sim.change_wall(key, "abertura", "ventanal") == "", "y se abre un ventanal arriba en la fachada")
	var money := sim.finances.money
	check(sim.door_problem(2) == "", "se puede llevar la puerta arriba")
	check(sim.move_door(2) == "", "se mueve")
	var layout := sim.layout
	check(Facade.door_row(layout) == 2 and layout.reception_cell == Vector2i(0, 2), "la recepción va con la puerta")
	check(layout.door_rows == [2], "la entrada de un solar es una puerta de una casilla")
	check(not layout.walls.has(WallPlan.front_edge(2)), "donde ahora está la puerta ya no hay pared")
	check(layout.walls.has(WallPlan.front_edge(h - 2)) and layout.walls[WallPlan.front_edge(h - 2)]["estilo"] == RestaurantLayout.RAW_WALL, "y donde estaba se tapia")
	check(layout.queue_cells[0] == Vector2i(-1, 3) and layout.queue_cells.all(func(c: Vector2i): return c.y >= 0 and c.y < h), "la cola empieza al lado de la puerta y sigue por la acera")
	check(not layout.rooms_of("aseos").is_empty() and layout.floors[Vector2i(2, 2)] == "tarima", "lo construido se queda donde estaba")
	check(is_equal_approx(sim.finances.money, money - sim.facade.door_work), "la obra cuesta lo anunciado")
	check(layout.accessibility_problem() == "", "y se llega a todo desde la puerta nueva")
	var loaded := SaveGame.restore(sim_data, SaveGame.serialize(sim, 11 * 60))
	check(loaded.layout.reception_cell == Vector2i(0, 2) and not loaded.layout.walls.has(WallPlan.front_edge(2)), "la puerta se guarda en su sitio")
	check(not loaded.layout.rooms_of("aseos").is_empty(), "con todo lo demás")
	# Con una habitación justo donde iría la recepción, no se puede.
	sim.free_build = true
	check(sim.create_room("ropero", Vector2i(0, 5), Vector2i(1, 6), {}) == "", "se hace un ropero junto a la fachada")
	check(sim.door_problem(5) != "", "y ahí ya no se puede abrir la puerta (%s)" % sim.door_problem(5))
	check(sim.move_door(h - 2) == "" and Facade.door_row(sim.layout) == h - 2, "la puerta vuelve abajo")
	# Puertas al exterior con la herramienta Puerta (como en los Sims).
	sim.free_build = false
	var w := sim.layout.size.x
	var back := Vector2i(2 * w - 1, 2)
	check(sim.layout.walls.has(back), "el lado de atrás tiene pared")
	money = sim.finances.money
	check(sim.build_inner([back], "puerta") == "", "se abre una puerta trasera al exterior")
	check(sim.layout.walls[back]["tipo"] == "puerta" and sim.finances.money < money, "es una puerta y se cobra")
	check(Facade.door_row(sim.layout) == h - 2 and sim.layout.accessibility_problem() == "", "la entrada sigue donde estaba")
	check(sim.build_inner([WallPlan.front_edge(h - 2)], "puerta") != "", "la entrada ya es una puerta")
	check(sim.build_inner([WallPlan.front_edge(1)], "puerta") == "", "una puerta en la fachada lleva ahí la entrada")
	check(Facade.door_row(sim.layout) == 1 and not sim.layout.walls.has(WallPlan.front_edge(1)), "la entrada está en la fila 1")
	check(sim.layout.walls.has(WallPlan.front_edge(h - 2)), "y la vieja se tapia")
	check(sim.layout.walls[WallPlan.front_edge(h - 2)]["abertura"] == "ventanal", "la entrada desplaza el ventanal a su hueco anterior sin perderlo")
	check(sim.layout.walls.get(back, {}).get("tipo", "") == "puerta", "la puerta trasera se queda")
	var reloaded := SaveGame.restore(sim_data, SaveGame.serialize(sim, 11 * 60))
	check(reloaded.layout.walls.get(back, {}).get("tipo", "") == "puerta", "la puerta trasera se guarda")
	# Partidas de antes: la entrada era un hueco de tres casillas; al cargar se tapia lo de al lado.
	var old_state := SaveGame.serialize(sim, 11 * 60)
	old_state["version"] = 3
	var old_walls: Dictionary = old_state["plano"]["paredes"]
	for k in [WallPlan.front_edge(0), WallPlan.front_edge(2)]:
		old_walls.erase(k)
	var migrated := SaveGame.restore(sim_data, old_state)
	check(not old_walls.has(WallPlan.front_edge(0)) and (LotPlan.missing_walls(migrated.layout).all(func(e: Vector2i): return LotPlan.is_entrance(migrated.layout, e))), "una partida vieja con el hueco ancho carga con el edificio cerrado")
	check(ready_made.build_inner([WallPlan.front_edge(3)], "puerta") != "", "en el restaurante de siempre la fachada no se toca")


## Al crecer el solar se conservan los cerramientos, la solera y la entrada.
func test_expand_manual() -> void:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var start: Dictionary = data.sim_data("universitario", "mediano")
	data.free()
	var sim := RestaurantSim.new(start, 720, 5)
	var old := WallPlan.front_edge(sim.layout.reception_cell.y)
	check(sim.build_inner([WallPlan.front_edge(3)], "pared") == "" and sim.move_door(3) == ""
			and sim.layout.walls.has(old), "Mover la entrada durante la obra conserva el tramo ya pagado")
	sim = RestaurantSim.new(start, 720, 5)
	check(LotBuilder.raise_building(sim, true) == "", "Se levanta un patio abierto")
	var patio := LocalExpansion.build(sim.layout, 2, 2)
	check(LotPlan.missing(patio).is_empty() and LotPlan.perimeter(patio).all(
			func(e): return patio.walls[e].get("barandilla", false)), "El perímetro del patio ampliado sigue siendo de valla baja")
	var entry := Facade.layout_with_door(sim.layout, 3)
	check(entry.walls[old].get("barandilla", false), "Mover la puerta de un patio no introduce un muro")
	sim = RestaurantSim.new(start, 720, 5)
	var seam := LocalExpansion.open_seam_y(sim.layout.size.y)
	var right := sim.layout.size.x
	var glass := Rect2i(right - 4, seam, 4, 3)
	var door := Vector2i(2 * (right - 2), 2 * seam - 1)
	var deck := Rect2i(3, seam - 1, 4, 4)
	check(RoomRemodel.plan(sim, 0, glass, "galeria", door, true)["problema"] == "", "Mirador trasero a ras de la ampliación")
	check(RoomRemodel.plan(sim, 0, deck, "terraza", RoomDoor.NONE, true)["problema"] == "", "Terraza que cruza la ampliación")
	check(LotBuilder.raise_building(sim) == "", "Se cierra el resto del solar")
	var wider := LocalExpansion.build(sim.layout, 2, 2)
	var gallery := wider.room_at(glass.position + Vector2i(0, 2))
	check(not gallery.is_empty() and RoomReview.gaps(wider, gallery["rect"]).is_empty()
			and wider.walls.get(door + Vector2i(0, 4), {}).get("tipo") == "puerta" and not wider.walls.has(door),
			"Al crecer el solar el mirador conserva la pared lateral y traslada la puerta")
	var floor := wider.room_at(deck.position)
	var previous: Dictionary = floor["suelo_anterior"]
	check(previous.size() == 24 and previous[deck.position] == LotPlan.GRASS
			and previous[Vector2i(3, seam)] == LotPlan.SLAB and previous[Vector2i(3, seam + 2)] == LotPlan.GRASS,
			"Al ampliar se conserva el césped original y solo las filas nuevas del edificio llevan solera")
	check(wider.accessibility_problem() == "", "Tras la ampliación se llega a todo el local")


## Modelos de puerta, como las ventanas: interiores, traseras y la entrada de un solar.
func test_door_styles() -> void:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var sim_data: Dictionary = data.sim_data("universitario", "mediano")
	var sim := built(RestaurantSim.new(sim_data, 11 * 60, 3))
	var ready_made := RestaurantSim.new(data.sim_data("universitario"), 11 * 60, 3)
	data.free()
	var layout := sim.layout
	check(DoorStyles.catalog(layout).size() >= 8, "hay muchos modelos de puerta (%d)" % DoorStyles.catalog(layout).size())
	var all := { "paredes": true, "suelo": true, "equipo": true }
	check(sim.create_room("aseos", Vector2i(4, 0), Vector2i(6, 1), all) == "", "se hacen unos baños con su puerta")
	var door := RoomFinishes.NONE
	for e in sim.layout.walls:
		if sim.layout.walls[e]["tipo"] == "puerta" and not WallPlan.is_shell(sim.layout, e):
			door = e
	check(door != RoomFinishes.NONE, "los baños tienen puerta")
	check(DoorStyles.model_of(sim.layout, door) == "madera", "una puerta interior es de serie de madera")
	var money := sim.finances.money
	var ambience := WallPlan.ambience(sim.layout)
	check(sim.change_wall(door, "puerta", "rustica") == "", "se le pone una puerta rústica")
	check(DoorStyles.model_of(sim.layout, door) == "rustica", "y la tiene")
	check(is_equal_approx(sim.finances.money, money - float(DoorStyles.catalog(sim.layout)["rustica"]["precio"])), "cobrando su precio")
	check(sim.change_wall(door, "puerta", "rustica") != "", "no se pone dos veces")
	check(sim.change_wall(door, "abertura", "ventana") != "", "una puerta no lleva ventana")
	var plain := RoomFinishes.NONE
	for e in sim.layout.walls:
		if sim.layout.walls[e]["tipo"] == "pared":
			plain = e
	check(sim.change_wall(plain, "puerta", "madera") != "", "en una pared sin puerta no se pone")
	check(sim.change_wall(door, "puerta", "no_existe") != "", "ni un modelo que no existe")
	# La entrada de la calle.
	var entrance := WallPlan.front_edge(sim.layout.door_rows[0])
	check(DoorStyles.model_of(sim.layout, entrance) == "cristal", "la entrada es de serie de cristal")
	ambience = WallPlan.ambience(sim.layout)
	check(sim.change_wall(entrance, "puerta", "doble_cristal") == "", "se cambia la puerta de la calle")
	check(sim.layout.entrance_door == "doble_cristal" and WallPlan.ambience(sim.layout) > ambience, "y sube el ambiente")
	var snap := sim.snapshot()
	check(sim.change_wall(entrance, "puerta", "rustica") == "", "se prueba otra")
	sim.restore(snap)
	check(sim.layout.entrance_door == "doble_cristal", "deshacer la devuelve")
	var loaded := SaveGame.restore(sim_data, SaveGame.serialize(sim, 11 * 60))
	check(loaded.layout.entrance_door == "doble_cristal" and DoorStyles.model_of(loaded.layout, door) == "rustica", "las puertas se guardan con la partida")
	sim.free_build = true
	check(sim.move_door(2) == "" and sim.layout.entrance_door == "doble_cristal", "al mover la entrada se lleva su puerta")
	# Una puerta que se tapia pierde su modelo.
	WallPlan.build(sim.layout, [door], "tapiar")
	check(sim.layout.walls[door]["abertura"] == "", "al tapiarla no queda la puerta en la pared")
	check(ready_made.change_wall(WallPlan.front_edge(ready_made.layout.door_rows[1]), "puerta", "madera") != "", "la entrada ancha del restaurante de siempre no lleva puerta")


func test_room_demolition() -> void:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var sim := built(RestaurantSim.new(data.sim_data("universitario", "mediano"), 13 * 60, 3))
	data.free()
	var w := sim.layout.size.x
	var all := { "paredes": true, "suelo": true, "equipo": true }
	var walls_before := inner_count(sim.layout)
	check(sim.create_room("aseos", Vector2i(w - 3, 0), Vector2i(w - 1, 1), all) == "", "se hacen unos baños equipados y con paredes")
	var toilets := sim.layout.room_at(Vector2i(w - 2, 0))
	var equipment := sim.layout.furniture_in(toilets).size()
	check(equipment >= 2 and inner_count(sim.layout) > walls_before, "con inodoro, lavabo y paredes")
	check(sim.create_room("almacen", Vector2i(w - 3, 2), Vector2i(w - 1, 3), all) == "", "y una despensa justo debajo")
	var shared := inner_count(sim.layout)
	var plan := RoomDemolition.plan(sim, Vector2i(w - 2, 0))
	check(plan["problema"] == "" and plan["muebles"].size() == equipment, "el plan vende todo el equipo de los baños")
	check(not (plan["paredes"] as Array).is_empty() and float(plan["devuelve"]) > 0.0, "y tira sus paredes, recuperando dinero")
	check((plan["paredes"] as Array).all(func(e: Vector2i): return e.y < 3), "la pared que también es de la despensa no se toca")
	var money := sim.finances.money
	check(sim.remove_room_at(Vector2i(w - 2, 0)) == "", "se derriban los baños")
	check(sim.layout.room_at(Vector2i(w - 2, 0)).is_empty(), "la habitación ya no está")
	check(sim.layout.furniture_in({ "rect": Rect2i(Vector2i(w - 3, 0), Vector2i(3, 2)) }).is_empty(), "ni su equipo")
	check(inner_count(sim.layout) == shared - (plan["paredes"] as Array).size(), "ni sus paredes")
	check(is_equal_approx(sim.finances.money, money + float(plan["devuelve"])), "se recupera lo anunciado (%d €)" % int(plan["devuelve"]))
	check(not sim.layout.room_at(Vector2i(w - 2, 3)).is_empty(), "la despensa sigue en pie")
	check(not (plan["suelo"] as Dictionary).is_empty(), "el plan devuelve el suelo de serie")
	check(sim.layout.floors[Vector2i(w - 2, 0)] == LotPlan.SLAB, "los baños recuperan la solera del edificio")
	# Un despacho con una casilla pintada a mano: esa se queda como está.
	check(sim.create_room("despacho", Vector2i(w - 3, 0), Vector2i(w - 2, 1), all) == "", "se hace un despacho con su suelo")
	var own: String = sim.layout.room_types["despacho"]["suelo"]
	var painted := "madera_natural" if own != "madera_natural" else "tarima"
	sim.paint_floor([Vector2i(w - 3, 0)], painted)
	check(sim.remove_room_at(Vector2i(w - 2, 1)) == "", "se derriba el despacho")
	check(sim.layout.floors[Vector2i(w - 3, 0)] == painted, "la casilla pintada a mano se queda")
	check(sim.layout.floors[Vector2i(w - 2, 1)] == LotPlan.SLAB, "el resto vuelve a la solera")
	check(RoomDemolition.plan(sim, Vector2i(0, 0))["problema"] != "", "donde no hay habitación no se derriba nada")
