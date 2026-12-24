extends RefCounted
## Las marcas de «Mover puerta» se prueban antes de gastar. Los tabiques
## dibujados a mano, las medianeras y las vallas conservan sus acabados.


static func run(t) -> void:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var start: Dictionary = data.sim_data("universitario", "mediano")
	data.free()
	_manual(t, start)
	_shared(t, start)
	_perimeter(t, start)
	_isolated(t, start)


static func _manual(t, start: Dictionary) -> void:
	var sim: RestaurantSim = t.built(RestaurantSim.new(start, 720, 72))
	var layout := sim.layout
	var from := Vector2i(6, 5)
	var corner := Vector2i(11, 8)
	var branch := Vector2i(9, 2)
	var separate := Vector2i(18, 5)
	var line := [from, Vector2i(8, 5), Vector2i(10, 5), Vector2i(11, 6), corner, Vector2i(9, 4), branch, separate]
	t.check(sim.build_inner(line, "pared") == "" and sim.build_inner([from], "puerta") == "" and
			sim.change_wall(from, "puerta", "vaiven") == "", "Puerta de vaivén en un tabique manual con giro y cruce")
	var options := RoomDoor.move_options(layout, Rect2i(), from)
	t.check(options.has(corner) and options.has(branch) and not options.has(separate),
			"Las marcas siguen el tabique por esquinas y cruces, sin saltar al muro de enfrente")
	var before := sim.snapshot()
	for e in options:
		t.check(RoomDoor.move_problem(sim, Rect2i(), from, e) == "" and before == sim.snapshot(),
				"Se puede previsualizar %s sin obras ni pagos" % e)
	for e in [from, separate, WallPlan.front_edge(1), WallPlan.back_edge(2)]:
		t.check(RoomDoor.move(sim, Rect2i(), from, e) != "" and before == sim.snapshot(),
				"La puerta interior no se pierde al tocar %s" % e)
	var cash := sim.finances.money
	sim.finances.money = 0.0
	t.check(RoomDoor.move_problem(sim, Rect2i(), from, corner) != "" and RoomDoor.move(sim, Rect2i(), from, corner) != ""
			and layout.walls[from].tipo == "puerta", "Sin presupuesto la puerta sigue en su sitio")
	sim.finances.money = cash
	t.check(RoomDoor.move(sim, Rect2i(), from, corner) == "" and cash - sim.finances.money == RestaurantSim.WALL_PRICE
			and DoorStyles.model_of(layout, corner) == "vaiven", "Trasladar por una esquina aprovecha la hoja y cobra solo cerrar el hueco")
	sim.restore(before)
	t.check(sim.finances.money == cash and DoorStyles.model_of(layout, from) == "vaiven" and layout.walls[corner].tipo == "pared",
			"Al deshacer se restituyen la puerta y el saldo")
	sim.free_build = true
	t.check(RoomDoor.move_cost(sim) == 0.0 and RoomDoor.move(sim, Rect2i(), from, corner) == "" and sim.finances.money == cash,
			"Traslado gratuito en modo libre")


static func _shared(t, start: Dictionary) -> void:
	var sim: RestaurantSim = t.built(RestaurantSim.new(start, 720, 73))
	var layout := sim.layout
	var a := Rect2i(1, 1, 3, 3)
	var b := Rect2i(4, 1, 3, 3)
	var shared := Vector2i(7, 4)
	var left := Vector2i(4, 1)
	var right := Vector2i(10, 1)
	var other := Vector2i(10, 7)
	t.check(LotBuilder.build_room(sim, a, Vector2i(4, 7)) == "" and LotBuilder.build_room(sim, b, other) == ""
			and sim.build_inner([shared], "puerta") == "", "Dos cuartos comunicados y dos salidas a la sala")
	for x in [3.4, 3.5, 3.6]:
		var picked := RoomDoor.pick(layout, Vector2(x, 2.0))
		var options := RoomDoor.move_options(layout, picked.get("rect", Rect2i()), shared)
		t.check(picked.get("puerta") == shared and options.has(left) and options.has(right),
				"Tocar una medianera ofrece ambos cuartos incluso en el borde %s" % x)
	t.check(sim.build_inner([other], "tapiar") == "", "La segunda habitación solo tiene acceso por la primera")
	var before := sim.snapshot()
	var moves := RoomDoor.move_options(layout, a, shared)
	t.check(not moves.has(left) and moves.has(right) and RoomDoor.move_problem(sim, a, shared, left) != "" and sim.snapshot() == before,
			"No se ofrece un traslado que encierre al vecino")
	t.check(RoomDoor.move(sim, a, shared, right) == "" and RoomDoor.has_access(layout, a) and RoomDoor.has_access(layout, b),
			"Se traslada por el otro lado manteniendo los dos accesos")


static func _perimeter(t, start: Dictionary) -> void:
	var sim: RestaurantSim = t.built(RestaurantSim.new(start, 720, 74))
	var layout := sim.layout
	var rail := WallPlan.back_edge(2)
	var wall := WallPlan.back_edge(6)
	var window := WallPlan.back_edge(8)
	t.check(sim.build_inner([rail], "barandilla") == "" and sim.build_inner([rail], "puerta") == ""
			and sim.change_wall(rail, "puerta", "cristal") == "", "Abrir una puerta de servicio sobre la valla")
	t.check(sim.change_wall(window, "abertura", "ventanal") == "", "Ventana junto al destino")
	var before := sim.snapshot()
	for edge in [window, WallPlan.front_edge(1), WallPlan.front_edge(layout.reception_cell.y)]:
		t.check(not RoomDoor.move_options(layout, Rect2i(), rail).has(edge)
				and RoomDoor.move_problem(sim, Rect2i(), rail, edge) != "" and sim.snapshot() == before,
				"La trasera protege ventanas y fachada en %s" % edge)
	t.check(RoomDoor.move(sim, Rect2i(), rail, wall) == "" and layout.walls[rail].get("barandilla", false)
			and not layout.walls[wall].get("sobre_barandilla", false), "Al pasar de la valla al muro se restaura la valla original")
	t.check(RoomDoor.move(sim, Rect2i(), wall, rail) == "" and not layout.walls[wall].get("barandilla", false),
			"De vuelta a la valla queda un muro de obra donde estaba la puerta")
	var saved := SaveGame.from_bytes(SaveGame.to_bytes(SaveGame.serialize(sim, sim.minutes)))
	var restored := SaveGame.restore(start, saved)
	t.check(DoorStyles.model_of(restored.layout, rail) == "cristal" and RoomDoor.move(restored, Rect2i(), rail, wall) == ""
			and restored.layout.walls[rail].get("barandilla", false), "La partida conserva el modelo y el material anterior al traslado")


static func _isolated(t, start: Dictionary) -> void:
	var sim: RestaurantSim = t.built(RestaurantSim.new(start, 720, 75))
	var layout := sim.layout
	var rect := Rect2i(5, 4, 3, 3)
	var edge := RoomDoor.best(layout, rect)
	var recess := EdgeGrid.rect_border(Rect2i(RoomDoor.outer_cell(rect, edge), Vector2i.ONE))
	recess.erase(edge)
	t.check(sim.build_inner(recess, "pared") == "" and LotBuilder.build_room(sim, rect) == "", "Cuarto con rincón cerrado junto a una pared")
	var from: Vector2i = RoomDoor.existing(layout, rect)[0]
	var moves := RoomDoor.move_options(layout, rect, from)
	t.check(not moves.is_empty() and not moves.has(edge) and RoomDoor.move_problem(sim, rect, from, edge) != "",
			"El rincón aislado no recibe una marca amarilla")
	for to in moves:
		t.check(RoomDoor.move_problem(sim, rect, from, to) == "", "Cada alternativa deja paso de verdad en %s" % to)
