extends RefCounted
## Pruebas de los gráficos del local: acabados de los muebles (data/acabados.json), mallas y
## materiales compartidos, texturas y relieve de suelos y paredes, la marca de casilla del
## modo construir y cómo se mueve su fantasma (GhostMotion).
## `t` es el ejecutor (run_tests.gd): t.check(...), t.load_data(...).


static func run(t) -> void:
	_finish_data(t)
	_shared_parts(t)
	_bevel_and_merge(t)
	_finish_textures(t)
	_ghost_motion(t)
	_build_effects(t)
	_showcase(t)
	_paint_look(t)
	_meadow(t)


## Cada acabado nombrado existe y cada ranura de color de los muebles tiene su acabado.
static func _finish_data(t) -> void:
	var cfg := FurnitureModels.finishes()
	var finishes: Dictionary = cfg.get("acabados", {})
	t.check(finishes.has("mate") and finishes.has("metal") and finishes.has("tela"), "acabados.json tiene mate, metal y tela")
	for hex in cfg.get("colores", {}):
		t.check(finishes.has(cfg["colores"][hex]), "el color %s tiene un acabado que existe" % hex)
		t.check(Color.html_is_valid(hex), "%s es un color" % hex)
	for id in finishes:
		var f: Dictionary = finishes[id]
		t.check(float(f.get("rugosidad", -1)) >= 0.0 and float(f.get("rugosidad", 2)) <= 1.0, "rugosidad de «%s» entre 0 y 1" % id)
		t.check(float(f.get("metalico", -1)) >= 0.0 and float(f.get("metalico", 2)) <= 1.0, "metálico de «%s» entre 0 y 1" % id)
	var data: Dictionary = t.load_data()
	var slots := {}
	for def in data["muebles"].values():
		for v in def.get("variantes", []):
			for slot in v["colores"]:
				slots[slot] = true
	for slot in slots:
		t.check(finishes.has(slot), "la ranura «%s» de las variantes tiene acabado" % slot)
	# El latón brilla y es metal; la tela, mate; un color cualquiera, mate.
	t.check(FurnitureModels.finish_of(FurnitureModels.BRASS) == "laton", "el latón es latón")
	t.check(FurnitureModels.finish_of(Color("123456")) == "mate", "un color sin acabado es mate")
	var brass := FurnitureModels._material(FurnitureModels.BRASS, false)
	var cloth := FurnitureModels._material(FurnitureModels.CLOTH, false)
	t.check(brass.metallic > 0.3 and brass.roughness < 0.5, "el latón brilla (metálico %.2f, rugosidad %.2f)" % [brass.metallic, brass.roughness])
	t.check(cloth.metallic == 0.0 and cloth.roughness > 0.8, "la tela es mate")


## Dos muebles iguales comparten mallas y materiales; lo que brilla tiene el suyo; el
## fantasma y las piezas pequeñas no hacen sombra.
static func _shared_parts(t) -> void:
	var data: Dictionary = t.load_data()
	var by_id: Dictionary = data["muebles"]
	var a := FurnitureModels.build(by_id["mesa_4_roble"], 0, false, "verde")
	var b := FurnitureModels.build(by_id["mesa_4_roble"], 1, false, "verde")
	var ma: Array = a.find_children("*", "MeshInstance3D", true, false)
	var mb: Array = b.find_children("*", "MeshInstance3D", true, false)
	t.check(ma.size() == mb.size() and ma.size() > 10, "dos mesas iguales tienen las mismas piezas (%d)" % ma.size())
	var same_mesh := 0
	var same_mat := 0
	for i in ma.size():
		if ma[i].mesh == mb[i].mesh:
			same_mesh += 1
		if ma[i].material_override == mb[i].material_override:
			same_mat += 1
	t.check(same_mesh == ma.size(), "comparten todas las mallas (%d de %d)" % [same_mesh, ma.size()])
	# La vela brilla con su propio material (DayLight la enciende sola); el resto, compartido.
	t.check(same_mat >= ma.size() - 2, "comparten los materiales salvo lo que brilla (%d de %d)" % [same_mat, ma.size()])
	var glows := 0
	for m in ma:
		if m.is_in_group("brillo"):
			glows += 1
			t.check(not mb.any(func(o): return o.material_override == m.material_override), "lo que brilla no comparte material")
	# En el local, la tela de la silla es mate y el pie de hierro, metal.
	var fabric := 0
	for m in ma:
		if m.get_meta("color", Color.WHITE) == Color("2f6b5e"):
			fabric += 1
			t.check((m.material_override as StandardMaterial3D).roughness > 0.8, "la tela de la silla es mate")
	t.check(fabric >= 4, "las sillas de roble llevan su tela (%d piezas)" % fabric)
	var small_shadow := 0
	for m in ma:
		var size: Vector3 = m.mesh.get_aabb().size
		if maxf(size.x, maxf(size.y, size.z)) < 0.1 and m.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			small_shadow += 1
	t.check(small_shadow == 0, "las piezas pequeñas no hacen sombra")
	a.free()
	b.free()
	var ghost := FurnitureModels.build(by_id["mesa_4_roble"], 0, true, "verde")
	var casts := 0
	for m in ghost.find_children("*", "MeshInstance3D", true, false):
		if m.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			casts += 1
		var mat := m.material_override as StandardMaterial3D
		t.check(mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED, "el fantasma es transparente")
	t.check(casts == 0, "el fantasma no hace sombra")
	ghost.free()
	# Con todo el catálogo construido dos veces, la segunda no crea mallas ni materiales nuevos.
	for def in by_id.values():
		FurnitureModels.build(def).free()
	var first := FurnitureModels.cache_sizes()
	var pieces := 0
	for def in by_id.values():
		var model := FurnitureModels.build(def)
		pieces += model.find_children("*", "MeshInstance3D", true, false).size()
		model.free()
	var second := FurnitureModels.cache_sizes()
	t.check(first == second, "construir otra vez el catálogo no crea mallas ni materiales (%s -> %s)" % [first, second])
	t.check(second.x < pieces / 2 and second.y < pieces / 2, "hay muchas menos mallas (%d) y materiales (%d) que piezas (%d)" % [second.x, second.y, pieces])
	print("Muebles: %d piezas con %d mallas y %d materiales" % [pieces, second.x, second.y])


## La caja biselada es cerrada y mira hacia fuera; en el local, cada mueble funde sus piezas
## en unas pocas mallas (compartidas entre muebles iguales) sin perder lo que brilla ni las luces.
static func _bevel_and_merge(t) -> void:
	var box := MeshMerge.bevel_box_mesh(Vector3(0.8, 0.1, 0.6), 0.02)
	var arrays := box.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	t.check(verts.size() == 44 * 3, "la caja biselada tiene 44 triángulos (%d)" % (verts.size() / 3))
	t.check(box.get_aabb().size.is_equal_approx(Vector3(0.8, 0.1, 0.6)), "y mide lo que se pide")
	var outward := 0
	var clockwise := 0
	for i in range(0, verts.size(), 3):
		var center := (verts[i] + verts[i + 1] + verts[i + 2]) / 3.0
		if normals[i].dot(center) > 0.0:
			outward += 1
		# Godot dibuja la cara delantera en el sentido de las agujas del reloj.
		if (verts[i + 1] - verts[i]).cross(verts[i + 2] - verts[i]).dot(normals[i]) < 0.0:
			clockwise += 1
	t.check(outward == 44 and clockwise == 44, "todas sus caras miran hacia fuera (%d, %d)" % [outward, clockwise])
	var data: Dictionary = t.load_data()
	var by_id: Dictionary = data["muebles"]
	for id in ["mesa_4_elegante", "barra_bar", "chimenea", "lampara_pie", "sofa"]:
		var loose := FurnitureModels.build(by_id[id], 1, false, "")
		var merged := FurnitureModels.build(by_id[id], 1, false, "", true)
		var count := func(n: Node, type: String) -> int:
			return n.find_children("*", type, true, false).size()
		# Como mucho una malla por acabado y sombra, más lo que brilla, lo transparente y la mancha.
		t.check(count.call(merged, "MeshInstance3D") < count.call(loose, "MeshInstance3D") and count.call(merged, "MeshInstance3D") <= 12, "%s: fundido tiene menos piezas (%d de %d)" % [id, count.call(merged, "MeshInstance3D"), count.call(loose, "MeshInstance3D")])
		t.check(count.call(merged, "Light3D") == count.call(loose, "Light3D"), "%s: conserva sus luces" % id)
		var glows := func(n: Node) -> int:
			return n.find_children("*", "MeshInstance3D", true, false).filter(func(m): return m.is_in_group("brillo")).size()
		t.check(glows.call(merged) == glows.call(loose), "%s: conserva lo que brilla (%d)" % [id, glows.call(loose)])
		# Ocupa lo mismo: la caja que envuelve todas las piezas no cambia.
		var bounds := func(n: Node3D) -> AABB:
			var box_all := AABB()
			var first := true
			for m in n.find_children("*", "MeshInstance3D", true, false):
				if m.mesh is PlaneMesh:
					continue
				var xf: Transform3D = m.transform
				var p: Node = m.get_parent()
				while p != n:
					xf = p.transform * xf
					p = p.get_parent()
				# Punto a punto: la caja de una pieza inclinada mide más que la pieza.
				for s in m.mesh.get_surface_count():
					for v in m.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
						box_all = AABB(xf * v, Vector3.ZERO) if first else box_all.expand(xf * v)
						first = false
			return box_all
		var a: AABB = bounds.call(loose)
		var b: AABB = bounds.call(merged)
		t.check(a.position.distance_to(b.position) < 0.01 and a.size.distance_to(b.size) < 0.01, "%s: fundido ocupa lo mismo" % id)
		var again := FurnitureModels.build(by_id[id], 3, false, "", true)
		var shared := true
		var ma: Array = merged.find_children("*", "MeshInstance3D", true, false)
		var mb: Array = again.find_children("*", "MeshInstance3D", true, false)
		for i in ma.size():
			if not ma[i].is_in_group("brillo") and ma[i].mesh != mb[i].mesh:
				shared = false
		t.check(shared and ma.size() == mb.size(), "%s: dos iguales comparten las mallas fundidas" % id)
		loose.free()
		merged.free()
		again.free()


## Suelos y paredes: textura, relieve donde tiene sentido y casilla marcada.
static func _finish_textures(t) -> void:
	var data: Dictionary = t.load_data()
	for id in data["acabados"]["suelos"]:
		var def: Dictionary = data["acabados"]["suelos"][id]
		var tex := FinishTextures.floor_texture(id)
		t.check(tex != null and tex.get_width() == FinishTextures.SIZE, "el suelo «%s» tiene textura" % id)
		t.check(def.has("relieve"), "el suelo «%s» dice su relieve" % id)
		var relief := FinishTextures.relief_texture("f", id, 0.5)
		t.check((relief != null) == (float(def.get("relieve", 0)) > 0.0), "relieve del suelo «%s» (solo si lo pide)" % id)
	t.check(FinishTextures.relief_texture("f", "vinilico") == null, "el vinílico es liso (sin relieve)")
	var walls: Dictionary = data["acabados"]["paredes"]["estilos"]
	for id in walls:
		var def: Dictionary = walls[id]
		var tex := FinishTextures.wall_texture(id)
		if not id in FinishTextures.WALL_TEXTURED:
			t.check(tex == null, "la pintura «%s» es lisa" % id)
		else:
			t.check(tex != null, "la pared «%s» tiene textura" % id)
			t.check(def.has("relieve") and def.has("rugosidad"), "la pared «%s» dice su relieve y su rugosidad" % id)
			t.check(FinishTextures.relief_texture("w", id, 0.5) != null, "la pared «%s» tiene relieve" % id)
	# Las tablas tienen juntas hundidas y caras planas; las pendientes no se salen de rango.
	var height: PackedFloat32Array = FinishTextures._pair("f", "madera_natural")[1]
	var low := 0
	var high := 0
	for h in height:
		if h < 0.1:
			low += 1
		elif h > 0.8:
			high += 1
	t.check(low > 100 and high > height.size() / 2, "la madera tiene juntas (%d) y caras (%d)" % [low, high])
	var img := FinishTextures.relief_texture("f", "madera_natural", 0.5).get_image()
	var flat := img.get_pixel(64, 16)
	t.check(absf(flat.r - 0.5) < 0.15 and absf(flat.g - 0.5) < 0.15, "en mitad de una tabla el relieve es casi plano")
	# Brilla más la cara que la junta (alfa = parte de la rugosidad).
	t.check(img.get_pixel(5, 0).a > img.get_pixel(64, 16).a, "la junta es más mate que la tabla")
	# La marca de casilla: borde más fuerte que el centro y transparente en las esquinas.
	var mark := FinishTextures.tile_mark_texture().get_image()
	var center := mark.get_pixel(32, 32).a
	var edge := mark.get_pixel(32, 2).a
	t.check(edge > center and center > 0.3, "la casilla marcada tiene el borde más fuerte (%.2f > %.2f)" % [edge, center])
	t.check(mark.get_pixel(0, 0).a < 0.05, "la casilla marcada tiene las esquinas redondeadas")
	# El sombreador de acabados se carga.
	t.check(load("res://scenes/world3d/finish.gdshader") is Shader, "el sombreador de acabados existe")


## El fantasma aparece con rebote, se desliza sin depender de los fotogramas y flota.
static func _ghost_motion(t) -> void:
	t.check(is_equal_approx(GhostMotion.pop_scale(0.0), GhostMotion.POP_FROM), "el fantasma sale pequeño")
	t.check(is_equal_approx(GhostMotion.pop_scale(GhostMotion.POP_TIME), 1.0) and is_equal_approx(GhostMotion.pop_scale(5.0), 1.0), "y se queda en su tamaño")
	var peak := 0.0
	for i in 30:
		peak = maxf(peak, GhostMotion.pop_scale(i * GhostMotion.POP_TIME / 30.0))
	t.check(peak > 1.02 and peak < 1.2, "con un pequeño rebote (%.2f)" % peak)
	# Dos pasos de 1/60 s recorren lo mismo que uno de 1/30 s.
	var two := 1.0 - (1.0 - GhostMotion.approach(GhostMotion.FOLLOW, 1.0 / 60.0)) * (1.0 - GhostMotion.approach(GhostMotion.FOLLOW, 1.0 / 60.0))
	t.check(is_equal_approx(two, GhostMotion.approach(GhostMotion.FOLLOW, 1.0 / 30.0)), "el deslizamiento no depende de los fotogramas")
	t.check(GhostMotion.approach(GhostMotion.FOLLOW, 0.25) > 0.95, "en un cuarto de segundo ya ha llegado")
	t.check(GhostMotion.hover_target(true) > GhostMotion.hover_target(false), "llevado con el dedo flota más alto")
	t.check(GhostMotion.wobble(0.0, 1.234) == 0.0, "quieto no tiembla")


## Las obras tienen sus efectos: polvo al poner, nube al vender, destellos al pintar.
static func _build_effects(t) -> void:
	var cfg := FxLibrary.config()
	t.check(FxMix.validate(cfg).is_empty(), "efectos.json sigue siendo coherente")
	t.check(FxMix.effects_for(cfg, "mueble_colocado").size() >= 2, "poner un mueble levanta polvo y destellos")
	t.check(not FxMix.effects_for(cfg, "mueble_quitado").is_empty(), "vender un mueble hace una nube")
	t.check(not FxMix.effects_for(cfg, "acabado_cambiado").is_empty(), "pintar suelo o pared da destellos")
	# Con el tiempo parado (construyendo) se ven igual.
	t.check(FxMix.can_spawn("polvo_obra", 10.0, 0, {}, 0, cfg, "todos"), "el polvo sale con el juego en pausa")


## Menú de pruebas: «Madera y ladrillo» pone el suelo del comedor y el ladrillo de golpe.
static func _showcase(t) -> void:
	var sim: RestaurantSim = t.built(RestaurantSim.new(t.load_data(), 9 * 60, 5))
	var changed := [0]
	sim.finishes_changed.connect(func(): changed[0] += 1)
	var text := DebugActions.showcase_finishes(sim, "madera_natural", ["ladrillo"])
	t.check(changed[0] == 1, "se avisa una sola vez (%d)" % changed[0])
	var wood := 0
	for c in sim.layout.floors:
		if sim.layout.floors[c] == "madera_natural":
			wood += 1
	t.check(wood > 20, "el comedor queda de madera (%d casillas): %s" % [wood, text])
	var brick := 0
	for key in sim.layout.walls:
		if sim.layout.walls[key].get("estilo", "") == "ladrillo":
			brick += 1
	t.check(brick > 10, "las paredes quedan de ladrillo (%d tramos)" % brick)


## Aspecto de cuadro: muebles y personajes llevan pinceladas; el fantasma de obra, no.
static func _paint_look(t) -> void:
	var wood := FurnitureModels._material(Color("a0673a"), false)
	t.check(wood.albedo_texture == PaintLook.BRUSH and wood.uv1_triplanar, "los muebles llevan pinceladas")
	t.check(MeshMerge.vertex_color_material(wood).albedo_texture == PaintLook.BRUSH, "también fundidos")
	t.check(Bot.material(Color("ffffff")).albedo_texture == PaintLook.BRUSH, "y los personajes")
	t.check(FurnitureModels._material(Color("a0673a"), true).albedo_texture == null, "el fantasma va liso")
	for tex in [PaintLook.BRUSH, PaintLook.COBBLES, PaintLook.SLABS, PaintLook.BLOTCHES]:
		t.check(tex.get_image().has_mipmaps(), "%s: con mipmaps (sin ellos parpadea de lejos)" % tex.resource_path.get_file())
	var g := PaintLook.grading().gradient
	t.check(g.sample(0.0).b > g.sample(0.0).r and g.sample(1.0).r > g.sample(1.0).b, "sombras frías y luces cálidas")
	for i in 20:
		t.check(g.sample(i / 20.0).get_luminance() < g.sample((i + 1) / 20.0).get_luminance(), "el virado no invierte los tonos")


## El prado: nada crece dentro del local ni en la calle, y cabe en un móvil.
static func _meadow(t) -> void:
	var before := FxSettings.quality()
	var counts := {}
	for quality in ["todos", "pocos", "ninguno"]:
		FxSettings._quality = quality
		var meadow := Meadow.new()
		meadow.setup(Rect2(-8.3, -2.8, 23.3, 15.8), Vector2(-7.5, -3.5), Rect2(-3.5, -0.65, 15.0, 10.15))
		var spots := []
		var triangles := 0
		var wrong := 0
		for node in meadow.find_children("*", "MultiMeshInstance3D", true, false):
			var mm: MultiMesh = node.multimesh
			triangles += mm.instance_count * mm.mesh.surface_get_array_len(0) / 3
		for list in meadow.tufts.values() + meadow.blooms.values():
			spots.append_array(list)
		for spot in spots:
			if meadow.clearance(Vector2(spot.origin.x, spot.origin.z)) < 0.0:
				wrong += 1
		t.check(wrong == 0, "no crece hierba en el local ni en la calle (%d)" % wrong)
		t.check(triangles < 60000, "hierba para un móvil (%d triángulos)" % triangles)
		counts[quality] = spots.size()
		meadow.free()
	FxSettings._quality = "todos"
	var huge := Meadow.new()
	huge.setup(Rect2(-8.3, -2.8, 40, 40), Vector2(-7.5, -3.5), Rect2(-3.5, -0.65, 30, 30))
	var total := 0
	for list in huge.tufts.values() + huge.blooms.values():
		total += list.size()
	t.check(total <= Meadow.MAX_TUFTS and total > 3000, "en un local enorme la hierba tiene tope (%d)" % total)
	huge.free()
	FxSettings._quality = before
	t.check(counts["todos"] > counts["pocos"] * 1.8 and counts["pocos"] > 0 and counts["ninguno"] == 0, "el ajuste «Efectos» regula la hierba (%s)" % counts)
