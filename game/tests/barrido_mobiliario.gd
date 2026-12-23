extends SceneTree
## Auditoría lenta del catálogo. Usa todas las casillas, incluidas las que
## deben fallar. Puede repartirse entre procesos con -- --parte=1/4 etc.
## godot --headless --path game -s res://tests/barrido_mobiliario.gd -- --local=pequeno

var failed := 0
var tried := 0
var placed := 0


func _initialize() -> void:
	var local := "pequeno"
	var part := 0
	var parts := 1
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--local="):
			local = arg.trim_prefix("--local=")
		if arg.begins_with("--parte="):
			part = int(arg.trim_prefix("--parte=").get_slice("/", 0)) - 1
			parts = int(arg.get_slice("/", 1))
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	if not data.locales.has(local) or part < 0 or part >= parts:
		printerr("Revisa el local y la parte del barrido")
		data.free()
		quit(1)
		return
	var sim := RestaurantSim.new(data.sim_data("universitario", local), 690, 42)
	data.free()
	sim.begin_build_session()
	sim.free_build = true
	var base := sim.snapshot()
	var items := sim.layout.catalog.keys()
	for i in range(part, items.size(), parts):
		sim.restore(base)
		_check_item(sim, items[i])
	print("Barrido %s %d/%d · %d casos · %d aceptados · %d fallos" % [local, part + 1, parts, tried, placed, failed])
	quit(1 if failed else 0)


func _check_item(sim: RestaurantSim, tipo: String) -> void:
	var layout := sim.layout
	var def: Dictionary = layout.catalog[tipo]
	var purpose := RoomUsage.purpose(layout, tipo)
	# Prepara solo las zonas exclusivas. Las piezas públicas deben funcionar
	# directamente en el local, también antes de adosar paredes o suelos.
	if purpose != "" and not RoomUsage.public_item(layout, tipo):
		var rect := Rect2i(Vector2i.ONE, layout.size - 2 * Vector2i.ONE)
		var error: String = sim.plan_open_room(rect, true).problema
		if error == "" and def.get("techo", false):
			error = sim.buy_furniture("fogon" if purpose == "cocina" else "lavabo", rect.get_center(), 0)
		if error != "":
			_fail(tipo, error)
			return
	var candidates := layout.cells_for(tipo)
	var before := sim.snapshot()
	for rot in 4:
		var count := 0
		for x in layout.size.x:
			for y in layout.size.y:
				var c := Vector2i(x, y)
				var title := "%s %s giro %d" % [tipo, c, rot]
				tried += 1
				var preview := sim.build_problem(tipo, c, rot)
				if sim.snapshot() != before:
					_fail(title, "la vista previa ha cambiado la partida")
					sim.restore(before)
				var result := sim.buy_furniture(tipo, c, rot)
				if result != preview:
					_fail(title, "previsión '%s', compra '%s'" % [preview, result])
				if result == "":
					count += 1
					placed += 1
					var f: Dictionary = layout.furniture.back()
					if f.tipo != tipo or f.celda != c or f.rot != rot or sim.finances.money != before.money:
						_fail(title, "pieza, giro, casilla o importe incorrecto")
					if not candidates.has(c):
						_fail(title, "Encajar descartaría esta posición válida")
					var reason := layout.accessibility_problem()
					if reason != "":
						_fail(title, reason)
					sim.restore(before)
				elif sim.snapshot() != before:
					_fail(title, "se rechazó, pero cambió la partida")
					sim.restore(before)
		if count == 0:
			_fail(tipo, "ninguna posición válida con giro %d" % rot)


func _fail(title: String, reason: String) -> void:
	failed += 1
	if failed <= 20:
		printerr("FALLO %s · %s" % [title, reason])
