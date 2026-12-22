extends RefCounted
## Las muestras del catálogo coinciden con la pared y las baldas siguen a los aparatos.


static func run(t) -> void:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var sim: RestaurantSim = t.built(RestaurantSim.new(data.sim_data("universitario", "pequeno"), 10 * 60, 53))
	data.free()
	sim.free_build = true
	t.check(sim.create_room("cocina", Vector2i(1, 0), Vector2i(4, 3), { "paredes": true }) == "", "Cocina en el fondo del local")
	var view := RoomFinishes.new()
	view.setup(sim)
	for id in ["crema", "azul", "salvia", "arcilla", "lino", "vidriado"]:
		var def: Dictionary = sim.layout.wall_catalog["estilos"][id]
		var tex := FinishTextures.wall_sample(def)
		var mat: ShaderMaterial = view._style_mat(id)
		t.check(tex != null and mat.get_shader_parameter("albedo_tex") == tex, "La pared comparte la muestra de %s" % id)
		if tex != null and def.has("zocalo"):
			var sample := tex.get_image()
			var top := sample.get_pixel(10, 20)
			var bottom := sample.get_pixel(10, 90)
			t.check(top.get_luminance() - bottom.get_luminance() > 0.1, "La pintura %s tiene zócalo" % id)
	var cell := Vector2i(2, 0)
	t.check(sim.buy_furniture("plancha", cell, 0) == "" and view._shelves.size() == 1, "Balda sobre la plancha junto al muro")
	var uid: int = sim.layout.furniture_at(cell).get("uid", -1)
	t.check(sim.move_furniture(uid, cell, 1) == "" and view._shelves.is_empty(), "Al girar la plancha se quita la balda")
	t.check(sim.move_furniture(uid, cell, 0) == "" and view._shelves.size() == 1, "Al volver a apoyarla en la pared reaparece")
	t.check(sim.buy_furniture("campana", cell, 0) == "" and view._shelves.is_empty(), "La campana tiene prioridad sobre la balda")
	var hood := sim.layout.furniture_all_at(cell).filter(func(f): return f["tipo"] == "campana")
	if not hood.is_empty():
		t.check(sim.sell_furniture(hood[0]["uid"]) == "" and view._shelves.size() == 1, "Al retirar la campana queda sitio")
	t.check(sim.change_wall(WallPlan.back_edge(cell.x), "abertura", "ventana") == "" and view._shelves.is_empty(), "La balda nunca tapa la ventana")
	view.free()
