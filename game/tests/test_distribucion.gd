extends RefCounted
## Integración de la planta, las habitaciones con equipamiento y las reformas.


static func run(t) -> void:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var start: Dictionary = data.sim_data("universitario", "mediano")
	data.free()
	_kitchen(t, start)
	_resize(t, start)
	_building(t, start)
	_terrace(t, start)
	_service(t, start)


static func _kitchen(t, start: Dictionary) -> void:
	var sim := RestaurantSim.new(start, 720, 71)
	var layout := sim.layout
	var dining := Rect2i(1, 1, 10, 10)
	t.check(LotBuilder.raise_building(sim) == "" and sim.plan_open_room(dining, true).problema == "", "Sala de 100 m²")
	var room := layout.room_at(dining.position)
	var id: int = room.id
	var before := sim.snapshot()
	var tiles := layout.floors.duplicate()
	var pos := Vector2i(3, 3)
	var plan := RoomPresets.plan(sim, "cocina_completa", pos, 0)
	t.check(plan.problema == "" and plan.rect.get_area() == 20 and sim.snapshot() == before,
			"Se ensaya una cocina de 20 m² sin recortar aún la sala · " + plan.problema)
	var result := RoomPresets.place(sim, "cocina_completa", pos, 0)
	t.check(result == "", "Se equipa la cocina dentro de la sala · " + result)
	if result != "":
		return
	var kitchen := layout.room_at(pos)
	room = RoomRemodel.room_by_id(layout, id)
	t.check(layout.room_area(room) == 80 and layout.room_area(kitchen) == 20 and kitchen.tipo == "cocina",
			"La sala cede 20 m² a la cocina sin cambiar su identidad")
	t.check(layout.furniture_in(room).is_empty() and not layout.furniture_in(kitchen).is_empty() and RoomDoor.has_access(layout, kitchen.rect),
			"La puerta comunica la cocina con el comedor y los aparatos son solo de la cocina")
	var saved := SaveGame.serialize(sim, sim.minutes)
	var restored := SaveGame.restore(start, saved)
	t.check(restored.layout.room_area(RoomRemodel.room_by_id(restored.layout, id)) == 80 and restored.layout.room_at(pos).tipo == "cocina",
			"Cargar conserva la superficie útil y el uso")
	var snap := restored.snapshot()
	t.check(restored.remove_room_at(dining.position) != "" and snap == restored.snapshot(), "El derribo de sala no se lleva la cocina")
	var removal := restored.remove_room_at(pos)
	t.check(removal == "" and restored.layout.room_area(restored.layout.room_at(pos)) == 100 and restored.layout.room_at(pos).id == id,
			"El comedor recibe sus 20 m² al retirar la cocina · " + removal)
	t.check(restored.layout.floors == tiles and restored.layout.walls == before.walls and restored.layout.furniture.is_empty(),
			"Vuelven el suelo y los muros originales, sin aparatos ni tabiques fantasma")
	restored.restore(snap)
	t.check(restored.snapshot() == snap and restored.layout.room_area(RoomRemodel.room_by_id(restored.layout, id)) == 80, "Deshacer recupera los dos espacios")


static func _resize(t, start: Dictionary) -> void:
	var sim := RestaurantSim.new(start, 720, 73)
	var layout := sim.layout
	var outer := Rect2i(2, 1, 10, 10)
	var inner := Rect2i(2, 1, 4, 3)
	t.check(sim.plan_open_room(outer, true).problema == "" and LotBuilder.build_room(sim, inner) == "", "Cuarto en la esquina de la sala")
	var child := layout.room_at(inner.position)
	var parent := layout.room_at(Vector2i(10, 6))
	t.check(parent.id != child.id and layout.room_area(parent) == 88, "La esquina inicial puede ser del cuarto")
	var next := Rect2i(2, 1, 5, 4)
	var plan := RoomRemodel.plan(sim, child.id, next, child.tipo, RoomDoor.NONE, true)
	t.check(plan.problema == "" and layout.room_area(RoomRemodel.room_by_id(layout, parent.id)) == 80,
			"Al aumentar el cuarto se descuenta solo el incremento · " + plan.problema)
	var before := sim.snapshot()
	t.check(RoomRemodel.plan(sim, parent.id, Rect2i(3, 1, 9, 10), parent.tipo, RoomDoor.NONE, true).problema != ""
			and before == sim.snapshot(), "El recorte de sala que atraviesa otro cuarto se rechaza sin cobrar")
	plan = RoomRemodel.plan(sim, parent.id, Rect2i(2, 1, 11, 10), parent.tipo, RoomDoor.NONE, true)
	t.check(plan.problema == "" and layout.room_area(RoomRemodel.room_by_id(layout, parent.id)) == 90,
			"Ampliar la sala mantiene intacta la estancia de la esquina · " + plan.problema)
	var small := Rect2i(2, 1, 3, 3)
	plan = RoomRemodel.plan(sim, child.id, small, child.tipo, RoomDoor.NONE, true)
	t.check(plan.problema == "" and layout.room_area(RoomRemodel.room_by_id(layout, parent.id)) == 101,
			"Al reducir el cuarto el comedor recupera inmediatamente el sobrante · " + plan.problema)


static func _building(t, start: Dictionary) -> void:
	var sim := RestaurantSim.new(start, 720, 44)
	var layout := sim.layout
	var base := Rect2i(0, 0, 12, layout.size.y)
	var court := Rect2i(4, 4, 3, 3)
	var before := sim.snapshot()
	var legacy := SaveGame.serialize(sim, sim.minutes)
	legacy.version = 7
	legacy.plano.erase("cobertura")
	legacy.plano.erase("cierres_obra")
	var old := SaveGame.restore(start, legacy)
	t.check(old.layout.coverage.is_empty() and old.layout.surface_edges.is_empty(), "La partida anterior conserva la distribución clásica")
	var plan := LotBuilder.surface_plan(sim, base, false, RoomDoor.NONE, true)
	t.check(plan.problema == "" and layout.coverage.size() == base.get_area(), "Edificio de planta parcial · " + plan.problema)
	var roof := sim.snapshot()
	plan = LotBuilder.surface_plan(sim, court, true, RoomDoor.NONE, true)
	t.check(plan.problema == "" and layout.coverage.get(court.position) == LotPlan.YARD, "Patio bajo el cielo · " + plan.problema)
	var snapshot := sim.snapshot()
	var copy := SaveGame.restore(start, SaveGame.serialize(sim, sim.minutes))
	t.check(copy.layout.coverage == layout.coverage and copy.layout.surface_edges == layout.surface_edges,
			"La cubierta y los muros generados se conservan al guardar")
	var larger := LocalExpansion.build(copy.layout, 2, 2)
	t.check(larger.coverage == layout.coverage and larger.walls == layout.walls and larger.floors[layout.size] == LotPlan.GRASS,
			"Comprar terreno no desplaza el patio ni asfalta el jardín")
	t.check(sim.move_door(3) == "" and sim.layout.coverage == layout.coverage and sim.layout.reception_cell.y == 3,
			"Mover la entrada conserva la planta a medida")
	copy.restore(roof)
	t.check(copy.layout.coverage.get(court.position) == LotPlan.BUILDING and copy.snapshot() == roof, "Deshacer el patio recupera la cubierta")
	copy.restore(snapshot)
	t.check(snapshot == copy.snapshot(), "Rehacer el patio restaura puertas, muros y pagos")
	copy.restore(before)
	t.check(before == copy.snapshot(), "Deshacer el edificio devuelve el terreno de partida")


static func _terrace(t, start: Dictionary) -> void:
	var sim := RestaurantSim.new(start, 720, 24)
	var layout := sim.layout
	var frame := Rect2i(0, 0, 10, layout.size.y)
	var rect := Rect2i(10, 4, 5, 5)
	var seat := Vector2i(13, 6)
	var garden := Vector2i(15, 6)
	t.check(LotBuilder.surface_plan(sim, frame, false, RoomDoor.NONE, true).problema == "", "Local con espacio de terraza")
	var plan := RoomRemodel.plan(sim, 0, rect, "terraza")
	t.check(plan.problema == "" and plan.puertas.size() == 5, "Se comparan los cinco accesos de la terraza")
	if plan.puertas.is_empty():
		return
	var door: Vector2i = plan.puertas.back()
	plan = RoomRemodel.plan(sim, 0, rect, "terraza", door, true)
	t.check(plan.problema == "" and layout.walls[door].tipo == "puerta", "Se abre solo el paso seleccionado")
	var id: int = layout.room_at(rect.position).id
	t.check(not layout.find_path(layout.reception_cell, seat).is_empty() and layout.find_path(seat, garden).is_empty(),
			"Las bandejas llegan a la terraza sin atajar por el jardín")
	t.check(sim.buy_furniture("mesa_terraza_2", seat, 0) == "", "Mesa de terraza colocada")
	var original := sim.snapshot()
	t.check(RoomRemodel.plan(sim, id, Rect2i(10, 4, 2, 5), "terraza", RoomDoor.NONE, true).problema != ""
			and original == sim.snapshot(), "Una reducción no deja la mesa en el jardín")
	var preview := RoomRemodel.plan(sim, id, rect, "comedor")
	t.check(preview.problema == "" and preview.coste > 0 and original == sim.snapshot(),
			"Se puede cubrir la terraza desde Reformar sin pagos durante el ensayo · " + preview.problema)
	var cash := sim.finances.money
	sim.finances.money = preview.coste - 1
	var poor := sim.snapshot()
	t.check(RoomRemodel.plan(sim, id, rect, "comedor", RoomDoor.NONE, true).problema != "" and poor == sim.snapshot(),
			"Sin presupuesto se conservan también la cubierta, la mesa y el acceso")
	sim.finances.money = cash
	plan = RoomRemodel.plan(sim, id, rect, "comedor", RoomDoor.NONE, true)
	t.check(plan.problema == "" and layout.coverage.get(seat) == LotPlan.BUILDING and layout.room_at(seat).tipo == "comedor"
			and cash - sim.finances.money == preview.coste and LotPlan.missing(layout).is_empty(), "Cubrir la terraza y mantener el servicio · " + plan.problema)
	var inside := sim.snapshot()
	plan = RoomRemodel.plan(sim, id, rect, "terraza")
	t.check(plan.problema == "" and sim.snapshot() == inside, "Descubrir la sala es reversible")
	plan = RoomRemodel.plan(sim, id, rect, "terraza", RoomDoor.NONE, true)
	t.check(plan.problema == "" and layout.coverage.get(seat) == LotPlan.YARD and layout.furniture == original.furniture
			and LotPlan.missing(layout).is_empty(), "Recuperar el exterior con la misma mesa y un paso practicable · " + plan.problema)


## El único lugar para un grupo de cuatro está en el jardín acondicionado.
## La comanda y la cuenta deben cruzar la puerta de la terraza.
static func _service(t, start: Dictionary) -> void:
	var sim := RestaurantSim.new(start, 720, 5)
	var layout := sim.layout
	var frame := Rect2i(0, 0, 10, layout.size.y)
	t.check(LotBuilder.surface_plan(sim, frame, false, RoomDoor.NONE, true).problema == "", "Planta parcial del bar")
	t.check(sim.plan_open_room(Rect2i(1, 1, 8, 10), true).problema == "", "Sala de barra junto a la entrada")
	var terrace := RoomRemodel.plan(sim, 0, Rect2i(10, 4, 5, 6), "terraza", RoomDoor.NONE, true)
	t.check(terrace.problema == "", "Terraza con acceso desde la barra")
	for x in range(2, 6):
		t.check(sim.buy_furniture("barra_bar", Vector2i(x, 2), 0) == "", "Puesto de barra interior")
	t.check(sim.buy_furniture("mesa_terraza_4", Vector2i(12, 7), 0) == "", "Única mesa en el exterior")
	for dish in ["pincho_queso", "agua_mineral", "cana"]:
		sim.add_dish(dish)
	sim.inventory.restock_to(sim.stock_targets, sim.ingredients)
	for i in 3:
		sim.hire(0)
	sim.set_role(sim.staff.back(), "barra")
	sim.assign_homes(true)
	t.check(sim.is_open_for_new_customers() and LotPlan.missing(layout).is_empty(), "Abrir sin urbanizar el resto de la parcela")
	sim.open_today = false
	sim._add_group(4, [])
	for i in 1500:
		sim.update(0.1)
		if sim.groups.is_empty():
			break
	t.check(sim.groups.is_empty() and sim.day_stats.clientes_servidos == 4 and sim.finances.income.get("ventas", 0.0) > 0.0,
			"Los cuatro clientes salen tras recibir y pagar la consumición en la terraza")
