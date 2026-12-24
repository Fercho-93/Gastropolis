extends RefCounted
## Construir, completar y transformar el perímetro son operaciones diferentes.


static func run(t) -> void:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	for id in data.locales:
		var lot: Dictionary = data.sim_data("universitario", id)
		for patio in [false, true]:
			_round_trip(t, lot, patio)
	var start: Dictionary = data.sim_data("universitario", "mediano")
	data.free()
	_partial(t, start)
	_protected(t, start)
	_rooms(t, start)
	_later_rooms(t, start)
	_expansion(t, start)
	var classic := RestaurantSim.new(t.load_data(), 720, 59)
	var saved := classic.snapshot()
	t.check(LotBuilder.raise_building(classic, true, true) != "" and classic.snapshot() == saved,
			"El restaurante de fábrica mantiene su fachada")


static func _round_trip(t, start: Dictionary, patio: bool) -> void:
	var sim := RestaurantSim.new(start, 720, 59)
	var layout := sim.layout
	var sides := LotPlan.perimeter(layout)
	var entry := WallPlan.front_edge(layout.reception_cell.y)
	var empty := sim.snapshot()
	var plan := LotBuilder.building_plan(sim, patio)
	t.check(plan == LotBuilder.quote(sim, patio) and sim.snapshot() == empty, "Consultar el presupuesto y el plano no toca la partida")
	t.check(plan.paredes == sides and plan.cambios.is_empty() and plan.suelo.size() == layout.size.x * layout.size.y,
			"Todas las medidas excluyen el hueco de la entrada")
	t.check(plan.vallas == (sides.size() if patio else 0) and plan.muros + plan.vallas == sides.size(), "Se distingue muro de valla")
	t.check(LotBuilder.raise_building(sim, patio) == "" and sim.finances.money == empty.money - plan.coste
			and not layout.walls.has(entry) and LotPlan.missing(layout).is_empty(), "La primera obra cobra solo su presupuesto")
	var full := sim.snapshot()
	t.check(LotBuilder.raise_building(sim, patio, true) != "" and sim.snapshot() == full, "Un cierre idéntico no vuelve a cobrar")
	plan = LotBuilder.building_plan(sim, not patio, true)
	t.check(plan.posibles == sides.size() and plan.cambios == sides and plan.paredes.is_empty() and plan.suelo.is_empty()
			and plan.coste == sides.size() * RestaurantSim.WALL_PRICE, "Cambiar el cierre no vuelve a comprar el suelo")
	sim.finances.money = plan.coste - 1
	var poor := sim.snapshot()
	t.check(LotBuilder.raise_building(sim, not patio, true).contains("dinero") and sim.snapshot() == poor, "Presupuesto insuficiente sin reforma parcial")
	sim.finances.money = full.money
	t.check(LotBuilder.raise_building(sim, not patio, true) == "" and sim.finances.money == full.money - plan.coste
			and sides.all(func(e): return layout.walls[e].get("barandilla", false) != patio)
			and not layout.walls.has(entry), "Se cambian todos los tramos compatibles sin mover la entrada")
	t.check(LotBuilder.raise_building(sim, patio, true) == "" and layout.walls == full.walls, "Cambiar de idea devuelve la geometría original")
	sim.restore(full)
	t.check(sim.snapshot() == full, "Deshacer recupera también los gastos")


static func _partial(t, start: Dictionary) -> void:
	var sim := RestaurantSim.new(start, 720, 59)
	var wall := WallPlan.back_edge(2)
	var cell := Vector2i(1, 1)
	t.check(sim.build_inner([wall], "pared") == "" and sim.paint_floor([cell], "tarima").problema == "", "Solar con obra empezada")
	var old := sim.snapshot()
	var finish := LotBuilder.quote(sim, true)
	var change := LotBuilder.quote(sim, true, true)
	t.check(finish.posibles == 1 and finish.cambios.is_empty() and change.cambios == [wall]
			and change.coste == finish.coste + RestaurantSim.WALL_PRICE, "En un solar parcial se ofrece completar o reformar")
	t.check(LotBuilder.raise_building(sim, true) == "" and sim.layout.walls[wall] == old.walls[wall], "Completar respeta el muro hecho a mano")
	sim.restore(old)
	t.check(LotBuilder.raise_building(sim, true, true) == "" and sim.layout.walls[wall].barandilla
			and sim.layout.floors[cell] == "tarima" and old.money - sim.finances.money == change.coste, "Reformar incluye el muro y conserva el pavimento")


static func _protected(t, start: Dictionary) -> void:
	var sim := RestaurantSim.new(start, 720, 59)
	var paint := WallPlan.back_edge(2)
	var window := WallPlan.back_edge(3)
	var picture := WallPlan.back_edge(4)
	var rear := WallPlan.back_edge(5)
	var inside := Vector2i(7, 8)
	t.check(LotBuilder.raise_building(sim) == "" and sim.change_wall(paint, "estilo", "azul") == ""
			and sim.change_wall(window, "abertura", "ventanal") == "" and sim.change_wall(picture, "adorno", "aplique") == ""
			and sim.build_inner([rear], "puerta") == "" and sim.change_wall(rear, "puerta", "cristal") == ""
			and sim.build_inner([inside], "pared") == "", "Fachada terminada, puerta trasera y tabique interior")
	var saved := sim.snapshot()
	var plan := LotBuilder.building_plan(sim, true, true)
	t.check(plan.protegidos.size() == 3 and plan.protegidos.has(window) and plan.protegidos.has(picture)
			and plan.protegidos.has(rear) and not plan.cambios.has(inside), "Puertas, ventanas, adornos y tabiques no entran en la factura")
	t.check(LotBuilder.raise_building(sim, true, true) == "" and sim.layout.walls[paint].estilo == "azul"
			and sim.layout.walls[paint].barandilla and saved.money - sim.finances.money == plan.coste, "El zócalo de la valla conserva la pintura")
	for e in [window, picture, rear, inside]:
		t.check(saved.walls[e] == sim.layout.walls[e], "Se mantiene íntegro el tramo %s" % e)
	var restored := SaveGame.restore(start, SaveGame.from_bytes(SaveGame.to_bytes(SaveGame.serialize(sim, sim.minutes))))
	t.check(restored.layout.walls == sim.layout.walls and LotBuilder.quote(restored, true, true).posibles == 0,
			"Una partida con muros, vallas y accesos no ofrece reformas ficticias al cargar")
	t.check(LotBuilder.raise_building(restored, false, true) == "" and restored.layout.walls == saved.walls,
			"Al volver a cerrar se conserva cada acabado y puerta")


static func _rooms(t, start: Dictionary) -> void:
	var sim := RestaurantSim.new(start, 720, 59)
	var deck := Rect2i(0, 0, 4, 3)
	var room := Rect2i(6, 0, 3, 3)
	var open := Rect2i(10, 0, 3, 3)
	t.check(RoomRemodel.plan(sim, 0, deck, "terraza", RoomDoor.NONE, true).problema == ""
			and LotBuilder.build_room(sim, room) == "" and sim.plan_open_room(open, true).problema == "", "Terraza, cuarto y zona abierta contiguos al exterior")
	var low := WallPlan.back_edge(2)
	var high := WallPlan.back_edge(7)
	var flexible := WallPlan.back_edge(11)
	t.check(LotBuilder.raise_building(sim) == "" and sim.demolish_inner([high, low]) == "", "Se quita un tramo exterior de cada zona")
	var house := LotBuilder.quote(sim)
	var patio := LotBuilder.quote(sim, true, true)
	t.check(house.muros == 1 and house.nuevas_vallas == [low] and patio.muros == 1 and patio.nuevas_vallas == [low],
			"Reposición de un tramo de terraza y uno de habitación en un proyecto mixto")
	var before := sim.snapshot()
	t.check(LotBuilder.raise_building(sim, true, true) == "" and sim.layout.walls[low].barandilla
			and sim.layout.walls[flexible].barandilla and not sim.layout.walls[high].get("barandilla", false)
			and sim.layout.rooms == before.rooms and RoomDoor.has_access(sim.layout, room), "El patio deja el cuarto cubierto y accesible")
	var env := sim.conditions
	var summer := env.frame()
	t.check(env.sense(summer, open.position).y == env.sense(summer, deck.position).y and env.sense(summer, room.position).y == 50,
			"La zona abierta comparte clima con el patio y la habitación sigue cubierta")
	t.check(LotBuilder.raise_building(sim, false, true) == "" and sim.layout.walls[low].barandilla
			and not sim.layout.walls[flexible].get("barandilla", false) and env.sense(env.frame(), open.position).y == 50,
			"El edificio devuelve el clima interior a la zona abierta y mantiene la terraza")


## Una terraza o un cuarto tienen su propia altura visible aunque el tramo
## que quede al borrar esa zona sea de otro tipo.
static func _later_rooms(t, start: Dictionary) -> void:
	var sim := RestaurantSim.new(start, 720, 59)
	var room := Rect2i(0, 0, 4, 3)
	var side := WallPlan.back_edge(2)
	t.check(LotBuilder.raise_building(sim) == "" and RoomRemodel.plan(sim, 0, room, "terraza", RoomDoor.NONE, true).problema == "",
			"Terraza posterior a la construcción")
	var plan := LotBuilder.quote(sim, true, true)
	t.check(plan.protegidos.has(side) and not plan.cambios.has(side) and plan.cambios.size() == LotPlan.perimeter(sim.layout).size() - 7,
			"El patio posterior descuenta los siete tramos que la terraza ya muestra como valla")
	sim = RestaurantSim.new(start, 720, 59)
	t.check(LotBuilder.raise_building(sim, true) == "" and LotBuilder.build_room(sim, room) == "", "Cuarto añadido a la esquina del patio")
	plan = LotBuilder.quote(sim, false, true)
	t.check(plan.protegidos.has(side) and not plan.cambios.has(side) and LotBuilder.raise_building(sim, false, true) == ""
			and not LotPlan.is_patio(sim.layout), "El muro del cuarto añadido se conserva sin volver a cobrarse")


static func _expansion(t, start: Dictionary) -> void:
	var sim := RestaurantSim.new(start, 720, 59)
	sim.free_build = true
	sim.license = { "estado": "aprobada" }
	var old := sim.layout.size
	t.check(LotBuilder.raise_building(sim, true) == "" and sim.expand_local(1, 1) == "" and sim.layout.size == old + Vector2i.ONE,
			"El patio se puede ampliar por ambos lados")
	var plan := LotBuilder.quote(sim, false, true)
	var cash := sim.finances.money
	t.check(plan.cambios == LotPlan.perimeter(sim.layout) and plan.coste == 0 and LotBuilder.raise_building(sim, false, true) == ""
			and sim.finances.money == cash and LotPlan.missing(sim.layout).is_empty(), "En modo libre también cambia el perímetro añadido")
