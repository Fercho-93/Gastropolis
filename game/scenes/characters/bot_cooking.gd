class_name BotCooking
extends RefCounted
## Un personaje cocinando: se acerca al mueble (subido a un cajón si es alto para él), saca los
## utensilios del paso en que está y mueve las manos con ellos: corta, fríe, le da la vuelta a
## la tortilla, mete la bandeja en el horno, emplata... Lo usan el gestor y los cocineros con
## el paso que da la simulación (Kitchen.step_for). Solo dibuja.
##
## Medidas en metros desde el centro de la casilla: x a la derecha, y arriba y -z hacia el
## mueble, cuyo centro está en z = -1 y su borde cerca de z = -0,53. Los personajes no tienen
## brazos, así que las manos se llevan directamente a donde hacen falta.

## Alto de lo que hay encima de cada mueble (KitchenModels).
const TOPS := { "encimera": 0.88, "pase": 0.915, "fuego": 0.91, "plancha": 0.9, "freidora": 0.9, "cafetera": 0.88 }
## Cuánto se acerca al mueble y a qué altura quiere los ojos.
const REACH := { "nevera": -0.02, "horno": -0.08 }
const REACH_COUNTER := 0.27
const EYES_AT := 1.06
const EYES := 0.56
const WOOD := Color("b98a55")
const STEEL := KitchenModels.BRIGHT

## Catálogo de muebles (lo pone el mundo): de ahí sale el color de la puerta que se abre.
static var catalog := {}

var _door := STEEL
var bot: Bot
var station: Node3D
## Piezas que se mueven: nombre -> nodo.
var parts := {}
var kind := ""
var recipe := ""
var place := ""
## El mueble de delante ("nevera", "horno"...): a los que se abren se les pinta la puerta.
var furniture := ""
## Segundos reales desde que empezó este gesto.
var since := 0.0
var _key := ""
var _offset := Vector3.ZERO
var _left := Vector3.ZERO
var _right := Vector3.ZERO
var _lean := 0.0


func _init(of: Bot) -> void:
	bot = of
	station = Node3D.new()
	bot.add_child(station)
	station.scale = Vector3.ONE / bot.scale.x


## Lo que hace ahora; vacío = deja de cocinar y recoge los utensilios.
func set_step(step: Dictionary) -> void:
	var key := "%s|%s|%s|%s|%s" % [step.get("actividad", ""), step.get("receta", ""), step.get("sitio", ""), step.get("mueble", ""), step.get("acabado", "")] if not step.is_empty() else ""
	if key == _key:
		return
	_key = key
	since = 0.0
	parts.clear()
	for c in station.get_children():
		c.queue_free()
	kind = step.get("actividad", "")
	recipe = step.get("receta", "")
	place = step.get("sitio", "")
	furniture = step.get("mueble", "")
	_door = _door_color(furniture, step.get("acabado", ""))
	if kind != "":
		_build()


func active() -> bool:
	return kind != ""


## ¿Va de camino con algo en las manos?
func carries() -> bool:
	return kind.begins_with("llevar")


func _top() -> float:
	return TOPS.get(place, 0.88)


func _raise() -> float:
	return maxf(0.0, EYES_AT - EYES * bot.scale.x) if TOPS.has(place) else 0.0


## Acerca (o devuelve a su sitio) el cuerpo, poco a poco.
func settle(delta: float) -> void:
	since += delta
	var goal := Vector3(0, _raise(), -float(REACH.get(place, REACH_COUNTER))) if active() and not carries() else Vector3.ZERO
	_offset = _offset.lerp(goal, minf(1.0, delta * 9.0))
	if _offset.length() < 0.002 and not active():
		_offset = Vector3.ZERO


## Mueve el cuerpo, las manos y los utensilios. Se llama después de la pose normal.
func animate(t: float) -> void:
	var s := bot.scale.x
	bot._rig.position.x = _offset.x / s
	bot._rig.position.z = _offset.z / s
	bot._rig.position.y += _offset.y / s
	if not active():
		return
	if carries():
		# Andando: el cuerpo va a su paso y las manos sujetan la bandeja por delante.
		var held := Vector3(0, (0.42 + bot._torso.position.y) * s + bot._rig.position.y * s, -0.3 * s)
		parts["util"].position = held
		_put_hand(bot._hand_l, -1.0, held + Vector3(-0.15, 0.0, 0.03))
		_put_hand(bot._hand_r, 1.0, held + Vector3(0.15, 0.0, 0.03))
		return
	bot._rig.rotation.y = 0.0
	_lean = 0.0
	# De reposo, las dos manos junto a la encimera.
	_left = Vector3(-0.17, _top() + 0.05, -0.5)
	_right = Vector3(0.17, _top() + 0.05, -0.5)
	_move(t)
	bot._torso.rotation = Vector3(-_lean, 0, 0)
	bot._torso.position.y = absf(sin(t * 5.0)) * 0.006
	_put_hand(bot._hand_l, -1.0, _left)
	_put_hand(bot._hand_r, 1.0, _right)


func _put_hand(hand: Node3D, side: float, at: Vector3) -> void:
	var local := (bot._rig.transform * bot._torso.transform).affine_inverse() * (at / bot.scale.x)
	hand.rotation = Vector3.ZERO
	hand.position = local - Vector3(0.045 * side, -0.11, 0)


# --- Utensilios de cada gesto ----------------------------------------------------------------

func _node(name: String, at := Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.position = at
	station.add_child(n)
	parts[name] = n
	return n


func _build() -> void:
	var top := _top()
	if _raise() > 0.05:
		_crate(_raise())
	var look := DishModels.look(recipe)
	match kind:
		"llevar_genero", "llevar_bol", "llevar_plato":
			_carried(_node("util"), look)
		"freir_cesta":
			DishModels.fryer(_node("util"), recipe, Vector3.ZERO, false)
			for k in 9:
				FurnitureModels._sphere(_node("burbuja%d" % k), 0.018, Vector3.ZERO, DishModels.color("fff3cf"), false)
		"nevera":
			_open_fridge()
			var item := _node("cosa")
			if DishModels.is_drink(recipe):
				DishModels.bottle(item, recipe)
			else:
				DishModels._scatter(item, Vector3.ZERO, 0.05, 4, 0.045, look["crudo"])
		"cortar":
			_board(top)
			var whole := _node("pieza", _work() + Vector3(-0.05, 0.05, 0))
			var piece := FurnitureModels._sphere(whole, 0.055, Vector3.ZERO, DishModels.color(look["crudo"][0]), false)
			piece.scale = Vector3(1.35, 0.85, 0.95)
			for k in 7:
				var bit := _node("trozo%d" % k, _work() + Vector3(0.05 + (k % 3) * 0.035, 0.034, -0.05 + (k / 3) * 0.05))
				FurnitureModels._box(bit, Vector3(0.028, 0.02, 0.028), Vector3.ZERO, DishModels.color(look["crudo"][k % 2]), false).rotation.y = k
			_knife()
		"batir", "mezclar":
			_mixing_bowl(top)
			var tool := _node("util")
			if kind == "batir":
				for k in 3:
					var loop := FurnitureModels._ring(tool, 0.026, 0.003, Vector3(0, -0.15, 0), STEEL, false)
					loop.rotation = Vector3(PI / 2.0, 0, 0)
					loop.scale = Vector3(1.0, 1.0, 1.7)
					var turn := Node3D.new()
					tool.add_child(turn)
					loop.reparent(turn, false)
					turn.rotation.y = k * PI / 3.0
			else:
				FurnitureModels._sphere(tool, 0.035, Vector3(0, -0.15, 0), WOOD, false).scale = Vector3(1.0, 1.2, 0.35)
			FurnitureModels._rod(tool, Vector3(0, -0.11, 0), Vector3(0, 0.03, 0), 0.009, STEEL if kind == "batir" else WOOD, false)
		"alinar", "decorar":
			var dish := _node("plato", _work())
			if recipe in ["entrecot", "pollo_asado"]:
				DishModels._plate(dish)
				var meat := FurnitureModels._sphere(dish, 0.07, Vector3(0, 0.04, 0), DishModels.color("e8b48a" if recipe == "pollo_asado" else "b4473d"), false)
				meat.scale = Vector3(1.2, 0.8 if recipe == "pollo_asado" else 0.35, 0.9)
			else:
				dish.add_child(DishModels.served(recipe))
			var held := _node("util")
			if kind == "alinar":
				var tint: String = { "patatas_bravas": "d8431f", "flan": "7a3c14", "entrecot": "f3f3ee" }.get(recipe, "d8b83a")
				Shapes.lathe(held, [[0.026, 0.0], [0.028, 0.006], [0.028, 0.085], [0.011, 0.115], [0.01, 0.145], [0.0, 0.147]], Vector3(0, -0.07, 0), DishModels.color(tint), false)
			for k in 5:
				var drop := _node("gota%d" % k)
				var tints: Array = look["trozos"] if kind == "decorar" else [{ "patatas_bravas": "d8431f", "flan": "7a3c14", "entrecot": "4a4a4a" }.get(recipe, "e6c84a")]
				FurnitureModels._sphere(drop, 0.011, Vector3.ZERO, DishModels.color("f6cf5a" if recipe == "macarrones_queso" else tints[k % tints.size()]), false)
		"amasar":
			var tray := _node("bandeja", _work() + Vector3(-0.2, 0, -0.06))
			Shapes.pad(tray, Vector3(0.24, 0.016, 0.2), 0.03, 0.006, Vector3(0, 0.01, 0), STEEL, false)
			for k in 6:
				var done := _node("hecha%d" % k, _work() + Vector3(-0.27 + (k % 3) * 0.07, 0.036, -0.1 + (k / 3) * 0.08))
				FurnitureModels._sphere(done, 0.022, Vector3.ZERO, DishModels.color("e2b777"), false).scale = Vector3(0.9, 0.9, 1.6)
			var crumbs := _node("pan", _work() + Vector3(0.13, 0, 0))
			Shapes.lathe(crumbs, [[0.07, 0.0], [0.1, 0.02], [0.095, 0.02], [0.0, 0.012]], Vector3.ZERO, DishModels.PLATE, false)
			FurnitureModels._cyl(crumbs, 0.08, 0.08, 0.008, Vector3(0, 0.018, 0), DishModels.color("d9ab63"), false)
			var ball := _node("pieza")
			FurnitureModels._sphere(ball, 0.024, Vector3.ZERO, DishModels.color("e2b777"), false).scale = Vector3(0.9, 0.9, 1.6)
		"remover":
			DishModels.flame(station, _pot_at() + Vector3(0, -0.018, 0))
			var pot := _node("olla", _pot_at())
			DishModels._pot(pot)
			FurnitureModels._cyl(pot, 0.139, 0.139, 0.006, Vector3(0, 0.135, 0), DishModels.color(look["sarten"]), false)
			var bits := _node("caldo", _pot_at() + Vector3(0, 0.14, 0))
			DishModels._scatter(bits, Vector3.ZERO, 0.1, 6, 0.014, look["trozos"])
			_spoon(0.3)
		"sofreir", "freir", "voltear", "echar", "vigilar", "flambear":
			DishModels.flame(station, _pan_at() + Vector3(0, -0.018, 0))
			var pan := _node("sarten", _pan_at())
			DishModels._pan(pan, _pan_radius(), true)
			var frying := kind == "freir"
			FurnitureModels._cyl(pan, _pan_radius() * 0.86, _pan_radius() * 0.8, 0.01, Vector3(0, 0.018, 0), DishModels.color("e9b93c" if frying else look["sarten"]), false)
			var food := Node3D.new()
			food.position.y = 0.03
			pan.add_child(food)
			parts["comida"] = food
			if kind == "voltear":
				Shapes.lathe(food, [[0.08, -0.018], [0.105, -0.008], [0.105, 0.012], [0.08, 0.022], [0.0, 0.022]], Vector3.ZERO, DishModels.color("f0bf3e"), false)
				FurnitureModels._cyl(food, 0.075, 0.075, 0.003, Vector3(0, 0.024, 0), DishModels.color("c98a2a"), false)
			elif recipe == "croquetas":
				for k in 5:
					FurnitureModels._sphere(food, 0.021, Vector3(cos(k * 1.26) * 0.07, 0.004, sin(k * 1.26) * 0.07), DishModels.color("c98a45"), false).scale = Vector3(1.0, 0.9, 1.6)
			else:
				DishModels._cubes(food, Vector3.ZERO, _pan_radius() * 0.72, 9, 0.026, look["trozos"])
			if kind == "echar":
				var bowl := _node("util")
				DishModels._bowl(bowl, 0.085, DishModels.PLATE)
				FurnitureModels._sphere(bowl, 0.066, Vector3(0, 0.04, 0), DishModels.color("fbf3dc"), false).scale.y = 0.4
				for k in 8:
					FurnitureModels._sphere(_node("gota%d" % k), 0.009, Vector3.ZERO, DishModels.color("fbf3dc"), false)
			elif kind == "flambear":
				for k in 5:
					var flame := _node("llama%d" % k)
					var tongue := Shapes.lathe(flame, [[0.0, 0.0], [0.035, 0.03], [0.03, 0.08], [0.0, 0.17]], Vector3.ZERO, DishModels.color(["ff8a1e", "ffc23a"][k % 2]), false)
					FurnitureModels._shine(tongue, DishModels.color(["ff6a12", "ffb020"][k % 2]), 1.6)
			elif kind != "voltear":
				_spoon(0.24, frying)
		"plancha":
			for k in 2:
				var steak := _node("filete%d" % k, Vector3(-0.12 + k * 0.24, _top() + 0.02, -0.86))
				Shapes.pad(steak, Vector3(0.17, 0.034, 0.12), 0.05, 0.014, Vector3.ZERO, DishModels.color("8a3f28"), false)
				for j in 3:
					Shapes.pad(steak, Vector3(0.012, 0.004, 0.1), 0.004, 0.001, Vector3(-0.045 + j * 0.045, 0.018, 0), DishModels.color("38190e"), false)
			var tongs := _node("util")
			for side in [-1.0, 1.0]:
				Shapes.tube(tongs, [Vector3(0, 0.02, 0.02), Vector3(side * 0.02, -0.06, -0.09), Vector3(side * 0.012, -0.12, -0.19)], 0.007, STEEL, false)
		"hornear", "sacar_horno", "vigilar_horno":
			_open_oven(kind != "vigilar_horno")
			if kind != "vigilar_horno":
				var tray := _node("bandeja")
				Shapes.pad(tray, Vector3(0.38, 0.02, 0.27), 0.04, 0.008, Vector3.ZERO, KitchenModels.DARK, false)
				var food := DishModels.served(recipe)
				food.scale = Vector3.ONE * 1.25
				food.position.y = 0.01
				tray.add_child(food)
		"servir":
			var cup := _node("vaso", _work())
			DishModels.glass(cup, recipe, Vector3.ZERO, 0.0)
			var full := _node("lleno", _work())
			DishModels.glass(full, recipe, Vector3.ZERO, 1.0)
			full.visible = false
			DishModels.bottle(_node("util"), recipe)
			var stream := _node("chorro")
			FurnitureModels._cyl(stream, 0.005, 0.005, 1.0, Vector3(0, -0.5, 0), DishModels.color(DishModels.DRINKS.get(recipe, ["", "cfeaf6"])[1]), false)
		"cafe_maquina":
			var cup := _node("vaso", Vector3(0.0, _top() + 0.03, -0.72))
			cup.add_child(DishModels.served("cafe"))
			var jug := _node("util")
			Shapes.lathe(jug, [[0.03, 0.0], [0.038, 0.01], [0.034, 0.07], [0.04, 0.09], [0.036, 0.09]], Vector3(0, -0.05, 0), STEEL, false)
		"emplatar":
			var dish := _node("plato", _work())
			if not DishModels.is_drink(recipe):
				DishModels._plate(dish)
			var food := _node("comida", _work())
			food.add_child(DishModels.served(recipe))


## Lo que lleva de un sitio a otro: el género de la nevera, lo cortado o el plato terminado.
func _carried(held: Node3D, look: Dictionary) -> void:
	if kind == "llevar_plato":
		held.add_child(DishModels.served(recipe))
		return
	if DishModels.is_drink(recipe):
		DishModels.bottle(held, recipe)
		return
	if kind == "llevar_bol":
		DishModels._bowl(held, 0.12, STEEL)
		DishModels._cubes(held, Vector3(0, 0.06, 0), 0.075, 9, 0.03, look["crudo"])
		return
	Shapes.pad(held, Vector3(0.32, 0.02, 0.22), 0.04, 0.008, Vector3(0, 0.0, 0), STEEL, false)
	DishModels._scatter(held, Vector3(0, 0.045, 0), 0.085, 6, 0.042, look["crudo"])


## Donde se trabaja: a la derecha de la encimera, cerca del borde.
func _work() -> Vector3:
	return Vector3(0.1 if place != "pase" else 0.0, _top(), -0.71)


func _pan_at() -> Vector3:
	return Vector3(0.21, _top(), -0.96)


func _pot_at() -> Vector3:
	return Vector3(-0.21, _top(), -0.97)


func _pan_radius() -> float:
	return 0.2 if recipe == "paella_marisco" else 0.165


func _crate(height: float) -> void:
	var box := _node("cajon", Vector3(0, 0, -REACH_COUNTER))
	Shapes.pad(box, Vector3(0.46, 0.04, 0.36), 0.03, 0.01, Vector3(0, height - 0.02, 0), WOOD, false)
	for y in [0.3, 0.75]:
		Shapes.pad(box, Vector3(0.42, height * 0.3, 0.32), 0.02, 0.008, Vector3(0, height * y - 0.02, 0), WOOD.darkened(0.18), false)


func _board(top: float) -> void:
	var board := _node("tabla", Vector3(_work().x, top, _work().z))
	Shapes.pad(board, Vector3(0.36, 0.024, 0.24), 0.04, 0.008, Vector3(0, 0.012, 0), Color("c08a52"), false)


func _knife() -> void:
	var knife := _node("util")
	Shapes.panel(knife, Vector3(0.006, 0.045, 0.17), 0.002, 0.001, Vector3(0, -0.03, -0.11), STEEL, false)
	FurnitureModels._rod(knife, Vector3(0, -0.018, -0.02), Vector3(0, -0.012, 0.07), 0.012, DishModels.BLACK, false)


func _mixing_bowl(top: float) -> void:
	var bowl := _node("bol", Vector3(_work().x, top, _work().z))
	DishModels._bowl(bowl, 0.13, STEEL)
	if kind == "batir":
		FurnitureModels._cyl(bowl, 0.108, 0.1, 0.012, Vector3(0, 0.05, 0), DishModels.color("f3c23c"), false)
	else:
		var salad := _node("comida", Vector3(_work().x, top + 0.07, _work().z))
		DishModels._scatter(salad, Vector3.ZERO, 0.085, 9, 0.036, DishModels.look(recipe)["trozos"])


## Cuchara de palo larga (o espumadera): cuelga de la mano hacia la cazuela.
func _spoon(length: float, slotted := false) -> void:
	var spoon := _node("util")
	FurnitureModels._rod(spoon, Vector3(0, 0.03, 0), Vector3(0, -length, 0), 0.009, STEEL if slotted else WOOD, false)
	var tip := FurnitureModels._sphere(spoon, 0.036, Vector3(0, -length, 0), STEEL if slotted else WOOD, false)
	tip.scale = Vector3(1.0, 0.35, 1.0) if slotted else Vector3(0.9, 1.2, 0.4)


## La nevera abierta: el interior frío e iluminado, y la puerta girada a un lado.
## El color de las puertas de este aparato con su acabado: el de los modelos (acero sin él).
static func _door_color(tipo: String, finish: String) -> Color:
	for v in catalog.get(tipo, {}).get("variantes", []):
		if v["id"] == finish and v["colores"].has("cuerpo"):
			var color := Color(String(v["colores"]["cuerpo"]))
			return STEEL if color == KitchenModels.STEEL else color.lightened(0.07)
	return STEEL


func _open_fridge() -> void:
	if furniture in ["nevera_bajo", "isla_tapas"]:
		var low := _node("dentro", Vector3(0.215, 0.38, -0.52))
		FurnitureModels._shine(Shapes.panel(low, Vector3(0.39, 0.57, 0.012), 0.05, 0.004, Vector3.ZERO, Color("dff3fb"), false), Color("bfe6f7"), 0.7)
		for k in 2:
			Shapes.pad(low, Vector3(0.36, 0.014, 0.03), 0.01, 0.004, Vector3(0, -0.18 + k * 0.24, 0.02), STEEL, false)
			DishModels._scatter(low, Vector3(0, -0.13 + k * 0.24, 0.025), 0.08, 3, 0.04, [["d23c32", "f3cf68", "6fae4a"], ["f3efe2", "b4473d", "86c25a"]][k])
		var side := _node("puerta", Vector3(0.42, 0.38, -0.52))
		Shapes.panel(side, Vector3(0.4, 0.6, 0.04), 0.06, 0.016, Vector3(-0.2, 0, 0.02), _door, false)
		return
	if furniture != "nevera":
		return
	var inside := _node("dentro", Vector3(0, 1.17, -0.572))
	var light := Shapes.panel(inside, Vector3(0.76, 0.92, 0.012), 0.06, 0.004, Vector3.ZERO, Color("dff3fb"), false)
	FurnitureModels._shine(light, Color("bfe6f7"), 0.7)
	for k in 3:
		Shapes.pad(inside, Vector3(0.72, 0.016, 0.04), 0.01, 0.004, Vector3(0, -0.3 + k * 0.29, 0.024), STEEL, false)
		DishModels._scatter(inside, Vector3(-0.2 + k * 0.05, -0.25 + k * 0.29, 0.03), 0.02, 2, 0.045, [["d23c32", "6fae4a"], ["f3efe2", "e9b64c"], ["b4473d", "f3cf68"]][k])
		DishModels._scatter(inside, Vector3(0.17, -0.25 + k * 0.29, 0.03), 0.02, 2, 0.04, [["f3cf68", "e6c878"], ["7fc4e8", "7fc4e8"], ["86c25a", "f3efe2"]][k])
	var hinge := _node("puerta", Vector3(0.41, 1.17, -0.57))
	Shapes.panel(hinge, Vector3(0.8, 0.96, 0.05), 0.08, 0.02, Vector3(-0.4, 0, 0.03), _door, false)


## El horno: la puerta que baja y el interior al rojo.
func _open_oven(opened: bool) -> void:
	if furniture != "horno":
		return
	var inside := _node("dentro", Vector3(0, 0.39, -0.518))
	var glow := Shapes.panel(inside, Vector3(0.6, 0.38, 0.008), 0.06, 0.003, Vector3.ZERO, DishModels.color("ff9d3a" if opened else "c9571c"), false)
	FurnitureModels._shine(glow, DishModels.color("ff7a1e"), 0.9)
	if opened:
		var hinge := _node("puerta", Vector3(0, 0.15, -0.5))
		Shapes.panel(hinge, Vector3(0.76, 0.52, 0.035), 0.06, 0.012, Vector3(0, 0.26, 0), _door, false)
	else:
		var food := _node("comida", Vector3(0, 0.29, -0.505))
		var shown := DishModels.served(recipe)
		shown.scale = Vector3(1.3, 1.2, 0.1)
		food.add_child(shown)


# --- Movimiento --------------------------------------------------------------------------------

func _tool(at: Vector3, turn := Vector3.ZERO) -> void:
	if parts.has("util"):
		parts["util"].position = at
		parts["util"].rotation = turn


## Bolitas que caen de `from` a la altura `floor_y`, una detrás de otra.
func _drops(t: float, from: Vector3, floor_y: float, count: int, spread: float) -> void:
	for k in count:
		if not parts.has("gota%d" % k):
			continue
		var phase := fposmod(t * 2.4 + float(k) / count, 1.0)
		var drop: Node3D = parts["gota%d" % k]
		drop.position = Vector3(from.x + sin(k * 2.1) * spread * phase, lerpf(from.y, floor_y, phase * phase), from.z + cos(k * 1.7) * spread * phase)


## Apunta la cuchara desde la mano hacia `target`.
func _aim_tool(hand: Vector3, target: Vector3) -> void:
	var dir := (target - hand).normalized()
	_tool(hand)
	parts["util"].quaternion = Quaternion(Vector3.DOWN, dir)


func _move(t: float) -> void:
	var w := _work()
	match kind:
		"nevera":
			# Abre, se asoma a buscar y saca lo que hace falta.
			var reach := 0.5 + 0.5 * sin(t * 2.4 - 1.2)
			var low := furniture in ["nevera_bajo", "isla_tapas"]
			_lean = (0.34 if low else 0.12) * reach
			_left = Vector3(-0.2, 0.62, -0.26)
			_right = Vector3(0.05, lerpf(0.72, 1.0, reach), lerpf(-0.3, -0.52, reach))
			if low:
				_right = Vector3(0.15, lerpf(0.7, 0.42, reach), lerpf(-0.3, -0.5, reach))
			parts["cosa"].position = _right + Vector3(-0.03, 0.06, -0.04)
			if parts.has("puerta"):
				parts["puerta"].rotation.y = lerpf(0.0, 1.9, minf(1.0, since * 3.0))
		"cortar":
			var chop := absf(sin(t * 11.0))
			var slide := fposmod(t * 0.35, 1.0)
			_left = w + Vector3(-0.085 - slide * 0.02, 0.09, 0.01)
			_right = w + Vector3(0.03 - slide * 0.045, 0.085 + chop * 0.07, 0.06)
			_tool(_right + Vector3(0, -0.012, -0.02), Vector3(0.12 + chop * 0.3, 0.12, 0))
			parts["pieza"].scale.x = lerpf(1.0, 0.45, slide)
			for k in 7:
				parts["trozo%d" % k].visible = slide * 7.0 > k * 0.9 or since > 3.0
			_lean = 0.07
		"batir", "mezclar":
			var speed := 13.0 if kind == "batir" else 5.0
			var spin := Vector3(cos(t * speed), 0, sin(t * speed)) * 0.04
			_left = w + Vector3(-0.15, 0.1, 0.02)
			_right = w + Vector3(0.03, 0.22, 0.05) + spin
			_tool(_right, Vector3(-spin.z * 4.0, 0, spin.x * 4.0))
			if parts.has("comida"):
				# La ensalada salta un poco al darle la vuelta.
				parts["comida"].rotation.y = t * 1.6
				parts["comida"].position.y = _top() + 0.07 + absf(sin(t * 5.0)) * 0.025
			_lean = 0.05
		"alinar":
			var shake := sin(t * 9.0) * 0.015
			_left = w + Vector3(-0.16, 0.05, 0.05)
			_right = w + Vector3(0.09 + sin(t * 1.8) * 0.04, 0.26 + shake, 0.05)
			_tool(_right, Vector3(-0.3, 0, 2.2))
			_drops(t, _right + Vector3(-0.07, -0.05, -0.02), _top() + 0.05, 5, 0.03)
		"decorar":
			_left = w + Vector3(-0.15, 0.05, 0.05)
			_right = w + Vector3(sin(t * 2.2) * 0.06, 0.2 + sin(t * 12.0) * 0.012, 0.04)
			_drops(t, _right + Vector3(0, -0.05, -0.03), _top() + 0.07, 5, 0.05)
			_lean = 0.08
		"amasar":
			# Rueda la croqueta entre las manos y la deja con las demás.
			var roll := sin(t * 10.0) * 0.03
			var cycle := fposmod(t, 1.6) / 1.6
			var over := Vector3(lerpf(0.13, -0.2, smoothstep(0.7, 0.95, cycle)), 0.1 + sin(cycle * PI) * 0.04, 0)
			var at := w + over
			_left = at + Vector3(-0.045, 0.012, 0.02 + roll)
			_right = at + Vector3(0.045, 0.012, 0.02 - roll)
			parts["pieza"].position = at
			parts["pieza"].visible = cycle < 0.95
			for k in 6:
				parts["hecha%d" % k].visible = since > (k + 1) * 1.5 or k == 0
			_lean = 0.06
		"remover":
			var pot := _pot_at()
			var tip := pot + Vector3(cos(t * 3.6) * 0.07, 0.13, sin(t * 3.6) * 0.07)
			_right = pot + Vector3(0.14 + cos(t * 3.6) * 0.03, 0.33, 0.24 + sin(t * 3.6) * 0.03)
			_left = pot + Vector3(-0.02, 0.17, 0.27)
			_aim_tool(_right, tip)
			parts["caldo"].rotation.y = -t * 1.5
		"sofreir", "freir":
			var pan := _pan_at()
			var shake := sin(t * 7.0) * 0.012 if kind == "sofreir" else 0.0
			parts["sarten"].position = pan + Vector3(0, 0, shake)
			_right = pan + Vector3(0, 0.055, 0.3 + shake)
			var tip := pan + Vector3(cos(t * 4.2) * 0.07, 0.035 + maxf(0.0, sin(t * 2.1)) * 0.05, sin(t * 4.2) * 0.06)
			_left = pan + Vector3(-0.2, 0.24, 0.2)
			_aim_tool(_left, tip)
			parts["comida"].position.y = 0.03 + (absf(sin(t * 16.0)) * 0.006 if kind == "freir" else 0.0)
			parts["comida"].rotation.y = t * 0.5
		"freir_cesta":
			# Hunde la cesta, espera a que se doren y la sacude al sacarla.
			var cycle := fposmod(t, 3.6) / 3.6
			var up := smoothstep(0.62, 0.72, cycle) * (1.0 - smoothstep(0.92, 1.0, cycle))
			var shake := sin(t * 24.0) * 0.012 * up
			var at := Vector3(0.21 + shake, _top() - 0.07 + up * 0.2, -0.95)
			parts["util"].position = at
			parts["util"].rotation.x = -0.12 * up
			_right = at + Vector3(0, 0.19, 0.36)
			_left = Vector3(-0.16, _top() + 0.05, -0.52)
			for k in 9:
				var pop := fposmod(t * 2.2 + k * 0.37, 1.0)
				parts["burbuja%d" % k].position = Vector3(0.21 + sin(k * 2.4) * 0.12, _top() - 0.004, -0.95 + cos(k * 2.4) * 0.17)
				parts["burbuja%d" % k].scale = Vector3(1, 0.5, 1) * sin(pop * PI) * (1.0 - 0.8 * up)
			_lean = 0.06
		"voltear", "flambear":
			# Baja la sartén, tira hacia arriba y la recoge en el aire.
			var pan := _pan_at()
			var cycle := fposmod(t, 1.9) / 1.9
			var air := clampf((cycle - 0.3) / 0.5, 0.0, 1.0)
			var toss := sin(clampf(cycle / 0.42, 0.0, 1.0) * PI) * 0.12 if kind == "voltear" else maxf(0.0, sin(t * 5.0)) * 0.05
			var at := pan + Vector3(-0.06, toss, 0.02)
			parts["sarten"].position = at
			parts["sarten"].rotation.x = -toss * 1.6
			_right = at + Vector3(0.02, 0.06, 0.29)
			_left = at + Vector3(-0.09, 0.045, 0.25)
			if kind == "voltear":
				parts["comida"].position.y = 0.03 + sin(air * PI) * 0.42 - toss * minf(1.0, air * 4.0) * (1.0 - air)
				parts["comida"].rotation.x = air * PI
				_lean = -0.05 * sin(air * PI)
			else:
				parts["comida"].position.y = 0.03 + maxf(0.0, sin(t * 5.0 - 0.7)) * 0.05
				for k in 5:
					var flame: Node3D = parts["llama%d" % k]
					flame.position = at + Vector3(cos(k * 1.26) * 0.07, 0.03, sin(k * 1.26) * 0.07)
					flame.scale = Vector3.ONE * (0.8 + 0.45 * sin(t * (11.0 + k * 1.7) + k))
					flame.rotation.z = sin(t * 8.0 + k) * 0.18
				_lean = -0.08
		"echar":
			var pan := _pan_at()
			var turn := sin(t * 1.6) * 0.05
			_right = pan + Vector3(0.1 + turn, 0.27, 0.12)
			_left = pan + Vector3(-0.1 + turn, 0.27, 0.12)
			_tool(pan + Vector3(turn, 0.25, 0.08), Vector3(-1.0, 0, 0))
			_drops(t, pan + Vector3(turn, 0.27, -0.01), pan.y + 0.03, 8, 0.09)
			_lean = 0.05
		"vigilar":
			# Mira cómo va y, de vez en cuando, prueba con la cuchara.
			var pan := _pan_at()
			var taste := smoothstep(0.55, 0.7, fposmod(t, 4.0) / 4.0) * (1.0 - smoothstep(0.85, 0.97, fposmod(t, 4.0) / 4.0))
			var mouth := Vector3(0.1, _offset.y + 0.55 * bot.scale.x, -REACH_COUNTER - 0.36)
			_right = (pan + Vector3(0.02, 0.24, 0.24)).lerp(mouth + Vector3(0.12, -0.03, 0.05), taste)
			_left = Vector3(-0.27, _offset.y + 0.3 * bot.scale.x, -REACH_COUNTER - 0.06)
			_aim_tool(_right, (pan + Vector3(-0.03, 0.035, 0.0)).lerp(mouth + Vector3(-0.1, 0.0, 0.04), taste))
			_lean = 0.1 * (1.0 - taste)
		"plancha":
			var cycle := fposmod(t, 2.6) / 2.6
			var which := int(t / 2.6) % 2
			var flip := clampf((cycle - 0.45) / 0.35, 0.0, 1.0)
			for k in 2:
				var steak: Node3D = parts["filete%d" % k]
				steak.position.y = _top() + 0.02 + (sin(flip * PI) * 0.16 if k == which else 0.0)
				steak.rotation.z = flip * PI if k == which else 0.0
			var over: Vector3 = parts["filete%d" % which].position
			_right = over + Vector3(0.05, 0.13 + 0.05 * sin(minf(cycle, 0.45) / 0.45 * PI), 0.24)
			_tool(_right, Vector3(0.1, 0.2, 0))
			_left = Vector3(-0.22, _top() + 0.07, -0.52)
		"hornear", "sacar_horno":
			# La bandeja entra hasta el fondo (o sale hacia él) con las dos manos.
			var go := smoothstep(0.35, 1.5, since)
			var depth := go if kind == "hornear" else 1.0 - go
			var tray := Vector3(0, lerpf(0.62, 0.38, minf(1.0, depth * 1.6)), lerpf(-0.36, -0.6, depth))
			parts["bandeja"].position = tray
			parts["bandeja"].visible = depth < 0.98
			_left = tray + Vector3(-0.21, 0.01, 0.06)
			_right = tray + Vector3(0.21, 0.01, 0.06)
			_lean = 0.35 * depth
			if parts.has("puerta"):
				# La puerta se abre hacia abajo y, al terminar, se cierra.
				var shut := smoothstep(1.7, 2.2, since)
				parts["puerta"].rotation.x = lerpf(0.0, 1.45, minf(1.0, since * 4.0)) * (1.0 - shut)
				parts["dentro"].visible = shut < 1.0
		"vigilar_horno":
			# Agachado, mirando por el cristal, con las manos en las rodillas.
			_lean = 0.3 + sin(t * 1.4) * 0.04
			_left = Vector3(-0.2, 0.3, -0.2)
			_right = Vector3(0.2, 0.3 + maxf(0.0, sin(t * 0.9) - 0.7) * 1.2, -0.22)
		"servir":
			var fill := clampf((since - 0.25) / 1.6, 0.0, 1.0)
			_left = w + Vector3(-0.055, 0.07, 0.03)
			var pouring := fill > 0.0 and fill < 1.0
			_right = w + Vector3(0.14, 0.27 if pouring else 0.12, 0.04)
			_tool(_right + (Vector3(0.06, 0.02, -0.02) if pouring else Vector3(0, -0.1, -0.04)), Vector3(0, 0, 1.95) if pouring else Vector3.ZERO)
			parts["chorro"].visible = pouring
			parts["chorro"].position = w + Vector3(0.0, 0.22, 0.02)
			parts["chorro"].scale.y = 0.2 - 0.09 * fill
			parts["lleno"].visible = fill > 0.05
			parts["lleno"].scale.y = maxf(0.2, fill)
			parts["vaso"].visible = fill < 1.0
		"cafe_maquina":
			_left = Vector3(-0.13, _top() + 0.24, -0.6)
			_right = Vector3(0.13, _top() + 0.12 + sin(t * 3.0) * 0.012, -0.58)
			_tool(_right + Vector3(0.0, 0.0, -0.05))
			_lean = 0.05
		"emplatar":
			# Coloca la comida con mimo, limpia el borde y avisa.
			var grow := smoothstep(0.0, 1.0, minf(1.0, since * 1.1))
			parts["comida"].scale = Vector3.ONE * maxf(0.25, grow)
			parts["comida"].position = w + Vector3(0, (1.0 - grow) * 0.12, 0)
			var around := t * 2.6
			_right = w + Vector3(0.1 + cos(around) * 0.03, 0.09 + (1.0 - grow) * 0.08, 0.05 + sin(around) * 0.03)
			_left = w + Vector3(-0.13, 0.04, 0.05)
			_lean = 0.1
