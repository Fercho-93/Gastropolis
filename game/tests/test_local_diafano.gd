extends RefCounted
## Montaje pieza a pieza desde un solar vacío. No hay cuartos prefabricados,
## equipo automático, dinero gratis ni clientes o ingredientes de prueba.


static func run(t) -> void:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var start: Dictionary = data.sim_data("universitario", "mediano")
	data.free()
	_servicio(t, start)
	_obra(t, start)
	_pase(t, start)


static func _servicio(t, start: Dictionary) -> void:
	var sim := RestaurantSim.new(start, 10 * 60 + 50, 53)
	var layout := sim.layout
	t.check(layout.rooms.is_empty() and layout.furniture.is_empty() and layout.walls.is_empty(), "El solar empieza vacío")
	t.check(sim.build_inner(LotPlan.perimeter(layout), "pared") == "", "Se levanta solo el perímetro, dejando la entrada")
	t.check(sim.paint_floor(layout.floors.keys(), "vinilico")["casillas"] == 208, "Se pavimenta el solar")
	for rect in [Rect2i(1, 0, 5, 4), Rect2i(6, 0, 2, 2), Rect2i(13, 0, 3, 3), Rect2i(12, 10, 4, 3), Rect2i(1, 9, 5, 3)]:
		var plan := sim.plan_open_room(rect, true)
		t.check(plan["problema"] == "" and plan["suelo"].is_empty(), "Zona libre en %s sin cambiar el vinilo" % rect)
	t.check(layout.cells_for("fogon").has(Vector2i(1, 0)), "Se sugiere una zona libre para el primer fogón")
	t.check(sim.build_problem("fogon", Vector2i(1, 3), 0) != "", "El cocinero debe trabajar dentro")
	t.check(sim.build_problem("pase", Vector2i(1, 1), 0) != "", "El pase no se recoge desde el interior")
	t.check(sim.build_problem("lavabo", Vector2i(13, 10), 2) != "", "El lavabo se usa desde dentro")
	t.check(sim.build_problem("ordenador", Vector2i(13, 1), 0) != "", "La silla se queda en el despacho")
	for f in [
		["fogon", 1, 0, 0], ["campana", 1, 0, 0], ["isla_tapas", 2, 0, 0], ["cafetera", 5, 0, 0],
		["pase_caliente", 3, 3, 0], ["estanteria_despensa", 7, 0, 0], ["ordenador", 15, 0, 0],
		["lavabo", 12, 12, 2], ["cabina", 15, 12, 2], ["cabina", 14, 12, 2],
		["barra_bar", 2, 10, 0], ["barra_bar", 3, 10, 0], ["barra_bar", 4, 10, 0],
		["taburete", 2, 11, 0], ["taburete", 3, 11, 0], ["taburete", 4, 11, 0],
		["mesa_4", 3, 6, 0], ["mesa_4", 7, 6, 0], ["mesa_4", 11, 6, 0], ["mesa_2", 9, 10, 0],
	]:
		var reason := sim.buy_furniture(f[0], Vector2i(f[1], f[2]), f[3])
		t.check(reason == "", "Compra de %s en (%d,%d) %s" % [f[0], f[1], f[2], reason])
	t.check(sim.build_problem("campana", Vector2i(1, 0), 0) != "", "Una sola campana sobre el fogón")
	t.check(sim.build_problem("fogon", Vector2i(1, 2), 2) != "", "Dos cocineros no comparten puesto")
	t.check(layout.room_missing(layout.room_at(Vector2i(1, 0))).is_empty(), "El pase caliente cumple la función de pase")
	t.check(layout.walls.size() == LotPlan.perimeter(layout).size() and RoomReview.pending(sim).is_empty(), "Prescinde de tabiques")
	for purpose in ["cocina", "almacen", "despacho", "aseos", "barra"]:
		var rooms := layout.rooms_of(purpose)
		t.check(rooms.size() == 1 and layout.room_ready(rooms[0]) and rooms[0].get("abierta", false), "Zona equipada de %s" % purpose)
	t.check(layout.accessibility_problem() == "" and sim.bathroom_capacity() == 2, "Dos cabinas y todos los puestos accesibles")
	var loaded := SaveGame.restore(start, SaveGame.serialize(sim, sim.minutes))
	t.check(loaded.layout.rooms == layout.rooms and loaded.missing_essentials().is_empty(), "Se guardan zonas y usos")
	for dish in ["tortilla_patatas", "agua_mineral"]:
		sim.add_dish(dish)
	sim.set_portions(30)
	t.check(sim.place_order() == "", "Se pide el género antes de las once")
	for i in 3:
		t.check(sim.hire(0) == "", "Contratar al empleado %d" % (i + 1))
	t.check(sim.set_role(sim.staff[1], "cocina") == "" and sim.set_role(sim.staff[2], "barra") == "", "Reparto entre sala, cocina y barra")
	sim.set_manager_covering("todo")
	for i in 250 * 4:
		sim.update(0.25)
	t.check(sim.is_open_for_new_customers() and sim.pantry.boxes.is_empty(), "El pedido se ha guardado y hay servicio")
	t.check(sim.day_stats["platos"].get("tortilla_patatas", 0) > 0 and sim.day_stats["clientes_servidos"] > 0
			and sim.finances.income.get("ventas", 0.0) > 0.0, "Del primer pedido al cobro en un local diáfano")


static func _obra(t, start: Dictionary) -> void:
	var sim := RestaurantSim.new(start, 720, 22)
	var layout := sim.layout
	var rect := Rect2i(2, 2, 2, 1)
	sim.paint_floor([rect.position], "tarima")
	var money := sim.finances.money
	var initial := sim.snapshot()
	var plan := sim.plan_open_room(rect)
	t.check(plan["suelo"] == [Vector2i(3, 2)] and plan["coste"] > 0 and sim.snapshot() == initial, "La vista previa solo cubre la hierba y no cobra")
	sim.finances.money = 0.0
	t.check(sim.plan_open_room(rect, true)["problema"] != "" and layout.rooms.is_empty() and layout.floors == initial["floors"], "La falta de dinero no deja la obra a medias")
	sim.finances.money = money
	t.check(sim.plan_open_room(rect, true) == plan and is_equal_approx(sim.finances.money, money - plan["coste"]), "Se paga el presupuesto")
	t.check(layout.floors[rect.position] == "tarima" and layout.floors[Vector2i(3, 2)] == LotPlan.SLAB, "Se respeta la pintura y se añade solera")
	for blocked in [rect, Rect2i(-1, 0, 2, 2), Rect2i(layout.reception_cell, Vector2i.ONE)]:
		t.check(sim.plan_open_room(blocked, true)["problema"] != "", "Se impide invadir la entrada, otra zona o la calle")
	t.check(sim.buy_furniture("estanteria_despensa", rect.position, 0) == "" and layout.room_at(rect.position)["tipo"] == "almacen", "Despensa de dos casillas")
	t.check(sim.buy_furniture("mesa_2", Vector2i(6, 6), 0) == "", "Mesa junto a una zona por delimitar")
	t.check(sim.plan_open_room(Rect2i(7, 5, 3, 2))["problema"] != "", "La nueva zona no se lleva una silla ajena")
	var desk := Vector2i(11, 7)
	sim.plan_open_room(Rect2i(desk, Vector2i(3, 3)), true)
	t.check(sim.surround_room(desk) == "" and not layout.room_at(desk).get("abierta", false), "Al cerrar la zona se recuerda el cambio")
	sim.demolish_inner(EdgeGrid.rect_border(layout.room_at(desk)["rect"]))
	t.check(layout.room_at(desk).get("abierta", false), "Al desmontar los tabiques vuelve a ser abierta")


static func _pase(t, start: Dictionary) -> void:
	var sim := RestaurantSim.new(start, 720, 21)
	var layout := sim.layout
	sim.plan_open_room(Rect2i(2, 2, 5, 3), true)
	sim.buy_furniture("fogon", Vector2i(2, 2), 0)
	var uid: int = layout.furniture_at(Vector2i(2, 2))["uid"]
	t.check(sim.move_furniture(uid, Vector2i(2, 3), 2) == "", "Al mover el fogón se libera su antiguo puesto")
	var a := Vector2i(6, 9)
	var b := Vector2i(8, 9)
	var door := Vector2i(10, 9)
	t.check(sim.build_inner([a, b, door], "pared") == "" and sim.build_inner([door], "puerta") == "", "Pared de cocina con puerta")
	t.check(sim.build_problem("pase", Vector2i(5, 4), 0) != "" and sim.build_problem("planta_pequena", Vector2i(5, 5), 0) != "", "Los muebles no ciegan ninguna cara de la puerta")
	sim.change_wall(a, "adorno", "espejo")
	t.check(sim.buy_furniture("pase", Vector2i(3, 4), 0) != "" and layout.walls[a]["adorno"] == "espejo", "El pase no destruye adornos")
	sim.change_wall(a, "adorno", "")
	t.check(sim.buy_furniture("pase", Vector2i(3, 4), 0) == "" and layout.walls[a]["abertura"] == WallPlan.HATCH, "Se abre una ventanilla")
	uid = layout.furniture_at(Vector2i(3, 4))["uid"]
	t.check(sim.move_furniture(uid, Vector2i(4, 4), 0) == "" and layout.walls[a]["abertura"] == "" and layout.walls[b]["abertura"] == WallPlan.HATCH, "La ventanilla acompaña al pase")
	t.check(sim.sell_furniture(uid) == "" and layout.walls[b]["abertura"] == "" and sim.build_inner([b], "puerta") == "", "Al vender el pase se puede abrir otra puerta")
