extends RefCounted
## Pruebas del mobiliario: que cada modelo quepa en sus casillas (nada atraviesa la pared de al
## lado), que las piezas curvas de Shapes estén bien cerradas y que ningún mueble pueda tapar
## el sitio desde el que se usa otro.
## `t` es el ejecutor (run_tests.gd): t.check(...), t.load_data(...).

## Lo que puede asomar un tirador o un mando por fuera de la casilla (metros).
const SLACK := 0.03
## Tope de triángulos de un mueble: se juega en el móvil.
const MAX_TRIANGLES := 8000


static func run(t) -> void:
	_models_fit(t)
	_fixtures_fit(t)
	_shapes_closed(t)
	_placement_rules(t)
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var start: Dictionary = data.sim_data("universitario", "mediano")
	data.free()
	_customer_area(t, start)
	_wardrobe(t, start)
	_multiple_objects(t, start)
	_multiple_stations(t, start)


static func _in_root(root: Node3D, node: Node3D) -> Transform3D:
	var xf := node.transform
	var parent := node.get_parent()
	while parent != root:
		xf = (parent as Node3D).transform * xf
		parent = parent.get_parent()
	return xf


## Cada pieza de cada modelo queda dentro de las casillas del mueble (contando las sillas de
## las mesas y la del escritorio) y no se hunde en el suelo ni flota.
static func _models_fit(t) -> void:
	for def in t.load_data()["muebles"].values():
		var cells: Array = def.get("huella", [[0, 0]]).duplicate()
		if def.get("tipo", "") == "mesa":
			for o in RestaurantLayout.SEAT_OFFSETS[int(def["plazas"])]:
				cells.append([o.x, o.y])
		if RestaurantLayout._has_chair(def):
			cells.append(def["uso"])
		var model := FurnitureModels.build(def)
		var worst := 0.0
		var lowest := INF
		var triangles := 0
		for m in model.find_children("*", "MeshInstance3D", true, false):
			if m.material_override == FurnitureModels._blob_material():
				continue
			var xf := _in_root(model, m)
			for s in m.mesh.get_surface_count():
				var arrays: Array = m.mesh.surface_get_arrays(s)
				var idx = arrays[Mesh.ARRAY_INDEX]
				triangles += (idx.size() if idx != null else arrays[Mesh.ARRAY_VERTEX].size()) / 3
				for v in arrays[Mesh.ARRAY_VERTEX]:
					var p: Vector3 = xf * v
					lowest = minf(lowest, p.y)
					var out := INF
					for c in cells:
						out = minf(out, maxf(absf(p.x - c[0]), absf(p.z - c[1])) - 0.5)
					worst = maxf(worst, out)
		t.check(worst <= SLACK, "%s cabe en sus casillas (se sale %.2f)" % [def["id"], worst])
		t.check(triangles <= MAX_TRIANGLES, "%s es ligero (%d triángulos)" % [def["id"], triangles])
		if not def.get("techo", false):
			t.check(absf(lowest) < 0.02, "%s pisa el suelo (%.3f)" % [def["id"], lowest])
		model.free()


## Lo que el local trae puesto (mostrador, fogones, almacén...) tampoco se sale de su casilla.
static func _fixtures_fit(t) -> void:
	t.check(FixtureModels.counter_runs([Vector2i(8, 2), Vector2i(8, 1), Vector2i(8, 4), Vector2i(9, 2)])
			== [[Vector2i(8, 1), 2], [Vector2i(8, 4), 1], [Vector2i(9, 2), 1]], "el mostrador se parte en tramos rectos")
	# nombre -> [cómo se pone, hueco que puede ocupar (medio ancho y medio fondo)]
	var makers := {
		"mostrador": [func(r): FixtureModels.counter(r, Vector2i(0, -1), 3), Vector2(0.56, 1.52)],
		"caja": [func(r): FixtureModels.till(r, Vector3.ZERO), Vector2(0.5, 0.5)],
		"vitrina": [func(r): FixtureModels.pastry_case(r, Vector3.ZERO), Vector2(0.5, 0.5)],
		"cafetera": [func(r): FixtureModels.coffee_machine(r, Vector3.ZERO), Vector2(0.5, 0.5)],
		"fogón": [func(r): FixtureModels.stove(r, Vector3.ZERO), Vector2(0.53, 0.53)],
		"librería": [func(r): FixtureModels.office_shelf(r, Vector3.ZERO), Vector2(0.5, 0.17)],
		"planta": [func(r): FixtureModels.office_plant(r, Vector3.ZERO), Vector2(0.5, 0.5)],
	}
	for kind in 3:
		makers["detalle %d" % kind] = [func(r): FixtureModels.counter_item(r, kind, Vector3.ZERO), Vector2(0.5, 0.5)]
		makers["almacén %d" % kind] = [func(r): FixtureModels.storage(r, Vector3.ZERO, Vector3.FORWARD, kind), Vector2(0.5, 0.5)]
	for name in makers:
		var root := Node3D.new()
		makers[name][0].call(root)
		var limit: Vector2 = makers[name][1]
		var worst := -INF
		for m in root.find_children("*", "MeshInstance3D", true, false):
			var xf := _in_root(root, m)
			for s in m.mesh.get_surface_count():
				for v in m.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
					var p: Vector3 = xf * v
					worst = maxf(worst, maxf(absf(p.x) - limit.x, absf(p.z) - limit.y))
		t.check(worst > -INF and worst <= 0.0, "de fábrica, %s cabe en su sitio (se sale %.3f)" % [name, worst])
		root.free()


## Las mallas curvas miran hacia fuera: cada cara, en el sentido de su normal. Si una se
## girara, en el juego se vería el mueble por dentro.
static func _shapes_closed(t) -> void:
	var meshes := {
		"cojín": Shapes.pad_mesh(Vector3(0.6, 0.1, 0.4), 0.1, 0.03, 0.02),
		"torno": Shapes.lathe_mesh([[0.1, 0.0], [0.2, 0.1], [0.05, 0.3]]),
		"tubo": Shapes.tube_mesh(Shapes.curve([Vector3.ZERO, Vector3(0, 0.3, 0), Vector3(0.2, 0.4, 0.1)]), 0.03),
		"respaldo": Shapes.wrap_mesh(0.2, 2.0, 0.4, 0.05, 0.4, 0.1),
		"hoja": Shapes.leaf_mesh(0.3, 0.1, 0.1, 0.1),
		"mantel": Shapes.cloth_mesh(0.4, 0.36, 12),
	}
	for name in meshes:
		var arrays: Array = meshes[name].surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var wrong := 0
		var volume := 0.0
		for i in range(0, idx.size(), 3):
			var a := verts[idx[i]]
			var cross := (verts[idx[i + 1]] - a).cross(verts[idx[i + 2]] - a)
			if cross.dot(normals[idx[i]] + normals[idx[i + 1]] + normals[idx[i + 2]]) > 1e-9:
				wrong += 1
			volume -= a.dot(cross) / 6.0
		t.check(wrong == 0, "%s: todas las caras siguen su normal (%d mal)" % [name, wrong])
		if name not in ["hoja", "mantel"]:
			t.check(volume > 0.0, "%s: cerrado y mirando hacia fuera (%.4f)" % [name, volume])
	var pad: AABB = meshes["cojín"].get_aabb()
	t.check(absf(pad.size.x - 0.6) < 0.001 and absf(pad.size.z - 0.4) < 0.001, "el cojín mide lo que se pide")


## Con un mueble «de uso» puesto, ningún otro puede acabar en el sitio desde el que se usa,
## se coloque el que se coloque, en la casilla y con el giro que sea.
static func _placement_rules(t) -> void:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var tried := 0
	var covered := 0
	for id in ["ordenador", "inodoro", "lavabo", "perchero", "estacion_camareros", "aparador", "cafetera", "fogon"]:
		var sim: RestaurantSim = t.built(RestaurantSim.new(data.sim_data("universitario", "mediano"), 11 * 60, 3))
		sim.free_build = true
		var layout := sim.layout
		var def: Dictionary = layout.catalog[id]
		var room := "cocina" if def.has("zona") else String(def.get("solo_en", ""))
		if room != "":
			t.check(sim.create_room(room, Vector2i(1, 1), Vector2i(5, 4), {}) == "", "%s: habitación de %s" % [id, room])
		var base := Vector2i(3, 2)
		for rot in 4:
			t.check(layout.placement_problem(id, base, rot) == "", "%s se puede poner con giro %d (%s)" % [id, rot, layout.placement_problem(id, base, rot)])
			var uid := layout.add_furniture(id, base, rot)
			var use := base + RestaurantLayout.rotate_cell(RestaurantLayout.v2i(def["uso"]), rot)
			for other in layout.catalog:
				if layout.catalog[other].get("techo", false):
					continue
				# Basta probar donde el otro pisaría el sitio de uso.
				for other_rot in 4:
					var fp := layout.footprint(other, Vector2i.ZERO, other_rot)
					for part in fp["solid"] + fp["seats"]:
						tried += 1
						if layout.placement_problem(other, use - part, other_rot) == "":
							covered += 1
			if RestaurantLayout._has_chair(def):
				# Otro escritorio no puede compartir la silla.
				var facing := use - RestaurantLayout.rotate_cell(RestaurantLayout.v2i(def["uso"]), (rot + 2) % 4)
				t.check(layout.placement_problem(id, facing, (rot + 2) % 4) != "", "%s: dos no comparten silla" % id)
			layout.remove_furniture(uid)
	data.free()
	t.check(tried > 1000 and covered == 0, "ningún mueble tapa el sitio de uso de otro (%d de %d)" % [covered, tried])


## En una zona de clientes pueden convivir la barra, la espera, el ropero y
## las mesas, en cualquier orden. El equipo de uso privado sí necesita su zona.
static func _customer_area(t, start: Dictionary) -> void:
	var sim := RestaurantSim.new(start, 720, 71)
	var layout := sim.layout
	var origin := Vector2i(3, 3)
	var area := Rect2i(2, 1, 7, 7)
	t.check(sim.plan_open_room(area, true).problema == "", "Zona de clientes")
	t.check(sim.buy_furniture("cafetera", origin, 0) == "" and layout.room_at(origin).tipo == "comedor",
			"Una cafetera por sí sola no convierte la sala en cocina")
	t.check(sim.buy_furniture("perchero", Vector2i(7, 3), 0) == "" and sim.buy_furniture("mesa_2", Vector2i(5, 6), 0) == ""
			and sim.buy_furniture("barra_bar", Vector2i(5, 3), 0) == "" and sim.buy_furniture("taburete", Vector2i(5, 4), 0) == ""
			and layout.room_at(origin).tipo == "barra" and layout.counter_seats().size() == 1, "El perchero comparte espacio con las mesas y la barra")
	var restored := SaveGame.restore(start, SaveGame.serialize(sim, sim.minutes))
	t.check(restored.layout.furniture_problem() == "" and restored.layout.objects.cafetera.celda == origin
			and restored.layout.working_use_cells("ropero") == [Vector2i(7, 4)], "La cafetera y el perchero siguen en servicio después de cargar")
	t.check(sim.create_room("aseos", Vector2i(10, 4), Vector2i(13, 7)) == "", "Baños fuera de la zona de servicio")
	var before := sim.snapshot()
	for id in ["perchero", "cafetera", "banco_espera", "sofa", "sillon_lectura", "aparador", "estacion_camareros"]:
		var wc := Vector2i(11, 5)
		t.check(not layout.cells_for(id).has(wc) and sim.buy_furniture(id, wc, 0) != "" and sim.snapshot() == before,
				"No se ofrece ni se cobra %s en unos baños" % id)
	for id in ["cafetera", "perchero", "estacion_camareros", "aparador"]:
		t.check(sim.build_problem(id, Vector2i(11, 3), 0) != "" and sim.build_problem(id, Vector2i(11, 3), 2) == "",
				"El frente de %s debe dar a la sala, no al baño" % id)
	t.check(sim.build_problem("ordenador", Vector2i(12, 9), 0) != "", "El escritorio sigue necesitando despacho")
	t.check(sim.plan_open_room(Rect2i(10, 8, 4, 4), true).problema == "" and sim.buy_furniture("cafetera", Vector2i(11, 8), 0) == ""
			and sim.buy_furniture("fogon", Vector2i(12, 8), 0) == "" and layout.room_at(Vector2i(11, 8)).tipo == "cocina",
			"Una cafetera ya colocada permite completar la cocina")
	var stove: int = layout.furniture.back().uid
	t.check(layout.cells_for("fogon", stove).has(Vector2i(12, 9)) and sim.move_problem(stove, Vector2i(12, 9), 2) == "",
			"Encajar puede intercambiar el fogón y su puesto de trabajo al girarlo")
	t.check(layout.cells_for("campana").has(Vector2i(12, 9)) and sim.build_problem("campana", Vector2i(12, 9), 0) == "",
			"La campana se puede encajar también encima del puesto del cocinero")
	t.check(layout.cells_for("colgante").has(layout.reception_cell) and sim.build_problem("colgante", layout.reception_cell, 0) == "",
			"La luz de la entrada no ocupa el suelo")


static func _wardrobe(t, start: Dictionary) -> void:
	var sim: RestaurantSim = t.built(RestaurantSim.new(start, 720, 71))
	var cell := Vector2i(2, 3)
	var spot := cell + Vector2i.DOWN
	t.check(sim.layout.cells_for("perchero").has(cell) and sim.buy_furniture("perchero", cell, 0) == ""
			and sim.layout.working_use_cells("ropero") == [spot], "El perchero funciona sin habitación")
	var uid: int = sim.layout.furniture.back().uid
	t.check(sim.buy_furniture("barra_bar", Vector2i(5, 3), 0) == "" and sim.buy_furniture("taburete", Vector2i(5, 4), 0) == "",
			"Bar con perchero y sin mesas")
	sim.add_dish("agua_mineral")
	sim.inventory.restock_to(sim.stock_targets, sim.ingredients)
	sim.set_manager_covering("todo")
	sim.open_today = false
	var g := DebugActions.spawn_group(sim, 1)
	sim.customers.ai.ensure(g)
	g.has_coats = true
	var dropped := false
	var retrieved := false
	var locked := false
	for step in 480:
		sim.update(0.25)
		if g.coat_left and not dropped:
			dropped = g.coat_cell == spot
			locked = sim.sell_problem(uid) != "" and sim.move_problem(uid, cell, 1) != ""
		retrieved = retrieved or (g.coat_state == "cogiendo" and g.members[0].last_cell == spot)
		if sim.groups.is_empty():
			break
	t.check(dropped, "El cliente deja su abrigo en el perchero de la sala (%s, %s)" % [g.state, g.coat_state])
	t.check(locked, "No se puede mover ni vender el perchero mientras tiene un abrigo")
	t.check(retrieved and not g.coat_left, "El cliente recoge su abrigo en el mismo sitio")
	t.check(sim.sell_problem(uid) == "", "Se puede vender el perchero cuando se han recogido todos los abrigos")


static func _multiple_objects(t, start: Dictionary) -> void:
	var sim: RestaurantSim = t.built(RestaurantSim.new(start, 720, 71))
	sim.open_today = false
	var layout := sim.layout
	for kind in ["cafetera", "ordenador"]:
		var y := 3 if kind == "cafetera" else 8
		if kind == "ordenador":
			t.check(sim.create_room("despacho", Vector2i(2, 7), Vector2i(13, 10)) == "", "Despacho amplio")
		var targets: Array[Vector2i] = [Vector2i(4, y), Vector2i(10, y)]
		for cell in targets:
			t.check(sim.buy_furniture(kind, cell, 0) == "", "Mueble interactivo %s en %s" % [kind, cell])
		targets.reverse()
		for cell in targets:
			var key := ""
			for id in layout.objects:
				if layout.objects[id].celda == cell:
					key = id
			t.check(key != "", "Se puede tocar cada copia de " + kind)
			if key == "":
				continue
			var obj: Dictionary = layout.objects[key]
			sim.order_manager_use(key)
			var locked := sim.sell_problem(obj.uid) != ""
			sim.build_problem("planta_pequena", Vector2i(8, 5), 0)
			for step in 200:
				sim.update(0.25)
				if sim.manager.state == Manager.State.USANDO:
					break
			t.check(locked and layout.objects[kind].celda == cell and sim.manager.mover.last_cell == obj.uso
					and sim.manager.using == kind, "El gestor usa la pieza tocada en " + str(cell))
			if kind == "ordenador":
				t.check(layout.is_sittable(obj.uso) and layout.furniture_at(obj.uso).get("uid") == obj.uid,
						"Tocar la silla elige su escritorio")
			sim.stop_manager()
		t.check(layout.furniture_problem() == "", "Todos los muebles interactivos conservan su acceso")


static func _multiple_stations(t, start: Dictionary) -> void:
	var sim: RestaurantSim = t.built(RestaurantSim.new(start, 720, 71))
	t.check(sim.buy_furniture("estacion_camareros", Vector2i(2, 3), 0) == ""
			and sim.buy_furniture("aparador", Vector2i(12, 7), 0) == "", "Dos estaciones de servicio distantes")
	var homes := sim.layout.waiter_homes
	t.check(homes.size() == 4 and homes[0].distance_squared_to(Vector2i(2, 4)) <= 2
			and homes[1].distance_squared_to(Vector2i(12, 8)) <= 2, "Los camareros se reparten entre las dos estaciones")
