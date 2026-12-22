extends RefCounted
## Construcción a mano sobre césped. Cada tramo, puerta y mueble se compra por separado.


static func run(t) -> void:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var solar: Dictionary = data.sim_data("universitario", "mediano")
	data.free()
	_restaurante(t, RestaurantSim.new(solar, 660, 3))
	_acceso(t, RestaurantSim.new(solar, 660, 4))
	_patio(t, RestaurantSim.new(solar, 660, 5))


static func _restaurante(t, sim: RestaurantSim) -> void:
	var layout := sim.layout
	var cash := sim.finances.money
	t.check(layout.walls.is_empty() and layout.rooms.is_empty() and layout.furniture.is_empty(), "El solar empieza vacío")
	var far := 2 * layout.size - Vector2i.ONE
	var corners := [Vector2i(-1, -1), Vector2i(far.x, -1), far, Vector2i(-1, far.y)]
	for i in 4:
		var line := EdgeGrid.line_edges(corners[i], corners[(i + 1) % 4])
		t.check(sim.build_inner(line, "pared") == "", "Se levanta de esquina a esquina el lado %d" % i)
	t.check(LotPlan.missing_walls(layout).is_empty() and not layout.walls.has(WallPlan.front_edge(layout.reception_cell.y)),
			"La fachada conserva la entrada")
	t.check(cash - sim.finances.money == LotPlan.perimeter(layout).size() * RestaurantSim.WALL_PRICE, "La entrada queda fuera del presupuesto")
	t.check(sim.paint_floor(layout.floors.keys(), "tarima")["problema"] == "" and LotPlan.missing(layout).is_empty(), "Se pavimenta a mano")

	# Primero muros, luego puerta. Todavía no se ha usado la herramienta Habitación.
	var kitchen := Rect2i(5, 2, 4, 3)
	for e in EdgeGrid.rect_border(kitchen):
		t.check(sim.build_inner([e], "pared") == "", "Tabique de cocina %s" % e)
	var before := sim.snapshot()
	var plan := LotBuilder.room_plan(sim, kitchen)
	t.check(plan["problema"] == "" and plan["coste"] == RestaurantSim.DOOR_PRICE and before == sim.snapshot(),
			"Si solo falta la puerta, el plano cobra solo la puerta")
	var from := Vector2i(14, 9)
	var to := Vector2i(16, 9)
	t.check(sim.build_inner([from], "puerta") == "" and sim.change_wall(from, "puerta", "vaiven") == "", "Puerta de vaivén en tabique manual")
	var picked := RoomDoor.pick(layout, EdgeGrid.world_center(from))
	t.check(picked.get("puerta") == from and RoomDoor.move_options(layout, Rect2i(), from).has(to), "Se puede elegir una puerta sin habitación")
	cash = sim.finances.money
	t.check(RoomDoor.move(sim, Rect2i(), from, to) == "" and layout.walls[to]["abertura"] == "vaiven"
			and cash - sim.finances.money == RestaurantSim.WALL_PRICE, "Se traslada la misma puerta pagando solo el cierre")
	var line := EdgeGrid.line_edges(Vector2i(13, 9), Vector2i(21, 9))
	line.append(line.back())
	cash = sim.finances.money
	t.check(sim.inner_cost(line, "pared") == 2 * RestaurantSim.WALL_PRICE and sim.build_inner(line, "pared") == ""
			and cash - sim.finances.money == 2 * RestaurantSim.WALL_PRICE and layout.walls[to]["abertura"] == "vaiven",
			"Prolongar una pared no tapia la puerta ni cobra tramos repetidos")

	plan = LotBuilder.room_plan(sim, kitchen)
	cash = sim.finances.money
	t.check(plan["con_puerta"] and plan["puertas"].is_empty() and LotBuilder.build_room(sim, kitchen) == ""
			and cash == sim.finances.money and layout.room_at(kitchen.position).get("libre", false), "El recinto manual se registra gratis y sin duplicar la puerta")
	t.check(sim.buy_furniture("fogon", Vector2i(5, 2), 0) == "" and sim.buy_furniture("pase", Vector2i(5, 4), 0) == ""
			and layout.kitchen_works(), "Fogón y pase convierten el recinto manual en cocina")
	t.check(sim.change_wall(Vector2i(12, 9), "abertura", "ventanal") == "", "Ventanal junto a la puerta")
	before = sim.snapshot()
	for e in [Vector2i(10, 9), Vector2i(10, 3), Vector2i(12, 9)]:
		t.check(sim.build_inner([e], "puerta") != "" and RoomDoor.move(sim, kitchen, to, e) != "" and sim.snapshot() == before,
				"Una puerta no pisa la ventanilla, el fogón ni un ventanal en %s" % e)
	for r in [kitchen, Rect2i(8, 3, 3, 3), Rect2i(0, 10, 3, 3)]:
		t.check(LotBuilder.build_room(sim, r) != "" and sim.snapshot() == before, "No se cobra una habitación repetida, solapada o sobre la entrada")

	var bath := Rect2i(9, 2, 3, 3)
	t.check(LotBuilder.build_room(sim, bath, Vector2i(20, 9)) == "" and sim.buy_furniture("inodoro", Vector2i(9, 2), 0) == ""
			and sim.buy_furniture("lavabo", Vector2i(11, 2), 0) == "", "Baño junto a la cocina")
	t.check(LotBuilder.build_room(sim, Rect2i(12, 0, 3, 2), Vector2i(26, 3)) == "" and sim.buy_furniture("estanteria_despensa", Vector2i(12, 0), 0) == "",
			"Despensa montada a mano")
	t.check(LotBuilder.build_room(sim, Rect2i(13, 9, 3, 3), Vector2i(25, 20)) == "" and sim.buy_furniture("ordenador", Vector2i(15, 9), 0) == "",
			"Despacho montado a mano")
	t.check(sim.buy_furniture("mesa_4", Vector2i(4, 8), 0) == "" and sim.missing_essentials().is_empty()
			and layout.accessibility_problem() == "" and RoomReview.pending(sim).is_empty(), "Restaurante con mesa, cocina, baño, despacho y despensa accesibles")
	t.check(sim.remove_room_at(bath.position) == "" and RoomReview.gaps(layout, kitchen).is_empty()
			and layout.kitchen_works() and layout.accessibility_problem() == "", "Al derribar el baño la cocina conserva su medianera")
	before = sim.snapshot()
	t.check(LotBuilder.build_room(sim, Rect2i(4, 8, 3, 3)) != "" and sim.snapshot() == before,
			"Una habitación no parte una mesa y sus sillas")
	var extra := Rect2i(8, 7, 2, 2)
	t.check(LotBuilder.build_room(sim, extra) == "" and sim.remove_room_at(extra.position) == ""
			and layout.floors[extra.position] == "tarima", "Se conserva la tarima que estaba antes del cuarto")


static func _acceso(t, sim: RestaurantSim) -> void:
	var layout := sim.layout
	var rect := Rect2i(5, 4, 3, 3)
	var nearest := RoomDoor.best(layout, rect)
	var alcove := RoomDoor.outer_cell(rect, nearest)
	var closing := EdgeGrid.rect_border(Rect2i(alcove, Vector2i.ONE))
	closing.erase(nearest)
	t.check(sim.build_inner(closing, "pared") == "", "Rincón al otro lado de la puerta más cercana")
	var before := sim.snapshot()
	t.check(LotBuilder.build_room(sim, rect, nearest) != "" and before == sim.snapshot(), "Una puerta a un rincón sin salida se rechaza sin cobrar")
	t.check(LotBuilder.build_room(sim, rect) == "" and RoomDoor.has_access(layout, rect) and not RoomDoor.existing(layout, rect).has(nearest),
			"La puerta automática busca un recorrido válido incluso sin muebles")
	var door: Vector2i = RoomDoor.existing(layout, rect)[0]
	before = sim.snapshot()
	t.check(sim.build_inner([door], "pared") != "" and sim.snapshot() == before, "Un trazo no puede tapiar la única salida de la sala")
	t.check(RoomDoor.move(sim, rect, door, nearest) != "" and sim.snapshot() == before, "Mover la puerta tampoco deja la sala aislada")
	var person := Vector2i(12, 8)
	t.check(WallPlan.build_problem(layout, EdgeGrid.rect_border(Rect2i(person, Vector2i.ONE)), "pared", [person]) != "",
			"No se puede emparedar a una persona que esté lejos de su puesto")
	var office := Rect2i(13, 0, 3, 3)
	var bath := Rect2i(13, 3, 3, 3)
	var shared := Vector2i(28, 5)
	var exit_door := Vector2i(25, 10)
	t.check(LotBuilder.build_room(sim, office, shared) == "", "Despacho vacío junto al borde")
	var plan := LotBuilder.room_plan(sim, bath)
	t.check(plan["problema"] == "" and plan["puerta"] != shared and plan["puertas"].has(exit_door) and not plan["puertas"].has(shared),
			"La única puerta del primer cuarto no basta para acceder a ambos")
	t.check(LotBuilder.build_room(sim, bath, exit_door) == "" and RoomDoor.has_access(layout, office)
			and RoomDoor.has_access(layout, bath) and RoomDoor.existing(layout, bath).has(exit_door),
			"El segundo cuarto tiene la salida elegida y el primero sigue siendo accesible")


static func _patio(t, sim: RestaurantSim) -> void:
	var layout := sim.layout
	var fixed := WallPlan.back_edge(1)
	var wall := WallPlan.back_edge(2)
	var door := WallPlan.back_edge(3)
	t.check(sim.build_inner([fixed], "pared") == "" and LotBuilder.raise_building(sim, true) == ""
			and not layout.walls[fixed].has("barandilla") and layout.walls[wall].get("barandilla", false), "El patio respeta los muros previos")
	var cash := sim.finances.money
	t.check(sim.build_inner([wall], "pared") == "" and not layout.walls[wall].has("barandilla")
			and cash - sim.finances.money == RestaurantSim.WALL_PRICE, "Una barandilla se puede cerrar por tramos")
	t.check(sim.build_inner([door], "puerta") == "" and not layout.walls[door].has("barandilla"), "La puerta sustituye a la barandilla")
