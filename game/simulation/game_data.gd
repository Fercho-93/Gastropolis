extends Node
## Autoload "GameData": carga el contenido del juego desde los JSON de res://data.

const DATA_DIR := "res://data/"
## Dinero con el que empieza una partida nueva: con él se compra el local y se equipa.
const NEW_GAME_MONEY := 66000
## Cada día se pagan en tasas e impuestos 1/700 del valor del local.
const TAX_DIVISOR := 700.0

## id -> diccionario con los datos del ingrediente.
var ingredients: Dictionary = {}
## id -> diccionario con los datos de la receta.
var recipes: Dictionary = {}
## Local, personal, carta y dinero con los que empieza la partida.
var start: Dictionary = {}
## Llegada de clientes por hora y tamaño de los grupos.
var demand: Dictionary = {}
## Barrios donde se puede abrir el restaurante, en orden (id -> datos).
var barrios: Dictionary = {}
## Planos que tuvo antes el restaurante montado (los de start["local"]): los necesitan las
## partidas que se empezaron con ellos.
var planos_antiguos: Array = []
## Tipos de vecino (estudiante, ejecutivo...) y rasgos de carácter.
var perfiles: Dictionary = {}
var rasgos: Dictionary = {}
## Vida del barrio: vínculos entre vecinos, boca a boca y gente de la calle.
var vida_barrio: Dictionary = {}
## Colecciones (estilos) de muebles: paleta y a qué perfiles gustan.
var colecciones: Dictionary = {}
## Catálogo de muebles y decoración del modo construcción.
var muebles: Dictionary = {}
## Locales que se pueden comprar (id -> datos), del más pequeño al más grande.
var locales: Dictionary = {}
## Suelos y paredes (estilos, ventanas y adornos) del modo construcción.
var suelos: Dictionary = {}
var paredes: Dictionary = {}
## Toldos, carteles y obra de la puerta (fachada.json, tal cual).
var fachada: Dictionary = {}
## Tipos de habitación (baños, ropero, barra, despacho).
var habitaciones: Dictionary = {}
## Luz a lo largo del día (iluminacion.json, tal cual; lo interpreta LightCycle).
var iluminacion: Dictionary = {}
var ambiente_local: Dictionary = {}
## IA de los clientes: necesidades, momentos y guion de la visita; y lo que pueden hacer.
var clientes_ia: Dictionary = {}
var acciones_clientes: Array = []
## IA del personal: ritmos de las necesidades, descansos, momentos... y rasgos de carácter.
var personal_ia: Dictionary = {}
var rasgos_personal: Dictionary = {}
## Proveedores por reparto y reglas de la despensa (GDD 5.5).
var proveedores: Dictionary = {}
var despensa: Dictionary = {}


func _ready() -> void:
	load_all()


func load_all() -> void:
	ingredients = _by_id(_load_json("ingredients.json"))
	recipes = _by_id(_load_json("recipes.json"))
	start = _load_json("restaurant_start.json")
	planos_antiguos = _load_json("planos_antiguos.json")
	demand = _load_json("demand.json")
	barrios = _by_id(_load_json("barrios.json"))
	perfiles = _by_id(_load_json("perfiles.json"))
	rasgos = _by_id(_load_json("rasgos.json"))
	vida_barrio = _load_json("vida_barrio.json")
	muebles = _by_id(_load_json("muebles.json"))
	locales = _by_id(_load_json("locales.json"))
	suelos = _by_id(_load_json("suelos.json"))
	habitaciones = _by_id(_load_json("habitaciones.json"))
	colecciones = _by_id(_load_json("colecciones.json"))
	personal_ia = _load_json("personal_ia.json")
	proveedores = _load_json("proveedores.json")
	despensa = _load_json("despensa.json")
	rasgos_personal = _by_id(_load_json("rasgos_personal.json"))
	var walls = _load_json("paredes.json")
	paredes = { "estilos": _by_id(walls["estilos"]), "aberturas": _by_id(walls["aberturas"]), "adornos": _by_id(walls["adornos"]),
			"puertas": _by_id(walls.get("puertas", [])), "puerta_de_serie": walls.get("puerta_de_serie", {}) }
	fachada = _load_json("fachada.json")
	iluminacion = _load_json("iluminacion.json")
	ambiente_local = _load_json("ambiente_local.json")
	clientes_ia = _load_json("clientes_ia.json")
	acciones_clientes = _load_json("acciones_clientes.json")
	for error in validate():
		push_error(error)


## Todo lo que necesita RestaurantSim para arrancar. Con un barrio, la clientela son sus
## vecinos; sin él, clientes anónimos con la demanda genérica.
## Con un local, se parte de ese local vacío comprado con el dinero inicial: queda lo que
## sobra y sin personal (el gestor se encarga de todo hasta que contrate).
func sim_data(barrio_id: String = "", local_id: String = "") -> Dictionary:
	var data := { "ingredients": ingredients, "recipes": recipes, "start": start, "demand": demand, "muebles": muebles, "fachada": fachada,
			"acabados": { "suelos": suelos, "paredes": paredes, "habitaciones": habitaciones, "colecciones": colecciones },
			"clientes_ia": clientes_ia, "acciones_clientes": acciones_clientes }
	data["planos_antiguos"] = planos_antiguos
	data["ambiente_local"] = ambiente_local
	data["personal_ia"] = personal_ia
	data["proveedores"] = proveedores
	data["despensa"] = despensa
	data["rasgos_personal"] = rasgos_personal
	if barrios.has(barrio_id):
		data["barrio"] = barrios[barrio_id]
		data["perfiles"] = perfiles
		data["rasgos"] = rasgos
		data["vida_barrio"] = vida_barrio
	if locales.has(local_id):
		var local: Dictionary = locales[local_id]
		var price := local_price(local_id, barrio_id)
		var begin: Dictionary = start.duplicate(true)
		begin["local"] = LocalFactory.build(int(local["comedor"][0]), int(local["comedor"][1]))
		begin["dinero_inicial"] = NEW_GAME_MONEY - price
		# Al empezar no hay nadie contratado: el gestor lo hace todo, también los pedidos.
		begin["personal"] = []
		# Ni carta ni existencias: el gestor elige sus platos y compra lo que necesitan.
		begin["carta"] = []
		begin["stock_objetivo"] = { "bebidas": 0 }
		data["start"] = begin
		data["pedidos_manuales"] = true
		data["local_comprado"] = { "id": local_id, "nombre": local["nombre"], "precio": price,
				"tasas_dia": roundf(price / TAX_DIVISOR), "calle": local.get("calle", ""),
				"visibilidad": float(local.get("visibilidad", 1.0)) }
	return data


## Lo que cuesta un local en un barrio: el precio base por lo caro que sea el suelo allí
## y por lo bien situado que esté (en una calle principal o una esquina se paga más).
func local_price(local_id: String, barrio_id: String) -> int:
	var base := float(locales[local_id]["precio"])
	var factor := float(barrios[barrio_id]["alquiler_dia"]) / 100.0 if barrios.has(barrio_id) else 1.0
	var location := 0.7 + 0.3 * float(locales[local_id].get("visibilidad", 1.0))
	return roundi(base * factor * location / 500.0) * 500


## Comprueba que el contenido es coherente. Devuelve la lista de errores.
func validate() -> Array[String]:
	var errors: Array[String] = []
	for e in LightCycle.validate(iluminacion):
		errors.append(e)
	errors.append_array(RecipeSteps.validate(recipes))
	for recipe_id in recipes:
		var recipe: Dictionary = recipes[recipe_id]
		for ingredient_id in recipe["ingredientes"]:
			if not ingredients.has(ingredient_id):
				errors.append("Receta '%s' usa ingrediente desconocido '%s'" % [recipe_id, ingredient_id])
	for item in start.get("carta", []):
		if not recipes.has(item["receta"]):
			errors.append("La carta incluye la receta desconocida '%s'" % item["receta"])
	for ingredient_id in start.get("stock_objetivo", {}):
		if not ingredients.has(ingredient_id):
			errors.append("Stock objetivo de ingrediente desconocido '%s'" % ingredient_id)
	for col_id in colecciones:
		for key in ["gusta", "disgusta"]:
			for profile_id in colecciones[col_id].get(key, []):
				if not perfiles.has(profile_id):
					errors.append("Colección '%s' nombra un perfil desconocido '%s'" % [col_id, profile_id])
	for mueble_id in muebles:
		var m: Dictionary = muebles[mueble_id]
		if m.get("coleccion", "") != "" and not colecciones.has(m["coleccion"]):
			errors.append("Mueble '%s' es de una colección desconocida '%s'" % [mueble_id, m["coleccion"]])
		for v in m.get("variantes", []):
			if not v.has("id") or not v.has("colores"):
				errors.append("Mueble '%s' tiene una variante sin id o sin colores" % mueble_id)
	for barrio_id in barrios:
		for profile_id in barrios[barrio_id]["poblacion"]:
			if not perfiles.has(profile_id):
				errors.append("Barrio '%s' tiene un perfil desconocido '%s'" % [barrio_id, profile_id])
		var b: Dictionary = barrios[barrio_id]
		for r in b.get("competencia", []):
			for profile_id in r.get("publico", []):
				if not perfiles.has(profile_id):
					errors.append("Rival '%s' de '%s' se dirige a un perfil desconocido '%s'" % [r["nombre"], barrio_id, profile_id])
		for profile_id in b.get("de_paso", {}).get("perfiles", {}):
			if not perfiles.has(profile_id):
				errors.append("Barrio '%s' recibe gente de paso de un perfil desconocido '%s'" % [barrio_id, profile_id])
		var week: Dictionary = b.get("semana", {})
		for meal in week:
			if (week[meal] as Array).size() != 7:
				errors.append("Barrio '%s': la semana de '%s' debe tener 7 días" % [barrio_id, meal])
		if b.has("meses") and (b["meses"] as Array).size() != 12:
			errors.append("Barrio '%s': 'meses' debe tener 12 valores" % barrio_id)
	for profile_id in perfiles:
		for trait_id in perfiles[profile_id]["rasgos"]:
			if not rasgos.has(trait_id):
				errors.append("Perfil '%s' usa un rasgo desconocido '%s'" % [profile_id, trait_id])
		for recipe_id in perfiles[profile_id]["gustos"]:
			if not recipes.has(recipe_id):
				errors.append("Perfil '%s' le gusta una receta desconocida '%s'" % [profile_id, recipe_id])
		var routine: Dictionary = perfiles[profile_id].get("rutina", {})
		for meal in ["comida", "cena"]:
			if routine.has(meal) and (routine[meal] as Array).size() != 7:
				errors.append("Perfil '%s': la rutina de '%s' debe tener 7 días" % [profile_id, meal])
		if routine.has("meses") and (routine["meses"] as Array).size() != 12:
			errors.append("Perfil '%s': los meses de la rutina deben ser 12" % profile_id)
	for profile_id in vida_barrio.get("vinculos", {}).get("afines", {}):
		if not perfiles.has(profile_id):
			errors.append("vida_barrio.json: perfil desconocido '%s' en 'afines'" % profile_id)
	for local_id in locales:
		var size: Array = locales[local_id]["comedor"]
		if size.size() != 2 or int(size[1]) < LocalFactory.MIN_HEIGHT:
			errors.append("El local '%s' tiene un comedor con tamaño no válido" % local_id)
	for m in start.get("local", {}).get("muebles", []):
		if not muebles.has(m["tipo"]):
			errors.append("El local empieza con un mueble desconocido '%s'" % m["tipo"])
	errors.append_array(_validate_customers())
	errors.append_array(_validate_staff_ai())
	errors.append_array(_validate_pantry())
	errors.append_array(_validate_service())
	return errors


func _validate_service() -> Array[String]:
	var errors: Array[String] = []
	var config := ambiente_local
	if config.get("exterior_mes", []).size() != 12 or config.get("volumen", []).size() != 3:
		errors.append("Faltan meses del año o niveles de la gramola en ambiente_local.json")
	if float(config.get("inercia_minutos", 0)) <= 0 or float(config.get("intervalo", 0)) <= 0:
		errors.append("Los intervalos de ambiente deben ser positivos")
	for id in config.get("fuentes", {}):
		var values: Array = config.fuentes[id]
		if not muebles.has(id) or values.size() != 2 or values[0] < 0 or values[1] < 0:
			errors.append("Revisa el ruido y el calor de '%s'" % id)
	var stock: Dictionary = despensa.get("vajilla", {})
	for key in ["vasos", "platos"]:
		var pack: Dictionary = stock.get(key, {})
		if pack.get("inicio", 0) <= 0 or pack.get("lote", 0) <= 0 or pack.get("precio", 0) <= 0:
			errors.append("Falta cantidad inicial, lote o precio de '%s'" % key)
	var washing: Dictionary = stock.get("equipos", {})
	for id in ["manual", "fregadero"] + RoomConditions.WASHING:
		var spec: Dictionary = washing.get(id, {})
		if id != "manual" and not muebles.has(id):
			errors.append("Falta la pieza de lavado '%s' en el catálogo" % id)
		var fields := ["cesta", "por_pieza", "euros_pieza"] if id in ["manual", "fregadero"] else ["cesta", "carga", "ciclo", "euros_ciclo"]
		for field in fields:
			if spec.get(field, 0) <= 0:
				errors.append("Revisa '%s' del lavado con '%s'" % [field, id])
	return errors


## Proveedores y despensa: cada ingrediente tiene su reparto y cada reparto, a quién comprar.
func _validate_pantry() -> Array[String]:
	var errors: Array[String] = []
	var categories := {}
	for c in proveedores.get("repartos", []):
		categories[c["id"]] = true
		if c.get("proveedores", []).is_empty():
			errors.append("proveedores.json: el reparto '%s' no tiene proveedores" % c["id"])
		for s in c.get("proveedores", []):
			for key in ["id", "nombre", "precio", "calidad", "fiabilidad", "pedido_minimo", "descripcion"]:
				if not s.has(key):
					errors.append("proveedores.json: a un proveedor de '%s' le falta '%s'" % [c["id"], key])
	for ingredient_id in ingredients:
		var ingredient: Dictionary = ingredients[ingredient_id]
		if not categories.has(ingredient.get("reparto", "")):
			errors.append("ingredients.json: '%s' no tiene un reparto conocido" % ingredient_id)
		if float(ingredient.get("ocupa", 0.0)) <= 0.0:
			errors.append("ingredients.json: '%s' no dice cuánto ocupa" % ingredient_id)
	for recipe_id in recipes:
		if recipes[recipe_id].has("tanda"):
			for key in ["raciones", "acabado_min", "dura_dias"]:
				if not recipes[recipe_id]["tanda"].has(key):
					errors.append("recipes.json: a la tanda de '%s' le falta '%s'" % [recipe_id, key])
	for key in ["capacidad_base", "cajas", "tandas"]:
		if not despensa.has(key):
			errors.append("despensa.json no tiene '%s'" % key)
	return errors


## IA de los clientes: categorías de las recetas, necesidades, momentos y acciones coherentes.
func _validate_customers() -> Array[String]:
	var errors: Array[String] = []
	errors.append_array(DietaryMenu.validate(clientes_ia.get("dietas", {}), ingredients))
	for recipe_id in recipes:
		if not CustomerOrders.CATEGORIES.has(recipes[recipe_id].get("categoria", "principal")):
			errors.append("Receta '%s' con categoría desconocida '%s'" % [recipe_id, recipes[recipe_id]["categoria"]])
	if not recipes.values().any(func(r): return r.get("categoria", "principal") == "principal"):
		errors.append("No hay ningún plato principal")
	var needs: Dictionary = clientes_ia.get("necesidades", {})
	for id in needs:
		if not Needs.CATALOG.has(id):
			errors.append("clientes_ia: necesidad desconocida '%s'" % id)
	for profile_id in clientes_ia.get("modificadores", {}).get("perfil", {}):
		if not perfiles.has(profile_id):
			errors.append("clientes_ia: modificador de un perfil desconocido '%s'" % profile_id)
	for trait_id in clientes_ia.get("modificadores", {}).get("rasgo", {}):
		if not rasgos.has(trait_id):
			errors.append("clientes_ia: modificador de un rasgo desconocido '%s'" % trait_id)
	for id in clientes_ia.get("momentos", {}):
		var m: Dictionary = clientes_ia["momentos"][id]
		if not m.has("texto") or not m.has("valor"):
			errors.append("clientes_ia: el momento '%s' necesita texto y valor" % id)
	if (clientes_ia.get("abrigos_por_mes", []) as Array).size() != 12:
		errors.append("clientes_ia: 'abrigos_por_mes' debe tener 12 valores")
	var contexts := [CustomerAI.CONTEXT_QUEUE, CustomerAI.CONTEXT_BAR, CustomerAI.CONTEXT_WAITING, CustomerAI.CONTEXT_EATING, CustomerAI.CONTEXT_AFTER]
	var ids := {}
	for a in acciones_clientes:
		var id: String = a.get("id", "")
		if id == "" or ids.has(id):
			errors.append("acciones_clientes: acción sin id o repetida '%s'" % id)
		ids[id] = true
		for ctx in a.get("contextos", []):
			if not contexts.has(ctx):
				errors.append("acciones_clientes: '%s' en un contexto desconocido '%s'" % [id, ctx])
		for need in a.get("cubre", {}).keys() + a.get("anuncia", {}).keys():
			if not needs.has(need):
				errors.append("acciones_clientes: '%s' cubre una necesidad desconocida '%s'" % [id, need])
		if (a.get("duracion", []) as Array).size() != 2:
			errors.append("acciones_clientes: '%s' necesita duración [mín, máx]" % id)
	return errors


## Personal: rasgos con nombre y descripción, y personal_ia.json con lo que necesita la IA.
func _validate_staff_ai() -> Array[String]:
	var errors: Array[String] = []
	for trait_id in rasgos_personal:
		var t: Dictionary = rasgos_personal[trait_id]
		if not t.has("nombre") or not t.has("descripcion"):
			errors.append("Rasgo del personal '%s' sin nombre o sin descripción" % trait_id)
		if t.has("horas") and (not t.has("rapidez_horas") or not t.has("rapidez_resto")):
			errors.append("Rasgo del personal '%s' con horas pero sin rapidez_horas/rapidez_resto" % trait_id)
	for p in start.get("personal", []):
		for trait_id in p.get("rasgos", []):
			if not rasgos_personal.has(trait_id):
				errors.append("%s empieza con un rasgo desconocido '%s'" % [p["nombre"], trait_id])
	for key in ["necesidades_iniciales", "gasto", "moral", "cuidarse", "rato_libre", "momentos", "relaciones", "cocina", "tareas"]:
		if not personal_ia.has(key):
			errors.append("personal_ia.json no tiene '%s'" % key)
	for care_id in personal_ia.get("cuidarse", {}):
		var c: Dictionary = personal_ia["cuidarse"][care_id]
		for key in ["necesidad", "pide", "urgente", "minutos", "cubre"]:
			if not c.has(key):
				errors.append("personal_ia.json: '%s' no tiene '%s'" % [care_id, key])
		if c.has("necesidad") and not Needs.CATALOG.has(c["necesidad"]):
			errors.append("personal_ia.json: '%s' cubre una necesidad desconocida '%s'" % [care_id, c["necesidad"]])
	for moment_id in personal_ia.get("momentos", {}):
		var m: Dictionary = personal_ia["momentos"][moment_id]
		if not m.has("texto") or not m.has("valor") or not m.has("minutos"):
			errors.append("personal_ia.json: el momento '%s' necesita texto, valor y minutos" % moment_id)
	return errors


static func _load_json(file_name: String) -> Variant:
	var path := DATA_DIR + file_name
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed == null:
		push_error("No se pudo leer %s" % path)
	return parsed


static func _by_id(entries: Variant) -> Dictionary:
	var by_id := {}
	if entries is Array:
		for entry in entries:
			by_id[entry["id"]] = entry
	return by_id
