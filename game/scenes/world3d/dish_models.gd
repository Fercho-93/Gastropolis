class_name DishModels
extends RefCounted
## La comida de cada receta: servida (en el pase, en la bandeja y en la mesa), cruda sobre la
## tabla y a medio hacer en la sartén o la olla. Un plato sirve para todas las escenas y se
## funde en pocas mallas (MeshMerge).

const PLATE := Color("fbfaf6")
const BLACK := KitchenModels.BLACK
## Qué se ve de cada receta al prepararla: `crudo` (sobre la tabla), `sarten` (color de lo que
## hay al fuego) y `trozos` (los tropezones).
const LOOKS := {
	"ensalada_mixta": { "crudo": ["6fae4a", "d23c32"], "sarten": "8cc063", "trozos": ["6fae4a", "d23c32", "f3efe2"] },
	"ensalada_huerta": { "crudo": ["6fae4a", "d23c32"], "sarten": "8cc063", "trozos": ["6fae4a", "d23c32", "585e25"] },
	"tortilla_patatas": { "crudo": ["e6c878", "d9b45c"], "sarten": "f0bf3e", "trozos": ["ecd48c", "e0b95a"] },
	"paella_marisco": { "crudo": ["d23c32", "7fae52"], "sarten": "e79b2c", "trozos": ["f08a68", "d23c32", "6fae4a"] },
	"pollo_asado": { "crudo": ["e6c878", "e6c878"], "sarten": "c9853f", "trozos": ["e6c878"] },
	"entrecot": { "crudo": ["b4473d", "b4473d"], "sarten": "7a3a1e", "trozos": ["8a4a30"] },
	"macarrones_queso": { "crudo": ["f3cf68", "f3cf68"], "sarten": "d2452f", "trozos": ["f0d488", "f0d488"] },
	"patatas_bravas": { "crudo": ["e6c878", "d9b45c"], "sarten": "e0a83c", "trozos": ["f0cf74", "e6bb55"] },
	"croquetas": { "crudo": ["e2b777", "e2b777"], "sarten": "f1e6cc", "trozos": ["c98a45", "b9772f"] },
	"flan": { "crudo": ["e9b64c", "8a4a1e"], "sarten": "8a4a1e", "trozos": ["e9b64c"] },
	"tarta_queso": { "crudo": ["f3e3b6", "c23a4a"], "sarten": "f3e3b6", "trozos": ["c23a4a", "e36a78"] },
}
## Bebidas: color de la botella (o del grifo) y de lo que se sirve.
const DRINKS := {
	"agua_mineral": ["7fc4e8", "cfeaf6"], "refresco": ["c2352e", "6b2a18"], "cana": ["b98a2e", "f0b032"],
	"copa_vino": ["2f4a34", "7b1f35"], "cafe": ["3a2418", "ac7348"], "cafe_solo": ["3a2418", "4a2b1a"],
}


static func look(recipe_id: String) -> Dictionary:
	return LOOKS.get(recipe_id, LOOKS["ensalada_mixta"])


static func is_drink(recipe_id: String) -> bool:
	return DRINKS.has(recipe_id)


static func color(hex: String) -> Color:
	return Color.html(hex)


## El plato terminado, apoyado en y = 0 (unos 22 cm de ancho).
static func served(recipe_id: String) -> Node3D:
	var root := Node3D.new()
	match recipe_id:
		"ensalada_mixta", "ensalada_huerta":
			_bowl(root, 0.105, PLATE)
			_scatter(root, Vector3(0, 0.055, 0), 0.075, 9, 0.032, ["6fae4a", "86c25a", "5c9a3c"])
			if recipe_id == "ensalada_huerta":
				_scatter(root, Vector3(0, 0.08, 0), 0.055, 5, 0.02, ["d23c32", "d23c32", "ecd4eb"])
				_scatter(root, Vector3(0, 0.094, 0), 0.045, 4, 0.011, ["585e25", "7e8322"])
			else:
				_scatter(root, Vector3(0, 0.08, 0), 0.055, 5, 0.02, ["d23c32", "d23c32", "fbf6e6"])
		"tortilla_patatas":
			_plate(root)
			Shapes.lathe(root, [[0.06, 0.0], [0.078, 0.012], [0.078, 0.03], [0.062, 0.042], [0.0, 0.043]], Vector3(0, 0.014, 0), color("eebb3a"), false)
			var top := FurnitureModels._cyl(root, 0.05, 0.05, 0.003, Vector3(0, 0.058, 0), color("c98a2a"), false)
			top.scale = Vector3(1.0, 1.0, 0.8)
			_scatter(root, Vector3(0.0, 0.06, 0), 0.035, 4, 0.008, ["a86a1c"])
		"paella_marisco":
			_pan(root, 0.115, false)
			FurnitureModels._cyl(root, 0.1, 0.1, 0.014, Vector3(0, 0.022, 0), color("eba23a"), false)
			for k in 5:
				var a := k * TAU / 5.0
				var shrimp := FurnitureModels._ring(root, 0.018, 0.008, Vector3(cos(a) * 0.058, 0.036, sin(a) * 0.058), color("f07f5c"), false)
				shrimp.rotation.y = -a
			_scatter(root, Vector3(0, 0.031, 0), 0.08, 8, 0.009, ["d23c32", "6fae4a", "4f9440"])
			FurnitureModels._sphere(root, 0.018, Vector3(0, 0.036, 0), color("f4dc4a"), false)
		"pollo_asado":
			_plate(root)
			var body := FurnitureModels._sphere(root, 0.055, Vector3(-0.015, 0.048, 0), color("c77d33"), false)
			body.scale = Vector3(1.15, 0.8, 0.95)
			for side in [-1.0, 1.0]:
				var leg := FurnitureModels._sphere(root, 0.024, Vector3(0.035, 0.045, side * 0.042), color("b86c28"), false)
				leg.scale = Vector3(1.5, 0.9, 0.9)
				FurnitureModels._rod(root, Vector3(0.06, 0.05, side * 0.045), Vector3(0.085, 0.06, side * 0.052), 0.006, PLATE, false)
			_cubes(root, Vector3(-0.02, 0.022, 0), 0.082, 7, 0.02, ["ecc865", "e0b04c"])
		"entrecot":
			_plate(root)
			var steak := Shapes.pad(root, Vector3(0.12, 0.024, 0.08), 0.035, 0.01, Vector3(-0.015, 0.026, 0.01), color("7a3b22"), false)
			steak.rotation.y = 0.35
			for k in 3:
				var mark := Shapes.pad(root, Vector3(0.008, 0.003, 0.07), 0.003, 0.001, Vector3(-0.05 + k * 0.035, 0.0395, 0.01), color("3a1b10"), false)
				mark.rotation.y = 0.75
			for k in 5:
				var fry := FurnitureModels._box(root, Vector3(0.05, 0.01, 0.01), Vector3(0.055, 0.022 + (k % 2) * 0.01, -0.05 + k * 0.014), color("f0cf74"), false)
				fry.rotation.y = k * 0.7
			_scatter(root, Vector3(-0.05, 0.022, -0.055), 0.02, 3, 0.014, ["6fae4a"])
		"macarrones_queso":
			Shapes.pad(root, Vector3(0.2, 0.05, 0.14), 0.04, 0.012, Vector3(0, 0.026, 0), color("b5573a"), false)
			Shapes.pad(root, Vector3(0.175, 0.012, 0.115), 0.03, 0.005, Vector3(0, 0.05, 0), color("f0b545"), false)
			for k in 8:
				var tube := FurnitureModels._cyl(root, 0.009, 0.009, 0.035, Vector3(-0.06 + (k % 4) * 0.04, 0.058, -0.025 + (k / 4) * 0.05), color(["f6d782", "e9a83a"][k % 2]), false)
				tube.rotation = Vector3(PI / 2.0, k * 0.9, 0)
			_scatter(root, Vector3(0, 0.057, 0), 0.06, 4, 0.01, ["b5651f"])
		"aceitunas":
			_bowl(root, 0.095, color("c46a3c"))
			_scatter(root, Vector3(0, 0.05, 0), 0.061, 10, 0.021, ["879934", "645d2a", "aabb46", "493b40"])
			_scatter(root, Vector3(0, 0.074, 0), 0.04, 4, 0.018, ["73892d", "88a03b"])
			FurnitureModels._rod(root, Vector3(0, 0.064, 0), Vector3(0.055, 0.145, 0), 0.003, color("e2bc88"), false)
		"frutos_secos":
			_bowl(root, 0.095, PLATE)
			_scatter(root, Vector3(0, 0.053, 0), 0.065, 14, 0.018, ["bb763d", "eab65d", "934f2c", "f8d49a"])
			_scatter(root, Vector3(0, 0.07, 0), 0.045, 7, 0.014, ["e6b96b", "8f4628", "d99739"])
		"pan_aceite", "pincho_queso":
			_plate(root)
			for side in [-1, 1]:
				var x: float = 0.036 * side
				Shapes.pad(root, Vector3(0.064, 0.023, 0.119), 0.026, 0.006, Vector3(x, 0.026, 0), color("bb722d"), false)
				Shapes.pad(root, Vector3(0.057, 0.005, 0.111), 0.024, 0.002, Vector3(x, 0.039, 0), color("ffdda3"), false)
				if recipe_id == "pincho_queso":
					FurnitureModels._cyl(root, 0.03, 0.03, 0.012, Vector3(x, 0.048, 0.011), color("d23c32"), false)
					Shapes.pad(root, Vector3(0.051, 0.015, 0.069), 0.004, 0.003, Vector3(x, 0.061, 0), color("fff1b5"), false)
					FurnitureModels._rod(root, Vector3(x, 0.066, 0), Vector3(x + side * 0.008, 0.106, 0), 0.003, color("c79055"), false)
				else:
					_scatter(root, Vector3(x, 0.041, 0), 0.018, 6, 0.01, ["dfb432", "eac42b"])
		"patatas_bravas":
			_bowl(root, 0.1, color("c98a58"))
			_cubes(root, Vector3(0, 0.055, 0), 0.06, 9, 0.03, ["efc75f", "e3b04a"])
			for p in [Vector3(0, 0.09, 0), Vector3(0.03, 0.082, 0.02), Vector3(-0.028, 0.08, -0.012)]:
				FurnitureModels._sphere(root, 0.024, p, color("d8431f"), false).scale.y = 0.45
		"croquetas":
			_plate(root)
			for k in 6:
				var c := FurnitureModels._sphere(root, 0.02, Vector3(-0.045 + (k % 3) * 0.045, 0.03 + (0.02 if k == 4 else 0.0), -0.025 + (k / 3) * 0.045), color(["c98a45", "bb7a34"][k % 2]), false)
				c.scale = Vector3(1.0, 0.9, 1.7)
				c.rotation.y = 0.3 * (k - 2)
		"flan":
			_plate(root)
			FurnitureModels._cyl(root, 0.072, 0.072, 0.004, Vector3(0, 0.017, 0), color("8a4a1e"), false)
			Shapes.lathe(root, [[0.052, 0.0], [0.052, 0.004], [0.036, 0.048], [0.03, 0.052], [0.0, 0.052]], Vector3(0, 0.017, 0), color("ecb94e"), false)
			FurnitureModels._cyl(root, 0.033, 0.036, 0.006, Vector3(0, 0.069, 0), color("7a3c14"), false)
		"tarta_queso":
			_plate(root)
			Shapes.pad(root, Vector3(0.11, 0.012, 0.075), 0.012, 0.003, Vector3(0, 0.02, 0), color("b9803f"), false)
			Shapes.pad(root, Vector3(0.108, 0.04, 0.073), 0.012, 0.005, Vector3(0, 0.045, 0), color("f6e8c0"), false)
			Shapes.pad(root, Vector3(0.108, 0.01, 0.073), 0.012, 0.004, Vector3(0, 0.068, 0), color("b92f42"), false)
			_scatter(root, Vector3(0.01, 0.077, 0), 0.025, 3, 0.012, ["d8465a", "3a4a9a"])
		"cafe", "cafe_solo":
			FurnitureModels._cyl(root, 0.062, 0.05, 0.008, Vector3(0, 0.006, 0), PLATE, false)
			Shapes.lathe(root, [[0.02, 0.0], [0.034, 0.018], [0.038, 0.05], [0.034, 0.05], [0.03, 0.02], [0.0, 0.014]], Vector3(0, 0.01, 0), PLATE, false)
			var height := 0.05 if recipe_id == "cafe" else 0.04
			FurnitureModels._cyl(root, 0.033, 0.033, 0.003, Vector3(0, height, 0), color(DRINKS[recipe_id][1]), false)
			FurnitureModels._ring(root, 0.015, 0.005, Vector3(0.046, 0.036, 0), PLATE, false).rotation.x = PI / 2.0
		"agua_mineral", "refresco", "cana", "copa_vino":
			glass(root, recipe_id, Vector3.ZERO, 1.0)
		_:
			_plate(root)
			_scatter(root, Vector3(0, 0.03, 0), 0.05, 6, 0.024, ["d9a35b", "6fae4a"])
	MeshMerge.merge(root, "plato|%s" % recipe_id)
	return root


## El vaso de una bebida, lleno hasta `level` (0-1).
static func glass(root: Node3D, recipe_id: String, at: Vector3, level: float) -> void:
	var liquid := color(DRINKS.get(recipe_id, DRINKS["agua_mineral"])[1])
	var clear := Color(0.86, 0.94, 1.0, 0.45)
	if recipe_id == "copa_vino":
		Shapes.lathe(root, [[0.036, 0.0], [0.034, 0.005], [0.006, 0.01], [0.006, 0.065], [0.03, 0.082], [0.043, 0.115], [0.036, 0.16]], at, clear, false)
		if level > 0.0:
			FurnitureModels._cyl(root, 0.038, 0.012, 0.045 * level, at + Vector3(0, 0.078 + 0.0225 * level, 0), liquid, false)
		return
	Shapes.lathe(root, [[0.032, 0.0], [0.034, 0.006], [0.042, 0.13], [0.039, 0.13], [0.032, 0.012]], at, clear, false)
	if level > 0.0:
		FurnitureModels._cyl(root, 0.037, 0.031, 0.1 * level, at + Vector3(0, 0.01 + 0.05 * level, 0), liquid, false)
	if recipe_id == "cana" and level > 0.4:
		FurnitureModels._cyl(root, 0.04, 0.038, 0.022, at + Vector3(0, 0.02 + 0.1 * level, 0), Color("fffaf0"), false)
	elif recipe_id == "refresco" and level > 0.6:
		FurnitureModels._box(root, Vector3(0.022, 0.022, 0.022), at + Vector3(0.008, 0.108, 0), Color(0.9, 0.97, 1.0, 0.8), false).rotation = Vector3(0.4, 0.6, 0)


## Botella de una bebida, de pie en y = 0 (el cuello arriba).
static func bottle(root: Node3D, recipe_id: String) -> void:
	var tint := color(DRINKS.get(recipe_id, ["d9b43c", "f0d060"])[0])
	Shapes.lathe(root, [[0.034, 0.0], [0.036, 0.008], [0.036, 0.12], [0.014, 0.165], [0.013, 0.2], [0.016, 0.202], [0.016, 0.212], [0.0, 0.212]], Vector3.ZERO, tint, false)
	Shapes.lathe(root, [[0.0368, 0.04], [0.0368, 0.095]], Vector3.ZERO, Color("f7f1e2"), false)


## Lo que se está haciendo solo en un aparato, con el origen en el centro de su casilla y el
## frente hacia +z: "olla", "sarten", "horno", "plancha" o "freidora".
static func cooking(recipe_id: String, kind: String) -> Node3D:
	var root := Node3D.new()
	var tints := look(recipe_id)
	var top := KitchenModels.TOP
	match kind:
		"olla":
			flame(root, Vector3(0, top + 0.012, 0))
			var pot := _part(root, Vector3(0, top + 0.03, 0))
			_pot(pot)
			FurnitureModels._cyl(pot, 0.139, 0.139, 0.006, Vector3(0, 0.135, 0), color(tints["sarten"]), false)
			_scatter(pot, Vector3(0, 0.14, 0), 0.1, 6, 0.014, tints["trozos"])
		"sarten":
			flame(root, Vector3(0, top + 0.012, 0))
			var pan := _part(root, Vector3(0, top + 0.03, 0))
			var radius := 0.2 if recipe_id == "paella_marisco" else 0.165
			_pan(pan, radius, true)
			FurnitureModels._cyl(pan, radius * 0.86, radius * 0.8, 0.01, Vector3(0, 0.018, 0), color(tints["sarten"]), false)
			_cubes(pan, Vector3(0, 0.03, 0), radius * 0.72, 9, 0.026, tints["trozos"])
		"horno":
			var glow := Shapes.panel(root, Vector3(0.58, 0.32, 0.006), 0.08, 0.002, Vector3(0, 0.38, 0.481), color("c9571c"), false)
			FurnitureModels._shine(glow, color("ff7a1e"), 0.9)
			var food := served(recipe_id)
			food.scale = Vector3(1.4, 1.3, 0.06)
			food.position = Vector3(0, 0.28, 0.488)
			root.add_child(food)
		"plancha":
			for k in 2:
				var steak := _part(root, Vector3(-0.12 + k * 0.24, top + 0.04, 0.14))
				Shapes.pad(steak, Vector3(0.17, 0.034, 0.12), 0.05, 0.014, Vector3.ZERO, color("8a3f28"), false)
				for j in 3:
					Shapes.pad(steak, Vector3(0.012, 0.004, 0.1), 0.004, 0.001, Vector3(-0.045 + j * 0.045, 0.018, 0), color("38190e"), false)
		"freidora":
			fryer(root, recipe_id, Vector3(0.21, top - 0.05, 0.05))
	MeshMerge.merge(root, "haciendo|%s|%s" % [kind, recipe_id])
	return root


## La cesta de la freidora con lo que se fríe (y espuma si está dentro del aceite).
static func fryer(root: Node3D, recipe_id: String, at: Vector3, foam := true) -> void:
	KitchenModels.fryer_basket(root, at, false)
	if recipe_id == "croquetas":
		for k in 6:
			FurnitureModels._sphere(root, 0.024, at + Vector3(-0.07 + (k % 3) * 0.07, 0.07, -0.05 + (k / 3) * 0.1), color("c98a45"), false).scale = Vector3(1.0, 0.9, 1.6)
	else:
		_cubes(root, at + Vector3(0, 0.055, 0), 0.1, 12, 0.032, look(recipe_id)["trozos"])
	if foam:
		for k in 9:
			FurnitureModels._sphere(root, 0.016 + 0.006 * (k % 3), at + Vector3(sin(k * 2.4) * 0.12, 0.066, cos(k * 2.4) * 0.17), color("fff3cf"), false).scale.y = 0.5


## La lumbre de un quemador encendido: corona azul con puntas naranjas.
static func flame(root: Node3D, at: Vector3) -> void:
	FurnitureModels._shine(FurnitureModels._ring(root, 0.092, 0.013, at, color("4aa3ff"), false), color("3a8cff"), 1.4)
	for k in 8:
		var a := k * TAU / 8.0
		var tip := Shapes.lathe(root, [[0.0, 0.0], [0.014, 0.008], [0.0, 0.034]], at + Vector3(cos(a) * 0.1, 0, sin(a) * 0.1), color("ff9a3a"), false)
		FurnitureModels._shine(tip, color("ff7a1e"), 1.3)


static func _part(root: Node3D, at: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = at
	root.add_child(n)
	return n


# --- Mientras se cocina --------------------------------------------------------------------

## Sartén de `radius`; con `handle`, el mango va hacia +z (hacia quien cocina).
static func _pan(root: Node3D, radius: float, handle: bool) -> void:
	Shapes.lathe(root, [[radius * 0.78, 0.0], [radius, 0.03], [radius * 1.04, 0.036], [radius * 0.95, 0.034], [radius * 0.76, 0.008], [0.0, 0.008]], Vector3.ZERO, BLACK, false)
	if handle:
		Shapes.tube(root, [Vector3(0, 0.03, radius * 0.95), Vector3(0, 0.05, radius + 0.06), Vector3(0, 0.055, radius + 0.2)], 0.014, BLACK, false)
	else:
		for side in [-1.0, 1.0]:
			Shapes.tube(root, [Vector3(side * radius, 0.03, -0.025), Vector3(side * (radius + 0.022), 0.034, 0), Vector3(side * radius, 0.03, 0.025)], 0.006, color("c2352e"), false)


static func _pot(root: Node3D) -> void:
	Shapes.lathe(root, [[0.13, 0.0], [0.15, 0.015], [0.152, 0.17], [0.16, 0.178], [0.143, 0.178], [0.14, 0.12], [0.0, 0.12]], Vector3.ZERO, Color("c4cad0"), false)
	for x in [-1.0, 1.0]:
		Shapes.tube(root, [Vector3(x * 0.15, 0.14, -0.04), Vector3(x * 0.19, 0.142, -0.02), Vector3(x * 0.19, 0.142, 0.02), Vector3(x * 0.15, 0.14, 0.04)], 0.01, BLACK, false)


static func _bowl(root: Node3D, radius: float, tint: Color) -> void:
	Shapes.lathe(root, [[radius * 0.45, 0.0], [radius * 0.8, radius * 0.28], [radius, radius * 0.62], [radius * 0.94, radius * 0.62], [radius * 0.76, radius * 0.3], [0.0, radius * 0.2]], Vector3.ZERO, tint, false)


static func _plate(root: Node3D) -> void:
	Shapes.lathe(root, [[0.05, 0.0], [0.09, 0.008], [0.112, 0.018], [0.11, 0.021], [0.08, 0.013], [0.0, 0.012]], Vector3.ZERO, PLATE, false)


## `count` bolitas repartidas en un círculo (siempre igual: sin azar).
static func _scatter(root: Node3D, at: Vector3, radius: float, count: int, size: float, colors: Array) -> void:
	for k in count:
		var a := k * 2.4
		var r := radius * sqrt((k + 0.5) / count)
		var m := FurnitureModels._sphere(root, size, at + Vector3(cos(a) * r, (k % 3) * size * 0.25, sin(a) * r), color(colors[k % colors.size()]), false)
		m.scale = Vector3(1.0, 0.7, 1.0)


static func _cubes(root: Node3D, at: Vector3, radius: float, count: int, size: float, colors: Array) -> void:
	for k in count:
		var a := k * 2.4
		var r := radius * sqrt((k + 0.5) / count)
		var m := FurnitureModels._box(root, Vector3(size, size * 0.85, size), at + Vector3(cos(a) * r, (k % 3) * size * 0.3, sin(a) * r), color(colors[k % colors.size()]), false)
		m.rotation = Vector3(0.2 * (k % 3), k * 0.9, 0.25 * (k % 2))
