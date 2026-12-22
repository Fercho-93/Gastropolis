extends RefCounted
## Obras desde un solar vacío. Cada pared, puerta y mueble se coloca por separado.


static func run(t) -> void:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var start: Dictionary = data.sim_data("universitario", "mediano")
	data.free()
	_front_and_back(t, start)
	_double_doors(t, start)
	_neighbors(t, start)
	_access(t, start)
	_service_rooms(t, start)
	_service(t, start)


static func _front_and_back(t, start: Dictionary) -> void:
	var sim := RestaurantSim.new(start, 720, 5)
	var layout := sim.layout
	var front := Rect2i(0, 0, 4, 3)
	var before := sim.snapshot()
	var price := float(layout.room_types["terraza"]["precio_casilla"])
	var tile := float(layout.floor_catalog["barro"]["precio"])
	var plan := RoomRemodel.plan(sim, 0, front, "terraza")
	t.check(plan["problema"] == "" and plan["bordes"].size() == 7 and before == sim.snapshot(), "El plano de la terraza en esquina incluye la barandilla sin ejecutar la obra")
	t.check(plan["coste"] == 12 * (price + tile) + 7 * RestaurantSim.WALL_PRICE, "La terraza presupuesta solo su perímetro exterior")
	var done := RoomRemodel.plan(sim, 0, front, "terraza", RoomDoor.NONE, true)
	t.check(done == plan and sim.finances.money == before["money"] - plan["coste"], "El coste de construir la terraza coincide con el plano")
	t.check(layout.walls.size() == 7 and layout.walls.has(WallPlan.front_edge(1)) and not layout.can_step(Vector2i(0, 1), Vector2i(-1, 1)), "La barandilla cierra el paso a la calle antes de construir el resto")
	var id: int = layout.room_at(front.position)["id"]
	var enlarged := RoomRemodel.plan(sim, id, Rect2i(0, 0, 5, 3), "terraza", RoomDoor.NONE, true)
	t.check(enlarged["bordes"] == [WallPlan.back_edge(4)] and enlarged["coste"] == 3 * (price + tile) + RestaurantSim.WALL_PRICE, "Solo se prolonga y paga el tramo exterior nuevo")
	t.check(sim.buy_furniture("mesa_terraza_2", Vector2i(2, 1), 0) == "", "Cabe un velador en el frente abierto")
	t.check(sim.buy_furniture("sombrilla", Vector2i(4, 0), 0) == "", "Se puede poner una sombrilla junto al borde")
	var low_wall := Vector2i(4, 5)
	t.check(sim.build_inner([low_wall], "pared") == "" and sim.change_wall(low_wall, "estilo", "vidriado") == "", "Se pone a mano una separación junto al frente")
	var walls := layout.walls.duplicate(true)
	t.check(sim.remove_room_at(front.position) == "" and layout.walls == walls and layout.tables.size() == 1, "Quitar una terraza abierta respeta el tabique independiente, las barandillas y las mesas")
	t.check(sim.build_inner(LotPlan.missing_walls(layout), "pared") == "", "Se completa el perímetro a mano")
	var back := Rect2i(layout.size.x - 5, 2, 5, 4)
	var tile_a := back.position + Vector2i.RIGHT
	var tile_b := tile_a + Vector2i.DOWN
	var custom := back.position + Vector2i(2, 2)
	sim.paint_floor([tile_a], "damero")
	sim.paint_floor([tile_b], "barro")
	var rear := RoomRemodel.plan(sim, 0, back, "terraza", RoomDoor.NONE, true)
	t.check(rear["problema"] == "" and rear["suelos"] == 18 * tile and rear["bordes"].is_empty(), "El patio trasero aprovecha el suelo y el perímetro ya pagados")
	t.check(layout.floors[tile_a] == "damero" and layout.floors[tile_b] == "barro", "El dibujo del patio respeta las baldosas colocadas a mano")
	sim.paint_floor([custom], "madera_natural")
	id = layout.room_at(back.position)["id"]
	var closed := RoomRemodel.plan(sim, id, back, "galeria", RoomDoor.NONE, true)
	t.check(closed["problema"] == "" and closed["suelos"] == 0.0, "Acristalar conserva el solado")
	var loaded := SaveGame.restore(start, SaveGame.serialize(sim, sim.minutes))
	t.check(loaded.remove_room_at(back.position) == "", "Se puede derribar el mirador tras guardar y cargar")
	t.check(loaded.layout.floors[back.position] == LotPlan.SLAB, "Al derribar se retira el suelo propio aunque haya cambiado el cerramiento")
	t.check(loaded.layout.floors[tile_a] == "damero" and loaded.layout.floors[tile_b] == "barro" and loaded.layout.floors[custom] == "madera_natural", "Se conserva la pintura anterior y posterior a la obra, aunque tuviera el mismo material")


static func _double_doors(t, start: Dictionary) -> void:
	var sim := RestaurantSim.new(start, 720, 7)
	var layout := sim.layout
	var room := Rect2i(4, 2, 5, 4)
	var wide := Rect2i(4, 2, 5, 5)
	var left := Vector2i(10, 11)
	var right := Vector2i(14, 11)
	var shift := Vector2i(0, 2)
	t.check(RoomRemodel.plan(sim, 0, room, "galeria", left, true)["problema"] == "", "Se construye la galería a mano con puerta al sur")
	var id: int = layout.room_at(room.position)["id"]
	t.check(sim.build_inner([right], "puerta") == "" and sim.change_wall(left, "puerta", "vaiven") == "" and sim.change_wall(right, "puerta", "cristal") == "", "Se instalan dos puertas distintas en una misma pared")
	var poster := Vector2i(12, 11)
	t.check(sim.change_wall(poster, "adorno", "aplique") == "", "Se coloca un aplique entre las puertas")
	var before := sim.snapshot()
	var preview := RoomRemodel.plan(sim, id, wide, "galeria")
	t.check(preview["problema"] == "" and not preview["puertas"].has(poster + shift) and sim.snapshot() == before, "La puerta del plano evita el aplique que se trasladará")
	var done := RoomRemodel.plan(sim, id, wide, "galeria", RoomDoor.NONE, true)
	var wall_cost := 5 * float(layout.room_types["galeria"]["precio_casilla"]) + 2 * RestaurantSim.WALL_PRICE
	t.check(done == preview and done["obras"] == wall_cost, "Se pagan dos laterales nuevos y se reutilizan las dos puertas")
	t.check(RoomDoor.existing(layout, wide).size() == 2 and layout.walls[left + shift]["abertura"] == "vaiven" and layout.walls[right + shift]["abertura"] == "cristal", "Cada puerta conserva su sitio y modelo al estirar")
	t.check(layout.walls[poster + shift]["adorno"] == "aplique", "El aplique acompaña a la pared que se desplaza")
	var to := Vector2i(16, 3)
	t.check(RoomDoor.move(sim, wide, right + shift, to) == "", "Se mueve una de las dos puertas al otro lado de la sala")
	var shrink := RoomRemodel.plan(sim, id, room, "galeria", RoomDoor.NONE, true)
	t.check(shrink["problema"] == "" and RoomDoor.existing(layout, room).size() == 2 and layout.walls[left]["abertura"] == "vaiven" and layout.walls[to]["abertura"] == "cristal", "Mover la otra pared conserva también la puerta del lado fijo")
	before = sim.snapshot()
	var open := RoomRemodel.plan(sim, id, room, "terraza", RoomDoor.NONE, true)
	t.check(open["problema"] != "" and before == sim.snapshot(), "No se desmonta la pared si se perdería el aplique")
	sim.change_wall(poster, "adorno", "")
	t.check(RoomRemodel.plan(sim, id, room, "terraza", RoomDoor.NONE, true)["problema"] == "" and RoomDoor.existing(layout, room).is_empty(), "La terraza vuelve a estar abierta tras retirar el aplique")


static func _neighbors(t, start: Dictionary) -> void:
	var sim := RestaurantSim.new(start, 720, 8)
	var layout := sim.layout
	var a := Rect2i(0, 0, 4, 3)
	var b := Rect2i(4, 0, 4, 3)
	var shared := Vector2i(7, 2)
	t.check(RoomRemodel.plan(sim, 0, a, "galeria", shared, true)["problema"] == "", "La primera galería tiene acceso por la derecha")
	t.check(RoomRemodel.plan(sim, 0, b, "terraza", RoomDoor.NONE, true)["problema"] == "", "Se adosa una terraza a la única salida")
	var id: int = layout.room_at(b.position)["id"]
	var second := RoomRemodel.plan(sim, id, b, "galeria", RoomDoor.NONE, true)
	t.check(second["problema"] == "" and second["puerta"] != RoomDoor.NONE and RoomDoor.has_access(layout, a) and RoomDoor.has_access(layout, b), "Acristalar dos galerías contiguas crea una salida común sin aislarlas")
	var open := RoomRemodel.plan(sim, id, b, "terraza", RoomDoor.NONE, true)
	t.check(open["problema"] == "" and RoomDoor.existing(layout, a) == [shared] and RoomReview.gaps(layout, a).is_empty(), "Al abrir la segunda terraza conserva la puerta y los muros de la vecina")
	t.check(sim.remove_room_at(a.position) == "" and not layout.walls.has(shared), "Al derribar la galería se quita la puerta que ya no necesita el patio")


static func _access(t, start: Dictionary) -> void:
	var sim := RestaurantSim.new(start, 720, 9)
	var layout := sim.layout
	var rect := Rect2i(4, 2, 5, 4)
	var divider := EdgeGrid.line_edges(Vector2i(11, 3), Vector2i(11, 11))
	t.check(sim.build_inner(divider, "pared") == "", "Se levanta un tabique interior a mano")
	sim.manager.mover = Mover.new(Vector2i(5, 3))
	var before := sim.snapshot()
	var bad := RoomRemodel.plan(sim, 0, rect, "galeria", Vector2i(14, 11), true)
	t.check(bad["problema"] != "" and sim.snapshot() == before, "Una puerta a la derecha del tabique dejaría al gestor encerrado a la izquierda")
	var good := RoomRemodel.plan(sim, 0, rect, "galeria", Vector2i(10, 11), true)
	t.check(good["problema"] == "" and not layout.find_path(layout.reception_cell, sim.manager.mover.last_cell).is_empty(), "Al cambiar de lado la puerta se puede salir")


## Equipar un cuarto como barra o ropero no cambia el cerramiento que se eligió.
static func _service_rooms(t, start: Dictionary) -> void:
	var rect := Rect2i(4, 3, 4, 3)
	var wider := Rect2i(4, 3, 5, 3)
	var door := Vector2i(15, 8)
	for open in [false, true]:
		for kind in ["barra", "ropero"]:
			var sim := RestaurantSim.new(start, 720, 25)
			var layout := sim.layout
			if open:
				t.check(sim.plan_open_room(rect, true)["problema"] == "", "Zona abierta para %s" % kind)
				# Dos tabiques largos dejan abiertos los dos extremos.
				t.check(sim.build_inner(EdgeGrid.rect_border(rect).slice(0, 8), "pared") == "", "Tabiques laterales del %s" % kind)
			else:
				t.check(LotBuilder.build_room(sim, rect, door) == "", "Habitación cerrada para %s" % kind)
			if kind == "barra":
				t.check(sim.buy_furniture("barra_bar", Vector2i(5, 4), 0) == "" and sim.buy_furniture("taburete", Vector2i(5, 5), 0) == "", "Se equipa la barra")
			else:
				t.check(sim.buy_furniture("perchero", Vector2i(5, 3), 0) == "", "Se equipa el ropero")
			var room := layout.room_at(rect.position)
			var walls := layout.walls.duplicate(true)
			var done := RoomRemodel.plan(sim, room["id"], wider, kind, RoomDoor.NONE, true)
			t.check(done["problema"] == "" and layout.room_at(wider.end - Vector2i.ONE).get("tipo") == kind, "Se amplía el espacio de %s" % kind)
			if open:
				t.check(layout.walls == walls, "Los tabiques de la zona abierta de %s se quedan donde estaban" % kind)
			else:
				t.check(not layout.walls.has(door) and RoomDoor.existing(layout, wider) == [door + Vector2i(2, 0)] and RoomReview.gaps(layout, wider).is_empty(), "La pared con puerta acompaña a la habitación de %s" % kind)


## Dos grupos y dos terrazas. La reforma se hace con los clientes sentados.
static func _service(t, start: Dictionary) -> void:
	var sim := RestaurantSim.new(start, 720, 5)
	var layout := sim.layout
	var front := Rect2i(0, 0, 4, 4)
	var back := Rect2i(11, 7, 5, 6)
	t.check(RoomRemodel.plan(sim, 0, front, "terraza", RoomDoor.NONE, true)["problema"] == "", "Se dibuja la zona de veladores de la calle")
	t.check(RoomRemodel.plan(sim, 0, back, "galeria", Vector2i(21, 18), true)["problema"] == "", "Se cierra el patio trasero con una puerta lateral")
	t.check(sim.build_inner(LotPlan.missing_walls(layout), "pared") == "" and sim.paint_floor(LotPlan.grass_cells(layout), "vinilico")["problema"] == "", "Se termina el edificio entre los dos patios")
	t.check(sim.plan_open_room(Rect2i(5, 0, 5, 3), true)["problema"] == "", "Se delimita el mostrador sin levantar tabiques")
	for room in [[Rect2i(11, 0, 2, 3), Vector2i(22, 5)], [Rect2i(13, 0, 3, 3), Vector2i(28, 5)], [Rect2i(13, 4, 3, 3), Vector2i(25, 10)]]:
		t.check(LotBuilder.build_room(sim, room[0], room[1]) == "", "Se construye el cuarto %s con su puerta" % room[0])
	for x in range(5, 9):
		t.check(sim.buy_furniture("barra_bar", Vector2i(x, 1), 0) == "" and sim.buy_furniture("taburete", Vector2i(x, 2), 0) == "", "Se instala el módulo de barra con su taburete")
	for f in [["inodoro", 15, 4], ["lavabo", 13, 4], ["estanteria_despensa", 11, 0], ["ordenador", 15, 0],
			["mesa_terraza_2", 1, 1], ["sombrilla", 3, 0], ["mesa_terraza_4", 13, 10]]:
		t.check(sim.buy_furniture(f[0], Vector2i(f[1], f[2]), 0) == "", "Se instala %s a mano" % f[0])
	for dish in ["pincho_queso", "agua_mineral", "cana"]:
		sim.add_dish(dish)
	sim.inventory.restock_to(sim.stock_targets, sim.ingredients)
	for i in 3:
		sim.hire(0)
	sim.set_role(sim.staff.back(), "barra")
	sim.assign_homes(true)
	t.check(sim.is_open_for_new_customers() and RoomReview.pending(sim).is_empty(), "Se puede abrir el bar de dos terrazas")
	sim.open_today = false  # Se siguen solo estas dos visitas.
	sim._add_group(4, [])
	sim._add_group(2, [])
	var family := sim.groups[0]
	var couple := sim.groups[1]
	var edited := false
	var reopened := false
	for i in 1500:
		sim.update(0.1)
		if not edited and family.at_table() and couple.at_table():
			edited = true
			var closed := RoomRemodel.plan(sim, layout.room_at(front.position)["id"], front, "galeria", RoomDoor.NONE, true)
			var wider := RoomRemodel.plan(sim, layout.room_at(back.position)["id"], Rect2i(10, 7, 6, 6), "galeria", RoomDoor.NONE, true)
			t.check(closed["problema"] == "" and wider["problema"] == "", "Se puede cerrar el frente y ampliar el fondo con gente sentada")
		if edited and not reopened and family.served_any and couple.served_any:
			reopened = RoomRemodel.plan(sim, layout.room_at(front.position)["id"], front, "terraza", RoomDoor.NONE, true)["problema"] == ""
		if sim.groups.is_empty():
			break
	t.check(reopened and sim.groups.is_empty() and sim.day_stats["clientes_servidos"] == 6 and sim.finances.income.get("ventas", 0.0) > 0.0, "Tras reabrir el frente los seis clientes pagan y salen")
