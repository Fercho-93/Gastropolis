extends SceneTree
## Recorrido de integración del editor y del servicio. No arranca una partida
## guardada ni activa el autoguardado. Las tarjetas usan sus señales reales y
## los toques y arrastres llegan a la escena por el viewport.
## godot --headless --path game -s res://tests/recorrido_construccion.gd [-- --abierto]
## Para amueblar en perspectiva añade --3d después de --.
## Para guardar imágenes, omite --headless y añade --capturas=<directorio> detrás de --.

var game
var scene
# Estas dos clases dependen de los autoload, que aún no existen al compilar -s.
var build
var panel
var sim: RestaurantSim
var camera: IsoCamera
var failed := 0
var count := 0
var outside := "--abierto" in OS.get_cmdline_user_args()
var captures := ""


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capturas=") and DisplayServer.get_name() != "headless":
			captures = arg.trim_prefix("--capturas=")
	go.call_deferred()


func shot(label: String) -> void:
	for i in 4:
		await process_frame
	if captures != "":
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		var prefix := "abierto-" if outside else "cerrado-"
		if "--3d" in OS.get_cmdline_user_args():
			prefix += "3d-"
		check(img.save_png(captures.path_join(prefix + label + ".png")) == OK, "Guardar captura " + label)


func point(x: float, z: float) -> Vector2:
	return camera.unproject_position(Vector3(x, 0, z))


func finger(pos: Vector2, down: bool, index := 3) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.pressed = down
	event.position = pos
	root.push_input(event, true)


func tap(pos: Vector2) -> void:
	check(not scene.hud.blocks_point(pos), "El panel deja tocar " + str(pos))
	finger(pos, true)
	finger(pos, false)


## En el móvil Godot traduce el toque de la interfaz a una pulsación de ratón.
## En las pruebas sin ventana se entrega al botón la misma secuencia.
func press_button(button: Button) -> void:
	var at := button.get_global_rect().get_center()
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.position = at
		event.global_position = at
		event.pressed = down
		root.push_input(event, true)
		await process_frame


func slide(p: Vector2, q: Vector2) -> void:
	for j in [0.5, 1.0]:
		var move := InputEventScreenDrag.new()
		move.index = 3
		move.position = p.lerp(q, j)
		move.relative = (q - p) / 2
		root.push_input(move, true)


func drag(p: Vector2, q: Vector2) -> void:
	check(not scene.hud.blocks_point(p), "El panel deja empezar el trazo en " + str(p))
	finger(p, true)
	slide(p, q)
	finger(q, false)


func card(tab: String, key: String) -> void:
	if panel.current_tab() != tab or panel._collapsed:
		panel.show_tab(tab)
	if not panel._card_buttons.has(key):
		check(false, "Falta la tarjeta " + key)
		return
	panel._card_buttons[key].pressed.emit()


func start_lot() -> void:
	game = root.get_node("Game")
	game.set_process(false)
	game.clock.set_speed(0)
	var data = root.get_node("GameData")
	sim = RestaurantSim.new(data.sim_data("universitario", "mediano"), 690.0, 12)
	game._sim = sim
	game.resume_build = game._first_build_step()
	scene = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	camera = scene.camera
	build = scene.build
	panel = scene.hud.build_panel
	await shot("cero")
	check(sim.layout.walls.is_empty() and sim.layout.rooms.is_empty() and sim.layout.furniture.is_empty(), "Solar vacío")
	check(not sim.free_build and build.active, "Edición con presupuesto")


func check(test: bool, note: String) -> void:
	count += 1
	if not test:
		failed += 1
		printerr("FALLO ", note, " ", build.message, " ", build.problem)


func apply_plan(note: String) -> void:
	check(build.pending and build.plan_ok(), note)
	if build.pending and build.plan_ok():
		build.accept_plan()
		check(not build.pending, note + " confirmación")


func room(key: String, a: Vector2i, b: Vector2i, door = null) -> void:
	var rooms := sim.layout.rooms.size()
	var tab := "salas" if key in RoomRemodel.DINING else "habitaciones"
	card(tab, "h:" + key)
	check(build.preset_id.is_empty(), "Habitación a mano, sin plantilla")
	await process_frame
	await process_frame
	if rooms % 2 == 1:
		tap(point(a.x, a.y))
		tap(point(b.x, b.y))
	else:
		drag(point(a.x, a.y), point(b.x, b.y))
	if rooms == 1:
		var cash := sim.finances.money
		build.set_partitioned(outside)
		check(build.pending and build.room_type != key, "Comparar el mismo plano con y sin tabiques")
		build.set_partitioned(not outside)
		check(build.pending and build.room_type == key and cash == sim.finances.money, "Volver al plano sin pagar")
	if door != null:
		tap(point(door.x, door.y))
		check(build._preview_door == Vector2i(door * 2), "Puerta manual %s" % door)
	apply_plan(key + str(a))
	check(sim.layout.rooms.size() == rooms + 1, "Registrar " + key)
	await process_frame


func place(id: String, x: int, y: int, rot := 0) -> void:
	card(sim.layout.catalog[id].categoria, "m:" + id)
	await process_frame
	await process_frame
	for i in posmod(rot - build.rot, 4):
		build.turn()
	if panel._float.visible and scene.hud.wall_view.visible:
		check(not panel._float.get_global_rect().intersects(scene.hud.wall_view.get_global_rect()), "Acciones de compra separadas del selector de paredes")
	tap(point(x, y))
	check(build.cell == Vector2i(x, y) and build.problem == "", "Colocar %s en (%d,%d)" % [id, x, y])
	if build.cell == Vector2i(x, y) and build.problem == "":
		var n := sim.layout.furniture.size()
		await process_frame
		await process_frame
		await press_button(panel._float.get_child(2))
		check(sim.layout.furniture.size() == n + 1 and sim.layout.furniture.back().tipo == id
				and sim.layout.furniture.back().celda == Vector2i(x, y), "Comprar " + id)
	await process_frame


func entry_zone() -> void:
	check(panel.current_tab() == "tabiques" and panel._card_buttons.has("h:terraza"), "La terraza está junto al edificio y el patio")
	panel.show_tab("habitaciones")
	panel._plan_toggle.pressed.emit()
	await process_frame
	await process_frame
	var key := "h:" + RoomStamp.OPEN
	# Un toque algo impreciso debe seleccionar la tarjeta, no retener la anterior.
	var button: Button = panel._card_buttons[key]
	var center := button.get_global_rect().get_center()
	finger(center, true)
	slide(center, center + Vector2(16, 0))
	finger(center + Vector2(16, 0), false)
	button.pressed.emit()
	check(not panel._swipe.just_swiped() and build.room_type == RoomStamp.OPEN, "Elegir zona abierta con un pequeño movimiento")
	await process_frame
	await process_frame
	var before := sim.snapshot()
	var y := sim.layout.reception_cell.y
	drag(point(0, y - 1), point(3, y + 1))
	check(build.pending and build.plan_ok() and panel._finish.text == "Aplicar" and not panel._finish.disabled, "Aplicar zona que incluye la entrada")
	await shot("entrada")
	panel._finish.pressed.emit()
	check(build.active and not build.pending and panel._finish.text == "Listo", "Aplicar no sale del editor")
	check(sim.layout.room_at(sim.layout.reception_cell).get("abierta", false) and sim.layout.walls.is_empty(), "Recepción abierta")
	var built := sim.snapshot()
	check(sim.layout.floors[Vector2i(2, y)] == LotPlan.SLAB, "La zona abierta cubre el césped con solera")
	card("habitaciones", "h:")
	await process_frame
	await process_frame
	tap(point(2, y))
	check(build.pending and panel._finish.text == "Derribar" and not panel._finish.disabled, "Confirmar el derribo de la zona abierta")
	panel._finish.pressed.emit()
	check(sim.layout.rooms.is_empty() and sim.layout.floors == before["floors"], "Derribar devuelve todo el césped del solar")
	await shot("derribo")
	build.undo()
	check(sim.snapshot() == built, "Deshacer el derribo recupera la zona con su solera")
	build.undo()
	check(before == sim.snapshot(), "Deshacer recupera el solar y el presupuesto")
	await place("planta_pequena", 1, y - 2)
	build.undo()
	card("habitaciones", key)
	build.set_room_size(3)
	await process_frame
	await process_frame
	tap(point(4, 4))
	drag(point(3, 3), point(4, 3))
	check(build.pending and build.drag_from == Vector2i(4, 3), "Mover el plano fijo desde una esquina conserva el agarre")
	build.discard_plan()
	check(build.message.begins_with("Toca"), "Al cancelar se conserva la ayuda de tamaño fijo")
	build.set_room_size(0)
	panel._finish.pressed.emit()
	await process_frame
	await process_frame
	check(not build.active and not scene.hud.stats_label.text.contains("Despacho"), "El despacho no es un requisito de obra")
	scene.hud._open_office("resumen")
	check(build.active and panel.current_tab() == "habitaciones" and build.message.contains("gestionar"), "La gestión sin ordenador explica cómo instalarlo")
	panel.show_tab("tabiques")
	await process_frame
	await process_frame


func shell() -> void:
	panel._plan_toggle.pressed.emit()
	card("tabiques", "t:pared")
	await shot("plano")
	# Soltar un dedo tras tocar con dos no debe dejar un trazo fantasma.
	var origin := point(2.5, 3.5)
	finger(origin, true)
	finger(point(6, 6), true, 4)
	finger(point(6, 6), false, 4)
	slide(origin, point(5.5, 3.5))
	finger(point(5.5, 3.5), false)
	check(not build.pending and not build.dragging, "Fin de gesto con dos dedos")
	panel._center_view()
	await process_frame
	var cash := sim.finances.money
	drag(point(1.5, 1.5), point(2.5, 1.5))
	apply_plan("Pared de una sola casilla")
	check(sim.layout.walls.size() == 1, "Un solo tramo con el plano alejado")
	build.undo()
	check(sim.layout.walls.is_empty() and cash == sim.finances.money, "Deshacer la pared y recuperar el dinero")
	await measured_lot()
	await wall_options()
	if outside:
		card("tabiques", "t:patio")
		await wall_button("Patio exterior")
		apply_plan("Patio abierto")
	else:
		card("tabiques", "t:pared")
		await process_frame
		var corners := [Vector2(-0.5, -0.5), Vector2(15.5, -0.5), Vector2(15.5, 12.5),
				Vector2(-0.5, 12.5), Vector2(-0.5, -0.5)]
		var kitchen := [Vector2(7.5, -0.5), Vector2(7.5, 3.5), Vector2(12.5, 3.5), Vector2(12.5, -0.5)]
		for line in [corners, kitchen]:
			for i in range(1, line.size()):
				var a: Vector2 = line[i - 1]
				var b: Vector2 = line[i]
				drag(point(a.x, a.y), point(b.x, b.y))
				apply_plan("Trazar hasta " + str(b))
				await process_frame
		card("tabiques", "t:puerta")
		await process_frame
		var before_door := sim.snapshot()
		tap(point(10, 3.5))
		check(sim.snapshot() == before_door, "Probar una puerta sin pagar")
		apply_plan("Abrir la puerta")
		check(sim.layout.walls.get(Vector2i(20, 7), {}).get("tipo") == "puerta", "Puerta nueva")
		card("tabiques", "t:mover")
		await process_frame
		var before_move := sim.snapshot()
		tap(point(10, 3.5))
		tap(point(11, 3.5))
		check(sim.snapshot() == before_move, "Marcar destino sin trasladar aún la puerta")
		apply_plan("Trasladar la puerta")
		check(sim.layout.walls.get(Vector2i(22, 7), {}).get("tipo") == "puerta", "Mover puerta en muro manual")
	await shot("tabiques")
	var before := sim.snapshot()
	card("tabiques", "t:mover")
	await process_frame
	tap(point(-0.5, sim.layout.reception_cell.y))
	tap(point(-0.5, 4))
	check(build.mode == build.Mode.PUERTA and build.pending and build.plan_ok(), "Previsualizar la entrada")
	build.discard_plan()
	check(sim.snapshot() == before and not build.pending, "Cancelar el cambio de entrada sin gastos")


func measured_lot() -> void:
	var before := sim.snapshot()
	card("tabiques", "t:edificio")
	await process_frame
	drag(point(0, 0), point(11, 12))
	check(build.pending and sim.snapshot() == before, "Presupuesto del edificio a medida")
	apply_plan("Construir dejando una franja de jardín")
	check(sim.layout.coverage.size() == 156 and LotPlan.missing(sim.layout).is_empty(), "El jardín queda fuera del edificio")
	card("habitaciones", "h:" + RoomStamp.OPEN)
	await process_frame
	drag(point(1, 1), point(10, 10))
	apply_plan("Dibujar un comedor de 100 m²")
	card("habitaciones", "hh:cocina_completa")
	await process_frame
	tap(point(6, 4))
	check(build.message.contains("80 m²"), "El presupuesto muestra el espacio que conservará el comedor")
	apply_plan("Colocar cocina de catálogo dentro de la sala")
	check(sim.layout.room_area(sim.layout.room_at(Vector2i.ONE)) == 80, "Ceder solo la superficie de cocina")
	build.cancel()
	await shot("cocina-interior")
	card("habitaciones", "h:")
	await process_frame
	tap(point(6, 4))
	check(build.message.contains("100 m²"), "La devolución de espacio se anticipa antes de derribar")
	apply_plan("Devolver la cocina al comedor")
	check(sim.layout.room_area(sim.layout.room_at(Vector2i(6, 4))) == 100, "Recuperar automáticamente la superficie")
	card("tabiques", "t:patio")
	await process_frame
	tap(point(4, 4))
	tap(point(6, 7))
	check(build.can_choose_door(), "Se puede elegir el paso al patio")
	apply_plan("Abrir un patio de 12 m²")
	check(sim.layout.coverage.get(Vector2i(4, 4)) == LotPlan.YARD, "El patio interior queda descubierto")
	card("tabiques", "h:terraza")
	await process_frame
	drag(point(12, 4), point(15, 8))
	check(build.can_choose_door(), "La terraza contigua ofrece accesos desde la sala")
	apply_plan("Acondicionar una terraza junto al edificio")
	check(sim.layout.room_at(Vector2i(13, 5)).get("tipo") == "terraza" and LotPlan.missing(sim.layout).is_empty(), "Patio y terraza independientes")
	build.cancel()
	panel.show_tab("tabiques")
	await shot("patio-y-terraza")
	for i in 6:
		build.undo()
	check(sim.snapshot() == before, "Volver al solar inicial sin perder dinero tras la reforma completa")


func wall_button(label: String) -> void:
	await process_frame
	await process_frame
	for b in panel._buttons.get_children():
		if b is Button and b.text == label:
			await press_button(b)
			await process_frame
			return
	check(false, "Falta la opción de Muros " + label)


func wall_options() -> void:
	var before := sim.snapshot()
	panel.show_tab("tabiques")
	await shot("muros")
	check(panel._card_buttons.size() == 9, "Las nueve herramientas del solar están disponibles")
	card("tabiques", "t:quitar")
	await wall_button("Trazar muro")
	check(build.inner_tool == "pared", "Derribar en un solar vacío ofrece un primer tramo")
	card("tabiques", "t:edificio")
	await wall_button("Todo el solar")
	apply_plan("Levantar el edificio completo")
	var building := sim.snapshot()
	card("tabiques", "t:patio")
	await wall_button("Patio exterior")
	check(build.wall_draft.convert and sim.snapshot() == building, "Presupuesto de conversión a patio")
	apply_plan("Convertir el perímetro")
	build.undo()
	check(sim.snapshot() == building, "Reponer el edificio y su coste")
	build.undo()
	check(sim.snapshot() == before, "Restaurar el solar tras probar los dos cierres")
	card("tabiques", "t:pared")
	await process_frame
	drag(point(2.5, 2.5), point(6.5, 4.5))
	await wall_button("Valla")
	await wall_button("L horizontal")
	check(build._preview_edges.size() == 6 and sim.snapshot() == before, "Valla en L sin gastar")
	await shot("valla")
	apply_plan("Valla en L")
	var fence := sim.snapshot()
	card("tabiques", "t:quitar")
	await process_frame
	tap(point(4, 2.5))
	check(build._preview_edges.size() == 1, "Tocar un tramo de valla")
	await wall_button("Línea entera")
	check(build._preview_edges.size() == 4, "La selección de línea se detiene en la esquina")
	build.discard_plan()
	check(sim.snapshot() == fence, "Cancelar el derribo sin cambios")
	drag(point(2.5, 2.5), point(5.5, 2.5))
	check(build._preview_edges.size() == 3 and sim.snapshot() == fence, "Arrastrar para derribar solo tres tramos")
	apply_plan("Derribo parcial")
	check(sim.layout.walls.size() == 3, "Los tramos fuera del arrastre se conservan")
	build.undo()
	build.undo()
	check(sim.snapshot() == before, "Deshacer la valla y el derribo")
	card("habitaciones", "h:" + RoomStamp.OPEN)
	await process_frame
	drag(point(3, 3), point(6, 5))
	apply_plan("Reservar una zona de prueba")
	card("tabiques", "t:rodear")
	await process_frame
	tap(point(4, 4))
	check(build.can_choose_door(), "Se puede elegir la puerta al cerrar la zona")
	apply_plan("Cerrar la zona")
	tap(point(4, 4))
	await wall_button("Abrir zona")
	apply_plan("Reabrir la zona")
	check(sim.layout.walls.is_empty() and sim.layout.rooms.size() == 1, "Reabrir mantiene la zona")
	for i in 3:
		build.undo()
	check(sim.snapshot() == before, "Deshacer zona, cierre y apertura")
	await register_manual_room()


func register_manual_room() -> void:
	var before := sim.snapshot()
	var perspective := "--3d" in OS.get_cmdline_user_args()
	if perspective:
		panel._plan_toggle.pressed.emit()
	card("tabiques", "t:pared")
	await shot("trazo")
	for endpoints in [[2.5, 2.5, 6.5, 5.5], [6.5, 5.5, 2.5, 2.5]]:
		drag(point(endpoints[0], endpoints[1]), point(endpoints[2], endpoints[3]))
		await wall_button("L horizontal")
		apply_plan("Completar el contorno manual en dos trazos")
	var cash := sim.finances.money
	card("tabiques", "t:rodear")
	await process_frame
	tap(point(4, 4))
	check(build.mode == build.Mode.HABITACION and build._preview_edges.is_empty(), "Reconocer los catorce tramos ya hechos")
	apply_plan("Registrar el cuarto")
	var doors := RoomDoor.existing(sim.layout, Rect2i(3, 3, 4, 3))
	check(doors.size() == 1 and cash - sim.finances.money == RestaurantSim.DOOR_PRICE, "Solo queda por pagar la puerta")
	if not doors.is_empty():
		card("tabiques", "t:mover")
		await process_frame
		var place := EdgeGrid.world_center(doors[0])
		tap(point(place.x, place.y))
		tap(point(6.5, 4))
		check(build.pending and build.plan_ok(), "Probar el cambio de puerta tras registrar el recinto")
		await shot("traslado")
		build.discard_plan()
	for i in 3:
		build.undo()
	check(sim.snapshot() == before, "Deshacer los dos trazos y el registro")
	if perspective:
		panel._plan_toggle.pressed.emit()
		await process_frame


func furnish() -> void:
	var kind = RoomStamp.OPEN if outside else RoomStamp.FREE
	await room(kind, Vector2i(8, 0), Vector2i(12, 3))
	var cash := sim.finances.money
	await place("fogon", 8, 0)
	build.undo()
	check(sim.layout.furniture.is_empty() and sim.finances.money == cash, "Deshacer equipo y cambio de uso")
	build.redo()
	check(sim.layout.rooms_of("cocina").size() == 1 and sim.finances.money < cash, "Rehacer la cocina")
	await place("pase_caliente", 9, 3)
	await place("isla_tapas", 9, 0)
	await place("cafetera", 12, 0)
	await place("nevera", 11, 0)
	await room(kind, Vector2i(13, 0), Vector2i(15, 3), null if outside else Vector2(14, 3.5))
	await place("estanteria_despensa", 13, 0)
	await place("estanteria_despensa", 14, 0)
	await place("estanteria_despensa", 15, 0)
	await room(kind, Vector2i(13, 6), Vector2i(15, 8), null if outside else Vector2(12.5, 8))
	await place("inodoro", 15, 6)
	await place("lavabo", 14, 6)
	await room(kind, Vector2i(13, 9), Vector2i(15, 12), null if outside else Vector2(12.5, 11))
	await place("ordenador", 15, 10)
	await room(RoomStamp.OPEN, Vector2i(2, 0), Vector2i(6, 2))
	for x in range(2, 6):
		await place("barra_bar", x, 1)
		await place("taburete", x, 2)
	await room("terraza", Vector2i(0, 4), Vector2i(3, 7))
	await place("mesa_terraza_2", 1, 5)
	await place("mesa_terraza_2", 1, 7)
	await place("sombrilla", 3, 4)
	if outside:
		await room("terraza", Vector2i(7, 9), Vector2i(11, 12))
	else:
		await room("galeria", Vector2i(7, 9), Vector2i(11, 12), Vector2(9, 8.5))
	await place("mesa_terraza_2", 8, 10, 1)
	await place("mesa_terraza_2", 10, 10, 1)
	await place("mesa_4_roble", 6, 6)
	await place("mesa_4_redonda", 4, 10)
	await place("mesa_alta_2", 10, 6)
	await shot("mobiliario")
	await move_light()


## Alterna dos muebles superpuestos, agarra la lámpara a su altura en la
## vista 3D y comprueba que moverla no desplaza la mesa ni cobra dos veces.
func move_light() -> void:
	var before := sim.finances.money
	await place("colgante", 6, 6)
	var lamp: int = sim.layout.furniture.back().uid
	var price := sim.finances.money
	check(build.problem == "", "Comprar una lámpara no deja el aviso de choque sobre la misma lámpara")
	build.cancel()
	if not camera.plan_view:
		tap(camera.unproject_position(Vector3(6, 1.4, 6)))
		check(build.uid == lamp, "Se puede elegir la lámpara tocándola a su altura")
		build.cancel()
	tap(point(6, 6))
	check(build.tipo == "mesa_4_roble", "Se puede elegir la mesa bajo la lámpara")
	tap(point(6, 6))
	check(build.uid == lamp, "Otro toque cambia de la mesa a la lámpara")
	var from := camera.unproject_position(Vector3(6, 1.85, 6))
	var to := camera.unproject_position(Vector3(10, 1.85, 6))
	drag(from, to)
	check(build.cell == Vector2i(10, 6) and build.problem == "", "Arrastrar el colgante hasta otra mesa")
	build.confirm()
	check(sim.layout.furniture_by_uid(lamp).get("celda") == Vector2i(10, 6) and sim.layout.tables.size() == 7
			and sim.finances.money == price, "Mover solo la lámpara conserva las mesas y el saldo")
	build.undo()
	build.undo()
	check(sim.layout.furniture_by_uid(lamp).is_empty() and sim.finances.money == before, "Deshacer el movimiento y la compra")
	var desk: Dictionary = sim.layout.objects.ordenador
	tap(point(desk.uso.x, desk.uso.y))
	check(build.uid == desk.uid, "La silla permite seleccionar el escritorio")
	tap(point(5, 5))
	check(build.problem != "", "El escritorio no se coloca en medio del comedor")
	build.snap_piece()
	check(build.problem == "" and sim.layout.room_at(build.cell).get("tipo") == "despacho", "Encajar encuentra el despacho desde la sala")
	build.cancel()
	check(sim.layout.furniture_by_uid(desk.uid).celda == desk.celda and sim.finances.money == before, "Cancelar conserva el escritorio y el saldo")


func decorate() -> void:
	for part in [["tarima", 6, 4], ["cocina", 8, 2], ["cocina", 14, 2],
			["gres", 14, 8], ["oficina", 14, 11], ["madera_natural", 5, 0]]:
		card("suelos", "f:" + part[0])
		build.set_brush("zona")
		await process_frame
		await process_frame
		tap(point(part[1], part[2]))
		check(sim.layout.floors.get(Vector2i(part[1], part[2])) == part[0], "Material " + str(part))
	if not outside:
		card("paredes", "p:estilo:vidriado")
		build.set_wall_scope("cuarto")
		await process_frame
		tap(point(9, -0.5))
		check(sim.layout.walls[Vector2i(18, -1)].estilo == "vidriado", "Pintar cocina")
	check(sim.layout.furniture.size() == 27 and sim.layout.tables.size() == 7, "27 muebles y siete mesas")
	check(sim.layout.rooms.size() == 7 and sim.missing_essentials().is_empty(), "Siete zonas listas para abrir")
	check(sim.layout.accessibility_problem() == "" and RoomReview.pending(sim).is_empty(), "Accesos y revisión")
	if outside:
		check(sim.layout.walls.values().all(func(w): return w.get("barandilla", false)), "Solo vallas, sin muros")
	print(sim.layout.rooms.map(func(r): return r.tipo), " · Saldo ", sim.finances.money, " €")
	build.cancel()
	panel._set_collapsed(true)
	panel._center_view()
	await shot("terminado")
	await review_service()
	panel.done.emit()
	await shot("local")
	check(not camera.plan_view, "Salir del plano")


func review_service() -> void:
	for dish in ["ensalada_mixta", "tortilla_patatas", "agua_mineral", "cana", "cafe"]:
		sim.add_dish(dish)
	var before := sim.snapshot()
	var buttons := panel.find_children("*", "Button", true, false) as Array
	var review := buttons.filter(func(b): return b.text == "Revisar")
	check(review.size() == 1, "Acceso al resumen de servicio")
	if review.is_empty():
		return
	review.front().pressed.emit()
	await shot("revision-servicio")
	check(panel._review != null and panel._review.report.required == 0, "Montaje completo en la revisión")
	if panel._review == null:
		return
	var at := point(6, 4)
	finger(at, true)
	finger(at, false)
	check(scene.hud.blocks_point(at) and build.mode == build.Mode.NADA, "Revisar evita editar el plano por accidente")
	var links := panel._review.find_children("*", "Button", true, false) as Array
	var routes := links.filter(func(b): return b.text == "Ver recorrido")
	check(not routes.is_empty(), "El recorrido de bandeja tiene un atajo")
	if routes.is_empty():
		panel._review.selected.emit("")
		return
	var link: Vector2 = routes.front().get_global_rect().get_center()
	finger(link, true)
	routes.front().pressed.emit()
	finger(link, false)
	await shot("recorrido-servicio")
	check(panel._review == null and camera.plan_view and panel._route.size() > 1, "Plano con recorrido de bandeja")
	check(build.message.begins_with("Desde ") and build.mode == build.Mode.NADA, "El toque que cierra la revisión no cae en el suelo")
	panel._clear_route()
	check(sim.snapshot() == before, "Revisar o cerrar el recorrido no altera el local ni la caja")


func service() -> void:
	# El servicio usa la IA normal con tres grupos iniciales y las llegadas naturales del barrio.
	sim.set_portions(30)
	sim.inventory.restock_to(sim.stock_targets, sim.ingredients)
	sim.refresh_candidates()
	for i in 3:
		sim.hire(0)
	sim.set_role(sim.staff.back(), "cocina")
	sim.assign_homes(true)
	sim.set_manager_covering("")
	game.fast_forward(32)
	for n in [2, 4, 2]:
		DebugActions.spawn_group(sim, n)
	game.fast_forward(18)
	await shot("servicio")
	game.fast_forward(160)
	print("Servicio de 210 minutos · ", sim.day_stats["grupos_servidos"], " grupos, ",
			sim.day_stats["clientes_servidos"], " clientes, ", sim.finances.income, " ", sim.day_stats["platos"])
	check(sim.day_stats["clientes_servidos"] >= 8 and sim.finances.income.get("ventas", 0) > 0, "Servicio y cobros")


func go() -> void:
	await start_lot()
	await entry_zone()
	await shell()
	if "--3d" in OS.get_cmdline_user_args():
		panel._plan_toggle.pressed.emit()
		await shot("perspectiva")
	await furnish()
	await decorate()
	await service()
	print(count, " comprobaciones, ", failed, " fallos")
	game._sim = null
	quit(1 if failed > 0 else 0)
