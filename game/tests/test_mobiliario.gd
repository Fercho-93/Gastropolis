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
