extends RefCounted
## Pruebas de accesos en distintas posiciones del solar. Sin habitaciones prefabricadas.


static func run(t) -> void:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	for size in ["pequeno", "salon"]:
		var start: Dictionary = data.sim_data("universitario", size)
		_perimeter(t, RestaurantSim.new(start, 720, 5))
		_rooms(t, RestaurantSim.new(start, 720, 8))
		_surround(t, RestaurantSim.new(start, 720, 9))
	data.free()


## Las puertas de servicio pueden cambiar de lado. La entrada de clientes tiene su propia obra.
static func _perimeter(t, sim: RestaurantSim) -> void:
	var layout := sim.layout
	var w := layout.size.x
	var h := layout.size.y
	var street := WallPlan.front_edge(layout.reception_cell.y)
	var line := EdgeGrid.line_edges(Vector2i(-1, -1), Vector2i(-1, h * 2 - 1))
	var cash := sim.finances.money
	t.check(sim.build_inner(line + line, "pared") == "" and not layout.walls.has(street)
			and cash - sim.finances.money == (h - 1) * RestaurantSim.WALL_PRICE, "La fachada duplicada conserva la entrada y se paga una vez")
	cash = sim.finances.money
	t.check(sim.build_inner(line, "pared") != "" and cash == sim.finances.money, "Repetir la fachada completa es gratuito")
	t.check(LotBuilder.raise_building(sim, true) == "", "Se completa el patio")
	var from := WallPlan.back_edge(0)
	t.check(sim.build_inner([from], "puerta") == "" and sim.change_wall(from, "puerta", "cristal") == "", "Puerta exterior de cristal sobre la valla")
	var stops := [WallPlan.back_edge(w - 1), Vector2i(2 * w - 1, 0), Vector2i(2 * w - 1, 2 * h - 2),
			Vector2i(2 * w - 2, 2 * h - 1), Vector2i(0, 2 * h - 1), WallPlan.back_edge(0)]
	var window := WallPlan.back_edge(2)
	t.check(sim.change_wall(window, "abertura", "ventanal") != "" and sim.build_inner([window], "pared") == ""
			and sim.change_wall(window, "abertura", "ventanal") == "", "Se levanta un muro en la valla para abrir un ventanal junto a la puerta")
	for to in stops:
		var picked := RoomDoor.pick(layout, EdgeGrid.world_center(from))
		var options := RoomDoor.move_options(layout, Rect2i(), from)
		t.check(picked.get("puerta") == from and options.has(to) and not options.has(window)
				and not options.any(WallPlan.is_facade), "Mover una puerta de servicio desde %s deja libre la fachada y evita ventanas" % from)
		cash = sim.finances.money
		t.check(RoomDoor.move(sim, Rect2i(), from, to) == "" and layout.walls[from].get("barandilla", false)
				and DoorStyles.model_of(layout, to) == "cristal" and cash - sim.finances.money == RestaurantSim.WALL_PRICE,
				"Se repone la barandilla y el modelo se conserva al mover a %s" % to)
		from = to
	var snap := sim.snapshot()
	var front := WallPlan.front_edge(3)
	t.check(RoomDoor.move(sim, Rect2i(), from, front) != "" and RoomDoor.move(sim, Rect2i(), from, window) != ""
			and sim.snapshot() == snap, "Ni la fachada ni la ventana admiten la trasera")
	cash = sim.finances.money
	var quote := sim.inner_cost([front], "puerta")
	t.check(quote == sim.door_cost() and sim.build_inner([front], "puerta") == "" and cash - sim.finances.money == quote,
			"El presupuesto de una puerta en fachada coincide con el traslado de la entrada")
	sim.free_build = true
	t.check(sim.inner_cost([street], "puerta") == 0.0 and sim.inner_cost([Vector2i(5, 6)], "pared") == 0.0,
			"En modo libre la entrada y los tabiques se presupuestan gratis")


## Se cierran habitaciones en las esquinas, el centro y cada lado, con y sin zona previa.
static func _rooms(t, sim: RestaurantSim) -> void:
	var layout := sim.layout
	var far := layout.size - Vector2i(3, 3)
	var before := sim.snapshot()
	var places := [Vector2i.ZERO, Vector2i(far.x, 0), far, Vector2i(0, far.y - 2),
			Vector2i(far.x / 2, 0), Vector2i(far.x, far.y / 2), Vector2i(far.x / 2, far.y), Vector2i(0, far.y / 2), far / 2]
	for p in places:
		var rect := Rect2i(p, Vector2i(3, 3))
		for marked in [false, true]:
			sim.restore(before)
			if marked:
				t.check(sim.plan_open_room(rect, true)["problema"] == "", "Zona libre en %s" % p)
			var cash := sim.finances.money
			var plan := LotBuilder.room_plan(sim, rect, RoomDoor.NONE, marked)
			var result := sim.surround_room(p) if marked else LotBuilder.build_room(sim, rect)
			t.check(plan["problema"] == "" and result == "" and cash - sim.finances.money == plan["coste"],
					"Presupuesto exacto al cerrar %s (zona previa %s)" % [p, marked])
			t.check(RoomDoor.has_access(layout, rect) and RoomReview.gaps(layout, rect).is_empty()
					and RoomDoor.existing(layout, rect).size() == 1, "Cuarto con una puerta practicable en %s" % p)
			var snap := sim.snapshot()
			t.check(sim.surround_room(p) != "" and sim.snapshot() == snap, "Rodear de nuevo no cobra en %s" % p)
			var from: Vector2i = plan["puerta"]
			for to in RoomDoor.move_options(layout, rect, from):
				t.check(RoomDoor.move(sim, rect, from, to) == "" and RoomDoor.has_access(layout, rect),
						"La puerta puede pasar de %s a %s" % [from, to])
				from = to


static func _surround(t, sim: RestaurantSim) -> void:
	var layout := sim.layout
	LotBuilder.raise_building(sim)
	var initial := sim.snapshot()
	var rect := Rect2i(3, 3, 1, 1)
	sim.plan_open_room(rect, true)
	for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		t.check(sim.buy_furniture("planta_pequena", rect.position + d, 0) == "", "Se coloca una maceta junto al cuarto")
	var snap := sim.snapshot()
	t.check(sim.surround_room(rect.position) != "" and sim.snapshot() == snap,
			"Rodear sin ningún acceso posible no cobra ni deja un cuarto sellado")
	sim.restore(initial)
	rect = Rect2i(0, 0, 3, 3)
	sim.plan_open_room(rect, true)
	var nearest := RoomDoor.best(layout, rect)
	var blockage := EdgeGrid.rect_border(Rect2i(RoomDoor.outer_cell(rect, nearest), Vector2i.ONE))
	blockage.erase(nearest)
	t.check(sim.build_inner(blockage, "pared") == "", "Se cierra un rincón al lado de la puerta sugerida")
	t.check(sim.surround_room(rect.position) == "" and RoomDoor.has_access(layout, rect) and not RoomDoor.existing(layout, rect).has(nearest),
			"Rodear evita una esquina cerrada y prueba otra salida")
	sim.restore(initial)
	rect = Rect2i(1, 1, 3, 3)
	var door := Vector2i(7, 4)
	t.check(LotBuilder.build_room(sim, rect, door) == "" and sim.plan_open_room(Rect2i(4, 1, 3, 3), true)["problema"] == "",
			"Zona abierta al otro lado de una puerta interior")
	t.check(RoomDoor.pick(layout, EdgeGrid.world_center(door)).get("rect") == rect,
			"Tocar la puerta elige la habitación cerrada, no la zona abierta contigua")
